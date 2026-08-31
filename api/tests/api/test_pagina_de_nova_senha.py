"""A página de `11e` — o destino do link que sai no e-mail.

Sem ela, `POST /auth/redefinir` era código morto por construção: existia, tinha teste e não
havia como chegar até ele. O que se verifica aqui é que o link do e-mail leva a uma página que
funciona, e que o token que vem de fora não vira código dentro dela.
"""

from __future__ import annotations

import re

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


async def test_o_token_entra_na_pagina_como_literal_de_javascript(cliente: AsyncClient) -> None:
    pagina = await cliente.get("/nova-senha?t=abc123")
    assert 'const token = "abc123";' in pagina.text


async def test_token_forjado_nao_escapa_do_script(cliente: AsyncClient) -> None:
    """Texto de fora dentro de `<script>` é injeção esperando acontecer.

    O caso perigoso é o `</script>`: fechando a tag, o resto do "token" viraria HTML — e depois
    disso qualquer coisa executa na origem da API.
    """
    forjado = '</script><img src=x onerror=alert(1)>"'
    pagina = await cliente.get("/nova-senha", params={"t": forjado})

    assert pagina.status_code == 200
    # O texto forjado continua sendo texto: aparece dentro da string, com o `</` neutralizado.
    assert r"<\/script><img src=x onerror=alert(1)>" in pagina.text
    # E a página tem um `</script>` só — o dela. Nenhuma tag nova foi aberta.
    assert len(re.findall(r"</script>", pagina.text)) == 1
    assert "<img" not in pagina.text.replace(r"<\/script><img src=x onerror=alert(1)>", "")


async def test_pagina_nao_entra_no_contrato(cliente: AsyncClient) -> None:
    """É página, não API: no OpenAPI, o gerador criaria um método que o app nunca chamaria."""
    esquema = (await cliente.get("/openapi.json")).json()
    assert "/nova-senha" not in esquema["paths"]
