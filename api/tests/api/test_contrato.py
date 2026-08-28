"""O contrato que o app consome — forma única de erro e OpenAPI limpo.

É aqui que se prende a ponta solta clássica: as duas suítes verdes e a produção quebrada. O
client Dart é gerado deste esquema, então o que este arquivo garante é o que o app enxerga.
"""

from __future__ import annotations

import pytest
from fastapi import FastAPI
from httpx import AsyncClient

from tests.api.conftest import Conta

#: Chaves obrigatórias de toda resposta de erro.
FORMA_DO_ERRO = {"mensagem", "campo", "regra"}


async def test_campo_faltando_no_corpo_usa_a_forma_padrao(
    cliente: AsyncClient, marina: Conta
) -> None:
    """Erro de payload sai igual a erro de regra — um caminho só de tratamento no app."""
    resposta = await cliente.post("/dividas", json={"nome": "Carlos"}, headers=marina.cabecalho)
    assert resposta.status_code == 422
    corpo = resposta.json()
    assert set(corpo) == FORMA_DO_ERRO
    assert corpo["mensagem"] == "Preencha este campo"
    assert corpo["campo"] in {"valor_centavos", "emprestado_em"}


async def test_tipo_errado_no_corpo_usa_a_forma_padrao(cliente: AsyncClient, marina: Conta) -> None:
    resposta = await cliente.post(
        "/dividas",
        json={
            "nome": "Carlos",
            "valor_centavos": "muito dinheiro",
            "emprestado_em": "2026-06-02",
        },
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    corpo = resposta.json()
    assert set(corpo) == FORMA_DO_ERRO
    assert corpo["mensagem"] == "Valor inválido para este campo"
    assert corpo["campo"] == "valor_centavos"


async def test_data_invalida_no_corpo_usa_a_forma_padrao(
    cliente: AsyncClient, marina: Conta
) -> None:
    resposta = await cliente.post(
        "/dividas",
        json={"nome": "Carlos", "valor_centavos": 1000, "emprestado_em": "trinta de junho"},
        headers=marina.cabecalho,
    )
    assert resposta.json()["campo"] == "emprestado_em"


@pytest.mark.parametrize(
    ("caminho", "esperado"),
    [
        ("/devedores/00000000-0000-0000-0000-000000000009", 404),
        ("/journal/00000000-0000-0000-0000-000000000009/desfazer", 404),
    ],
)
async def test_recurso_ausente_tambem_usa_a_forma_padrao(
    cliente: AsyncClient, marina: Conta, caminho: str, esperado: int
) -> None:
    """RN-091 — 404 com a mesma forma, sem revelar se o recurso existe."""
    metodo = "POST" if caminho.endswith("desfazer") else "GET"
    resposta = await cliente.request(metodo, caminho, headers=marina.cabecalho)
    assert resposta.status_code == esperado
    assert set(resposta.json()) == FORMA_DO_ERRO


def test_openapi_tem_uma_forma_so_de_erro(aplicacao: FastAPI) -> None:
    """O gerador de client Dart lê isto; duas formas de erro viram dois caminhos no app."""
    esquema = aplicacao.openapi()
    componentes = esquema["components"]["schemas"]

    assert "ErroDaApi" in componentes
    for morto in ("HTTPValidationError", "ValidationError", "LocationInner"):
        assert morto not in componentes, f"{morto} continua no contrato"

    for caminho, operacoes in esquema["paths"].items():
        for metodo, operacao in operacoes.items():
            for codigo, resposta in operacao.get("responses", {}).items():
                if not codigo.startswith("4") or "content" not in resposta:
                    continue
                referencia = resposta["content"]["application/json"]["schema"]
                assert referencia == {"$ref": "#/components/schemas/ErroDaApi"}, (
                    f"{metodo.upper()} {caminho} responde {codigo} com outra forma"
                )


def test_resposta_sem_corpo_nao_declara_corpo(aplicacao: FastAPI) -> None:
    """`schema: {}` vira `Object` no client Dart, e o client não sabe desserializar isso.

    O sintoma é cruel: um 202 bem-sucedido de "esqueci minha senha" virava mensagem de erro na
    tela, sem nenhum log dizendo o porquê.
    """
    esquema = aplicacao.openapi()
    for caminho, operacoes in esquema["paths"].items():
        for metodo, operacao in operacoes.items():
            for codigo, resposta in operacao.get("responses", {}).items():
                if not codigo.startswith("2"):
                    continue
                conteudo = resposta.get("content", {}).get("application/json")
                if conteudo is None:
                    continue
                assert conteudo["schema"] != {}, (
                    f"{metodo.upper()} {caminho} declara corpo vazio em {codigo}"
                )


def test_openapi_e_estavel_entre_chamadas(aplicacao: FastAPI) -> None:
    """O esquema é memorizado; se mudasse a cada chamada, o job de contrato oscilaria."""
    assert aplicacao.openapi() == aplicacao.openapi()
