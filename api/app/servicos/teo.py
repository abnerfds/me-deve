"""A conversa com o Téo (`3b`, `4b`, `4c`, `4d`, `4f`).

Aqui moram três coisas que o loop não decide: quem pode falar (RN-144), o que fica guardado da
conversa e o que acontece quando a pessoa toca no card de confirmação (RN-171).
"""

from __future__ import annotations

import json
import uuid
from datetime import date, datetime

from sqlalchemy import select, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.configuracoes import Configuracoes
from app.dominio.erros import ErroDeRegra, NaoEncontrado, PrecisaSerPro
from app.dominio.relogio import Relogio
from app.esquemas import devedores as esquemas_devedores
from app.esquemas.teo import (
    BlocoDaConversa,
    HistoricoDoTeo,
    MensagemDaConversa,
    PedidoDeMensagem,
    RespostaDoTeo,
)
from app.infra import repositorio, tabelas
from app.servicos import apresentacao
from app.servicos import devedores as servico
from app.teo import ferramentas, loop
from app.teo.provedor import ProvedorDeModelo, Turno

#: Quantas falas anteriores vão para o modelo. O suficiente para "e a Bianca?" fazer sentido,
#: sem mandar a conversa inteira a cada mensagem.
JANELA_DA_CONVERSA = 10


def e_pro(usuario: tabelas.Usuario, agora: datetime) -> bool:
    """RN-141."""
    return usuario.pro_ate is not None and usuario.pro_ate > agora


async def _garantir_contador(sessao: AsyncSession, usuario_id: uuid.UUID, dia: date) -> None:
    """Cria a linha do dia, se ainda não existir.

    `ON CONFLICT DO NOTHING` porque duas mensagens simultâneas no primeiro comando do dia
    tentavam inserir as duas e a segunda estourava `uq_teo_comandos_usuario_dia` — 500 no meio
    da conversa.
    """
    await sessao.execute(
        insert(tabelas.ComandoDoTeo)
        .values(id=uuid.uuid4(), usuario_id=usuario_id, dia=dia, usados=0)
        .on_conflict_do_nothing(constraint="uq_teo_comandos_usuario_dia")
    )


async def _usados_hoje(sessao: AsyncSession, usuario_id: uuid.UUID, dia: date) -> int:
    usados = await sessao.scalar(
        select(tabelas.ComandoDoTeo.usados).where(
            tabelas.ComandoDoTeo.usuario_id == usuario_id,
            tabelas.ComandoDoTeo.dia == dia,
        )
    )
    return int(usados or 0)


