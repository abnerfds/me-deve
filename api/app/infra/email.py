"""Envio de e-mail pelo Resend.

Feito com `httpx` direto, e não com o SDK, para que os testes possam fixar a resposta HTTP com
`respx` — inclusive as respostas de erro, que é o que a gente esquece de tratar.

Rede nunca é tocada em teste; a verificação com credencial real acontece no smoke de staging.
"""

from __future__ import annotations

from typing import Protocol

import httpx

from app.configuracoes import Configuracoes

URL_DO_RESEND = "https://api.resend.com/emails"


class Correio(Protocol):
    """Fronteira de envio. O serviço depende disto, não do Resend."""

    async def enviar_link_de_redefinicao(self, email: str, link: str) -> None:
        """Manda o e-mail de "esqueci minha senha" (`11e`)."""


class CorreioDoResend:
    def __init__(self, configuracoes: Configuracoes) -> None:
        self._configuracoes = configuracoes

    async def enviar_link_de_redefinicao(self, email: str, link: str) -> None:
        corpo = {
            "from": self._configuracoes.resend_remetente,
            "to": [email],
            "subject": "Criar uma nova senha no Me Deve",
            "html": (
                "<p>Oi! Recebemos um pedido para criar uma nova senha no Me Deve.</p>"
                f'<p><a href="{link}">Criar nova senha</a></p>'
                "<p>O link vale por 1 hora. Se não foi você, é só ignorar — "
                "sua senha atual continua valendo.</p>"
            ),
        }
        cabecalhos = {"Authorization": f"Bearer {self._configuracoes.resend_api_key}"}
        async with httpx.AsyncClient(timeout=10.0) as cliente:
            resposta = await cliente.post(URL_DO_RESEND, json=corpo, headers=cabecalhos)
            resposta.raise_for_status()


class CorreioSilencioso:
    """Usado quando não há chave configurada e nos testes que não olham para o e-mail."""

    def __init__(self) -> None:
        self.enviados: list[tuple[str, str]] = []

    async def enviar_link_de_redefinicao(self, email: str, link: str) -> None:
        self.enviados.append((email, link))


def obter_correio(configuracoes: Configuracoes) -> Correio:
    if not configuracoes.resend_api_key:
        return CorreioSilencioso()
    return CorreioDoResend(configuracoes)
