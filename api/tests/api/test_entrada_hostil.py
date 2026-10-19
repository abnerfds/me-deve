"""Entrada que o banco não guarda, e a rede de segurança por trás dela (RN-164).

Postgres recusa `\\x00` em coluna de texto, e quem descobria isso era o `asyncpg`, com a linha já
montada: a exceção subia até o servidor, o cliente recebia `Internal Server Error` em texto puro
— fora do contrato, e o app o lia como queda de rede — e o texto do erro levava o SQL **com os
parâmetros** para o log. Em `/auth/cadastro` isso significa o hash Argon2id da senha indo para um
lugar com outra política de acesso que o banco. Um POST anônimo bastava.
"""

from __future__ import annotations

import json

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient

from tests.api.conftest import Conta

#: Um nome com o byte no meio, como chegaria de um cliente qualquer.
NULO = "Ma\x00rina"


async def test_cadastro_com_byte_nulo_e_recusado_como_entrada_invalida(
    cliente: AsyncClient,
) -> None:
    resposta = await cliente.post(
        "/auth/cadastro",
        json={"nome": NULO, "email": "nova@medeve.atoslogos.com", "senha": "senha-boa"},
    )

    assert resposta.status_code == 422
    corpo = resposta.json()
    assert corpo["regra"] == "RN-002"
    assert corpo["campo"] == "nome"


async def test_o_cadastro_recusado_nao_leva_o_hash_da_senha_para_o_log(
    cliente: AsyncClient, caplog: pytest.LogCaptureFixture
) -> None:
    """O pior efeito do 500 anterior: a credencial derivada da senha no texto da exceção."""
    with caplog.at_level("DEBUG"):
        await cliente.post(
            "/auth/cadastro",
            json={"nome": NULO, "email": "outra@medeve.atoslogos.com", "senha": "senha-boa"},
        )

    tudo = json.dumps([registro.getMessage() for registro in caplog.records])
    assert "$argon2" not in tudo
    assert "senha_hash" not in tudo
    assert "senha-boa" not in tudo


async def test_login_com_byte_nulo_no_email_e_recusado(cliente: AsyncClient) -> None:
    """A outra porta pública. Recusa de entrada, e não 500 — que qualquer um poderia provocar."""
    resposta = await cliente.post(
        "/auth/login", json={"email": "ma\x00@medeve.atoslogos.com", "senha": "seja-la-o-que-for"}
    )

    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-003"


async def test_divida_com_byte_nulo_na_observacao_e_recusada(
    cliente: AsyncClient, marina: Conta
) -> None:
    """E o caminho autenticado, onde o texto vai para outra tabela."""
    resposta = await cliente.post(
        "/dividas",
        json={
            "nome": "Carlos Silva",
            "valor_centavos": 45000,
            "emprestado_em": "2026-08-01",
            "descricao": "conserto\x00do carro",
        },
        headers=marina.cabecalho,
    )

    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-024"


async def test_o_que_escapa_sai_com_a_forma_do_contrato(aplicacao: FastAPI) -> None:
    """A rede de segurança: exceção não tratada não vira `Internal Server Error` em texto puro.

    O app trata corpo fora do contrato como queda de rede e mostra `1m` — "não conseguimos falar
    com a nuvem" —, escondendo o erro de verdade de quem poderia consertá-lo.
    """

    @aplicacao.get("/estoura-de-proposito", include_in_schema=False)
    async def _estoura() -> None:
        raise RuntimeError("segredo=$argon2id$v=19$...")

    transporte = ASGITransport(app=aplicacao, raise_app_exceptions=False)
    async with AsyncClient(transport=transporte, base_url="http://teste") as c:
        resposta = await c.get("/estoura-de-proposito")

    assert resposta.status_code == 500
    assert resposta.headers["content-type"].startswith("application/json")
    assert set(resposta.json()) == {"mensagem", "campo", "regra"}
    assert "Algo deu errado" in resposta.json()["mensagem"]
    # E nada do que estava na exceção sai na resposta.
    assert "argon2" not in resposta.text


async def test_email_longo_demais_e_recusado_antes_do_banco(cliente: AsyncClient) -> None:
    """A coluna guarda 320 caracteres, e o formato era a única coisa conferida.

    Um e-mail de 411 caracteres chegava ao `INSERT` e repetia o defeito do byte nulo inteiro:
    500 anônimo, fora do contrato, com o hash Argon2id da senha no log junto do SQL.
    """
    longo = "a" * 400 + "@medeve.atoslogos.com"
    resposta = await cliente.post(
        "/auth/cadastro", json={"nome": "Marina", "email": longo, "senha": "senha-boa"}
    )

    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-003"


async def test_surrogate_solitario_e_recusado(cliente: AsyncClient) -> None:
    """O JSON aceita `U+D800`; o UTF-8 não o codifica, e o Postgres não o guarda.

    Mesma família do byte nulo, e a correção anterior só olhava `\x00` — quem descobria o
    surrogate era o driver, com a linha já montada.
    """
    # O corpo vai cru: o cliente HTTP daqui recusa serializar um surrogate, e quem manda é um
    # aparelho qualquer com o escape `\uD800` dentro do JSON — que o parser do servidor aceita.
    resposta = await cliente.post(
        "/auth/cadastro",
        content=(
            rb'{"nome": "Ma\ud800rina", "email": "sur@medeve.atoslogos.com", "senha": "senha-boa"}'
        ),
        headers={"content-type": "application/json"},
    )

    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-002"


async def test_caractere_fora_do_bmp_continua_valendo(cliente: AsyncClient) -> None:
    """O corte é o surrogate solitário, não "fora do BMP": emoji entra sem problema."""
    resposta = await cliente.post(
        "/auth/cadastro",
        json={"nome": "Marina 🙂", "email": "bmp@medeve.atoslogos.com", "senha": "senha-boa"},
    )

    assert resposta.status_code == 201


async def test_nome_que_triplica_ao_normalizar_e_recusado(
    cliente: AsyncClient, marina: Conta
) -> None:
    """`casefold` triplica em ligaduras — "ﬃ" vira "ffi" —, e a coluna normalizada tem 120.

    Um nome de 60 caracteres, válido por RN-002, virava 180 e estourava a coluna: 500 num
    caminho autenticado, quando a resposta certa é a mesma recusa de nome longo.
    """
    resposta = await cliente.post(
        "/dividas",
        json={
            "nome": "ﬃ" * 60,
            "valor_centavos": 45000,
            "emprestado_em": "2026-08-01",
        },
        headers=marina.cabecalho,
    )

    assert resposta.status_code == 422
    assert resposta.json()["regra"] == "RN-002"
