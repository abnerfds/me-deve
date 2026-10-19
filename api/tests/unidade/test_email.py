"""Envio pelo Resend — a rede é fixada com respx, nunca tocada.

Inclusive as respostas de erro, que é o que a gente esquece de tratar.
"""

from __future__ import annotations

import httpx
import pytest
import respx

from app.configuracoes import Configuracoes
from app.infra import email


def _cfg(chave: str = "chave-de-teste") -> Configuracoes:
    return Configuracoes(
        banco_url="postgresql+asyncpg://nao-usado/nao-usado",
        jwt_segredo="segredo-de-teste-que-nao-vai-para-lugar-nenhum",
        resend_api_key=chave,
    )


@respx.mock
async def test_envia_o_link_com_autenticacao_e_destinatario() -> None:
    """`11e` — o e-mail sai com o link de uma hora."""
    rota = respx.post(email.URL_DO_RESEND).mock(return_value=httpx.Response(200, json={}))
    correio = email.CorreioDoResend(_cfg())

    await correio.enviar_link_de_redefinicao(
        "marina@gmail.com", "https://medeve.atoslogos.com/x?t=abc"
    )

    pedido = rota.calls.last.request
    assert pedido.headers["authorization"] == "Bearer chave-de-teste"
    corpo = pedido.read().decode("utf-8")
    assert "marina@gmail.com" in corpo
    assert "https://medeve.atoslogos.com/x?t=abc" in corpo
    assert "Criar uma nova senha no Me Deve" in corpo


@respx.mock
async def test_erro_do_resend_nao_passa_despercebido() -> None:
    """Resposta de erro do fornecedor precisa estourar, não sumir em silêncio.

    O tipo é próprio: quem chama precisa saber que foi o envio que falhou, e não confundir com
    qualquer outro erro — em `11e` a resposta continua sendo 202 (RN-103).
    """
    respx.post(email.URL_DO_RESEND).mock(return_value=httpx.Response(422, json={"erro": "x"}))
    correio = email.CorreioDoResend(_cfg())

    with pytest.raises(email.FalhaAoEnviar):
        await correio.enviar_link_de_redefinicao(
            "marina@gmail.com", "https://medeve.atoslogos.com/x?t=a"
        )


@respx.mock
async def test_rede_fora_tambem_vira_falha_de_envio() -> None:
    """Timeout e recusa de conexão são a mesma coisa para quem chama: o e-mail não saiu."""
    respx.post(email.URL_DO_RESEND).mock(side_effect=httpx.ConnectError("sem rede"))
    correio = email.CorreioDoResend(_cfg())

    with pytest.raises(email.FalhaAoEnviar):
        await correio.enviar_link_de_redefinicao(
            "marina@gmail.com", "https://medeve.atoslogos.com/x?t=a"
        )


async def test_sem_chave_configurada_o_correio_e_silencioso() -> None:
    """Ambiente de desenvolvimento sem Resend não quebra o fluxo de "esqueci minha senha"."""
    correio = email.obter_correio(_cfg(chave=""))
    assert isinstance(correio, email.CorreioSilencioso)

    await correio.enviar_link_de_redefinicao(
        "marina@gmail.com", "https://medeve.atoslogos.com/x?t=a"
    )
    assert correio.enviados == [("marina@gmail.com", "https://medeve.atoslogos.com/x?t=a")]


def test_com_chave_configurada_usa_o_resend() -> None:
    assert isinstance(email.obter_correio(_cfg()), email.CorreioDoResend)
