"""Os cabeçalhos de segurança saem da própria API, em toda resposta.

Quando moravam no proxy, nenhum teste os via: em teste não há proxy. Agora o que se confere é a
resposta de verdade — a do JSON do app, a das páginas web, a do erro e a do limite.
"""

from __future__ import annotations

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient, Response

from app.principal import CABECALHOS_DE_SEGURANCA
from tests.api.conftest import Conta


def _protegida(resposta: Response) -> None:
    for nome, valor in CABECALHOS_DE_SEGURANCA.items():
        assert resposta.headers.get(nome) == valor, f"{resposta.request.url.path} sem {nome}"


@pytest.mark.parametrize("caminho", ["/saude", "/privacidade", "/nova-senha.js", "/nao-existe"])
async def test_toda_resposta_sai_com_os_cabecalhos(cliente: AsyncClient, caminho: str) -> None:
    _protegida(await cliente.get(caminho))


async def test_o_429_do_limite_tambem(cliente: AsyncClient, marina: Conta) -> None:
    """Ele volta antes da rota, por fora do roteamento — e ainda assim passa pela proteção."""
    corpo = {"email": marina.email, "senha": "chute"}
    for _ in range(11):
        resposta = await cliente.post("/auth/login", json=corpo)

    assert resposta.status_code == 429
    _protegida(resposta)


async def test_a_resposta_autenticada_tambem(cliente: AsyncClient, marina: Conta) -> None:
    _protegida(await cliente.get("/devedores", headers=marina.cabecalho))


async def test_o_500_do_imprevisto_tambem(aplicacao: FastAPI) -> None:
    """Ele nasce no `ServerErrorMiddleware`, por fora de todo middleware da aplicação."""

    @aplicacao.get("/estoura-de-proposito", include_in_schema=False)
    async def _estoura() -> None:
        raise RuntimeError("de propósito")

    transporte = ASGITransport(app=aplicacao, raise_app_exceptions=False)
    async with AsyncClient(transport=transporte, base_url="http://teste") as c:
        resposta = await c.get("/estoura-de-proposito")

    assert resposta.status_code == 500
    _protegida(resposta)


@pytest.mark.parametrize("caminho", ["/docs", "/redoc"])
async def test_a_documentacao_de_desenvolver_abre(cliente: AsyncClient, caminho: str) -> None:
    """Com a CSP, o Swagger e o ReDoc — script de CDN e inline — abriam em branco.

    Os outros cabeçalhos ficam: só a política de script sai, e só nessas páginas, que em produção
    nem existem (`MEDEVE_DOCS`).
    """
    resposta = await cliente.get(caminho)
    assert resposta.status_code == 200
    assert "content-security-policy" not in resposta.headers
    assert resposta.headers["x-frame-options"] == "DENY"