async def restantes(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> int | None:
    """Quantos comandos grátis sobraram hoje. Nulo em quem é Pro: não há limite."""
    if e_pro(usuario, relogio.agora()):
        return None
    usados = await _usados_hoje(sessao, usuario.id, relogio.hoje())
    return max(0, configuracoes.comandos_gratis_do_teo_por_dia - usados)


async def _consumir(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> int | None:
    """Gasta um comando do dia, ou recusa (RN-144 e RN-153). Nulo em quem é Pro.

    Grátis que esgota recebe 402 e o app abre `4f`. Pro também tem teto — mais alto, e a
    recusa é outra regra: com a RN-144, o app de quem já assina abriria o convite para assinar.
    """
    pro = e_pro(usuario, relogio.agora())
    hoje = relogio.hoje()
    await _garantir_contador(sessao, usuario.id, hoje)

    # O incremento e a checagem do teto acontecem no mesmo UPDATE: ler, comparar e gravar em
    # passos separados deixava duas mensagens simultâneas gastarem um comando só.
    limite = (
        configuracoes.comandos_do_teo_pro_por_dia
        if pro
        else configuracoes.comandos_gratis_do_teo_por_dia
    )
    sobrando = await sessao.scalar(
        update(tabelas.ComandoDoTeo)
        .where(
            tabelas.ComandoDoTeo.usuario_id == usuario.id,
            tabelas.ComandoDoTeo.dia == hoje,
            tabelas.ComandoDoTeo.usados < limite,
        )
        .values(usados=tabelas.ComandoDoTeo.usados + 1)
        .returning(tabelas.ComandoDoTeo.usados)
    )
    if sobrando is None and pro:
        raise ErroDeRegra(
            "RN-153",
            "Você chegou ao limite de hoje do Téo. Ele volta amanhã — suas anotações pela tela "
            "continuam normais.",
        )
    if sobrando is None:
        raise PrecisaSerPro(
            "RN-144",
            "Seus comandos grátis de hoje acabaram. O Téo faz parte do Me Deve Pro.",
        )
    return None if pro else max(0, limite - int(sobrando))


def _bloco_de_texto(texto: str) -> BlocoDaConversa:
    return BlocoDaConversa(tipo="texto", texto=texto)


async def _guardar(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    papel: str,
    texto: str,
    blocos: list[BlocoDaConversa],
    agora: datetime,
    *,
    confirmacao: bool = False,
) -> tabelas.MensagemDoTeo:
    """O histórico guarda o texto e os cards, para `3b` reabrir igual ao que foi visto.

    `confirmacao` marca a mensagem que nasce do toque no card, e não do modelo — é o que deixa o
    histórico dizer ao modelo que a ação aconteceu.
    """
    conteudo: dict[str, object] = {
        "texto": texto,
        "blocos": [b.model_dump(mode="json") for b in blocos],
    }
    if confirmacao:
        conteudo["confirmacao"] = True
    mensagem = tabelas.MensagemDoTeo(
        id=uuid.uuid4(),
        usuario_id=usuario_id,
        papel=papel,
        conteudo=json.dumps(conteudo, ensure_ascii=False),
        criado_em=agora,
    )
    sessao.add(mensagem)
    await sessao.flush()
    return mensagem


def _ler_mensagem(linha: tabelas.MensagemDoTeo) -> MensagemDaConversa:
    dados = json.loads(linha.conteudo)
    return MensagemDaConversa(
        id=str(linha.id),
        papel=linha.papel,
        texto=dados.get("texto", ""),
        blocos=[BlocoDaConversa.model_validate(b) for b in dados.get("blocos", [])],
    )


async def _historico(
    sessao: AsyncSession, usuario_id: uuid.UUID, limite: int
) -> list[tabelas.MensagemDoTeo]:
    linhas = await sessao.scalars(
        select(tabelas.MensagemDoTeo)
        .where(tabelas.MensagemDoTeo.usuario_id == usuario_id)
        .order_by(tabelas.MensagemDoTeo.ordem.desc())
        .limit(limite)
    )
    return list(reversed(list(linhas)))


def _texto_para_o_modelo(conteudo: dict[str, object]) -> str:
    """O que o modelo lê de uma mensagem antiga.

    A confirmação de um card não passa pelo modelo (RN-171): ele só a via como mais uma fala
    sua, "Pronto — anotei". Com a instrução dizendo que criar "só devolve proposta", lia essa
    fala como mentira, se desculpava e propunha a mesma dívida de novo (prints de 29/10).
    """
    texto = str(conteudo.get("texto", ""))
    if conteudo.get("confirmacao"):
        return f"{texto} [a pessoa tocou no card e confirmou: isto foi feito de verdade]"
    return texto


async def conversa(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> HistoricoDoTeo:
    """O que `3b` mostra ao abrir."""
    linhas = await _historico(sessao, usuario.id, 50)
    return HistoricoDoTeo(
        mensagens=[_ler_mensagem(linha) for linha in linhas],
        comandos_gratis_restantes=await restantes(sessao, usuario, relogio, configuracoes),
        comandos_gratis_por_dia=configuracoes.comandos_gratis_do_teo_por_dia,
        pro=e_pro(usuario, relogio.agora()),
    )


async def responder(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    pedido: PedidoDeMensagem,
    relogio: Relogio,
    configuracoes: Configuracoes,
    provedor: ProvedorDeModelo,
) -> RespostaDoTeo:
    """Uma mensagem da pessoa, do começo ao fim."""
    sobrando = await _consumir(sessao, usuario, relogio, configuracoes)
    agora = relogio.agora()

    anteriores = await _historico(sessao, usuario.id, JANELA_DA_CONVERSA)
    turnos = [
        Turno(
            papel="usuario" if linha.papel == "usuario" else "modelo",
            texto=_texto_para_o_modelo(json.loads(linha.conteudo)),
        )
        for linha in anteriores
    ]
    turnos.append(Turno(papel="usuario", texto=pedido.texto))

    await _guardar(sessao, usuario.id, "usuario", pedido.texto, [], agora)

    contexto = ferramentas.Contexto(
        sessao=sessao,
        usuario=usuario,
        relogio=relogio,
        configuracoes=configuracoes,
    )
    saida = await loop.conversar(provedor, contexto, turnos)

    blocos = [_bloco_de_texto(saida.texto), *saida.blocos]
    mensagem = await _guardar(sessao, usuario.id, "teo", saida.texto, saida.blocos, agora)

    return RespostaDoTeo(
        mensagem_id=str(mensagem.id),
        blocos=blocos,
        comandos_gratis_restantes=sobrando,
        comandos_gratis_por_dia=configuracoes.comandos_gratis_do_teo_por_dia,
        pro=e_pro(usuario, agora),
    )


async def confirmar(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    proposta_id: uuid.UUID,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> RespostaDoTeo:
    """A segunda fase (RN-171): executa a proposta sem passar pelo modelo.

    Não gasta comando grátis — o comando já foi cobrado na mensagem que gerou a proposta.
    """
    agora = relogio.agora()
    # A marca vem **antes** de executar, e no mesmo UPDATE que confere se ela já existe: ler,
    # comparar e gravar em passos separados deixava dois toques rápidos no card de `4b` criarem
    # a mesma dívida duas vezes. Quem perder a corrida não encontra proposta para confirmar.
    #
    # RN-091 — de outro usuário, inexistente ou já usada: a mesma resposta.
    marcada = await sessao.scalar(
        update(tabelas.PropostaDoTeo)
        .where(
            tabelas.PropostaDoTeo.id == proposta_id,
            tabelas.PropostaDoTeo.usuario_id == usuario.id,
            tabelas.PropostaDoTeo.confirmada_em.is_(None),
        )
        .values(confirmada_em=agora)
        .returning(tabelas.PropostaDoTeo.id)
    )
    if marcada is None:
        raise NaoEncontrado

    proposta = await sessao.get(tabelas.PropostaDoTeo, marcada)
    assert proposta is not None

    if proposta.tipo == "criar_divida":
        blocos = await _confirmar_criacao(sessao, usuario, proposta, relogio, configuracoes)
    elif proposta.tipo == "editar_divida":
        blocos = await _confirmar_edicao(sessao, usuario, proposta, relogio, configuracoes)
    else:
        blocos = await _confirmar_exclusao(sessao, usuario, proposta)

    await sessao.flush()

    texto = blocos[0].texto or ""
    mensagem = await _guardar(sessao, usuario.id, "teo", texto, blocos[1:], agora, confirmacao=True)
    return RespostaDoTeo(
        mensagem_id=str(mensagem.id),
        blocos=blocos,
        comandos_gratis_restantes=await restantes(sessao, usuario, relogio, configuracoes),
        comandos_gratis_por_dia=configuracoes.comandos_gratis_do_teo_por_dia,
        pro=e_pro(usuario, agora),
    )


async def _confirmar_criacao(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    proposta: tabelas.PropostaDoTeo,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> list[BlocoDaConversa]:
    pedido = esquemas_devedores.PedidoDeDivida.model_validate(proposta.payload)
    criada = await servico.criar_divida(sessao, usuario.id, pedido, relogio)
    detalhe = criada.detalhe
    hoje = relogio.hoje()
    devedor = await repositorio.carregar_devedor(sessao, usuario.id, uuid.UUID(detalhe.id))
    primeiro = apresentacao.primeiro_nome(detalhe.nome)
    return [
        _bloco_de_texto(f"Pronto — anotei a dívida de {detalhe.nome}."),
        BlocoDaConversa(
            tipo="feito",
            titulo="Dívida criada",
            detalhe=(
                f"somado ao que {primeiro} já devia"
                if criada.devedor_ja_existia
                else f"{primeiro} já aparece na sua lista"
            ),
            # `4b` — o card leva direto para quem acabou de entrar na lista.
            devedor=apresentacao.devedor_na_lista(devedor, hoje),
            rotulo_da_acao="Ver na lista",
        ),
    ]


async def _confirmar_edicao(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    proposta: tabelas.PropostaDoTeo,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> list[BlocoDaConversa]:
    dados = dict(proposta.payload)
    divida_id = uuid.UUID(str(dados.pop("divida_id")))
    pedido = esquemas_devedores.PedidoDeEdicaoDeDivida.model_validate(dados)
    # O mesmo serviço de `11d`: as regras são conferidas de novo contra o estado de agora, que
    # pode ter mudado entre a proposta e o toque.
    editada = await servico.editar_divida(
        sessao, usuario.id, divida_id, pedido, relogio, configuracoes
    )
    nome = editada.devedor.nome
    return [
        _bloco_de_texto(f"Pronto — corrigi a dívida de {nome}."),
        BlocoDaConversa(tipo="feito", titulo="Dívida atualizada", detalhe=nome),
    ]


async def _confirmar_exclusao(
    sessao: AsyncSession, usuario: tabelas.Usuario, proposta: tabelas.PropostaDoTeo
) -> list[BlocoDaConversa]:
    divida_id = uuid.UUID(str(proposta.payload["divida_id"]))
    await servico.apagar_divida(sessao, usuario.id, divida_id)
    return [
        _bloco_de_texto("Apaguei a dívida."),
        BlocoDaConversa(tipo="feito", titulo="Dívida apagada", detalhe="não dá pra desfazer"),
    ]
