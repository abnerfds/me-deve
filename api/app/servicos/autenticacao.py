"""Conta e sessão — RN-001 a RN-004, RN-092, RN-100 a RN-105.

Duas regras guiam este módulo:
- nenhuma resposta revela quais e-mails têm conta (RN-101, RN-103);
- senha em claro nunca sai daqui — nem para log, nem para exceção (RN-164).
"""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, timedelta

from sqlalchemy import delete, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from app.configuracoes import Configuracoes
from app.dominio import validacoes
from app.dominio.erros import ErroDeRegra, ServicoIndisponivel
from app.dominio.relogio import Relogio
from app.esquemas import autenticacao as esquemas
from app.infra import seguranca, tabelas
from app.infra.email import Correio, FalhaAoEnviar
from app.infra.play import CompraEncerrada, CompraInvalida, VerificadorDePlay, rotulo_do_token
from app.servicos import acompanhamento, exportacao, journal

_log = logging.getLogger(__name__)

_CREDENCIAL_INVALIDA = ErroDeRegra("RN-101", "Senha incorreta · Esqueci minha senha", "senha")


async def assinatura_atual(
    sessao: AsyncSession, usuario_id: uuid.UUID
) -> tabelas.Assinatura | None:
    """A última assinatura registrada — a de maior `expira_em`."""
    linha: tabelas.Assinatura | None = await sessao.scalar(
        select(tabelas.Assinatura)
        .where(tabelas.Assinatura.usuario_id == usuario_id)
        .order_by(tabelas.Assinatura.expira_em.desc())
        .limit(1)
    )
    return linha


async def perfil_da_conta(
    sessao: AsyncSession, usuario: tabelas.Usuario, agora: datetime
) -> esquemas.Perfil:
    """O perfil com tudo que precisa do banco: a assinatura e a contagem de relatórios de `12b`.

    Existe para o perfil não depender de qual rota o montou. Só `GET /configuracoes` lia a
    assinatura: entrar na conta e salvar um interruptor devolviam o perfil sem carência, sem
    "assinante desde" e sem cancelamento — e o app, que guarda o perfil que o servidor devolve,
    apagava a faixa âmbar de `12b` no primeiro toque em Ajustes.
    """
    atual = await assinatura_atual(sessao, usuario.id)
    return montar_perfil(
        usuario,
        agora,
        em_carencia=atual is not None and atual.em_carencia,
        assinante_desde=atual.inicia_em if atual else None,
        cancelada=atual is not None and atual.cancelada,
        relatorios_no_mes=await exportacao.relatorios_no_mes(sessao, usuario.id, agora),
    )


def montar_perfil(
    usuario: tabelas.Usuario,
    agora: datetime,
    em_carencia: bool = False,
    assinante_desde: datetime | None = None,
    relatorios_no_mes: int = 0,
    cancelada: bool = False,
) -> esquemas.Perfil:
    """O card de conta de `1l` e o estado Pro de `12b` (RN-141, RN-143).

    `assinante_desde` vem da assinatura, não de uma conta para trás a partir de `pro_ate`: o
    período pago nem sempre é de 30 dias, e o cartão de `12b` mostra a data para a pessoa
    conferir com o extrato do Play.
    """
    pro = usuario.pro_ate is not None and usuario.pro_ate > agora
    return esquemas.Perfil(
        id=str(usuario.id),
        nome=usuario.nome,
        email=usuario.email,
        lembrete_atraso=usuario.lembrete_atraso,
        lembrete_diario=usuario.lembrete_diario,
        tema=usuario.tema,
        pro=pro,
        pro_ate=usuario.pro_ate,
        assinante_desde=assinante_desde if pro else None,
        em_carencia=pro and em_carencia,
        assinatura_cancelada=pro and cancelada,
        relatorios_no_mes=relatorios_no_mes,
        email_confirmado=usuario.email_confirmado_em is not None,
    )


