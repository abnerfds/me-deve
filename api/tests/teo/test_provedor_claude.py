"""O provedor do Claude, com um transporte de mentira — a suíte nunca toca a rede.

Como no da OpenAI, o que se verifica é a **tradução**: o loop fala `Turno` e
`ChamadaDeFerramenta`, e só aqui aparece a forma da Anthropic. O SDK roda de verdade; só o HTTP
embaixo dele é roteirizado.
"""

from __future__ import annotations

import json
from typing import Any

import httpx2
import pytest

from app.configuracoes import Configuracoes
from app.teo.provedor import ChamadaDeFerramenta, ErroDoProvedor, Turno
from app.teo.provedor_claude import FALLBACK, ProvedorClaude

FERRAMENTAS: list[dict[str, Any]] = [
    {
        "name": "consultar_devedor",
        "description": "Quanto uma pessoa deve.",
        "parameters": {"type": "object", "properties": {"nome": {"type": "string"}}},
    }
]


@pytest.fixture
def configuracoes() -> Configuracoes:
    return Configuracoes(
        banco_url="postgresql+asyncpg://nao-usado/nao-usado",
        jwt_segredo="segredo-de-teste-com-mais-de-32-caracteres",
        teo_provedor="claude",
        anthropic_api_key="chave-de-teste",
        anthropic_modelo="claude-opus-5-5",
    )


class Servidor:
    """Responde em fila e guarda o que recebeu."""

    def __init__(self, *respostas: httpx2.Response) -> None:
        self.respostas = list(respostas)
        self.pedidos: list[httpx2.Request] = []

    def transporte(self) -> httpx2.MockTransport:
        def tratar(pedido: httpx2.Request) -> httpx2.Response:
            self.pedidos.append(pedido)
            return self.respostas.pop(0)

        return httpx2.MockTransport(tratar)

    def corpo(self, indice: int = 0) -> dict[str, Any]:
        corpo: dict[str, Any] = json.loads(self.pedidos[indice].content)
        return corpo


def mensagem(*conteudo: dict[str, Any], parada: str = "end_turn") -> httpx2.Response:
    return httpx2.Response(
        200,
        json={
            "id": "msg_1",
            "type": "message",
            "role": "assistant",
            "model": "claude-opus-5-5",
            "content": list(conteudo),
            "stop_reason": parada,
            "stop_sequence": None,
            "usage": {"input_tokens": 10, "output_tokens": 5},
        },
    )


PENSOU = {"type": "thinking", "thinking": "", "signature": "assinatura-opaca"}


async def test_manda_instrucao_historico_e_ferramentas(configuracoes: Configuracoes) -> None:
    """A instrução vai em `system`, e o esquema de cada ferramenta vira `input_schema`."""
    servidor = Servidor(mensagem({"type": "text", "text": "oi"}))

    resposta = await ProvedorClaude(configuracoes, servidor.transporte()).responder(
        "Você é o Téo.", [Turno(papel="usuario", texto="oi")], FERRAMENTAS
    )

    corpo = servidor.corpo()
    assert corpo["model"] == "claude-opus-5-5"
    assert corpo["system"] == "Você é o Téo."
    assert corpo["messages"] == [{"role": "user", "content": [{"type": "text", "text": "oi"}]}]
    assert corpo["tools"] == [
        {
            "name": "consultar_devedor",
            "description": "Quanto uma pessoa deve.",
            "input_schema": FERRAMENTAS[0]["parameters"],
        }
    ]
    assert corpo["output_config"] == {"effort": "low"}
    assert corpo["fallbacks"] == "default"
    assert FALLBACK in servidor.pedidos[0].headers["anthropic-beta"]
    # O SDK 2.x manda a chave como `Bearer`, não mais em `x-api-key`.
    assert servidor.pedidos[0].headers["authorization"] == "Bearer chave-de-teste"
    assert resposta.texto == "oi"


