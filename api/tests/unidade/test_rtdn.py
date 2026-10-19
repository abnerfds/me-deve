"""Os avisos do Play (RTDN): quem pode avisar, e o que o aviso diz.

As chaves são geradas aqui e servidas com `respx` no endereço das chaves públicas do Google:
o token é assinado de verdade, e a conferência roda o caminho inteiro, sem rede.
"""

from __future__ import annotations

import base64
import json
import time
from collections.abc import Iterator
from typing import Any

import httpx
import jwt
import pytest
import respx
from cryptography.hazmat.primitives.asymmetric import rsa

from app.configuracoes import Configuracoes
from app.infra.play import PlayIndisponivel
from app.infra.rtdn import (
    URL_DAS_CHAVES,
    Aviso,
    ConferenteDoGoogle,
    EmpurraoRecusado,
    ler_aviso,
)

AUDIENCIA = "https://medeve.atoslogos.com/play/notificacoes"
CONTA = "pubsub@medeve.iam.gserviceaccount.com"
PACOTE = "br.com.medeve.app"

_CHAVE = rsa.generate_private_key(public_exponent=65537, key_size=2048)
_OUTRA = rsa.generate_private_key(public_exponent=65537, key_size=2048)


def _jwks() -> dict[str, Any]:
    publica = json.loads(jwt.algorithms.RSAAlgorithm.to_jwk(_CHAVE.public_key()))
    return {"keys": [publica | {"kid": "chave-1", "alg": "RS256", "use": "sig"}]}


def _token(chave: rsa.RSAPrivateKey = _CHAVE, kid: str = "chave-1", **mudancas: Any) -> str:
    dados = {
        "iss": "https://accounts.google.com",
        "aud": AUDIENCIA,
        "email": CONTA,
        "email_verified": True,
        "iat": int(time.time()),
        "exp": int(time.time()) + 600,
    } | mudancas
    return jwt.encode(dados, chave, algorithm="RS256", headers={"kid": kid})


@pytest.fixture(autouse=True)
def _sem_chaves_guardadas() -> Iterator[None]:
    """O cache das chaves, a falha guardada e a trava são do processo: cada teste começa limpo.

    A trava também, porque ela fica presa ao event loop em que nasceu.
    """
    ConferenteDoGoogle._chaves = None
    ConferenteDoGoogle._falhou_ate = 0.0
    ConferenteDoGoogle._busca = None
    yield
    ConferenteDoGoogle._chaves = None
    ConferenteDoGoogle._falhou_ate = 0.0
    ConferenteDoGoogle._busca = None


@pytest.fixture
def conferente() -> ConferenteDoGoogle:
    return ConferenteDoGoogle(
        Configuracoes(
            banco_url="postgresql+asyncpg://x/y",
            jwt_segredo="x" * 32,
            rtdn_audiencia=AUDIENCIA,
            rtdn_conta=CONTA,
        )
    )


async def test_o_token_do_pubsub_passa_e_as_chaves_ficam_guardadas(
    conferente: ConferenteDoGoogle,
) -> None:
    with respx.mock:
        chaves = respx.get(URL_DAS_CHAVES).mock(return_value=httpx.Response(200, json=_jwks()))
        await conferente.conferir(f"Bearer {_token()}")
        await conferente.conferir(f"Bearer {_token()}")

    # Uma ida às chaves para dois avisos: elas giram devagar.
    assert chaves.call_count == 1


@pytest.mark.parametrize(
    "autorizacao",
    [
        None,
        "Basic abc",
        "Bearer isto-nao-e-jwt",
        f"Bearer {_token(aud='https://outro.app/x')}",
        f"Bearer {_token(iss='https://impostor.example')}",
        f"Bearer {_token(email='outra@exemplo.iam.gserviceaccount.com')}",
        f"Bearer {_token(email_verified=False)}",
        f"Bearer {_token(exp=int(time.time()) - 60)}",
        f"Bearer {_token(chave=_OUTRA)}",
        f"Bearer {_token(kid='chave-que-ninguem-publicou')}",
    ],
    ids=[
        "sem-token",
        "outro-esquema",
        "ilegivel",
        "outra-audiencia",
        "outro-emissor",
        "outra-conta",
        "email-nao-verificado",
        "vencido",
        "assinado-por-outra-chave",
        "chave-desconhecida",
    ],
)
async def test_quem_nao_e_o_pubsub_configurado_e_recusado(
    conferente: ConferenteDoGoogle, autorizacao: str | None
) -> None:
    with respx.mock:
        respx.get(URL_DAS_CHAVES).mock(return_value=httpx.Response(200, json=_jwks()))
        with pytest.raises(EmpurraoRecusado):
            await conferente.conferir(autorizacao)


