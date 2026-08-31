"""Configuração e dependências de composição."""

from __future__ import annotations

import json

import pytest

from app.configuracoes import SCHEMA, Configuracoes, obter_configuracoes
from app.dependencias import (
    obter_correio_configurado,
    obter_provedor,
    obter_relogio,
    obter_verificador_do_play,
)
from app.dominio.relogio import RelogioDoSistema
from app.infra.email import CorreioDoResend, CorreioSilencioso
from app.infra.play import VerificadorIndisponivel
from app.principal import criar_app
from app.teo.provedor import ProvedorGemini


def test_schema_e_o_do_me_deve() -> None:
    """O Postgres é compartilhado: nada pode viver fora deste schema."""
    assert SCHEMA == "medeve"


def test_configuracao_vem_do_ambiente(monkeypatch: pytest.MonkeyPatch) -> None:
    """Segredo sem valor padrão: faltando a variável, a aplicação não sobe."""
    obter_configuracoes.cache_clear()
    monkeypatch.setenv("BANCO_URL", "postgresql+asyncpg://exemplo/medeve")
    monkeypatch.setenv("JWT_SEGREDO", "um-segredo-com-pelo-menos-32-caracteres")
    try:
        configuracoes = obter_configuracoes()
        assert configuracoes.banco_url == "postgresql+asyncpg://exemplo/medeve"
        assert configuracoes.minutos_para_desfazer == 5  # RN-120
        assert configuracoes.comandos_gratis_do_teo_por_dia == 3  # RN-144
    finally:
        obter_configuracoes.cache_clear()


def test_jwt_segredo_curto_e_recusado() -> None:
    """Chave curta é chave fraca; melhor não subir do que subir insegura."""
    with pytest.raises(ValueError, match="jwt_segredo"):
        Configuracoes(banco_url="postgresql+asyncpg://x/y", jwt_segredo="curto")


def test_relogio_padrao_e_o_do_sistema() -> None:
    """RN-061 — o relógio real só é montado na fronteira de composição."""
    assert isinstance(obter_relogio(), RelogioDoSistema)


def test_correio_padrao_segue_a_configuracao() -> None:
    sem_chave = Configuracoes(banco_url="postgresql+asyncpg://x/y", jwt_segredo="a" * 32)
    com_chave = Configuracoes(
        banco_url="postgresql+asyncpg://x/y", jwt_segredo="a" * 32, resend_api_key="chave"
    )
    assert isinstance(obter_correio_configurado(sem_chave), CorreioSilencioso)
    assert isinstance(obter_correio_configurado(com_chave), CorreioDoResend)


def test_provedor_padrao_e_o_gemini() -> None:
    """RN-170 — o provedor real só é montado aqui, no servidor; o teste usa o roteirizado."""
    configuracoes = Configuracoes(
        banco_url="postgresql+asyncpg://x/y",
        jwt_segredo="um-segredo-com-pelo-menos-32-caracteres",
    )
    assert isinstance(obter_provedor(configuracoes), ProvedorGemini)


def test_a_chave_do_modelo_nunca_sai_no_contrato() -> None:
    """RN-170 — o loop roda no servidor, e a chave do provedor não chega ao cliente.

    O caminho por onde ela vazaria é o esquema: um campo com a chave, ou um exemplo com ela
    dentro. O OpenAPI é o que o app inteiro enxerga da API — se não está aqui, não sai daqui.
    """
    esquema = json.dumps(criar_app().openapi())
    for proibido in ("gemini_api_key", "x-goog-api-key", "resend_api_key", "jwt_segredo"):
        assert proibido not in esquema, f"{proibido} apareceu no contrato"


def test_nenhuma_rota_devolve_configuracao_do_servidor() -> None:
    """RN-164 — o que o servidor sabe de si não faz parte de resposta nenhuma."""
    esquemas = criar_app().openapi()["components"]["schemas"]
    campos = {campo for modelo in esquemas.values() for campo in (modelo.get("properties") or {})}
    assert not {c for c in campos if "chave" in c or "segredo" in c or "key" in c}


def test_verificador_padrao_recusa_sem_credencial() -> None:
    """RN-140 — sem a credencial do Play, ninguém vira Pro; o padrão é recusar."""
    configuracoes = Configuracoes(
        banco_url="postgresql+asyncpg://x/y",
        jwt_segredo="um-segredo-com-pelo-menos-32-caracteres",
    )
    assert isinstance(obter_verificador_do_play(configuracoes), VerificadorIndisponivel)
