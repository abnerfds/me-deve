"""Acompanhamento pelos dois lados — RN-185 a RN-199.

Quem emprestou anota tudo, como sempre, e convida. Quem deve aceita e passa a ler, sem escrever.

A leitura de quem deve sai daqui, por consultas próprias, montadas pelo vínculo: nenhuma consulta
do dono ganhou um "ou quem acompanha" (RN-194). Toda rota de escrita continua presa à cadeia de
RN-090, e para quem deve ela responde 404 como sempre.
"""

from __future__ import annotations

import hmac
import logging
import secrets
import uuid
from datetime import date, datetime, time, timedelta

from sqlalchemy import delete, func, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.configuracoes import Configuracoes
from app.dominio import dinheiro, modelos, validacoes
from app.dominio.erros import ErroDeRegra, NaoEncontrado
from app.dominio.modelos import StatusDivida
from app.dominio.relogio import FUSO
from app.esquemas import acompanhamento as esquemas
from app.infra import repositorio, seguranca, tabelas
from app.infra.email import Correio, FalhaAoEnviar

_log = logging.getLogger(__name__)

#: RN-188 — o convite vale uma semana.
DIAS_DO_CONVITE = 7
#: RN-191 — o Me Deve não vira disparador de e-mail. Reenviar conta.
CONVITES_POR_EMAIL_POR_DIA = 5
#: RN-190 — o código de `48d`.
MINUTOS_DO_CODIGO = 15
ERROS_DO_CODIGO = 5
SEGUNDOS_ENTRE_CODIGOS = 60
#: RN-190 — o cadastro não confere o e-mail: sem teto, uma conta com o endereço de outra pessoa
#: mandaria um código por minuto para ela, assinado pelo Me Deve.
CODIGOS_POR_DIA = 5

#: RN-191 — a mesma resposta para todo convite que não serve: expirado, usado, cancelado,
#: recusado, de pessoa apagada, de outro e-mail ou do próprio usuário. O motivo não sai daqui.
_INDISPONIVEL = ErroDeRegra("RN-191", "Este convite não está mais disponível", "convite")


async def _conta(sessao: AsyncSession, usuario_id: uuid.UUID) -> tabelas.Usuario:
    """A conta de um lado do vínculo. As FKs (CASCADE e SET NULL) não deixam apontar para o nada."""
    conta = await sessao.get(tabelas.Usuario, usuario_id)
    if conta is None:  # pragma: no cover -- inalcançável: a FK do vínculo é SET NULL e a do
        # devedor é CASCADE, então nenhuma linha lida aqui aponta para conta apagada.
        raise NaoEncontrado
    return conta


#: Do mais novo para o mais antigo. No mesmo instante, o que foi trocado por outro vai para o
#: fim: reenviar cancela e cria no mesmo segundo, e o vivo é o que vale.
_DO_MAIS_NOVO = (
    tabelas.Convite.criado_em.desc(),
    tabelas.Convite.cancelado_em.is_not(None),
    tabelas.Convite.id,
)


def _aberto(convite: tabelas.Convite, agora: datetime) -> bool:
    """Pendente para quem emprestou. O recusado conta: ele não fica sabendo (RN-187)."""
    return convite.usado_em is None and convite.cancelado_em is None and convite.expira_em > agora


# ---------------------------------------------------------------------------
# Quem emprestou
# ---------------------------------------------------------------------------


async def _convites_do_devedor(
    sessao: AsyncSession, devedor_id: uuid.UUID
) -> list[tabelas.Convite]:
    """Do mais novo para o mais antigo."""
    return list(
        await sessao.scalars(
            select(tabelas.Convite)
            .where(tabelas.Convite.devedor_id == devedor_id)
            .order_by(*_DO_MAIS_NOVO)
        )
    )


def _inicio_do_dia(agora: datetime) -> datetime:
    """O dia civil de São Paulo, como o contador do Téo (RN-144)."""
    return datetime.combine(agora.astimezone(FUSO).date(), time.min, tzinfo=FUSO)


async def _travar_conta(sessao: AsyncSession, usuario_id: uuid.UUID) -> None:
    """Serializa os pedidos da mesma conta. Sem isto, contar e gravar em paralelo estoura o teto:
    quatro convites simultâneos contavam quatro, e saíam oito e-mails num dia de teto cinco."""
    await sessao.execute(
        select(tabelas.Usuario.id).where(tabelas.Usuario.id == usuario_id).with_for_update()
    )


