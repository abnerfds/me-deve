"""Validação da compra no Google Play (RN-140).

Quem decide se alguém é Pro é o servidor, nunca o app: o cliente manda o token de compra e a
resposta vem do Google. Feito com `httpx` direto — como o Resend — para o teste fixar a resposta
com `respx` e nunca tocar a rede.
"""

from __future__ import annotations

import logging
import time
from dataclasses import dataclass
from datetime import datetime
from typing import Any, Protocol
from urllib.parse import quote

import httpx
import jwt

from app.configuracoes import Configuracoes

_log = logging.getLogger(__name__)

URL_DO_TOKEN = "https://oauth2.googleapis.com/token"
#: O que a coluna `assinaturas.produto` guarda.
TAMANHO_MAXIMO_PRODUTO = 80

URL_DO_PLAY = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications"
ESCOPO = "https://www.googleapis.com/auth/androidpublisher"

#: Estados de `subscriptionsv2` que valem como assinatura viva.
_ATIVOS = {
    "SUBSCRIPTION_STATE_ACTIVE",
    "SUBSCRIPTION_STATE_IN_GRACE_PERIOD",
    "SUBSCRIPTION_STATE_CANCELED",
}

#: A cobrança falhou e o Google está tentando de novo (RN-143).
_CARENCIA = "SUBSCRIPTION_STATE_IN_GRACE_PERIOD"


@dataclass(frozen=True, slots=True)
class CompraDoPlay:
    """O que o Google respondeu sobre uma compra."""

    produto: str
    expira_em: datetime

    #: RN-143 — benefícios seguem, com a faixa âmbar de `12b`.
    em_carencia: bool

    #: RN-142 — cancelada continua valendo até o fim do período já pago.
    cancelada: bool
    #: A conta do Me Deve que abriu a compra (`obfuscatedExternalAccountId`). O app a manda ao
    #: abrir a folha; sem ela, uma compra aprovada com outra pessoa logada no aparelho ia para
    #: quem estivesse dentro, e não para quem pagou.
    conta: str | None = None


def rotulo_do_token(token_de_compra: str) -> str:
    """O que do token vai para o log: o começo, que basta para achar a linha.

    O token inteiro, depois da exclusão da conta, valeria Pro para quem lesse o log — a ligação
    com o dono antigo foi apagada junto, e RN-140 não teria mais quem recusar.
    """
    return f"{token_de_compra[:12]}…"


class CompraInvalida(Exception):
    """Token que o Google não reconhece, ou assinatura que não vale agora."""


class CompraEncerrada(CompraInvalida):
    """A assinatura acabou de vez: expirou, e o Google não vai mais renová-la.

    Separada das outras recusas porque é a única definitiva. Suspensa por falta de pagamento
    (`ON_HOLD`), pausada ou pendente ainda podem voltar — e o servidor continua conferindo.
    """


class PlayIndisponivel(Exception):
    """O Google não respondeu. Não é culpa de quem comprou: nada é revogado por isso."""


class VerificadorDePlay(Protocol):
    """Fronteira da loja. O serviço depende disto, não do Google."""

    async def consultar(self, token_de_compra: str) -> CompraDoPlay:
        """Devolve o estado da compra, ou levanta `CompraInvalida`/`PlayIndisponivel`."""

    async def cancelar(self, produto: str, token_de_compra: str) -> None:
        """Desliga a renovação; o período pago segue (RN-142). 400 e 404 são `CompraInvalida`."""


