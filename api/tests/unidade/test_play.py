"""O verificador do Google Play — leitura da resposta e falhas de rede.

`respx` fixa o HTTP: nenhuma chave real, nenhuma rede. A geração da chave RSA é feita aqui
mesmo, para a asserção OAuth ser assinada de verdade e o teste não passar por um caminho falso.
"""

from __future__ import annotations

import json
from datetime import UTC, datetime
from typing import Any

import httpx
import jwt
import pytest
import respx
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa

from app.configuracoes import Configuracoes
from app.infra.play import (
    ESCOPO,
    URL_DO_PLAY,
    URL_DO_TOKEN,
    CompraInvalida,
    PlayIndisponivel,
    VerificadorDoGooglePlay,
    VerificadorIndisponivel,
    obter_verificador,
)

PACOTE = "br.com.medeve.app"
TOKEN = "token-de-compra-do-play"


def _chave() -> str:
    chave = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    return chave.private_bytes(
        encoding=serialization.Encoding.PEM,
        format=serialization.PrivateFormat.PKCS8,
        encryption_algorithm=serialization.NoEncryption(),
    ).decode()


@pytest.fixture(scope="module")
def conta_de_servico() -> str:
    return json.dumps(
        {"client_email": "medeve@exemplo.iam.gserviceaccount.com", "private_key": _chave()}
    )


@pytest.fixture
def configuracoes(conta_de_servico: str) -> Configuracoes:
    return Configuracoes(
        banco_url="postgresql+asyncpg://nao-usado/nao-usado",
        jwt_segredo="segredo-de-teste-que-nao-vai-para-lugar-nenhum",
        play_pacote=PACOTE,
        play_conta_de_servico=conta_de_servico,
    )


def _url_da_compra(token: str = TOKEN) -> str:
    return f"{URL_DO_PLAY}/{PACOTE}/purchases/subscriptionsv2/tokens/{token}"


def _oauth() -> respx.Route:
    return respx.post(URL_DO_TOKEN).mock(
        return_value=httpx.Response(200, json={"access_token": "acesso-de-teste"})
    )


def _assinatura(estado: str, expira: str = "2026-09-27T03:00:00Z") -> dict[str, Any]:
    return {
        "subscriptionState": estado,
        "lineItems": [{"productId": "pro_mensal", "expiryTime": expira}],
    }


async def test_assinatura_ativa_vira_data_de_expiracao(configuracoes: Configuracoes) -> None:
    """RN-141 — `pro_ate` é o fim do período pago, e vem do Google."""
    with respx.mock:
        oauth = _oauth()
        compra = respx.get(_url_da_compra()).mock(
            return_value=httpx.Response(200, json=_assinatura("SUBSCRIPTION_STATE_ACTIVE"))
        )
        resultado = await VerificadorDoGooglePlay(configuracoes).consultar(TOKEN)

    assert resultado.produto == "pro_mensal"
    assert resultado.expira_em == datetime(2026, 9, 27, 3, 0, tzinfo=UTC)
    assert resultado.em_carencia is False
    assert resultado.cancelada is False

    # A asserção OAuth é assinada com a chave da conta de serviço, no escopo do Play.
    corpo = dict(
        parte.split("=", 1)
        for parte in oauth.calls.last.request.read().decode().split("&")
    )
    conteudo = jwt.decode(
        httpx.QueryParams(oauth.calls.last.request.read().decode())["assertion"],
        options={"verify_signature": False},
        algorithms=["RS256"],
    )
    assert conteudo["scope"] == ESCOPO
    assert conteudo["aud"] == URL_DO_TOKEN
    assert corpo["grant_type"].startswith("urn%3Aietf")
    assert compra.calls.last.request.headers["Authorization"] == "Bearer acesso-de-teste"


async def test_carencia_e_reconhecida(configuracoes: Configuracoes) -> None:
    """RN-143 — a cobrança falhou, mas os benefícios seguem por até 7 dias."""
    with respx.mock:
        _oauth()
        respx.get(_url_da_compra()).mock(
            return_value=httpx.Response(
                200, json=_assinatura("SUBSCRIPTION_STATE_IN_GRACE_PERIOD")
            )
        )
        resultado = await VerificadorDoGooglePlay(configuracoes).consultar(TOKEN)

    assert resultado.em_carencia is True


async def test_cancelada_continua_valendo_ate_o_fim(configuracoes: Configuracoes) -> None:
    """RN-142 — cancelar no Play não corta o que já foi pago."""
    with respx.mock:
        _oauth()
        respx.get(_url_da_compra()).mock(
            return_value=httpx.Response(200, json=_assinatura("SUBSCRIPTION_STATE_CANCELED"))
        )
        resultado = await VerificadorDoGooglePlay(configuracoes).consultar(TOKEN)

    assert resultado.cancelada is True
    assert resultado.expira_em == datetime(2026, 9, 27, 3, 0, tzinfo=UTC)