async def _convites_por_email_hoje(
    sessao: AsyncSession, usuario_id: uuid.UUID, agora: datetime
) -> int:
    """RN-191."""
    inicio = _inicio_do_dia(agora)
    total = await sessao.scalar(
        select(func.count())
        .select_from(tabelas.Convite)
        .join(tabelas.Devedor, tabelas.Convite.devedor_id == tabelas.Devedor.id)
        .where(
            tabelas.Devedor.usuario_id == usuario_id,
            tabelas.Convite.email_destino.is_not(None),
            tabelas.Convite.criado_em >= inicio,
        )
    )
    return int(total or 0)


async def estado(
    sessao: AsyncSession, usuario_id: uuid.UUID, devedor_id: uuid.UUID, agora: datetime
) -> esquemas.EstadoDoAcompanhamento:
    """`47a`/`47b` — a linha de acompanhamento do detalhe da pessoa (RN-193)."""
    linha = await repositorio.buscar_linha_do_devedor(sessao, usuario_id, devedor_id)
    esgotados = await _convites_por_email_hoje(sessao, usuario_id, agora) >= (
        CONVITES_POR_EMAIL_POR_DIA
    )

    if linha.acompanhante_id is not None:
        conta = await _conta(sessao, linha.acompanhante_id)
        outros = await sessao.scalars(
            select(tabelas.Devedor.nome)
            .where(
                tabelas.Devedor.usuario_id == usuario_id,
                tabelas.Devedor.acompanhante_id == linha.acompanhante_id,
                tabelas.Devedor.id != linha.id,
            )
            .order_by(tabelas.Devedor.nome)
        )
        return esquemas.EstadoDoAcompanhamento(
            estado="ativo",
            nome_da_conta=conta.nome,
            desde=linha.acompanhado_desde,
            tambem_acompanha=list(outros),
            convites_por_email_esgotados=esgotados,
        )

    convites = await _convites_do_devedor(sessao, linha.id)
    aberto = next((c for c in convites if _aberto(c, agora)), None)
    if aberto is not None:
        return esquemas.EstadoDoAcompanhamento(
            estado="convidado",
            convite_por="email" if aberto.email_destino else "link",
            convite_enviado_em=aberto.criado_em,
            convite_vale_ate=aberto.expira_em,
            convites_por_email_esgotados=esgotados,
        )

    ultimo = convites[0] if convites else None
    expirou = (
        ultimo.expira_em
        if ultimo is not None and ultimo.usado_em is None and ultimo.cancelado_em is None
        else None
    )
    return esquemas.EstadoDoAcompanhamento(
        estado="nenhum",
        ultimo_convite_expirou_em=expirou,
        encerrado_nome=linha.ultimo_acompanhante_nome,
        encerrado_em=linha.acompanhamento_encerrado_em,
        convites_por_email_esgotados=esgotados,
    )


async def _cancelar_abertos(sessao: AsyncSession, devedor_id: uuid.UUID, agora: datetime) -> None:
    """RN-188 — um convite aberto por pessoa: o novo derruba o anterior."""
    await sessao.execute(
        update(tabelas.Convite)
        .where(
            tabelas.Convite.devedor_id == devedor_id,
            tabelas.Convite.usado_em.is_(None),
            tabelas.Convite.cancelado_em.is_(None),
        )
        .values(cancelado_em=agora)
    )