class VerificadorDoGooglePlay:
    def __init__(self, configuracoes: Configuracoes) -> None:
        self._configuracoes = configuracoes

    async def consultar(self, token_de_compra: str) -> CompraDoPlay:
        async with httpx.AsyncClient(timeout=15.0) as cliente:
            acesso = await self._token_de_acesso(cliente)
            # `quote` com `safe=""` fecha a segunda porta: o esquema já recusa o que não é
            # base64url, e aqui nem um `/` que passasse por outro caminho vira outro endpoint.
            url = (
                f"{URL_DO_PLAY}/{self._configuracoes.play_pacote}"
                f"/purchases/subscriptionsv2/tokens/{quote(token_de_compra, safe='')}"
            )
            try:
                resposta = await cliente.get(url, headers={"Authorization": f"Bearer {acesso}"})
            except httpx.HTTPError as erro:
                raise PlayIndisponivel(str(erro)) from erro

            # Só o 410 é definitivo: "a compra não está mais disponível". 404 é quase sempre o
            # pacote que o Google não acha — configuração errada, que marcar como encerrada
            # tornaria permanente para cada assinante que abrisse o app.
            if resposta.status_code == 410:
                raise CompraEncerrada("o Google não guarda mais essa compra (410)")
            if resposta.status_code in (400, 404):
                raise CompraInvalida(f"o Google recusou o token ({resposta.status_code})")
            if resposta.status_code != 200:
                raise PlayIndisponivel(f"o Google respondeu {resposta.status_code}")

        return _ler(resposta.json())

    async def cancelar(self, produto: str, token_de_compra: str) -> None:
        """RN-093 — quem exclui a conta não pode continuar sendo cobrado por ela.

        É a API v1 (`purchases.subscriptions.cancel`): desliga a renovação e deixa o período já
        pago correr, que é o que a pessoa teria feito sozinha no Play.
        """
        async with httpx.AsyncClient(timeout=15.0) as cliente:
            acesso = await self._token_de_acesso(cliente)
            url = (
                f"{URL_DO_PLAY}/{self._configuracoes.play_pacote}"
                f"/purchases/subscriptions/{quote(produto, safe='')}"
                f"/tokens/{quote(token_de_compra, safe='')}:cancel"
            )
            try:
                resposta = await cliente.post(url, headers={"Authorization": f"Bearer {acesso}"})
            except httpx.HTTPError as erro:
                raise PlayIndisponivel(str(erro)) from erro

        # 410: o Google não guarda mais a compra — não há renovação para impedir.
        if resposta.status_code == 410:
            _log.warning(
                "cancelamento de %s/%s: compra que o Google já esqueceu",
                produto,
                rotulo_do_token(token_de_compra),
            )
            return
        # 400 e 404 podem ser compra já cancelada ou expirada — ou configuração errada (pacote,
        # produto). Quem decide é o serviço, perguntando ao Google como a compra está: calar aqui
        # apagaria a conta com a cobrança de pé, sem rastro para cancelar à mão.
        if resposta.status_code in (400, 404):
            raise CompraInvalida(
                f"o Google recusou o cancelamento ({resposta.status_code}): {resposta.text[:200]}"
            )
        if resposta.status_code not in (200, 204):
            raise PlayIndisponivel(f"o Google respondeu {resposta.status_code}")

    async def _token_de_acesso(self, cliente: httpx.AsyncClient) -> str:
        """OAuth de conta de serviço: uma asserção assinada trocada por um token de acesso."""
        agora = int(time.time())
        conta = self._configuracoes.conta_de_servico_do_play
        asercao = jwt.encode(
            {
                "iss": conta["client_email"],
                "scope": ESCOPO,
                "aud": URL_DO_TOKEN,
                "iat": agora,
                "exp": agora + 3600,
            },
            conta["private_key"],
            algorithm="RS256",
        )
        try:
            resposta = await cliente.post(
                URL_DO_TOKEN,
                data={
                    "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
                    "assertion": asercao,
                },
            )
            resposta.raise_for_status()
        except httpx.HTTPError as erro:
            raise PlayIndisponivel(str(erro)) from erro

        acesso = resposta.json().get("access_token")
        if not acesso:
            raise PlayIndisponivel("resposta de OAuth sem token de acesso")
        return str(acesso)


def _ler(dados: dict[str, Any]) -> CompraDoPlay:
    estado = str(dados.get("subscriptionState", ""))
    if estado == "SUBSCRIPTION_STATE_EXPIRED":
        raise CompraEncerrada("assinatura expirada")
    if estado not in _ATIVOS:
        raise CompraInvalida(f"assinatura em estado {estado or 'desconhecido'}")

    linhas = dados.get("lineItems") or []
    if not linhas:
        raise CompraInvalida("resposta sem item de assinatura")

    item = linhas[-1]
    expira = item.get("expiryTime")
    if not expira:
        raise CompraInvalida("resposta sem data de expiração")

    try:
        expira_em = datetime.fromisoformat(str(expira).replace("Z", "+00:00"))
    except ValueError as erro:
        raise CompraInvalida("data de expiração ilegível") from erro
    # Sem fuso, a data passa pelo `fromisoformat` e só explode lá adiante, no `max()` contra o
    # `pro_ate` que já existe: "can't compare offset-naive and offset-aware datetimes", 500 em
    # quem acabou de pagar. O que vem do Google é conferido aqui como qualquer entrada externa.
    if expira_em.tzinfo is None:
        raise CompraInvalida("data de expiração sem fuso")

    # O `productId` vem do Google e vai para uma coluna de 80. O produto que o **cliente** manda
    # já tinha limite; este, o menos suspeito dos dois, não tinha — e um valor comprido virava
    # 500 no `INSERT`.
    produto = str(item.get("productId", ""))
    if len(produto) > TAMANHO_MAXIMO_PRODUTO:
        raise CompraInvalida("identificador de produto acima do tamanho previsto")

    identificadores = dados.get("externalAccountIdentifiers") or {}
    conta = identificadores.get("obfuscatedExternalAccountId")
    return CompraDoPlay(
        produto=produto,
        expira_em=expira_em,
        em_carencia=estado == _CARENCIA,
        cancelada=estado == "SUBSCRIPTION_STATE_CANCELED",
        conta=str(conta) if conta else None,
    )


class VerificadorIndisponivel:
    """Usado quando não há credencial configurada.

    Recusar é o único padrão seguro: um verificador que dissesse "sim" sem falar com o Google
    daria Pro de graça a quem mandasse qualquer texto no lugar do token.
    """

    async def consultar(self, token_de_compra: str) -> CompraDoPlay:
        raise PlayIndisponivel("nenhuma credencial do Google Play configurada")

    async def cancelar(self, produto: str, token_de_compra: str) -> None:
        raise PlayIndisponivel("nenhuma credencial do Google Play configurada")


def obter_verificador(configuracoes: Configuracoes) -> VerificadorDePlay:
    if not configuracoes.play_conta_de_servico:
        return VerificadorIndisponivel()
    return VerificadorDoGooglePlay(configuracoes)