@pytest.mark.parametrize(
    "estado",
    ["SUBSCRIPTION_STATE_EXPIRED", "SUBSCRIPTION_STATE_PENDING", ""],
)
async def test_estado_que_nao_vale_e_recusado(
    configuracoes: Configuracoes, estado: str
) -> None:
    with respx.mock:
        _oauth()
        respx.get(_url_da_compra()).mock(
            return_value=httpx.Response(200, json=_assinatura(estado))
        )
        with pytest.raises(CompraInvalida):
            await VerificadorDoGooglePlay(configuracoes).consultar(TOKEN)


@pytest.mark.parametrize(
    "corpo",
    [
        {"subscriptionState": "SUBSCRIPTION_STATE_ACTIVE"},
        {"subscriptionState": "SUBSCRIPTION_STATE_ACTIVE", "lineItems": [{}]},
        {
            "subscriptionState": "SUBSCRIPTION_STATE_ACTIVE",
            "lineItems": [{"expiryTime": "quinta que vem"}],
        },
    ],
)
async def test_resposta_incompleta_e_recusada(
    configuracoes: Configuracoes, corpo: dict[str, Any]
) -> None:
    """Uma resposta sem item, sem data ou com data ilegível não pode virar assinatura."""
    with respx.mock:
        _oauth()
        respx.get(_url_da_compra()).mock(return_value=httpx.Response(200, json=corpo))
        with pytest.raises(CompraInvalida):
            await VerificadorDoGooglePlay(configuracoes).consultar(TOKEN)


@pytest.mark.parametrize("codigo", [400, 404, 410])
async def test_token_recusado_pelo_google(configuracoes: Configuracoes, codigo: int) -> None:
    with respx.mock:
        _oauth()
        respx.get(_url_da_compra()).mock(return_value=httpx.Response(codigo))
        with pytest.raises(CompraInvalida):
            await VerificadorDoGooglePlay(configuracoes).consultar(TOKEN)


async def test_erro_do_google_vira_indisponibilidade(configuracoes: Configuracoes) -> None:
    """500 do Google não é compra inválida: ninguém perde o Pro por instabilidade alheia."""
    with respx.mock:
        _oauth()
        respx.get(_url_da_compra()).mock(return_value=httpx.Response(500))
        with pytest.raises(PlayIndisponivel):
            await VerificadorDoGooglePlay(configuracoes).consultar(TOKEN)


async def test_timeout_na_compra_vira_indisponibilidade(configuracoes: Configuracoes) -> None:
    with respx.mock:
        _oauth()
        respx.get(_url_da_compra()).mock(side_effect=httpx.ConnectTimeout("estourou"))
        with pytest.raises(PlayIndisponivel):
            await VerificadorDoGooglePlay(configuracoes).consultar(TOKEN)


async def test_falha_no_oauth_vira_indisponibilidade(configuracoes: Configuracoes) -> None:
    with respx.mock:
        respx.post(URL_DO_TOKEN).mock(return_value=httpx.Response(401))
        with pytest.raises(PlayIndisponivel):
            await VerificadorDoGooglePlay(configuracoes).consultar(TOKEN)


async def test_oauth_sem_token_vira_indisponibilidade(configuracoes: Configuracoes) -> None:
    with respx.mock:
        respx.post(URL_DO_TOKEN).mock(return_value=httpx.Response(200, json={}))
        with pytest.raises(PlayIndisponivel):
            await VerificadorDoGooglePlay(configuracoes).consultar(TOKEN)


async def test_sem_credencial_a_validacao_recusa(conta_de_servico: str) -> None:
    """O padrão seguro: sem credencial, ninguém vira Pro — nem por engano."""
    sem = Configuracoes(
        banco_url="postgresql+asyncpg://x/y",
        jwt_segredo="segredo-de-teste-que-nao-vai-para-lugar-nenhum",
    )
    verificador = obter_verificador(sem)
    assert isinstance(verificador, VerificadorIndisponivel)
    with pytest.raises(PlayIndisponivel):
        await verificador.consultar(TOKEN)

    com = Configuracoes(
        banco_url="postgresql+asyncpg://x/y",
        jwt_segredo="segredo-de-teste-que-nao-vai-para-lugar-nenhum",
        play_conta_de_servico=conta_de_servico,
    )
    assert isinstance(obter_verificador(com), VerificadorDoGooglePlay)