async def _emitir(
    sessao: AsyncSession,
    dono: tabelas.Usuario,
    linha: tabelas.Devedor,
    email: str | None,
    expira_em: datetime,
    agora: datetime,
    cfg: Configuracoes,
    correio: Correio,
) -> esquemas.ConviteCriado:
    if email is not None:
        await _travar_conta(sessao, dono.id)
    if email is not None and await _convites_por_email_hoje(sessao, dono.id, agora) >= (
        CONVITES_POR_EMAIL_POR_DIA
    ):
        raise ErroDeRegra(
            "RN-191",
            "Você chegou ao limite de convites por e-mail de hoje. Amanhã libera de novo. "
            "Pelo link, dá pra convidar agora.",
            "email",
        )

    await _cancelar_abertos(sessao, linha.id, agora)
    token = seguranca.gerar_token_opaco()
    sessao.add(
        tabelas.Convite(
            id=uuid.uuid4(),
            devedor_id=linha.id,
            token_hash=seguranca.resumir_token(token),
            email_destino=email,
            expira_em=expira_em,
            criado_em=agora,
        )
    )
    # A lembrança de `47b` vale "até o próximo convite".
    linha.ultimo_acompanhante_nome = None
    linha.acompanhamento_encerrado_em = None
    await sessao.flush()

    # RN-188 — o token vai no fragmento: o navegador não o manda ao servidor nem ao log.
    link = f"{cfg.url_do_app}/convite#{token}"
    # No fuso daqui: lido do banco, o reenvio chegaria em UTC, e a mesma data parecia outra.
    vale_ate = expira_em.astimezone(FUSO)
    if email is None:
        return esquemas.ConviteCriado(por="link", vale_ate=vale_ate, link=link)

    try:
        await correio.enviar_convite(
            email,
            # RN-188 — a marca diz ao app, antes do login, que o convite veio por e-mail (`49c`).
            f"{cfg.url_do_app}/convite#{esquemas.MARCA_DO_EMAIL}{token}",
            nome_quem_convidou=dono.nome,
            vale_ate=vale_ate.strftime("%d/%m"),
            empresa=await sessao.get(tabelas.Empresa, 1),
        )
    except FalhaAoEnviar:
        # RN-187 — a resposta é a mesma de qualquer jeito. O log fica sem e-mail e sem token.
        _log.warning("o convite não saiu: o fornecedor de e-mail recusou o envio")
    return esquemas.ConviteCriado(por="email", vale_ate=vale_ate)


async def convidar(
    sessao: AsyncSession,
    dono: tabelas.Usuario,
    devedor_id: uuid.UUID,
    pedido: esquemas.PedidoDeConvite,
    agora: datetime,
    cfg: Configuracoes,
    correio: Correio,
) -> esquemas.ConviteCriado:
    """`47c` — por e-mail ou por link (RN-186). A resposta não diz se o e-mail tem conta."""
    linha = await repositorio.buscar_linha_do_devedor(sessao, dono.id, devedor_id, travar=True)
    if linha.acompanhante_id is not None:
        raise ErroDeRegra("RN-185", "Essa pessoa já tem uma conta acompanhando", "email")
    email = validacoes.exigir_email(pedido.email) if pedido.email is not None else None
    expira_em = agora + timedelta(days=DIAS_DO_CONVITE)
    return await _emitir(sessao, dono, linha, email, expira_em, agora, cfg, correio)


async def reenviar(
    sessao: AsyncSession,
    dono: tabelas.Usuario,
    devedor_id: uuid.UUID,
    agora: datetime,
    cfg: Configuracoes,
    correio: Correio,
) -> esquemas.ConviteCriado:
    """`47e` — o servidor não guarda o link, então vai um novo, com a **mesma** validade.

    O anterior para de valer onde quer que esteja, inclusive no e-mail que já foi (RN-188).
    """
    linha = await repositorio.buscar_linha_do_devedor(sessao, dono.id, devedor_id, travar=True)
    aberto = next(
        (c for c in await _convites_do_devedor(sessao, linha.id) if _aberto(c, agora)), None
    )
    if aberto is None:
        raise ErroDeRegra("RN-188", "Não há convite pendente para reenviar", "convite")
    return await _emitir(
        sessao, dono, linha, aberto.email_destino, aberto.expira_em, agora, cfg, correio
    )


async def cancelar_convite(
    sessao: AsyncSession, usuario_id: uuid.UUID, devedor_id: uuid.UUID, agora: datetime
) -> None:
    """`47e` — "Cancelar convite", sem confirmação: não apaga nada.

    Trava a pessoa como o aceite trava: o cancelamento e um aceite em andamento não se cruzam.
    """
    linha = await repositorio.buscar_linha_do_devedor(sessao, usuario_id, devedor_id, travar=True)
    await _cancelar_abertos(sessao, linha.id, agora)
    await sessao.flush()


async def _ainda_acompanha(
    sessao: AsyncSession, dono_id: uuid.UUID, acompanhante_id: uuid.UUID
) -> bool:
    restante = await sessao.scalar(
        select(func.count())
        .select_from(tabelas.Devedor)
        .where(
            tabelas.Devedor.usuario_id == dono_id,
            tabelas.Devedor.acompanhante_id == acompanhante_id,
        )
    )
    return bool(restante)


