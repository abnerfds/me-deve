"""Sessão da web — RN-106.

O navegador não tem cofre: o token de renovação fica num cookie que o JavaScript não lê, e o
corpo da resposta nunca o traz. O cliente aqui fala `https`, como o navegador de verdade — por
cima de `http` ele nem guardaria um cookie `Secure`, e o teste passaria sem medir nada.
"""

from __future__ import annotations

from collections.abc import AsyncIterator

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient, Response

from app.rotas.autenticacao import CAMINHO_DO_COOKIE, COOKIE_DE_RENOVACAO
from tests.api.conftest import Conta

_SESSENTA_DIAS = 60 * 24 * 60 * 60


@pytest.fixture
async def navegador(aplicacao: FastAPI) -> AsyncIterator[AsyncClient]:
    async with AsyncClient(
        transport=ASGITransport(app=aplicacao), base_url="https://medeve.atoslogos.com"
    ) as c:
        yield c


def _cookie_gravado(resposta: Response) -> str:
    cabecalho = resposta.headers["set-cookie"]
    assert cabecalho.startswith(f"{COOKIE_DE_RENOVACAO}=")
    return cabecalho


async def _entrar(navegador: AsyncClient, marina: Conta) -> Response:
    resposta = await navegador.post(
        "/auth/web/login", json={"email": marina.email, "senha": "senha-boa"}
    )
    assert resposta.status_code == 200, resposta.text
    return resposta


async def test_o_login_da_web_guarda_a_renovacao_num_cookie_que_o_javascript_nao_le(
    navegador: AsyncClient, marina: Conta
) -> None:
    """RN-106 — e o token de acesso que volta no corpo abre a conta como o do app."""
    resposta = await _entrar(navegador, marina)

    corpo = resposta.json()
    assert set(corpo["sessao"]) == {"token_de_acesso", "expira_em"}
    assert corpo["perfil"]["email"] == marina.email

    atributos = _cookie_gravado(resposta).lower()
    for atributo in ("httponly", "secure", "samesite=strict", f"path={CAMINHO_DO_COOKIE}"):
        assert atributo in atributos
    assert f"max-age={_SESSENTA_DIAS}" in atributos  # RN-100 — a mesma validade do app

    acesso = {"Authorization": f"Bearer {corpo['sessao']['token_de_acesso']}"}
    assert (await navegador.get("/devedores", headers=acesso)).status_code == 200


async def test_o_cadastro_da_web_tambem_nao_devolve_a_renovacao_no_corpo(
    navegador: AsyncClient,
) -> None:
    """RN-106."""
    resposta = await navegador.post(
        "/auth/web/cadastro",
        json={"nome": "Marina", "email": "marina@gmail.com", "senha": "senha-boa"},
    )
    assert resposta.status_code == 201
    assert "token_de_renovacao" not in resposta.text
    _cookie_gravado(resposta)


async def test_o_navegador_so_manda_o_cookie_para_as_rotas_de_sessao_da_web(
    navegador: AsyncClient, marina: Conta
) -> None:
    """RN-106 — o resto da API nunca recebe o token de renovação."""
    await _entrar(navegador, marina)
    (cookie,) = list(navegador.cookies.jar)
    assert cookie.name == COOKIE_DE_RENOVACAO
    assert cookie.path == CAMINHO_DO_COOKIE


async def test_renovar_pelo_cookie_troca_o_cookie_e_o_antigo_deixa_de_valer(
    navegador: AsyncClient, marina: Conta
) -> None:
    """RN-102 + RN-100 — a aba recarregada volta logada, e o token usado não serve de novo."""
    await _entrar(navegador, marina)
    antigo = navegador.cookies[COOKIE_DE_RENOVACAO]

    renovada = await navegador.post("/auth/web/renovar")
    assert renovada.status_code == 200
    assert set(renovada.json()) == {"token_de_acesso", "expira_em"}
    assert navegador.cookies[COOKIE_DE_RENOVACAO] != antigo

    navegador.cookies.clear()
    navegador.cookies.set(COOKIE_DE_RENOVACAO, antigo, path=CAMINHO_DO_COOKIE)
    assert (await navegador.post("/auth/web/renovar")).status_code == 401


async def test_renovar_sem_cookie_responde_401(navegador: AsyncClient) -> None:
    """RN-101 — a mesma recusa de um token desconhecido."""
    resposta = await navegador.post("/auth/web/renovar")
    assert resposta.status_code == 401
    assert resposta.json()["regra"] == "RN-101"


async def test_sair_na_web_derruba_a_sessao_e_apaga_o_cookie_sem_pedir_o_acesso(
    navegador: AsyncClient, marina: Conta
) -> None:
    """`9b` — sem cabeçalho `Authorization`: a aba esquecida aberta já tem o acesso vencido."""
    await _entrar(navegador, marina)
    antigo = navegador.cookies[COOKIE_DE_RENOVACAO]

    saida = await navegador.post("/auth/web/sair")
    assert saida.status_code == 204
    assert "max-age=0" in _cookie_gravado(saida).lower()

    navegador.cookies.set(COOKIE_DE_RENOVACAO, antigo, path=CAMINHO_DO_COOKIE)
    assert (await navegador.post("/auth/web/renovar")).status_code == 401


async def test_sair_na_web_sem_cookie_so_apaga_o_cookie(navegador: AsyncClient) -> None:
    assert (await navegador.post("/auth/web/sair")).status_code == 204


async def test_a_web_e_o_app_dividem_o_teto_do_login(navegador: AsyncClient, marina: Conta) -> None:
    """RN-106 + RN-165 — alternar as duas portas não dá o dobro de chutes."""
    corpo = {"email": marina.email, "senha": "chute-errado"}
    codigos = []
    for i in range(11):
        porta = "/auth/login" if i % 2 else "/auth/web/login"
        codigos.append((await navegador.post(porta, json=corpo)).status_code)

    assert codigos[:10] == [401] * 10
    assert codigos[10] == 429


async def test_a_web_e_o_app_dividem_o_teto_do_cadastro(navegador: AsyncClient) -> None:
    """RN-106 + RN-165 — sem o balde comum, o cadastro da web ficava sem teto nenhum."""
    codigos = []
    for i in range(11):
        porta = "/auth/cadastro" if i % 2 else "/auth/web/cadastro"
        corpo = {"nome": "M", "email": f"m{i}@gmail.com", "senha": "curta"}
        codigos.append((await navegador.post(porta, json=corpo)).status_code)

    assert codigos[:10] == [422] * 10
    assert codigos[10] == 429


async def test_entrar_pela_web_perdoa_os_erros_do_mesmo_balde(
    navegador: AsyncClient, marina: Conta
) -> None:
    """RN-165 — quem acerta pela web não fica trancado pelos erros que cometeu antes."""
    errado = {"email": marina.email, "senha": "chute-errado"}
    for _ in range(9):
        await navegador.post("/auth/login", json=errado)
    await _entrar(navegador, marina)

    for _ in range(10):
        assert (await navegador.post("/auth/login", json=errado)).status_code == 401
