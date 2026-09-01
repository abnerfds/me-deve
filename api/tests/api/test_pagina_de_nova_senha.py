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


def _entre(texto: str, abertura: str, fechamento: str) -> str:
    return texto.split(abertura, 1)[1].split(fechamento, 1)[0]


async def test_o_html_servido_nao_tem_chave_escapada(cliente: AsyncClient) -> None:
    """A página é literal; chave dobrada é resto de molde e quebra CSS e JavaScript de uma vez.

    Enquanto o token vinha na query, a página era um molde de `.format()` e as chaves iam
    dobradas. Quando o molde saiu, elas ficaram no HTML: o `<style>` virava `:root {{ … }}` e o
    `<script>` nem carregava — "Salvar nova senha" não fazia nada, e `POST /auth/redefinir`
    voltava a ser inalcançável, que é o buraco que esta página existe para fechar.
    """
    pagina = (await cliente.get("/nova-senha")).text

    assert "{{" not in pagina
    assert "}}" not in pagina


async def test_o_javascript_da_pagina_tem_sintaxe_valida(cliente: AsyncClient) -> None:
    """Um `SyntaxError` no script não aparece em teste nenhum que só procure texto.

    Sem `node` na máquina, a verificação é estrutural: as chaves e os parênteses do script
    fecham, e o `fetch` da redefinição está lá inteiro. É o suficiente para pegar a classe de
    erro que já aconteceu — o script servido com chaves dobradas não fecha.
    """
    pagina = (await cliente.get("/nova-senha")).text
    script = _entre(pagina, "<script>", "</script>")

    assert script.count("{") == script.count("}")
    assert script.count("(") == script.count(")")
    assert "fetch('/auth/redefinir', {" in script

    estilo = _entre(pagina, "<style>", "</style>")
    assert estilo.count("{") == estilo.count("}")
    assert ":root { color-scheme: light; }" in estilo
