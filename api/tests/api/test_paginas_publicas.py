"""As quatro páginas que o app abre no navegador.

Os endereços já estavam escritos em `app/lib/dados/links.dart` e não existiam: o rodapé de `8b` e
de `1l`, o "Falar com o suporte" de RN-162 e o "Excluir conta pelo site" que o Play exige levavam
a lugar nenhum. O que se verifica aqui é que existem, que respondem HTML e que a exclusão pela web
faz o que promete — sem rota nova, pelas mesmas duas chamadas que o app usa.
"""

from __future__ import annotations

import re
from pathlib import Path
from urllib.parse import urlparse

import pytest
from httpx import AsyncClient

from tests.api.conftest import Conta

RAIZ = Path(__file__).resolve().parents[3]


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
    """O app é quem diz quais endereços existem — este teste **lê** `links.dart`.

    Repetir os quatro literais aqui provaria só que eu os digitei duas vezes: renomear
    `Enderecos.suporte` no app deixaria os dois lados verdes e o link morto no aparelho.
    """
    fonte = (RAIZ / "app" / "lib" / "dados" / "links.dart").read_text(encoding="utf-8")
    caminhos = {
        urlparse(endereco).path for endereco in re.findall(r"'(https://medeve\.app[^']*)'", fonte)
    }
    # `/nova-senha` sai do e-mail, não do app, e tem teste próprio.
    assert caminhos == {"/termos", "/privacidade", "/suporte", "/excluir-conta"}, caminhos

    for caminho in sorted(caminhos):
        assert (await cliente.get(caminho)).status_code == 200, caminho


async def test_a_pagina_de_exclusao_nao_tem_rota_propria(cliente: AsyncClient) -> None:
    """Ela usa `/auth/login` e `/auth/conta/excluir` — as mesmas do app, com a senha nos dois."""
    pagina = (await cliente.get("/excluir-conta")).text

    assert "'/auth/login'" in pagina
    assert "'/auth/conta/excluir'" in pagina
    # E não inventa uma rota sem autenticação para apagar conta.
    assert "/excluir-conta'" not in pagina.split("<script>")[1]


async def test_a_exclusao_que_falha_nao_deixa_sessao_de_pe(cliente: AsyncClient) -> None:
    """Entrar para excluir abre uma sessão de 60 dias; se a exclusão não acontece, ela cai.

    O dono não vê essa sessão em tela nenhuma e não teria como revogá-la — só trocando a senha.
    """
    pagina = (await cliente.get("/excluir-conta")).text

    # A página encerra a sessão no caminho de falha da exclusão.
    assert "encerrarSessao" in pagina
    assert "'/auth/sair'" in pagina

    corpo = pagina.split("if (resposta.status === 204)", 1)[1]
    assert corpo.index("encerrarSessao") < corpo.index("botao.disabled = false")

    # E também no `catch`: caindo a rede depois do login, a sessão ficava viva por 60 dias num
    # navegador que pode não ser o da pessoa. O ramo do erro de rede é o mais provável dos dois.
    # O último `catch` da página é o do envio; o primeiro é o do próprio `encerrarSessao`.
    rede = pagina.rsplit("} catch (erro) {", 1)[1]
    assert "encerrarSessao" in rede.split("});", 1)[0]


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


@pytest.mark.parametrize("caminho", ["/termos", "/privacidade", "/suporte", "/excluir-conta"])
async def test_as_paginas_publicas_tambem_saem_sem_chave_escapada(
    cliente: AsyncClient, caminho: str
) -> None:
    """A mesma armadilha da página de `11e`: chave dobrada é resto de molde, e quebra tudo."""
    pagina = (await cliente.get(caminho)).text

    assert "{{" not in pagina
    assert "}}" not in pagina
    assert pagina.count("<style>") == 1
    estilo = pagina.split("<style>", 1)[1].split("</style>", 1)[0]
    assert estilo.count("{") == estilo.count("}")


async def test_o_javascript_da_exclusao_tem_sintaxe_valida(cliente: AsyncClient) -> None:
    """O formulário que apaga a conta não pode chegar quebrado ao navegador."""
    script = (await cliente.get("/excluir-conta")).text.split("<script>", 1)[1]
    script = script.split("</script>", 1)[0]

    assert script.count("{") == script.count("}")
    assert script.count("(") == script.count(")")
    assert "fetch('/auth/login', {" in script
    assert "fetch('/auth/conta/excluir', {" in script