async def _avisar_se_acabou(
    sessao: AsyncSession, dono: tabelas.Usuario, acompanhante_id: uuid.UUID
) -> None:
    """RN-196 — a faixa de `50g` só sai quando não sobra vínculo nenhum com quem emprestou."""
    if not await _ainda_acompanha(sessao, dono.id, acompanhante_id):
        sessao.add(
            tabelas.AvisoDeFim(
                id=uuid.uuid4(),
                usuario_id=acompanhante_id,
                quem_emprestou_id=dono.id,
                nome_quem_emprestou=dono.nome,
            )
        )


def _desligar(linha: tabelas.Devedor, nome_da_conta: str, agora: datetime) -> None:
    """RN-193 — o fim fica lembrado no devedor, porque a conta pode deixar de existir."""
    linha.acompanhante_id = None
    linha.acompanhado_desde = None
    linha.ultimo_acompanhante_nome = nome_da_conta
    linha.acompanhamento_encerrado_em = agora


async def parar_de_compartilhar(
    sessao: AsyncSession, dono: tabelas.Usuario, devedor_id: uuid.UUID, agora: datetime
) -> None:
    """`47g` — quem emprestou desfaz o vínculo. Nada é apagado (RN-195)."""
    linha = await repositorio.buscar_linha_do_devedor(sessao, dono.id, devedor_id, travar=True)
    await _cancelar_abertos(sessao, linha.id, agora)
    acompanhante_id = linha.acompanhante_id
    if acompanhante_id is None:
        await sessao.flush()
        return
    conta = await _conta(sessao, acompanhante_id)
    _desligar(linha, conta.nome, agora)
    await sessao.flush()
    await _avisar_se_acabou(sessao, dono, acompanhante_id)
    await sessao.flush()


async def antes_de_apagar_devedor(
    sessao: AsyncSession, dono_id: uuid.UUID, linha: tabelas.Devedor
) -> None:
    """RN-196 — apagar a pessoa acaba o acompanhamento; quem deve fica sabendo se for o último."""
    acompanhante_id = linha.acompanhante_id
    if acompanhante_id is None:
        return
    linha.acompanhante_id = None
    await sessao.flush()
    dono = await _conta(sessao, dono_id)
    await _avisar_se_acabou(sessao, dono, acompanhante_id)
    await sessao.flush()


async def antes_de_excluir_conta(
    sessao: AsyncSession, usuario: tabelas.Usuario, agora: datetime
) -> None:
    """RN-196 — a conta sai dos dois lados.

    Como quem deve, as pessoas que ela acompanhava voltam a `nenhum` com o nome guardado. Como
    quem emprestou, cada conta que a acompanhava ganha a faixa de `50g`.
    """
    acompanhadas = await sessao.scalars(
        select(tabelas.Devedor).where(tabelas.Devedor.acompanhante_id == usuario.id)
    )
    for linha in acompanhadas:
        _desligar(linha, usuario.nome, agora)

    quem_acompanha = await sessao.scalars(
        select(tabelas.Devedor.acompanhante_id)
        .where(
            tabelas.Devedor.usuario_id == usuario.id,
            tabelas.Devedor.acompanhante_id.is_not(None),
        )
        .distinct()
    )
    for acompanhante_id in quem_acompanha.all():
        sessao.add(
            tabelas.AvisoDeFim(
                id=uuid.uuid4(),
                usuario_id=acompanhante_id,
                quem_emprestou_id=usuario.id,
                nome_quem_emprestou=usuario.nome,
            )
        )
    await sessao.flush()


# ---------------------------------------------------------------------------
# Quem deve — o convite
# ---------------------------------------------------------------------------