async def test_o_relogio_da_vm_atrasado_nao_recusa_token_novo(
    conferente: ConferenteDoGoogle,
) -> None:
    """Emitido "30 s no futuro" para uma VM atrasada: passa. Dois minutos, não."""
    with respx.mock:
        respx.get(URL_DAS_CHAVES).mock(return_value=httpx.Response(200, json=_jwks()))
        await conferente.conferir(f"Bearer {_token(iat=int(time.time()) + 30)}")
        with pytest.raises(EmpurraoRecusado):
            await conferente.conferir(f"Bearer {_token(iat=int(time.time()) + 120)}")


async def test_com_o_google_fora_a_rota_nao_vira_amplificador(
    conferente: ConferenteDoGoogle,
) -> None:
    """Depois de uma falha, as chaves não são buscadas de novo por 30 s — nem por pedido anônimo."""
    with respx.mock:
        chaves = respx.get(URL_DAS_CHAVES).mock(return_value=httpx.Response(500))
        for _ in range(3):
            with pytest.raises(PlayIndisponivel):
                await conferente.conferir(f"Bearer {_token()}")

    assert chaves.call_count == 1


async def test_sem_configuracao_nada_passa() -> None:
    """Vazio, nenhum token vale — nem um assinado de verdade pelo Google para outra coisa."""
    sem = ConferenteDoGoogle(
        Configuracoes(banco_url="postgresql+asyncpg://x/y", jwt_segredo="x" * 32)
    )
    with pytest.raises(EmpurraoRecusado):
        await sem.conferir(f"Bearer {_token()}")


@pytest.mark.parametrize(
    "resposta",
    [httpx.Response(500), httpx.Response(200, text="não é json")],
    ids=["fora-do-ar", "resposta-estranha"],
)
async def test_sem_as_chaves_do_google_o_aviso_volta_depois(
    conferente: ConferenteDoGoogle, resposta: httpx.Response
) -> None:
    """503, e não 401: o Pub/Sub reenvia, e o aviso não se perde."""
    with respx.mock:
        respx.get(URL_DAS_CHAVES).mock(return_value=resposta)
        with pytest.raises(PlayIndisponivel):
            await conferente.conferir(f"Bearer {_token()}")


def _envelope(dados: Any) -> dict[str, Any]:
    return {"message": {"data": base64.b64encode(json.dumps(dados).encode()).decode()}}


@pytest.mark.parametrize(
    ("dados", "esperado"),
    [
        (
            {
                "packageName": PACOTE,
                "subscriptionNotification": {"notificationType": 2, "purchaseToken": "t"},
            },
            Aviso(token="t", revogado=False),
        ),
        (
            {
                "packageName": PACOTE,
                "subscriptionNotification": {"notificationType": 12, "purchaseToken": "t"},
            },
            Aviso(token="t", revogado=True),
        ),
        (
            {
                "packageName": PACOTE,
                "voidedPurchaseNotification": {"productType": 1, "purchaseToken": "t"},
            },
            # Anulação é por ordem — pode ser uma cobrança antiga: só reconfere.
            Aviso(token="t", revogado=False),
        ),
        (
            {
                "packageName": PACOTE,
                "voidedPurchaseNotification": {"productType": 2, "purchaseToken": "t"},
            },
            None,
        ),
        ({"packageName": PACOTE, "testNotification": {"version": "1.0"}}, None),
        ({"packageName": "outro.app", "subscriptionNotification": {"purchaseToken": "t"}}, None),
        ({"packageName": PACOTE, "subscriptionNotification": {"notificationType": 2}}, None),
        ([1, 2, 3], None),
    ],
    ids=[
        "renovou",
        "revogada",
        "reembolso-de-assinatura",
        "reembolso-de-compra-avulsa",
        "teste-do-console",
        "outro-app",
        "sem-token",
        "nao-e-objeto",
    ],
)
def test_o_que_o_aviso_diz(dados: Any, esperado: Aviso | None) -> None:
    assert ler_aviso(_envelope(dados), PACOTE) == esperado


@pytest.mark.parametrize(
    "corpo",
    [None, {}, {"message": {}}, {"message": {"data": "%%% não é base64 %%%"}}],
    ids=["nada", "vazio", "sem-data", "base64-invalido"],
)
def test_envelope_malformado_e_ignorado(corpo: Any) -> None:
    """Nulo, e não erro: reenviado, ele nunca daria certo."""
    assert ler_aviso(corpo, PACOTE) is None
