"""O provedor da OpenAI, com `respx` fixando o HTTP — a suíte nunca toca a rede.

O que se verifica aqui é a **tradução**: o loop fala uma língua só (`Turno`, `ChamadaDeFerramenta`)
e cada provedor a traduz para o formato do seu fornecedor. Um erro de tradução não aparece em
lugar nenhum além daqui, porque o loop e as ferramentas não sabem qual provedor está atendendo.
"""

from __future__ import annotations

import json
from typing import Any

import httpx
import pytest
import respx

from app.configuracoes import Configuracoes
from app.teo.provedor import ChamadaDeFerramenta, ErroDoProvedor, Turno
from app.teo.provedor_openai import URL_DA_OPENAI, ProvedorOpenAI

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
        teo_provedor="openai",
        openai_api_key="chave-de-teste",
        openai_modelo="gpt-5.6-luna",
    )


def _resposta(mensagem: dict[str, Any]) -> httpx.Response:
    return httpx.Response(200, json={"choices": [{"message": mensagem}]})


async def test_manda_instrucao_historico_e_ferramentas(configuracoes: Configuracoes) -> None:
    """A instrução vira mensagem `system`, e as ferramentas vão embrulhadas em `function`."""
    with respx.mock:
        rota = respx.post(URL_DA_OPENAI).mock(return_value=_resposta({"content": "oi"}))

        await ProvedorOpenAI(configuracoes).responder(
            "Você é o Téo.", [Turno(papel="usuario", texto="oi")], FERRAMENTAS
        )

        corpo = json.loads(rota.calls[0].request.content)
        assert corpo["model"] == "gpt-5.6-luna"
        assert corpo["messages"][0] == {"role": "system", "content": "Você é o Téo."}
        assert corpo["messages"][1] == {"role": "user", "content": "oi"}
        assert corpo["tools"][0]["function"]["name"] == "consultar_devedor"
        cabecalho = rota.calls[0].request.headers["authorization"]
        assert cabecalho == "Bearer chave-de-teste"


async def test_le_a_chamada_de_ferramenta(configuracoes: Configuracoes) -> None:
    """`arguments` vem como **texto** JSON, ao contrário do Gemini — e é aí que se erra."""
    with respx.mock:
        respx.post(URL_DA_OPENAI).mock(
            return_value=_resposta(
                {
                    "content": None,
                    "tool_calls": [
                        {
                            "id": "call_1",
                            "type": "function",
                            "function": {
                                "name": "consultar_devedor",
                                "arguments": '{"nome": "Ti Clemilton"}',
                            },
                        }
                    ],
                }
            )
        )

        resposta = await ProvedorOpenAI(configuracoes).responder("i", [], FERRAMENTAS)

        assert resposta.texto is None
        assert resposta.chamadas == (
            ChamadaDeFerramenta(nome="consultar_devedor", argumentos={"nome": "Ti Clemilton"}),
        )


async def test_ferramenta_sem_parametro_vira_argumentos_vazios(
    configuracoes: Configuracoes,
) -> None:
    """A OpenAI manda `arguments` vazio quando a ferramenta não recebe nada."""
    with respx.mock:
        respx.post(URL_DA_OPENAI).mock(
            return_value=_resposta(
                {
                    "tool_calls": [
                        {"function": {"name": "listar_devedores", "arguments": ""}},
                    ]
                }
            )
        )

        resposta = await ProvedorOpenAI(configuracoes).responder("i", [], FERRAMENTAS)

        assert resposta.chamadas[0].argumentos == {}