async def _abrir_sessao(
    sessao: AsyncSession, usuario: tabelas.Usuario, relogio: Relogio, cfg: Configuracoes
) -> esquemas.Sessao:
    """RN-100 — par de tokens. Do de renovação guardamos só o hash (RN-164)."""
    agora = relogio.agora()
    identificador = uuid.uuid4()
    acesso, expira = seguranca.gerar_token_de_acesso(usuario.id, identificador, agora, cfg)
    renovacao = seguranca.gerar_token_opaco()
    sessao.add(
        tabelas.Sessao(
            id=identificador,
            usuario_id=usuario.id,
            token_hash=seguranca.resumir_token(renovacao),
            expira_em=agora + timedelta(days=cfg.dias_do_token_de_renovacao),
            criado_em=agora,
        )
    )
    await sessao.flush()
    return esquemas.Sessao(token_de_acesso=acesso, token_de_renovacao=renovacao, expira_em=expira)


async def cadastrar(
    sessao: AsyncSession,
    pedido: esquemas.PedidoDeCadastro,
    relogio: Relogio,
    cfg: Configuracoes,
) -> esquemas.ContaCriada:
    """`1c` + `8a` + `8b`. E-mail repetido responde 409 com a mensagem de `11b` (RN-001)."""
    nome = validacoes.exigir_nome(pedido.nome)
    email = validacoes.exigir_email(pedido.email)
    senha = validacoes.exigir_senha(pedido.senha)

    usuario = tabelas.Usuario(
        id=uuid.uuid4(),
        nome=nome,
        email=email,
        senha_hash=seguranca.gerar_hash_de_senha(senha),
        criado_em=relogio.agora(),
    )
    sessao.add(usuario)
    try:
        await sessao.flush()
    except IntegrityError as erro:
        await sessao.rollback()
        raise ErroDeRegra("RN-001", "Esse e-mail já tem conta · Entrar", "email") from erro

    return esquemas.ContaCriada(
        sessao=await _abrir_sessao(sessao, usuario, relogio, cfg),
        perfil=await perfil_da_conta(sessao, usuario, relogio.agora()),
    )


async def entrar(
    sessao: AsyncSession,
    pedido: esquemas.PedidoDeLogin,
    relogio: Relogio,
    cfg: Configuracoes,
) -> esquemas.ContaCriada:
    """`8c`.

    RN-101: e-mail inexistente e senha errada respondem a mesma coisa, e o hash é conferido
    mesmo sem usuário, para o tempo de resposta não revelar quais e-mails têm conta.
    """
    email = validacoes.normalizar_email(pedido.email)
    usuario = await sessao.scalar(select(tabelas.Usuario).where(tabelas.Usuario.email == email))
    confere = seguranca.conferir_senha(
        pedido.senha, usuario.senha_hash if usuario is not None else None
    )
    if usuario is None or not confere:
        raise _CREDENCIAL_INVALIDA

    if seguranca.precisa_reprocessar(usuario.senha_hash):
        usuario.senha_hash = seguranca.gerar_hash_de_senha(pedido.senha)

    return esquemas.ContaCriada(
        sessao=await _abrir_sessao(sessao, usuario, relogio, cfg),
        perfil=await perfil_da_conta(sessao, usuario, relogio.agora()),
    )


async def renovar(
    sessao: AsyncSession, token: str, relogio: Relogio, cfg: Configuracoes
) -> esquemas.Sessao:
    """RN-102 — o app renova sozinho, sem jogar o usuário para fora."""
    agora = relogio.agora()

    # Revogar e conferir no mesmo UPDATE: ler `revogada_em is None` e gravar depois deixava o
    # mesmo token de renovação, usado duas vezes em paralelo, abrir duas cadeias de sessão — que
    # é exatamente o reuso que a rotação existe para detectar (RN-164).
    usuario_id = await sessao.scalar(
        update(tabelas.Sessao)
        .where(
            tabelas.Sessao.token_hash == seguranca.resumir_token(token),
            tabelas.Sessao.revogada_em.is_(None),
            tabelas.Sessao.expira_em > agora,
        )
        .values(revogada_em=agora)
        .returning(tabelas.Sessao.usuario_id)
    )
    if usuario_id is None:
        raise _CREDENCIAL_INVALIDA

    usuario = await sessao.get(tabelas.Usuario, usuario_id)
    if usuario is None:  # pragma: no cover -- a FK com CASCADE torna este estado inalcançável
        raise _CREDENCIAL_INVALIDA

    return await _abrir_sessao(sessao, usuario, relogio, cfg)


