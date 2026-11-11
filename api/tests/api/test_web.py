"""A web (`web/`) servida pela API em `/app`, na mesma origem do cookie da sessão (RN-106)."""

from __future__ import annotations

from collections.abc import AsyncIterator
from pathlib import Path

import pytest
from httpx import ASGITransport, AsyncClient

from app.configuracoes import Configuracoes
from app.principal import CABECALHOS_DE_SEGURANCA, criar_app
from tests.api.test_paginas_publicas import RAIZ, _Marcacao


@pytest.fixture
async def web(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> AsyncIterator[AsyncClient]:
    (tmp_path / "assets").mkdir()
    (tmp_path / "index.html").write_text("<!doctype html><title>Me Deve</title>")
    (tmp_path / "assets" / "index-abc123.js").write_text("console.log(1)")
    monkeypatch.setenv("MEDEVE_WEB", str(tmp_path))
    transporte = ASGITransport(app=criar_app())
    async with AsyncClient(transport=transporte, base_url="http://teste") as c:
        yield c


async def test_a_pagina_abre_e_sempre_pergunta_se_mudou(web: AsyncClient) -> None:
    resposta = await web.get("/app", follow_redirects=True)

    assert resposta.status_code == 200
    assert str(resposta.url) == "http://teste/app/"
    assert "<title>Me Deve</title>" in resposta.text
    assert resposta.headers["cache-control"] == "no-cache"


async def test_os_assets_com_hash_ficam_no_cache_para_sempre(web: AsyncClient) -> None:
    resposta = await web.get("/app/assets/index-abc123.js")

    assert resposta.status_code == 200
    assert resposta.headers["cache-control"] == "public, max-age=31536000, immutable"


async def test_o_que_nao_existe_nao_entra_em_cache(web: AsyncClient) -> None:
    """Um 404 "imutável" ficaria preso no navegador mesmo depois do arquivo existir."""
    resposta = await web.get("/app/assets/sumiu.js")

    assert resposta.status_code == 404
    assert "cache-control" not in resposta.headers


async def test_o_microfone_vale_so_na_web(web: AsyncClient) -> None:
    """O Téo da web ouve pelo navegador; as páginas e o JSON continuam sem microfone."""
    na_web = await web.get("/app/")
    fora = await web.get("/saude")

    assert "microphone=(self)" in na_web.headers["permissions-policy"]
    assert fora.headers["permissions-policy"] == CABECALHOS_DE_SEGURANCA["Permissions-Policy"]
    # O resto da proteção é o mesmo: a CSP `'self'` é o que a web aguenta, sem CDN nenhuma.
    for nome in ("Content-Security-Policy", "Strict-Transport-Security", "X-Frame-Options"):
        assert na_web.headers[nome] == CABECALHOS_DE_SEGURANCA[nome]


def test_a_pagina_da_web_roda_sob_a_csp() -> None:
    """A régua das páginas públicas: código dentro do HTML só rodaria com `'unsafe-inline'`."""
    marcacao = _Marcacao()
    marcacao.feed((RAIZ / "web" / "index.html").read_text(encoding="utf-8"))

    assert marcacao.inline == [], marcacao.inline
    assert marcacao.eventos == [], marcacao.eventos


async def test_sem_a_web_compilada_app_nao_existe(
    monkeypatch: pytest.MonkeyPatch, tmp_path: Path
) -> None:
    monkeypatch.setenv("MEDEVE_WEB", str(tmp_path / "nao-tem"))
    transporte = ASGITransport(app=criar_app())
    async with AsyncClient(transport=transporte, base_url="http://teste") as c:
        assert (await c.get("/app/")).status_code == 404


async def test_a_politica_conta_o_que_a_web_faz(web: AsyncClient) -> None:
    """O microfone de `/app` e o cookie da sessão (RN-106) só valem com a política dizendo."""
    pagina = (await web.get("/privacidade")).text
    dias = Configuracoes.model_fields["dias_do_token_de_renovacao"].default

    assert "reconhecimento de voz da versão web" in pagina
    assert "o Google no Chrome, a Apple no Safari, a Microsoft no" in pagina
    assert f"conectado por\n      até {dias} dias" in pagina