async def _resolver(
    sessao: AsyncSession, usuario: tabelas.Usuario, pedido: esquemas.PedidoSobreConvite
) -> tuple[tabelas.Convite, tabelas.Devedor]:
    """O convite que esta conta pode usar, ou `_INDISPONIVEL` — sem dizer por quê.

    Pelo token, vale o link (RN-188). Pelo id, só a notificação de quem já provou o e-mail
    (RN-190): o id sozinho não abre convite de ninguém.

    A pessoa da lista é travada **antes** de o convite ser lido de novo, na mesma ordem de
    convidar, reenviar e cancelar. Sem isto, um aceite que passou pela validação enquanto o
    convite era trocado ou aceito por outra conta gravava o vínculo mesmo assim: duas contas
    recebiam "aceito", e o convite ficava usado e cancelado ao mesmo tempo.
    """
    consulta = select(tabelas.Convite)
    if pedido.token:
        consulta = consulta.where(
            tabelas.Convite.token_hash == seguranca.resumir_token(pedido.token)
        )
    elif pedido.convite_id is not None and usuario.email_confirmado_em is not None:
        consulta = consulta.where(
            tabelas.Convite.id == pedido.convite_id,
            tabelas.Convite.email_destino == usuario.email,
        )
    else:
        raise _INDISPONIVEL
    achado = await sessao.scalar(consulta)
    if achado is None:
        raise _INDISPONIVEL
    devedor = await sessao.scalar(
        select(tabelas.Devedor)
        .where(tabelas.Devedor.id == achado.devedor_id)
        .with_for_update(of=tabelas.Devedor)
        .execution_options(populate_existing=True)
    )
    convite = await sessao.scalar(
        select(tabelas.Convite)
        .where(tabelas.Convite.id == achado.id)
        .execution_options(populate_existing=True)
    )
    if devedor is None or convite is None:  # pragma: no cover -- só quando a pessoa é apagada
        # entre a leitura do convite e a trava; a cascata leva os dois, e a resposta é a mesma.
        raise _INDISPONIVEL
    return convite, devedor


def _exigir_valido(
    convite: tabelas.Convite, devedor: tabelas.Devedor, usuario: tabelas.Usuario, agora: datetime
) -> None:
    """RN-190 e RN-191 — preso ao e-mail, nunca do próprio dono, nunca resolvido."""
    if (
        not _aberto(convite, agora)
        or convite.recusado_em is not None
        or devedor.usuario_id == usuario.id
        or devedor.acompanhante_id is not None
        or (convite.email_destino is not None and convite.email_destino != usuario.email)
    ):
        raise _INDISPONIVEL


async def previa(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    pedido: esquemas.PedidoSobreConvite,
    agora: datetime,
) -> esquemas.PreviaDoConvite:
    """`49a` — quem convidou e quantas dívidas, nenhum valor (RN-189)."""
    convite, devedor = await _resolver(sessao, usuario, pedido)
    _exigir_valido(convite, devedor, usuario, agora)
    dono = await _conta(sessao, devedor.usuario_id)
    quantidade = await sessao.scalar(
        select(func.count())
        .select_from(tabelas.Divida)
        .where(tabelas.Divida.devedor_id == devedor.id)
    )
    return esquemas.PreviaDoConvite(
        quem_convidou=dono.nome,
        quantidade_de_dividas=int(quantidade or 0),
        ja_acompanha=await _ainda_acompanha(sessao, dono.id, usuario.id),
        vale_ate=convite.expira_em,
    )


async def aceitar(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    pedido: esquemas.PedidoSobreConvite,
    agora: datetime,
) -> esquemas.ConviteAceito:
    """`49a` — "Aceitar e ver as dívidas" (RN-185)."""
    # `_resolver` travou a pessoa e releu o convite: quem chega depois espera, relê e cai em
    # `_INDISPONIVEL`. O uso único vem da trava, não de quem grava primeiro.
    convite, devedor = await _resolver(sessao, usuario, pedido)
    _exigir_valido(convite, devedor, usuario, agora)

    convite.usado_em = agora
    devedor.acompanhante_id = usuario.id
    devedor.acompanhado_desde = agora
    devedor.ultimo_acompanhante_nome = None
    devedor.acompanhamento_encerrado_em = None
    # RN-190 — quem aceita pelo link do próprio e-mail já provou que o endereço é dele.
    if convite.email_destino == usuario.email and usuario.email_confirmado_em is None:
        usuario.email_confirmado_em = agora
    await sessao.flush()

    # A faixa de `50g` daquela pessoa sai: voltou a acompanhar.
    await sessao.execute(
        delete(tabelas.AvisoDeFim).where(
            tabelas.AvisoDeFim.usuario_id == usuario.id,
            tabelas.AvisoDeFim.quem_emprestou_id == devedor.usuario_id,
        )
    )
    dono = await _conta(sessao, devedor.usuario_id)
    return esquemas.ConviteAceito(quem_emprestou_id=str(dono.id), nome=dono.nome)


async def recusar(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    pedido: esquemas.PedidoSobreConvite,
    agora: datetime,
) -> None:
    """`49a` — "Recusar". Quem emprestou nunca fica sabendo (RN-187).

    Só o convite por e-mail guarda a recusa: o por link não é de ninguém até alguém aceitar, e
    recusá-lo é só sair dele. Convite que não serve não responde erro: não há o que recusar.
    """
    try:
        convite, devedor = await _resolver(sessao, usuario, pedido)
        _exigir_valido(convite, devedor, usuario, agora)
    except ErroDeRegra:
        return
    if convite.email_destino is not None:
        convite.recusado_em = agora
        await sessao.flush()