async def esquecer_senha(
    sessao: AsyncSession,
    email_bruto: str,
    relogio: Relogio,
    cfg: Configuracoes,
    correio: Correio,
) -> None:
    """`11e` — RN-103: responde 202 sempre, exista ou não a conta.

    A tela sempre vira "Link enviado". Quem não tem conta simplesmente não recebe e-mail.
    """
    email = validacoes.normalizar_email(email_bruto)
    usuario = await sessao.scalar(select(tabelas.Usuario).where(tabelas.Usuario.email == email))
    if usuario is None:
        return

    # O link novo invalida os anteriores: pedir "esqueci minha senha" três vezes deixava três
    # links vivos por uma hora, e o primeiro e-mail — o que tem mais chance de ter vazado, porque
    # é o mais antigo — continuava valendo.
    await sessao.execute(
        update(tabelas.TokenDeRedefinicao)
        .where(
            tabelas.TokenDeRedefinicao.usuario_id == usuario.id,
            tabelas.TokenDeRedefinicao.usado_em.is_(None),
        )
        .values(usado_em=relogio.agora())
    )

    token = seguranca.gerar_token_opaco()
    sessao.add(
        tabelas.TokenDeRedefinicao(
            id=uuid.uuid4(),
            usuario_id=usuario.id,
            token_hash=seguranca.resumir_token(token),
            expira_em=relogio.agora() + timedelta(minutes=cfg.minutos_do_token_de_redefinicao),
            criado_em=relogio.agora(),
        )
    )
    await sessao.flush()
    try:
        # O token vai no **fragmento**: o navegador não o envia ao servidor, então ele não entra
        # no log de acesso nem em referer nenhum. Na query, cada clique no link escrevia o token
        # em texto puro no log da API — e quem lesse o log trocaria a senha da conta.
        await correio.enviar_link_de_redefinicao(
            email,
            f"{cfg.url_do_app}/nova-senha#t={token}",
            nome=usuario.nome,
            empresa=await sessao.get(tabelas.Empresa, 1),
        )
    except FalhaAoEnviar:
        # RN-103 — a resposta é 202 exista ou não a conta. Se a falha do fornecedor virasse 500,
        # o endpoint diria quem tem conta: 202 para quem não tem, 500 para quem tem. O log fica
        # sem o e-mail e sem o token; o que interessa para operar é que o Resend recusou.
        _log.warning("o link de redefinição não saiu: o fornecedor de e-mail recusou o envio")


async def redefinir_senha(
    sessao: AsyncSession, pedido: esquemas.PedidoDeRedefinicao, relogio: Relogio
) -> None:
    """RN-104 — uso único, 60 minutos, e derruba todas as sessões vivas."""
    agora = relogio.agora()
    nova = validacoes.exigir_senha(pedido.nova_senha, "nova_senha")

    # Marcar e conferir no mesmo UPDATE, como na renovação: ler `usado_em is None` e gravar
    # depois deixava o link de **uso único** ser usado duas vezes em paralelo, e quem gravasse
    # por último definia a senha da conta.
    usuario_id = await sessao.scalar(
        update(tabelas.TokenDeRedefinicao)
        .where(
            tabelas.TokenDeRedefinicao.token_hash == seguranca.resumir_token(pedido.token),
            tabelas.TokenDeRedefinicao.usado_em.is_(None),
            tabelas.TokenDeRedefinicao.expira_em > agora,
        )
        .values(usado_em=agora)
        .returning(tabelas.TokenDeRedefinicao.usuario_id)
    )
    if usuario_id is None:
        raise ErroDeRegra("RN-104", "Esse link expirou. Peça um novo.", "token")

    await _trocar_senha_e_derrubar_sessoes(sessao, usuario_id, nova, agora)


