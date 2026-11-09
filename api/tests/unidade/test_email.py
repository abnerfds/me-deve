"""Envio pelo Resend — a rede é fixada com respx, nunca tocada.

Inclusive as respostas de erro, que é o que a gente esquece de tratar.
"""

from __future__ import annotations

import httpx
import pytest
import respx

from app.configuracoes import Configuracoes
from app.infra import email
from app.infra.tabelas import Empresa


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
        "marina@gmail.com", "https://medeve.atoslogos.com/x?t=abc", nome="Marina", empresa=None
    )

    pedido = rota.calls.last.request
    assert pedido.headers["authorization"] == "Bearer chave-de-teste"
    corpo = pedido.read().decode("utf-8")
    assert "marina@gmail.com" in corpo
    assert "https://medeve.atoslogos.com/x?t=abc" in corpo
    assert "Criar uma nova senha no Me Deve" in corpo
    assert "Olá, Marina." in corpo


def test_o_rodape_traz_a_empresa_e_o_endereco_quando_houver() -> None:
    empresa = Empresa(razao_social="Sousa Apps", cnpj="62.385.918/0001-53", endereco=None)
    sem_endereco = email.montar_redefinicao("Marina", "marina@gmail.com", "https://x/#t=a", empresa)
    assert "Sousa Apps · CNPJ 62.385.918/0001-53\n" in sem_endereco

    empresa.endereco = "Rua A, 1, Fortaleza, CE"
    com_endereco = email.montar_redefinicao("Marina", "marina@gmail.com", "https://x/#t=a", empresa)
    assert "CNPJ 62.385.918/0001-53<br>Rua A, 1, Fortaleza, CE" in com_endereco


def test_sem_empresa_cadastrada_o_rodape_fica_so_com_o_contato() -> None:
    corpo = email.montar_redefinicao("Marina", "marina@gmail.com", "https://x/#t=a", None)
    assert "CNPJ" not in corpo
    assert "[[" not in corpo
    assert "mensagem.\n" in corpo


def test_nome_vindo_do_cadastro_nao_vira_html_nem_campo() -> None:
    """O nome é de quem se cadastrou: um `<a>` nele seria link num e-mail assinado pelo Me Deve."""
    corpo = email.montar_redefinicao(
        '<a href="https://golpe">Marina</a> [[link]]', "marina@gmail.com", "https://x/#t=a", None
    )
    assert '<a href="https://golpe"' not in corpo
    assert "&lt;a href=&quot;https://golpe&quot;&gt;Marina&lt;/a&gt; [[link]]" in corpo
    assert corpo.count("https://x/#t=a") == 3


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
            "marina@gmail.com", "https://medeve.atoslogos.com/x?t=a", nome="Marina", empresa=None
        )


@respx.mock
async def test_rede_fora_tambem_vira_falha_de_envio() -> None:
    """Timeout e recusa de conexão são a mesma coisa para quem chama: o e-mail não saiu."""
    respx.post(email.URL_DO_RESEND).mock(side_effect=httpx.ConnectError("sem rede"))
    correio = email.CorreioDoResend(_cfg())

    with pytest.raises(email.FalhaAoEnviar):
        await correio.enviar_link_de_redefinicao(
            "marina@gmail.com", "https://medeve.atoslogos.com/x?t=a", nome="Marina", empresa=None
        )


async def test_sem_chave_configurada_o_correio_e_silencioso() -> None:
    """Ambiente de desenvolvimento sem Resend não quebra o fluxo de "esqueci minha senha"."""
    correio = email.obter_correio(_cfg(chave=""))
    assert isinstance(correio, email.CorreioSilencioso)

    await correio.enviar_link_de_redefinicao(
        "marina@gmail.com", "https://medeve.atoslogos.com/x?t=a", nome="Marina", empresa=None
    )
    assert correio.enviados == [("marina@gmail.com", "https://medeve.atoslogos.com/x?t=a")]


def test_com_chave_configurada_usa_o_resend() -> None:
    assert isinstance(email.obter_correio(_cfg()), email.CorreioDoResend)


@respx.mock
async def test_o_convite_sai_sem_o_nome_no_assunto_e_com_o_link() -> None:
    """RN-186 e RN-189 — o nome de quem convidou é texto livre: fica fora do assunto."""
    rota = respx.post(email.URL_DO_RESEND).mock(return_value=httpx.Response(200, json={}))
    correio = email.CorreioDoResend(_cfg())

    await correio.enviar_convite(
        "carlos.h@gmail.com",
        "https://medeve.atoslogos.com/convite#abc",
        nome_quem_convidou="Marina Alves",
        vale_ate="16/11",
        empresa=None,
    )

    corpo = rota.calls.last.request.read().decode("utf-8")
    assert '"subject":"Você recebeu um convite no Me Deve"' in corpo.replace(": ", ":")
    assert "https://medeve.atoslogos.com/convite#abc" in corpo
    assert "Marina Alves" in corpo
    assert "16/11" in corpo
    assert "[[" not in corpo


@respx.mock
async def test_o_codigo_sai_no_assunto_e_no_corpo() -> None:
    """RN-190 — os 6 números, no assunto e no quadro do e-mail."""
    rota = respx.post(email.URL_DO_RESEND).mock(return_value=httpx.Response(200, json={}))
    correio = email.CorreioDoResend(_cfg())

    await correio.enviar_codigo("carlos.h@gmail.com", "481920", empresa=None)

    corpo = rota.calls.last.request.read().decode("utf-8")
    assert "Seu código do Me Deve: 481920" in corpo
    assert corpo.count("481920") >= 3
    assert "[[" not in corpo


def test_nome_de_quem_convida_nao_vira_link_nem_html() -> None:
    """RN-189 — "Banco: acesse banco.com.br" não pode virar link clicável assinado pelo Me Deve."""
    desarmado = email.desarmar_nome('Banco:\nacesse <a href="x">banco.com.br</a> @suporte')

    assert "<a" not in desarmado
    assert "\n" not in desarmado
    assert "banco.&#8203;com.&#8203;br" in desarmado
    assert "Banco:&#8203;" in desarmado
    assert "@&#8203;suporte" in desarmado

    corpo = email.montar_convite(
        "Banco: banco.com.br", "carlos.h@gmail.com", "https://x/convite#t", "16/11", None
    )
    assert "banco.&#8203;com.&#8203;br" in corpo
    assert "[[" not in corpo


def test_o_codigo_leva_o_rodape_da_empresa() -> None:
    empresa = Empresa(razao_social="Sousa Apps", cnpj="62.385.918/0001-53", endereco=None)
    corpo = email.montar_codigo("carlos.h@gmail.com", "481920", empresa)
    assert "Sousa Apps · CNPJ 62.385.918/0001-53" in corpo