# ---------------------------------------------------------------------------
# Quem deve — "Eu devo"
# ---------------------------------------------------------------------------


def _divida(divida: modelos.Divida, dia: date) -> esquemas.DividaAcompanhada:
    validos = sorted(
        (p for p in divida.pagamentos if p.vale),
        key=lambda p: (p.pago_em, str(p.identificador)),
        reverse=True,
    )
    return esquemas.DividaAcompanhada(
        id=str(divida.identificador),
        valor_centavos=divida.valor_centavos,
        valor_formatado=dinheiro.formatar_reais(divida.valor_centavos),
        saldo_centavos=divida.saldo,
        saldo_formatado=dinheiro.formatar_reais(divida.saldo),
        total_pago_centavos=divida.total_pago,
        total_pago_formatado=dinheiro.formatar_reais(divida.total_pago),
        percentual_pago=divida.percentual_pago,
        emprestado_em=divida.emprestado_em,
        vence_em=divida.vence_em,
        quitada_em=divida.quitada_em,
        status=divida.status(dia).value,
        dias_de_atraso=divida.dias_de_atraso(dia),
        pagamentos=[
            esquemas.PagamentoAcompanhado(
                valor_centavos=p.valor_centavos,
                valor_formatado=dinheiro.formatar_reais(p.valor_centavos),
                pago_em=p.pago_em,
            )
            for p in validos
        ],
    )


def _quem_emprestou(
    dono: tabelas.Usuario, linhas: list[tabelas.Devedor], agora: datetime
) -> esquemas.QuemEmprestou:
    """RN-199 — as pessoas da lista de quem emprestou viram uma linha só, pelo nome da conta."""
    hoje = agora.astimezone(FUSO).date()
    dividas = tuple(
        sorted(
            (d for linha in linhas for d in repositorio.para_devedor(linha).dividas),
            key=lambda d: d.chave_de_antiguidade(),
        )
    )
    junto = modelos.Devedor(identificador=dono.id, nome=dono.nome, criado_em=agora, dividas=dividas)
    prazos = [d.vence_em for d in junto.dividas_abertas() if d.vence_em is not None]
    return esquemas.QuemEmprestou(
        id=str(dono.id),
        nome=dono.nome,
        inicial=dono.nome.strip()[0].upper(),
        status=junto.status(hoje).value,
        dias_de_atraso=junto.dias_de_atraso(hoje),
        dias_para_vencer=(min(prazos) - hoje).days if prazos else None,
        total_aberto_centavos=junto.total_aberto,
        total_aberto_formatado=dinheiro.formatar_reais(junto.total_aberto),
        total_pago_centavos=junto.total_pago,
        total_pago_formatado=dinheiro.formatar_reais(junto.total_pago),
        total_emprestado_centavos=junto.total_emprestado,
        total_emprestado_formatado=dinheiro.formatar_reais(junto.total_emprestado),
        percentual_pago=junto.percentual_pago,
        quantidade_de_dividas=len(dividas),
        quantidade_atrasadas=sum(1 for d in dividas if d.status(hoje) is StatusDivida.ATRASADA),
        dividas=[_divida(d, hoje) for d in dividas],
    )


async def listar(
    sessao: AsyncSession, usuario: tabelas.Usuario, agora: datetime
) -> esquemas.Acompanhamentos:
    """ "Eu devo" — só o que outras pessoas anotaram para esta conta (RN-192)."""
    linhas = list(
        (
            await sessao.scalars(
                select(tabelas.Devedor)
                .where(tabelas.Devedor.acompanhante_id == usuario.id)
                .execution_options(populate_existing=True)
            )
        ).unique()
    )
    por_dono: dict[uuid.UUID, list[tabelas.Devedor]] = {}
    for linha in linhas:
        por_dono.setdefault(linha.usuario_id, []).append(linha)

    grupos = []
    for dono_id, do_dono in por_dono.items():
        dono = await _conta(sessao, dono_id)
        grupos.append(_quem_emprestou(dono, do_dono, agora))
    # Atraso primeiro, como no Início; depois pelo nome, para a ordem não pular entre aberturas.
    grupos.sort(key=lambda g: (g.status != StatusDivida.ATRASADA.value, g.nome.casefold(), g.id))

    avisos = await sessao.scalars(
        select(tabelas.AvisoDeFim)
        .where(tabelas.AvisoDeFim.usuario_id == usuario.id)
        .order_by(tabelas.AvisoDeFim.criado_em, tabelas.AvisoDeFim.id)
    )
    return esquemas.Acompanhamentos(
        quem_emprestou=grupos,
        avisos=[esquemas.AvisoDeFimLido(id=str(a.id), nome=a.nome_quem_emprestou) for a in avisos],
    )