async def trocar_senha(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    pedido: esquemas.PedidoDeTrocaDeSenha,
    relogio: Relogio,
    cfg: Configuracoes,
) -> esquemas.Sessao:
    """`9a` — RN-105: exige a senha atual e invalida as sessões existentes.

    Devolve um par novo. Sem isso, quem acabou de trocar a senha também perderia a própria
    sessão: o token de acesso duraria mais alguns minutos e, na primeira renovação, o app
    devolveria a pessoa para `8c` — logo depois de ela fazer tudo certo.
    """
    if not seguranca.conferir_senha(pedido.senha_atual, usuario.senha_hash):
        raise ErroDeRegra("RN-105", "Senha incorreta", "senha_atual")
    nova = validacoes.exigir_senha(pedido.nova_senha, "nova_senha")
    await _trocar_senha_e_derrubar_sessoes(sessao, usuario.id, nova, relogio.agora())
    return await _abrir_sessao(sessao, usuario, relogio, cfg)


async def _trocar_senha_e_derrubar_sessoes(
    sessao: AsyncSession, usuario_id: uuid.UUID, nova_senha: str, agora: datetime
) -> None:
    await sessao.execute(
        update(tabelas.Usuario)
        .where(tabelas.Usuario.id == usuario_id)
        .values(senha_hash=seguranca.gerar_hash_de_senha(nova_senha))
    )
    await sessao.execute(
        update(tabelas.Sessao)
        .where(tabelas.Sessao.usuario_id == usuario_id, tabelas.Sessao.revogada_em.is_(None))
        .values(revogada_em=agora)
    )
    # RN-104 — trocar a senha por qualquer caminho invalida os links de redefinição pendentes.
    await sessao.execute(
        update(tabelas.TokenDeRedefinicao)
        .where(
            tabelas.TokenDeRedefinicao.usuario_id == usuario_id,
            tabelas.TokenDeRedefinicao.usado_em.is_(None),
        )
        .values(usado_em=agora)
    )
    await sessao.flush()


async def sair(sessao: AsyncSession, sessao_id: uuid.UUID, agora: datetime) -> None:
    """`9b` — "Suas dívidas continuam salvas na nuvem".

    Derruba **este** aparelho, não todos: sair no tablet não pode obrigar a digitar a senha de
    novo no telefone. Quem quer derrubar tudo troca a senha (RN-105).
    """
    await sessao.execute(
        update(tabelas.Sessao)
        .where(tabelas.Sessao.id == sessao_id, tabelas.Sessao.revogada_em.is_(None))
        .values(revogada_em=agora)
    )
    await sessao.flush()


async def sair_pelo_token(sessao: AsyncSession, token: str, agora: datetime) -> None:
    """`9b` na web (RN-106) — a sessão é achada pelo cookie, não pelo token de acesso.

    Assim sair funciona mesmo com o acesso vencido, que é o normal de uma aba esquecida aberta.
    """
    await sessao.execute(
        update(tabelas.Sessao)
        .where(
            tabelas.Sessao.token_hash == seguranca.resumir_token(token),
            tabelas.Sessao.revogada_em.is_(None),
        )
        .values(revogada_em=agora)
    )
    await sessao.flush()


async def _cancelar_renovacao(viva: tabelas.Assinatura, verificador: VerificadorDePlay) -> None:
    """RN-093 — cancela, ou confirma com o Google que não há o que cancelar."""
    try:
        await verificador.cancelar(viva.produto, viva.token_de_compra)
        return
    except CompraInvalida:
        pass
    except Exception as erro:
        # Google fora do ar, ou credencial colada errada: nada é apagado, e a pessoa tenta de novo.
        _log.exception(
            "exclusão adiada: cancelar %s/%s falhou",
            viva.produto,
            rotulo_do_token(viva.token_de_compra),
        )
        raise ServicoIndisponivel from erro

    # O Google recusou o cancelamento. Se a compra acabou de vez, ou a pessoa já desligou a
    # renovação no Play, não há cobrança para impedir; qualquer outra resposta deixa a conta de
    # pé — com o token no log para quem for cancelar à mão.
    try:
        situacao = await verificador.consultar(viva.token_de_compra)
    except CompraEncerrada:
        return
    except Exception:
        pass
    else:
        if situacao.cancelada:
            return
    _log.error(
        "exclusão travada: o Google recusou cancelar %s/%s",
        viva.produto,
        rotulo_do_token(viva.token_de_compra),
    )
    raise ServicoIndisponivel


