"""A conversa com o Téo (`3b`, `4b`, `4c`, `4d`, `4f`).

Aqui moram três coisas que o loop não decide: quem pode falar (RN-144), o que fica guardado da
conversa e o que acontece quando a pessoa toca no card de confirmação (RN-171).
"""

from __future__ import annotations

import json
import uuid
from datetime import datetime

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.configuracoes import Configuracoes
from app.dominio.erros import NaoEncontrado, PrecisaSerPro
from app.dominio.relogio import Relogio
from app.esquemas import devedores as esquemas_devedores
from app.esquemas.teo import (
    BlocoDaConversa,
    HistoricoDoTeo,
    MensagemDaConversa,
    PedidoDeMensagem,
    RespostaDoTeo,
)
from app.infra import tabelas
from app.servicos import devedores as servico
from app.teo import ferramentas, loop
from app.teo.provedor import ProvedorDeModelo, Turno

#: Quantas falas anteriores vão para o modelo. O suficiente para "e a Bianca?" fazer sentido,
#: sem mandar a conversa inteira a cada mensagem.
JANELA_DA_CONVERSA = 10


def e_pro(usuario: tabelas.Usuario, agora: datetime) -> bool:
    """RN-141."""
    return usuario.pro_ate is not None and usuario.pro_ate > agora


async def _contador(
    sessao: AsyncSession, usuario_id: uuid.UUID, relogio: Relogio
) -> tabelas.ComandoDoTeo:
    """O contador do dia civil de São Paulo (RN-144)."""
    hoje = relogio.hoje()
    linha = await sessao.scalar(
        select(tabelas.ComandoDoTeo).where(
            tabelas.ComandoDoTeo.usuario_id == usuario_id,
            tabelas.ComandoDoTeo.dia == hoje,
        )
    )
    if linha is None:
        linha = tabelas.ComandoDoTeo(
            id=uuid.uuid4(), usuario_id=usuario_id, dia=hoje, usados=0
        )
        sessao.add(linha)
        await sessao.flush()
    return linha


async def restantes(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> int | None:
    """Quantos comandos grátis sobraram hoje. Nulo em quem é Pro: não há limite."""
    if e_pro(usuario, relogio.agora()):
        return None
    linha = await _contador(sessao, usuario.id, relogio)
    return max(0, configuracoes.comandos_gratis_do_teo_por_dia - linha.usados)


async def _consumir(
    sessao: AsyncSession,
    usuario: tabelas.Usuario,
    relogio: Relogio,
    configuracoes: Configuracoes,
) -> int | None:
    """Gasta um comando grátis, ou recusa com 402 e o app abre `4f` (RN-144)."""
    if e_pro(usuario, relogio.agora()):
        return None

    linha = await _contador(sessao, usuario.id, relogio)
    if linha.usados >= configuracoes.comandos_gratis_do_teo_por_dia:
        raise PrecisaSerPro(
            "RN-144",
            "Seus comandos grátis de hoje acabaram. O Téo faz parte do Me Deve Pro.",
        )
    linha.usados += 1
    await sessao.flush()
    return max(0, configuracoes.comandos_gratis_do_teo_por_dia - linha.usados)


def _bloco_de_texto(texto: str) -> BlocoDaConversa:
    return BlocoDaConversa(tipo="texto", texto=texto)


async def _guardar(
    sessao: AsyncSession,
    usuario_id: uuid.UUID,
    papel: str,
    texto: str,
    blocos: list[BlocoDaConversa],
    agora: datetime,
) -> tabelas.MensagemDoTeo:
    """O histórico guarda o texto e os cards, para `3b` reabrir igual ao que foi visto."""
    mensagem = tabelas.MensagemDoTeo(
        id=uuid.uuid4(),
        usuario_id=usuario_id,
        papel=papel,
        conteudo=json.dumps(
            {"texto": texto, "blocos": [b.model_dump(mode="json") for b in blocos]},
            ensure_ascii=False,
        ),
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
            texto=json.loads(linha.conteudo).get("texto", ""),
        )
        for linha in anteriores
    ]
    turnos.append(Turno(papel="usuario", texto=pedido.texto))

    await _guardar(sessao, usuario.id, "usuario", pedido.texto, [], agora)

    contexto = ferramentas.Contexto(
        sessao=sessao,
        usuario_id=usuario.id,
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
    proposta = await sessao.scalar(
        select(tabelas.PropostaDoTeo).where(
            tabelas.PropostaDoTeo.id == proposta_id,
            tabelas.PropostaDoTeo.usuario_id == usuario.id,
        )
    )
    # RN-091 — de outro usuário, inexistente ou já usada: a mesma resposta.
    if proposta is None or proposta.confirmada_em is not None:
        raise NaoEncontrado

    agora = relogio.agora()
    if proposta.tipo == "criar_divida":
        blocos = await _confirmar_criacao(sessao, usuario, proposta, relogio, configuracoes)
    else:
        blocos = await _confirmar_exclusao(sessao, usuario, proposta)

    proposta.confirmada_em = agora
    await sessao.flush()

    texto = blocos[0].texto or ""
    mensagem = await _guardar(sessao, usuario.id, "teo", texto, blocos[1:], agora)
    return RespostaDoTeo(
        mensagem_id=str(mensagem.id),
        blocos=blocos,
        comandos_gratis_restantes=await restantes(sessao, usuario, relogio, configuracoes),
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
    return [
        _bloco_de_texto(f"Pronto — anotei a dívida de {detalhe.nome}."),
        BlocoDaConversa(
            tipo="feito",
            titulo=f"{detalhe.nome} · {detalhe.total_aberto_formatado}",
            detalhe=(
                "somado ao que já devia"
                if criada.devedor_ja_existia
                else "primeira dívida dessa pessoa"
            ),
        ),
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