async def parar_de_acompanhar(
    sessao: AsyncSession, usuario: tabelas.Usuario, quem_emprestou_id: uuid.UUID, agora: datetime
) -> None:
    """`50c` — encerra **todos** os vínculos com aquela conta (RN-199). Sem faixa: foi ele."""
    linhas = list(
        await sessao.scalars(
            select(tabelas.Devedor)
            .where(
                tabelas.Devedor.acompanhante_id == usuario.id,
                tabelas.Devedor.usuario_id == quem_emprestou_id,
            )
            .with_for_update(of=tabelas.Devedor)
        )
    )
    if not linhas:
        raise NaoEncontrado
    for linha in linhas:
        _desligar(linha, usuario.nome, agora)
    await sessao.flush()


async def dispensar_aviso(sessao: AsyncSession, usuario_id: uuid.UUID, aviso_id: uuid.UUID) -> None:
    """O ✕ da faixa de `50g`."""
    apagado = await sessao.scalar(
        delete(tabelas.AvisoDeFim)
        .where(tabelas.AvisoDeFim.id == aviso_id, tabelas.AvisoDeFim.usuario_id == usuario_id)
        .returning(tabelas.AvisoDeFim.id)
    )
    if apagado is None:
        raise NaoEncontrado


# ---------------------------------------------------------------------------
# Notificações e prova do e-mail
# ---------------------------------------------------------------------------


def _estado_recebido(convite: tabelas.Convite, agora: datetime) -> tuple[str, datetime | None]:
    if convite.usado_em is not None:
        return "aceito", convite.usado_em
    if convite.recusado_em is not None:
        return "recusado", convite.recusado_em
    if convite.cancelado_em is not None:
        return "indisponivel", convite.cancelado_em
    if convite.expira_em <= agora:
        return "expirou", convite.expira_em
    return "pendente", None


async def notificacoes(
    sessao: AsyncSession, usuario: tabelas.Usuario, agora: datetime
) -> esquemas.Notificacoes:
    """`48b` — os convites ao e-mail da conta, só depois de ele estar provado (RN-190).

    Sem a prova, a resposta é a mesma para todo mundo: não diz se existe convite.
    """
    if usuario.email_confirmado_em is None:
        return esquemas.Notificacoes(email_confirmado=False, novas=0, convites=[])

    linhas = (
        await sessao.execute(
            select(tabelas.Convite, tabelas.Usuario.nome)
            .join(tabelas.Devedor, tabelas.Convite.devedor_id == tabelas.Devedor.id)
            .join(tabelas.Usuario, tabelas.Devedor.usuario_id == tabelas.Usuario.id)
            .where(
                tabelas.Convite.email_destino == usuario.email,
                tabelas.Devedor.usuario_id != usuario.id,
            )
            .order_by(*_DO_MAIS_NOVO)
        )
    ).all()

    # Reenviar troca o convite por outro: um cartão por pessoa da lista, o mais novo. As linhas
    # vêm do mais novo para o mais antigo, e `setdefault` fica com o primeiro de cada pessoa.
    mais_novos: dict[uuid.UUID, tuple[tabelas.Convite, str]] = {}
    for convite, nome in linhas:
        mais_novos.setdefault(convite.devedor_id, (convite, nome))
    cartoes: list[esquemas.ConviteRecebido] = []
    for convite, nome in mais_novos.values():
        situacao, quando = _estado_recebido(convite, agora)
        cartoes.append(
            esquemas.ConviteRecebido(
                id=str(convite.id),
                quem_convidou=nome,
                criado_em=convite.criado_em,
                vale_ate=convite.expira_em,
                estado=situacao,
                resolvido_em=quando,
            )
        )
    cartoes.sort(key=lambda c: c.estado != "pendente")
    vistas = usuario.notificacoes_vistas_em
    novas = sum(
        1 for c in cartoes if c.estado == "pendente" and (vistas is None or c.criado_em > vistas)
    )
    return esquemas.Notificacoes(email_confirmado=True, novas=novas, convites=cartoes)