async def excluir_conta(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    senha: str,
    agora: datetime,
    verificador: VerificadorDePlay,
) -> None:
    """`9c` — RN-092: apaga tudo em cascata, e exige a senha no mesmo pedido.

    RN-093: é permitido mesmo com Pro ativo, e a renovação é cancelada no Google Play **antes**
    de apagar — depois, sem a conta, não sobraria quem soubesse da assinatura, e o Google
    continuaria cobrando todo mês. Google fora do ar vira 503 e nada é apagado: a pessoa tenta
    de novo, em vez de seguir pagando por uma conta que não existe.
    """
    if not seguranca.conferir_senha(senha, usuario.senha_hash):
        raise ErroDeRegra("RN-092", "Senha incorreta", "senha")

    # Toda compra que o Google não deu por encerrada, vencida ou não: a suspensa por falta de
    # pagamento (`ON_HOLD`) volta a cobrar quando o cartão é acertado, e a recém-vencida pode
    # estar sendo renovada agora. A data gravada no banco não diz quem ainda vai cobrar.
    vivas = await sessao.scalars(
        select(tabelas.Assinatura).where(
            tabelas.Assinatura.usuario_id == usuario.id,
            tabelas.Assinatura.encerrada.is_(False),
        )
    )
    for viva in vivas:
        await _cancelar_renovacao(viva, verificador)
    # RN-196 — o acompanhamento acaba dos dois lados, com o aviso e a lembrança de cada um.
    await acompanhamento.antes_de_excluir_conta(sessao, usuario, agora)
    await sessao.execute(delete(tabelas.Usuario).where(tabelas.Usuario.id == usuario.id))
    await sessao.flush()


async def atualizar_configuracoes(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    pedido: esquemas.PedidoDeConfiguracoes,
    relogio: Relogio,
) -> esquemas.ConfiguracoesAtualizadas:
    """`1l` — os dois toggles de lembrete, e a aparência de `16d`.

    RN-120: ligar ou desligar é reversível, e é o que permite ao Téo responder "Lembrete diário
    desligado · Desfazer" em `4d`.

    RN-149: a aparência **não** entra no journal. Desfazer existe para o que a pessoa pode ter
    feito sem querer e não vê acontecer — um lembrete que deixa de sair. Trocar o tema muda a
    tela inteira na hora; oferecer "Desfazer" para algo que a pessoa está olhando é ruído.
    """
    if pedido.tema is not None:
        usuario.tema = validacoes.exigir_aparencia(pedido.tema)

    mudancas: list[tuple[str, bool]] = []
    if pedido.lembrete_atraso is not None and pedido.lembrete_atraso != usuario.lembrete_atraso:
        mudancas.append(("lembrete_atraso", usuario.lembrete_atraso))
        usuario.lembrete_atraso = pedido.lembrete_atraso
    if pedido.lembrete_diario is not None and pedido.lembrete_diario != usuario.lembrete_diario:
        mudancas.append(("lembrete_diario", usuario.lembrete_diario))
        usuario.lembrete_diario = pedido.lembrete_diario
    await sessao.flush()

    journal_id = None
    if mudancas:
        # Todas as mudanças do mesmo PATCH, não só a primeira: um pedido que desliga os dois
        # lembretes de uma vez gravava metade, e o "Desfazer" restaurava metade.
        acao = await journal.registrar(
            sessao,
            usuario.id,
            journal.TipoDeAcao.LEMBRETE,
            {
                "campos": [
                    {"campo": campo, "valor_anterior": anterior} for campo, anterior in mudancas
                ]
            },
            relogio.agora(),
        )
        journal_id = str(acao.id)

    return esquemas.ConfiguracoesAtualizadas(
        perfil=await perfil_da_conta(sessao, usuario, relogio.agora()),
        journal_id=journal_id,
    )
