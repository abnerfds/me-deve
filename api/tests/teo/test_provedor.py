"""O provedor do Gemini — forma do pedido e leitura da resposta.

`respx` fixa o HTTP: a suíte nunca toca a rede nem gasta cota. O que se verifica aqui é o que
costuma quebrar em silêncio — o formato do corpo e o parsing das partes.
"""

from __future__ import annotations

import httpx
import pytest
import respx

from app.configuracoes import Configuracoes
from app.teo.provedor import (
    URL_DO_GEMINI,
    ChamadaDeFerramenta,
    ErroDoProvedor,
    ProvedorGemini,
    Turno,
)

FERRAMENTAS = [{"name": "consultar_devedor", "description": "…", "parameters": {}}]


@pytest.fixture
def configuracoes() -> Configuracoes:
    return Configuracoes(
        banco_url="postgresql+asyncpg://nao-usado/nao-usado",
        jwt_segredo="segredo-de-teste-que-nao-vai-para-lugar-nenhum",
        gemini_api_key="chave-de-teste",
        gemini_modelo="gemini-2.0-flash",
    )


def _url(configuracoes: Configuracoes) -> str:
    return f"{URL_DO_GEMINI}/{configuracoes.gemini_modelo}:generateContent"


async def test_manda_instrucao_historico_e_ferramentas(configuracoes: Configuracoes) -> None:
    with respx.mock:
        rota = respx.post(_url(configuracoes)).mock(
            return_value=httpx.Response(
                200, json={"candidates": [{"content": {"parts": [{"text": "Oi!"}]}}]}
            )
        )
        provedor = ProvedorGemini(configuracoes)
        resposta = await provedor.responder(
            "seja o Téo",
            [
                Turno(papel="usuario", texto="quanto o Carlos deve?"),
                Turno(
                    papel="modelo",
                    chamadas=(ChamadaDeFerramenta("consultar_devedor", {"nome": "Carlos"}),),
                ),
                Turno(
                    papel="ferramenta",
                    ferramenta="consultar_devedor",
                    resultado={"saldo": "R$ 450,00"},
                ),
            ],
            FERRAMENTAS,
        )

    assert resposta.texto == "Oi!"
    corpo = rota.calls.last.request.read()
    enviado = httpx.Response(200, content=corpo).json()

    assert enviado["system_instruction"]["parts"][0]["text"] == "seja o Téo"
    assert enviado["tools"][0]["function_declarations"] == FERRAMENTAS
    assert [c["role"] for c in enviado["contents"]] == ["user", "model", "user"]
    assert enviado["contents"][1]["parts"][0]["functionCall"] == {
        "name": "consultar_devedor",
        "args": {"nome": "Carlos"},
    }
    assert enviado["contents"][2]["parts"][0]["functionResponse"]["response"] == {
        "saldo": "R$ 450,00"
    }
    # A chave vai no cabeçalho, nunca na URL — URL vaza em log de proxy.
    assert rota.calls.last.request.headers["x-goog-api-key"] == "chave-de-teste"
    assert "chave-de-teste" not in str(rota.calls.last.request.url)


async def test_le_chamada_de_ferramenta(configuracoes: Configuracoes) -> None:
    with respx.mock:
        respx.post(_url(configuracoes)).mock(
            return_value=httpx.Response(
                200,
                json={
                    "candidates": [
                        {
                            "content": {
                                "parts": [
                                    {"text": "deixa comigo"},
                                    {
                                        "functionCall": {
                                            "name": "registrar_pagamento",
                                            "args": {"nome": "Carlos", "valor_centavos": 10000},
                                        }
                                    },
                                ]
                            }
                        }
                    ]
                },
            )
        )
        resposta = await ProvedorGemini(configuracoes).responder("i", [], FERRAMENTAS)

    assert resposta.texto == "deixa comigo"
    assert resposta.chamadas == (
        ChamadaDeFerramenta("registrar_pagamento", {"nome": "Carlos", "valor_centavos": 10000}),
    )


async def test_funcao_sem_argumentos_vira_dicionario_vazio(configuracoes: Configuracoes) -> None:
    with respx.mock:
        respx.post(_url(configuracoes)).mock(
            return_value=httpx.Response(
                200,
                json={
                    "candidates": [
                        {"content": {"parts": [{"functionCall": {"name": "resumo_do_mes"}}]}}
                    ]
                },
            )
        )
        resposta = await ProvedorGemini(configuracoes).responder("i", [], FERRAMENTAS)

    assert resposta.chamadas == (ChamadaDeFerramenta("resumo_do_mes", {}),)
    assert resposta.texto is None


async def test_sem_ferramentas_nao_manda_o_campo(configuracoes: Configuracoes) -> None:
    with respx.mock:
        rota = respx.post(_url(configuracoes)).mock(
            return_value=httpx.Response(
                200, json={"candidates": [{"content": {"parts": [{"text": "oi"}]}}]}
            )
        )
        await ProvedorGemini(configuracoes).responder("i", [], [])

    enviado = httpx.Response(200, content=rota.calls.last.request.read()).json()
    assert "tools" not in enviado


async def test_erro_http_vira_erro_do_provedor(configuracoes: Configuracoes) -> None:
    with respx.mock:
        respx.post(_url(configuracoes)).mock(return_value=httpx.Response(503))
        with pytest.raises(ErroDoProvedor):
            await ProvedorGemini(configuracoes).responder("i", [], FERRAMENTAS)


async def test_timeout_vira_erro_do_provedor(configuracoes: Configuracoes) -> None:
    with respx.mock:
        respx.post(_url(configuracoes)).mock(side_effect=httpx.ConnectTimeout("estourou"))
        with pytest.raises(ErroDoProvedor):
            await ProvedorGemini(configuracoes).responder("i", [], FERRAMENTAS)


async def test_resposta_sem_candidatos_vira_erro_do_provedor(
    configuracoes: Configuracoes,
) -> None:
    """Acontece de verdade quando o filtro de segurança do modelo corta a resposta."""
    with respx.mock:
        respx.post(_url(configuracoes)).mock(return_value=httpx.Response(200, json={}))
        with pytest.raises(ErroDoProvedor):
            await ProvedorGemini(configuracoes).responder("i", [], FERRAMENTAS)


@pytest.mark.parametrize(
    ("corpo", "descricao"),
    [
        (b"<html>proxy da rede</html>", "HTML de um proxy no caminho"),
        (b"[]", "resposta que é um array"),
        (
            b'{"candidates": [{"content": {"parts": [{"functionCall":'
            b' {"name": "x", "args": ["abc"]}}]}}]}',
            "`args` como lista em vez de objeto",
        ),
    ],
    ids=["html", "array", "args-lista"],
)
async def test_corpo_fora_do_formato_vira_erro_do_provedor(
    configuracoes: Configuracoes, corpo: bytes, descricao: str
) -> None:
    """Um 200 com corpo inesperado tem que degradar, não estourar.

    O `except` só pegava `httpx.HTTPError`, e o `resposta.json()` roda dentro dele:
    `JSONDecodeError`,
    `AttributeError` e `ValueError` escapavam e viravam 500 — com o comando grátis do Téo já gasto.
    O loop promete cair no texto de falha, e para isso a falha precisa chegar como `ErroDoProvedor`.
    """
    with respx.mock:
        respx.post(_url(configuracoes)).mock(return_value=httpx.Response(200, content=corpo))

        with pytest.raises(ErroDoProvedor):
            await ProvedorGemini(configuracoes).responder("i", [], FERRAMENTAS)