async def marcar_vistas(sessao: AsyncSession, usuario: tabelas.Usuario, agora: datetime) -> None:
    """`48a` — o ponto do sino some quando a pessoa abre Notificações."""
    usuario.notificacoes_vistas_em = agora
    await sessao.flush()


async def pedir_codigo(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    agora: datetime,
    correio: Correio,
) -> None:
    """`48c` → `48d` — manda os 6 números. O novo derruba o anterior."""
    if usuario.email_confirmado_em is not None:
        return
    # Dois pedidos ao mesmo tempo passavam juntos pela espera de um minuto.
    await _travar_conta(sessao, usuario.id)
    ultimo, hoje = (
        await sessao.execute(
            select(
                func.max(tabelas.CodigoDeConfirmacao.criado_em),
                func.count().filter(tabelas.CodigoDeConfirmacao.criado_em >= _inicio_do_dia(agora)),
            ).where(tabelas.CodigoDeConfirmacao.usuario_id == usuario.id)
        )
    ).one()
    if hoje >= CODIGOS_POR_DIA:
        raise ErroDeRegra(
            "RN-190", "Você já pediu códigos demais hoje. Amanhã dá pra pedir de novo.", "codigo"
        )
    if ultimo is not None and agora - ultimo < timedelta(seconds=SEGUNDOS_ENTRE_CODIGOS):
        raise ErroDeRegra("RN-190", "Espere um pouco antes de pedir outro código.", "codigo")

    await sessao.execute(
        update(tabelas.CodigoDeConfirmacao)
        .where(
            tabelas.CodigoDeConfirmacao.usuario_id == usuario.id,
            tabelas.CodigoDeConfirmacao.usado_em.is_(None),
        )
        .values(usado_em=agora)
    )
    codigo = f"{secrets.randbelow(10**6):06d}"
    sessao.add(
        tabelas.CodigoDeConfirmacao(
            id=uuid.uuid4(),
            usuario_id=usuario.id,
            codigo_hash=seguranca.resumir_token(codigo),
            expira_em=agora + timedelta(minutes=MINUTOS_DO_CODIGO),
            erros=0,
            criado_em=agora,
        )
    )
    await sessao.flush()
    try:
        await correio.enviar_codigo(
            usuario.email, codigo, empresa=await sessao.get(tabelas.Empresa, 1)
        )
    except FalhaAoEnviar as erro:
        # Aqui não há o que esconder: o e-mail é da própria conta, e a pessoa está esperando.
        raise ErroDeRegra(
            "RN-190", "Não conseguimos mandar o código agora. Tente de novo em instantes.", None
        ) from erro


async def confirmar_email(
    sessao: AsyncSession, usuario: tabelas.Usuario, codigo: str, agora: datetime
) -> None:
    """`48d` — RN-190: 6 números, 15 minutos, uso único, e morre depois de 5 erros.

    O erro conta mesmo quando a resposta é 422: quem chama faz o `commit` antes de responder.
    """
    atual = await sessao.scalar(
        select(tabelas.CodigoDeConfirmacao)
        .where(
            tabelas.CodigoDeConfirmacao.usuario_id == usuario.id,
            tabelas.CodigoDeConfirmacao.usado_em.is_(None),
            tabelas.CodigoDeConfirmacao.expira_em > agora,
        )
        .with_for_update()
    )
    # Sem `campo`, o código morreu e não há o que redigitar: o app apaga e trava as caixas (`48f`).
    if atual is None:
        raise ErroDeRegra("RN-190", "Esse código expirou. Peça um novo.")
    if atual.erros >= ERROS_DO_CODIGO:
        raise ErroDeRegra("RN-190", "Muitas tentativas. Peça um código novo.")
    if not hmac.compare_digest(atual.codigo_hash, seguranca.resumir_token(codigo.strip())):
        atual.erros += 1
        await sessao.flush()
        # `48f` — o quinto erro já derruba o código, sem esperar um sexto chute.
        if atual.erros >= ERROS_DO_CODIGO:
            raise ErroDeRegra("RN-190", "Muitas tentativas. Peça um código novo.")
        raise ErroDeRegra("RN-190", "Código errado. Confira e tente de novo.", "codigo")

    atual.usado_em = agora
    usuario.email_confirmado_em = agora
    await sessao.flush()