async def test_le_a_chamada_de_ferramenta_e_guarda_a_resposta_bruta(
    configuracoes: Configuracoes,
) -> None:
    servidor = Servidor(
        mensagem(
            PENSOU,
            {
                "type": "tool_use",
                "id": "toolu_a",
                "name": "consultar_devedor",
                "input": {"nome": "Carlos"},
            },
            parada="tool_use",
        )
    )

    resposta = await ProvedorClaude(configuracoes, servidor.transporte()).responder(
        "i", [Turno(papel="usuario", texto="quanto o Carlos deve?")], FERRAMENTAS
    )

    assert resposta.chamadas == (ChamadaDeFerramenta("consultar_devedor", {"nome": "Carlos"}),)
    assert resposta.texto is None
    assert [b.type for b in resposta.bruto] == ["thinking", "tool_use"]


async def test_o_raciocinio_volta_intacto_e_os_resultados_vao_juntos_pelo_id(
    configuracoes: Configuracoes,
) -> None:
    """A volta seguinte reenvia a resposta como veio, e casa cada resultado com o seu id."""
    primeira = Servidor(
        mensagem(
            PENSOU,
            {
                "type": "tool_use",
                "id": "toolu_a",
                "name": "consultar_devedor",
                "input": {"nome": "Ana"},
            },
            {
                "type": "tool_use",
                "id": "toolu_b",
                "name": "consultar_devedor",
                "input": {"nome": "Bia"},
            },
            parada="tool_use",
        )
    )
    pedido = await ProvedorClaude(configuracoes, primeira.transporte()).responder(
        "i", [Turno(papel="usuario", texto="e as duas?")], FERRAMENTAS
    )

    segunda = Servidor(mensagem({"type": "text", "text": "Ana deve 10, Bia deve 20."}))
    turnos = [
        Turno(papel="usuario", texto="e as duas?"),
        Turno(papel="modelo", chamadas=pedido.chamadas, bruto=pedido.bruto),
        Turno(papel="ferramenta", ferramenta="consultar_devedor", resultado={"deve": 10}),
        Turno(papel="ferramenta", ferramenta="consultar_devedor", resultado={"deve": 20}),
    ]
    await ProvedorClaude(configuracoes, segunda.transporte()).responder("i", turnos, FERRAMENTAS)

    mensagens = segunda.corpo()["messages"]
    assert [m["role"] for m in mensagens] == ["user", "assistant", "user"]
    assistente = mensagens[1]["content"]
    assert assistente[0]["type"] == "thinking"
    assert assistente[0]["signature"] == "assinatura-opaca"
    assert [b["id"] for b in assistente[1:]] == ["toolu_a", "toolu_b"]
    assert mensagens[2]["content"] == [
        {"type": "tool_result", "tool_use_id": "toolu_a", "content": '{"deve": 10}'},
        {"type": "tool_result", "tool_use_id": "toolu_b", "content": '{"deve": 20}'},
    ]


async def test_o_historico_comeca_pela_pessoa_e_pula_fala_vazia(
    configuracoes: Configuracoes,
) -> None:
    """A janela do histórico pode cortar numa fala do Téo; a Anthropic exige começar pelo user."""
    servidor = Servidor(mensagem({"type": "text", "text": "ok"}))
    turnos = [
        Turno(papel="modelo", texto="fala cortada pela janela"),
        Turno(papel="usuario", texto="oi"),
        Turno(papel="usuario", texto="   "),
        Turno(papel="modelo", texto=" "),
        Turno(papel="modelo", texto="Oi! Em que ajudo?"),
        Turno(papel="usuario", texto="quanto me devem?"),
    ]

    await ProvedorClaude(configuracoes, servidor.transporte()).responder("i", turnos, [])

    corpo = servidor.corpo()
    assert corpo["messages"] == [
        {"role": "user", "content": [{"type": "text", "text": "oi"}]},
        {"role": "assistant", "content": [{"type": "text", "text": "Oi! Em que ajudo?"}]},
        {"role": "user", "content": [{"type": "text", "text": "quanto me devem?"}]},
    ]
    assert "tools" not in corpo


