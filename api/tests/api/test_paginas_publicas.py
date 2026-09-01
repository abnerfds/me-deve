"""As quatro páginas que o app abre no navegador.

Os endereços já estavam escritos em `app/lib/dados/links.dart` e não existiam: o rodapé de `8b` e
de `1l`, o "Falar com o suporte" de RN-162 e o "Excluir conta pelo site" que o Play exige levavam
a lugar nenhum. O que se verifica aqui é que existem, que respondem HTML e que a exclusão pela web
faz o que promete — sem rota nova, pelas mesmas duas chamadas que o app usa.
"""

from __future__ import annotations

import pytest
from httpx import AsyncClient

from tests.api.conftest import Conta


@pytest.mark.parametrize(
    ("caminho", "titulo"),
    [
        ("/termos", "Termos de Uso"),
        ("/privacidade", "Política de Privacidade"),
        ("/suporte", "Suporte"),
        ("/excluir-conta", "Excluir a sua conta"),
    ],
)
async def test_as_quatro_paginas_respondem(cliente: AsyncClient, caminho: str, titulo: str) -> None:
    resposta = await cliente.get(caminho)

    assert resposta.status_code == 200
    assert resposta.headers["content-type"].startswith("text/html")
    assert titulo in resposta.text
    # O contato é o mesmo nas quatro: é para onde o suporte de RN-162 aponta.
    assert "suporte@medeve.app" in resposta.text


async def test_os_enderecos_sao_os_que_o_app_abre(cliente: AsyncClient) -> None:
    """`links.dart` fixa os quatro; um caminho renomeado aqui quebraria o link lá.

    O app aponta para `https://medeve.app/...`; o que este teste fixa é o final do endereço, que
    é a parte servida por esta API.
    """
    for caminho in ("/termos", "/privacidade", "/suporte", "/excluir-conta"):
        assert (await cliente.get(caminho)).status_code == 200


async def test_a_pagina_de_exclusao_nao_tem_rota_propria(cliente: AsyncClient) -> None:
    """Ela usa `/auth/login` e `/auth/conta/excluir` — as mesmas do app, com a senha nos dois."""
    pagina = (await cliente.get("/excluir-conta")).text

    assert "'/auth/login'" in pagina
    assert "'/auth/conta/excluir'" in pagina
    # E não inventa uma rota sem autenticação para apagar conta.
    assert "/excluir-conta'" not in pagina.split("<script>")[1]


async def test_a_exclusao_pela_web_apaga_a_conta(cliente: AsyncClient, marina: Conta) -> None:
    """O caminho inteiro que a página percorre, na ordem em que ela o percorre (RN-092)."""
    entrada = await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    assert entrada.status_code == 200
    token = entrada.json()["sessao"]["token_de_acesso"]

    exclusao = await cliente.post(
        "/auth/conta/excluir",
        json={"senha": "senha-boa"},
        headers={"Authorization": f"Bearer {token}"},
    )
    assert exclusao.status_code == 204

    # A conta sumiu: o mesmo login não abre mais.
    de_novo = await cliente.post("/auth/login", json={"email": marina.email, "senha": "senha-boa"})
    assert de_novo.status_code == 401


async def test_as_paginas_ficam_fora_do_contrato(cliente: AsyncClient) -> None:
    """São telas, não API: no OpenAPI virariam métodos que o app nunca chamaria."""
    caminhos = (await cliente.get("/openapi.json")).json()["paths"]

    for caminho in ("/termos", "/privacidade", "/suporte", "/excluir-conta"):
        assert caminho not in caminhos
