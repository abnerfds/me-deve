"""A página de `11e` — o destino do link que sai no e-mail.

Sem ela, `POST /auth/redefinir` era código morto por construção: existia, tinha teste e não
havia como chegar até ele. O que se verifica aqui é que o link do e-mail leva a uma página que
funciona, e que o token não passa pelo servidor no caminho.
"""

from __future__ import annotations

from httpx import AsyncClient

from app.infra.email import CorreioSilencioso
from tests.api.conftest import Conta, token_do_link


async def test_o_link_do_email_leva_a_uma_pagina_que_responde(
    cliente: AsyncClient, correio: CorreioSilencioso, marina: Conta
) -> None:
    """`11e` — o caminho inteiro: pedir o link, abrir a página, trocar a senha, entrar."""
    await cliente.post("/auth/esqueci-senha", json={"email": marina.email})
    _, link = correio.enviados[-1]

    caminho = link.removeprefix("https://medeve.app")
    pagina = await cliente.get(caminho)
    assert pagina.status_code == 200
    assert pagina.headers["content-type"].startswith("text/html")
    assert "Criar nova senha" in pagina.text

    # A página manda para a rota que já existia — e é ela que fecha o fluxo.
    resposta = await cliente.post(
        "/auth/redefinir",
        json={"token": token_do_link(correio), "nova_senha": "senha-nova-boa"},
    )
    assert resposta.status_code == 204

    entrada = await cliente.post(
        "/auth/login", json={"email": marina.email, "senha": "senha-nova-boa"}
    )
    assert entrada.status_code == 200


async def test_o_token_nao_passa_pelo_servidor(
    cliente: AsyncClient, correio: CorreioSilencioso, marina: Conta
) -> None:
    """RN-164 — o token vai no fragmento, que o navegador guarda para si.

    Na query ele apareceria em texto puro no log de acesso do uvicorn, e quem lesse o log
    trocaria a senha de qualquer conta cujo dono tivesse aberto o link na última hora. Guardar só
    o SHA-256 no banco não protegeria nada com o original no log.
    """
    await cliente.post("/auth/esqueci-senha", json={"email": marina.email})
    _, link = correio.enviados[-1]
    caminho, separador, fragmento = link.removeprefix("https://medeve.app").partition("#")

    assert separador == "#"
    assert caminho == "/nova-senha"
    assert fragmento.startswith("t=")
    assert "?" not in link

    # E a página é a mesma para todo mundo: ela não recebe o token, lê o fragmento no navegador.
    pagina = await cliente.get(caminho)
    assert pagina.status_code == 200
    assert fragmento.removeprefix("t=") not in pagina.text
    assert "location.hash" in pagina.text
    # O token some da barra de endereço depois de lido: senão fica no histórico do navegador.
    assert "history.replaceState" in pagina.text


async def test_pagina_nao_entra_no_contrato(cliente: AsyncClient) -> None:
    """É página, não API: no OpenAPI, o gerador criaria um método que o app nunca chamaria."""
    esquema = (await cliente.get("/openapi.json")).json()
    assert "/nova-senha" not in esquema["paths"]
