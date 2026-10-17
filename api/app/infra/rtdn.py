"""Avisos em tempo real do Google Play (RTDN): reembolso, revogação e renovação, na hora.

Sem eles, o servidor só sabia de uma assinatura quando o período vencia (a reconferência de
`servicos/assinatura.py`): um reembolso mantinha o Pro até o fim do mês pago. O Play publica cada
mudança num tópico do Pub/Sub, e o Pub/Sub a entrega aqui por *push*.

Quem chama a rota é o Google, e a prova disso é um token OIDC no `Authorization`, assinado com
as chaves públicas do Google, para a audiência e a conta de serviço configuradas na assinatura
do Pub/Sub. Não há segredo na URL: ela vai para o log do Caddy.
"""

from __future__ import annotations

import asyncio
import base64
import binascii
import json
import logging
import time
from dataclasses import dataclass
from typing import Any, ClassVar, Protocol

import httpx
import jwt

from app.configuracoes import Configuracoes
from app.infra.play import PlayIndisponivel

_log = logging.getLogger(__name__)

URL_DAS_CHAVES = "https://www.googleapis.com/oauth2/v3/certs"
EMISSORES = ("https://accounts.google.com", "accounts.google.com")

#: `SUBSCRIPTION_REVOKED`: reembolsada e cortada antes do fim do período.
REVOGADA = 12
#: `voidedPurchaseNotification.productType` de assinatura.
ASSINATURA = 1


@dataclass(frozen=True, slots=True)
class Aviso:
    """O que o Play disse sobre uma compra."""

    token: str
    #: Reembolso com corte de acesso: o Pro acaba agora, e não no fim do período.
    revogado: bool


class EmpurraoRecusado(Exception):
    """O pedido não veio do Pub/Sub configurado — ou o RTDN não está configurado."""


class ConferenteDeEmpurrao(Protocol):
    async def conferir(self, autorizacao: str | None) -> None:
        """Levanta `EmpurraoRecusado` (401) ou `PlayIndisponivel` (503, o Pub/Sub tenta de novo)."""


class ConferenteDoGoogle:
    """Confere o token OIDC que o Pub/Sub manda no push."""

    #: As chaves públicas do Google, guardadas por uma hora: elas giram devagar, e buscá-las a
    #: cada aviso seria uma ida à rede por pedido.
    _chaves: ClassVar[tuple[float, jwt.PyJWKSet] | None] = None
    _VALIDADE: ClassVar[float] = 3600.0
    #: Até quando uma falha ao buscar as chaves vale como resposta: com o Google fora, cada
    #: pedido anônimo nesta rota seria uma ida de até 10 s a ele.
    _falhou_ate: ClassVar[float] = 0.0
    _ESPERA_DEPOIS_DE_FALHAR: ClassVar[float] = 30.0
    _busca: ClassVar[asyncio.Lock | None] = None

    def __init__(self, configuracoes: Configuracoes) -> None:
        self._configuracoes = configuracoes

    async def conferir(self, autorizacao: str | None) -> None:
        audiencia = self._configuracoes.rtdn_audiencia
        conta = self._configuracoes.rtdn_conta
        if not audiencia or not conta:
            raise EmpurraoRecusado("RTDN não configurado")
        if not autorizacao or not autorizacao.lower().startswith("bearer "):
            raise EmpurraoRecusado("sem token")
        token = autorizacao[7:].strip()

        try:
            chave_id = jwt.get_unverified_header(token).get("kid")
        except jwt.PyJWTError as erro:
            raise EmpurraoRecusado("token ilegível") from erro
        chaves = await self._conjunto()
        try:
            chave = chaves[str(chave_id)]
        except KeyError as erro:
            raise EmpurraoRecusado("chave desconhecida") from erro

        try:
            dados = jwt.decode(
                token,
                chave.key,
                algorithms=["RS256"],
                audience=audiencia,
                issuer=EMISSORES,
                # O relógio da VM atrasado não pode recusar um token que acabou de ser emitido.
                leeway=60,
            )
        except jwt.PyJWTError as erro:
            raise EmpurraoRecusado(str(erro)) from erro
        if dados.get("email") != conta or dados.get("email_verified") is not True:
            raise EmpurraoRecusado("conta de serviço diferente da configurada")

    async def _conjunto(self) -> jwt.PyJWKSet:
        if ConferenteDoGoogle._busca is None:
            ConferenteDoGoogle._busca = asyncio.Lock()
        # Uma busca por vez: os pedidos que chegam juntos esperam a mesma resposta.
        async with ConferenteDoGoogle._busca:
            guardadas = ConferenteDoGoogle._chaves
            if guardadas is not None and time.monotonic() < guardadas[0]:
                return guardadas[1]
            if time.monotonic() < ConferenteDoGoogle._falhou_ate:
                raise PlayIndisponivel("chaves do Google: falha recente")
            try:
                async with httpx.AsyncClient(timeout=10.0) as cliente:
                    resposta = await cliente.get(URL_DAS_CHAVES)
                    resposta.raise_for_status()
                conjunto = jwt.PyJWKSet.from_dict(resposta.json())
            except (httpx.HTTPError, ValueError, jwt.PyJWTError) as erro:
                ConferenteDoGoogle._falhou_ate = time.monotonic() + self._ESPERA_DEPOIS_DE_FALHAR
                raise PlayIndisponivel(f"chaves do Google: {erro}") from erro
            ConferenteDoGoogle._chaves = (time.monotonic() + self._VALIDADE, conjunto)
            return conjunto


def ler_aviso(corpo: Any, pacote: str) -> Aviso | None:
    """O aviso dentro do envelope do Pub/Sub, ou nulo se não há o que fazer com ele.

    Nulo também para o que não se entende: o Pub/Sub reenvia tudo que não recebe 2xx, e uma
    mensagem malformada seria reenviada para sempre. Ela fica no log.
    """
    try:
        dados = json.loads(base64.b64decode(corpo["message"]["data"]))
    except (KeyError, TypeError, ValueError, binascii.Error):
        _log.warning("aviso do Play ilegível")
        return None
    if not isinstance(dados, dict) or dados.get("packageName") != pacote:
        return None

    assinatura = dados.get("subscriptionNotification")
    if isinstance(assinatura, dict) and assinatura.get("purchaseToken"):
        return Aviso(
            token=str(assinatura["purchaseToken"]),
            revogado=assinatura.get("notificationType") == REVOGADA,
        )
    anulada = dados.get("voidedPurchaseNotification")
    if (
        isinstance(anulada, dict)
        and anulada.get("productType") == ASSINATURA
        and anulada.get("purchaseToken")
    ):
        # Anulação é por **ordem** (cada renovação tem a sua), e inclui a contestação no banco de
        # uma cobrança antiga: cortar o Pro aqui tiraria um mês já pago. Ela só faz reconferir;
        # o corte de acesso de verdade chega como `SUBSCRIPTION_REVOKED`.
        return Aviso(token=str(anulada["purchaseToken"]), revogado=False)
    # `testNotification`, compra avulsa: nada a fazer.
    return None
