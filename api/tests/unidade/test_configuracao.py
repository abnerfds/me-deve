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
from app.teo.provedor_claude import ProvedorClaude
from app.teo.provedor_openai import ProvedorOpenAI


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
    # Vazia **declarada**, e não herdada: com a chave no `.env` de quem roda, o padrão vinha dela.
    sem_chave = Configuracoes(
        banco_url="postgresql+asyncpg://x/y", jwt_segredo="a" * 32, resend_api_key=""
    )
    com_chave = Configuracoes(
        banco_url="postgresql+asyncpg://x/y", jwt_segredo="a" * 32, resend_api_key="chave"
    )
    assert isinstance(obter_correio_configurado(sem_chave), CorreioSilencioso)
    assert isinstance(obter_correio_configurado(com_chave), CorreioDoResend)


@pytest.mark.parametrize(
    ("escolhido", "esperado"),
    [
        ("gemini", ProvedorGemini),
        ("openai", ProvedorOpenAI),
        ("claude", ProvedorClaude),
        ("qualquer-outro", ProvedorGemini),
    ],
)
def test_o_provedor_do_teo_e_escolhido_por_configuracao(escolhido: str, esperado: type) -> None:
    """RN-170 — o provedor real só é montado aqui, no servidor; o teste usa o roteirizado.

    O valor é declarado no teste, e não herdado do `.env`: a suíte não pode depender de qual
    provedor a máquina de quem roda tem configurado. Nome desconhecido cai no Gemini, que é o
    padrão — configuração errada não deixa o Téo sem provedor nenhum.
    """
    configuracoes = Configuracoes(
        banco_url="postgresql+asyncpg://x/y",
        jwt_segredo="um-segredo-com-pelo-menos-32-caracteres",
        teo_provedor=escolhido,
    )
    assert isinstance(obter_provedor(configuracoes), esperado)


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


def test_proxies_aceitam_endereco_solto_e_faixa() -> None:
    """RN-165 — o endereço de um container muda a cada `down && up`.

    Com só o endereço exato, a API deixaria de reconhecer o proxy justamente depois de um
    reinício, e passaria a usar o IP **dele** como origem de todo mundo: um balde único para o
    mundo inteiro, e dez senhas erradas de qualquer pessoa trancando o login de todos.
    """
    proxies = Configuracoes(
        banco_url="postgresql+asyncpg://x/y",
        jwt_segredo="x" * 40,
        proxies_confiaveis="10.77.0.0/24, 203.0.113.7",
    ).proxies

    assert "10.77.0.2" in proxies  # dentro da faixa
    assert "10.77.0.254" in proxies
    assert "203.0.113.7" in proxies  # endereço solto
    assert "10.78.0.2" not in proxies  # fora da faixa
    assert "203.0.113.8" not in proxies


def test_proxies_ignoram_lixo_sem_derrubar_a_api() -> None:
    """Um `.env` com um espaço a mais, ou um nome de host, não pode impedir a API de subir."""
    proxies = Configuracoes(
        banco_url="postgresql+asyncpg://x/y",
        jwt_segredo="x" * 40,
        proxies_confiaveis=" , caddy, 10.0.0.1 ",
    ).proxies

    assert "10.0.0.1" in proxies
    # Nome de host não resolve para endereço nenhum, mas casa consigo mesmo: é o que o Docker
    # poria em `client.host` se algum dia resolvesse por nome.
    assert "caddy" in proxies
    assert "10.0.0.2" not in proxies
    assert "não é endereço" not in proxies
    assert 42 not in proxies


def test_sem_proxies_nada_e_confiavel() -> None:
    """Vazio é o padrão, e vazio quer dizer "não confie em cabeçalho nenhum"."""
    proxies = Configuracoes(banco_url="postgresql+asyncpg://x/y", jwt_segredo="x" * 40).proxies
    assert "127.0.0.1" not in proxies


@pytest.mark.parametrize(
    ("provedor", "campo", "variavel"),
    [
        ("gemini", "gemini_api_key", "GEMINI_API_KEY"),
        ("openai", "openai_api_key", "OPENAI_API_KEY"),
        ("claude", "anthropic_api_key", "ANTHROPIC_API_KEY"),
    ],
)
def test_em_producao_so_a_chave_do_provedor_escolhido_e_obrigatoria(
    provedor: str, campo: str, variavel: str
) -> None:
    """A produção não sobe sem a chave de quem atende o Téo — e não pede a dos outros."""
    base = {
        "banco_url": "postgresql+asyncpg://x/y",
        "jwt_segredo": "um-segredo-com-pelo-menos-32-caracteres",
        "teo_provedor": provedor,
        "gemini_api_key": "",
        "openai_api_key": "",
        "anthropic_api_key": "",
    }
    with pytest.raises(ValueError, match=variavel):
        Configuracoes(**base, teo_exigir_chave=True)  # type: ignore[arg-type]

    com_a_chave = Configuracoes(**{**base, campo: "chave"}, teo_exigir_chave=True)  # type: ignore[arg-type]
    assert com_a_chave.chave_do_teo == "chave"
    # Fora da produção, faltar a chave é normal: o Téo responde o texto de falha.
    assert Configuracoes(**base).chave_do_teo == ""  # type: ignore[arg-type]