async def test_ferramenta_sem_parametro_ganha_esquema_vazio(configuracoes: Configuracoes) -> None:
    servidor = Servidor(mensagem({"type": "text", "text": "ok"}))
    sem_parametro = [{"name": "resumo", "description": "O resumo do mês."}]

    await ProvedorClaude(configuracoes, servidor.transporte()).responder(
        "i", [Turno(papel="usuario", texto="resumo")], sem_parametro
    )

    assert servidor.corpo()["tools"][0]["input_schema"] == {"type": "object", "properties": {}}


async def test_resultado_sem_chamada_vira_erro_do_provedor(configuracoes: Configuracoes) -> None:
    """Um resultado órfão a API recusaria com 400; aqui ele não chega a sair."""
    turnos = [
        Turno(papel="usuario", texto="oi"),
        Turno(papel="ferramenta", ferramenta="consultar_devedor", resultado={}),
    ]
    with pytest.raises(ErroDoProvedor):
        await ProvedorClaude(configuracoes, Servidor().transporte()).responder("i", turnos, [])


@pytest.mark.parametrize("parada", ["refusal", "max_tokens"])
async def test_recusa_ou_resposta_cortada_vira_erro_do_provedor(
    configuracoes: Configuracoes, parada: str
) -> None:
    """Cortada, a chamada de ferramenta pode vir com o argumento pela metade: não roda."""
    servidor = Servidor(
        mensagem(
            {"type": "tool_use", "id": "toolu_a", "name": "registrar_pagamento", "input": {}},
            parada=parada,
        )
    )
    with pytest.raises(ErroDoProvedor):
        await ProvedorClaude(configuracoes, servidor.transporte()).responder(
            "i", [Turno(papel="usuario", texto="oi")], []
        )


@pytest.mark.parametrize("status", [401, 429, 500, 529])
async def test_erro_da_api_vira_erro_do_provedor_sem_nova_tentativa(
    configuracoes: Configuracoes, status: int
) -> None:
    servidor = Servidor(
        httpx2.Response(status, json={"type": "error", "error": {"type": "x", "message": "y"}})
    )
    with pytest.raises(ErroDoProvedor):
        await ProvedorClaude(configuracoes, servidor.transporte()).responder(
            "i", [Turno(papel="usuario", texto="oi")], []
        )
    assert len(servidor.pedidos) == 1


async def test_erro_de_rede_vira_erro_do_provedor(configuracoes: Configuracoes) -> None:
    def cair(pedido: httpx2.Request) -> httpx2.Response:
        raise httpx2.ConnectError("sem rede", request=pedido)

    with pytest.raises(ErroDoProvedor):
        await ProvedorClaude(configuracoes, httpx2.MockTransport(cair)).responder(
            "i", [Turno(papel="usuario", texto="oi")], []
        )


@pytest.mark.parametrize(
    "resposta",
    [
        httpx2.Response(200, text="<html>portal do proxy</html>"),
        httpx2.Response(200, json={}),
        httpx2.Response(200, text="{nao e json", headers={"content-type": "application/json"}),
        mensagem({"type": "tool_use", "id": "toolu_a", "name": "x", "input": ["lista"]}),
    ],
)
async def test_resposta_fora_do_formato_vira_erro_do_provedor(
    configuracoes: Configuracoes, resposta: httpx2.Response
) -> None:
    """Como no Gemini e na OpenAI: um 200 estranho não pode virar 500 na conversa."""
    with pytest.raises(ErroDoProvedor):
        await ProvedorClaude(configuracoes, Servidor(resposta).transporte()).responder(
            "i", [Turno(papel="usuario", texto="oi")], []
        )