async def test_o_resultado_da_ferramenta_volta_amarrado_a_chamada(
    configuracoes: Configuracoes,
) -> None:
    """A OpenAI exige que o resultado cite o `tool_call_id` da chamada que o pediu."""
    with respx.mock:
        rota = respx.post(URL_DA_OPENAI).mock(return_value=_resposta({"content": "pronto"}))

        await ProvedorOpenAI(configuracoes).responder(
            "i",
            [
                Turno(papel="usuario", texto="quanto o Kiwi deve?"),
                Turno(
                    papel="modelo",
                    chamadas=(
                        ChamadaDeFerramenta(nome="consultar_devedor", argumentos={"nome": "Kiwi"}),
                    ),
                ),
                Turno(
                    papel="ferramenta",
                    ferramenta="consultar_devedor",
                    resultado={"saldo": "R$ 1.037,60"},
                ),
            ],
            FERRAMENTAS,
        )

        mensagens = json.loads(rota.calls[0].request.content)["messages"]
        chamada = mensagens[2]["tool_calls"][0]
        resultado = mensagens[3]
        assert chamada["function"]["arguments"] == '{"nome": "Kiwi"}'
        assert resultado["role"] == "tool"
        assert resultado["tool_call_id"] == chamada["id"]
        assert json.loads(resultado["content"]) == {"saldo": "R$ 1.037,60"}


async def test_erro_de_rede_vira_erro_do_provedor(configuracoes: Configuracoes) -> None:
    with respx.mock:
        respx.post(URL_DA_OPENAI).mock(side_effect=httpx.ConnectError("sem rede"))

        with pytest.raises(ErroDoProvedor):
            await ProvedorOpenAI(configuracoes).responder("i", [], FERRAMENTAS)


async def test_cota_estourada_vira_erro_do_provedor(configuracoes: Configuracoes) -> None:
    """429 é o que mais acontece com chave de plano gratuito — e não pode virar 500."""
    with respx.mock:
        respx.post(URL_DA_OPENAI).mock(return_value=httpx.Response(429, json={"error": {}}))

        with pytest.raises(ErroDoProvedor):
            await ProvedorOpenAI(configuracoes).responder("i", [], FERRAMENTAS)


@pytest.mark.parametrize(
    ("corpo", "caso"),
    [
        (b"<html>proxy</html>", "HTML de um proxy no caminho"),
        (b'{"choices": []}', "resposta sem escolha"),
        (
            b'{"choices":[{"message":{"tool_calls":[{"function":{"name":"x","arguments":"{"}}]}}]}',
            "`arguments` que não é JSON",
        ),
    ],
    ids=["html", "sem-escolha", "arguments-quebrado"],
)
async def test_corpo_fora_do_formato_vira_erro_do_provedor(
    configuracoes: Configuracoes, corpo: bytes, caso: str
) -> None:
    """200 com corpo inesperado degrada para o texto de falha, em vez de estourar."""
    with respx.mock:
        respx.post(URL_DA_OPENAI).mock(return_value=httpx.Response(200, content=corpo))

        with pytest.raises(ErroDoProvedor):
            await ProvedorOpenAI(configuracoes).responder("i", [], FERRAMENTAS)


async def test_sem_ferramentas_nao_manda_tools_nem_desliga_o_raciocinio(
    configuracoes: Configuracoes,
) -> None:
    """A avaliação do Téo chama o modelo sem ferramenta nenhuma — e aí os dois campos somem."""
    with respx.mock:
        rota = respx.post(URL_DA_OPENAI).mock(return_value=_resposta({"content": "oi"}))

        await ProvedorOpenAI(configuracoes).responder("i", [Turno(papel="usuario", texto="oi")], [])

        corpo = json.loads(rota.calls[0].request.content)
        assert "tools" not in corpo
        assert "reasoning_effort" not in corpo


async def test_com_ferramentas_o_raciocinio_e_desligado(configuracoes: Configuracoes) -> None:
    """A própria API recusa a combinação: "Function tools with reasoning_effort are not
    supported for gpt-5.6-luna in /v1/chat/completions"."""
    with respx.mock:
        rota = respx.post(URL_DA_OPENAI).mock(return_value=_resposta({"content": "oi"}))

        await ProvedorOpenAI(configuracoes).responder("i", [], FERRAMENTAS)

        assert json.loads(rota.calls[0].request.content)["reasoning_effort"] == "none"
