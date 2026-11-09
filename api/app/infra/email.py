"""Envio de e-mail pelo Resend.

Feito com `httpx` direto, e não com o SDK, para que os testes possam fixar a resposta HTTP com
`respx` — inclusive as respostas de erro, que é o que a gente esquece de tratar.

Rede nunca é tocada em teste; a verificação com credencial real acontece no smoke de staging.
"""

from __future__ import annotations

import html
import logging
import re
from typing import Protocol

import httpx

from app.configuracoes import CONTATO, Configuracoes
from app.infra import modelo_de_codigo, modelo_de_convite
from app.infra.modelo_de_redefinicao import MODELO
from app.infra.tabelas import Empresa

URL_DO_RESEND = "https://api.resend.com/emails"

_log = logging.getLogger(__name__)


class FalhaAoEnviar(Exception):
    """O fornecedor recusou ou não respondeu.

    Tem tipo próprio porque quem chama precisa distinguir "o e-mail não saiu" de qualquer outro
    erro: em `11e` a resposta é 202 de todo jeito (RN-103), e deixar a falha subir transformaria
    o endpoint num oráculo — 500 só acontece quando a conta existe.
    """


def _rodape(empresa: Empresa | None) -> str:
    if empresa is None:
        return ""
    rodape = f"<br><br>{html.escape(empresa.razao_social)} · CNPJ {html.escape(empresa.cnpj)}"
    if empresa.endereco:
        rodape += f"<br>{html.escape(empresa.endereco)}"
    return rodape


def _preencher(modelo: str, campos: dict[str, str], empresa: Empresa | None) -> str:
    """A troca é numa passada só — um nome com `[[link]]` dentro não é preenchido de novo."""
    todos = {**campos, "contato": html.escape(CONTATO), "empresa": _rodape(empresa)}
    return re.sub(r"\[\[(\w+)\]\]", lambda achado: todos[achado[1]], modelo)


def montar_redefinicao(nome: str, email: str, link: str, empresa: Empresa | None) -> str:
    """O HTML do e-mail de `11e`.

    Nome e e-mail vêm de quem se cadastrou: escapados, ou um nome com `<a href>` virava link
    dentro de um e-mail que sai assinado pelo Me Deve.
    """
    campos = {"nome": html.escape(nome), "email": html.escape(email), "link": html.escape(link)}
    return _preencher(MODELO, campos, empresa)


def desarmar_nome(nome: str) -> str:
    """RN-189 — o nome de quem convidou é texto livre, e o e-mail vai para qualquer endereço.

    Escapado, numa linha só, e com um espaço de largura zero depois de ".", "@", ":" e "/": o
    cliente de e-mail não transforma "banco.com.br" ou "fulano@x.com" em link clicável dentro
    de uma mensagem assinada pelo Me Deve.
    """
    linha = " ".join(nome.split())
    return re.sub(r"([.@:/])", r"\1&#8203;", html.escape(linha))


def montar_convite(
    nome_quem_convidou: str, email: str, link: str, vale_ate: str, empresa: Empresa | None
) -> str:
    """O e-mail de convite (RN-186). Sem valor nem detalhe: pode chegar a um estranho."""
    campos = {
        "nome_quem_convidou": desarmar_nome(nome_quem_convidou),
        "email_convidado": html.escape(email),
        "link": html.escape(link),
        "data_validade": html.escape(vale_ate),
    }
    return _preencher(modelo_de_convite.MODELO, campos, empresa)


def montar_codigo(email: str, codigo: str, empresa: Empresa | None) -> str:
    """O e-mail com o código que prova o e-mail da conta (RN-190)."""
    campos = {"email": html.escape(email), "codigo": html.escape(codigo)}
    return _preencher(modelo_de_codigo.MODELO, campos, empresa)


class Correio(Protocol):
    """Fronteira de envio. O serviço depende disto, não do Resend."""

    async def enviar_link_de_redefinicao(
        self, email: str, link: str, *, nome: str, empresa: Empresa | None
    ) -> None:
        """Manda o e-mail de "esqueci minha senha" (`11e`)."""

    async def enviar_convite(
        self,
        email: str,
        link: str,
        *,
        nome_quem_convidou: str,
        vale_ate: str,
        empresa: Empresa | None,
    ) -> None:
        """Manda o convite para acompanhar (RN-186)."""

    async def enviar_codigo(self, email: str, codigo: str, *, empresa: Empresa | None) -> None:
        """Manda o código que prova o e-mail (RN-190)."""


class CorreioDoResend:
    def __init__(self, configuracoes: Configuracoes) -> None:
        self._configuracoes = configuracoes

    async def enviar_link_de_redefinicao(
        self, email: str, link: str, *, nome: str, empresa: Empresa | None
    ) -> None:
        await self._enviar(
            email, "Criar uma nova senha no Me Deve", montar_redefinicao(nome, email, link, empresa)
        )

    async def enviar_convite(
        self,
        email: str,
        link: str,
        *,
        nome_quem_convidou: str,
        vale_ate: str,
        empresa: Empresa | None,
    ) -> None:
        # O assunto não leva o nome de quem convidou: é texto livre (RN-189).
        await self._enviar(
            email,
            "Você recebeu um convite no Me Deve",
            montar_convite(nome_quem_convidou, email, link, vale_ate, empresa),
        )

    async def enviar_codigo(self, email: str, codigo: str, *, empresa: Empresa | None) -> None:
        await self._enviar(
            email, f"Seu código do Me Deve: {codigo}", montar_codigo(email, codigo, empresa)
        )

    async def _enviar(self, email: str, assunto: str, conteudo: str) -> None:
        corpo = {
            "from": self._configuracoes.resend_remetente,
            "to": [email],
            "subject": assunto,
            "html": conteudo,
        }
        cabecalhos = {"Authorization": f"Bearer {self._configuracoes.resend_api_key}"}
        try:
            async with httpx.AsyncClient(timeout=10.0) as cliente:
                resposta = await cliente.post(URL_DO_RESEND, json=corpo, headers=cabecalhos)
                resposta.raise_for_status()
        except httpx.HTTPError as erro:
            raise FalhaAoEnviar(str(erro)) from erro


class CorreioSilencioso:
    """Usado quando não há chave configurada e nos testes que não olham para o e-mail."""

    def __init__(self) -> None:
        self.enviados: list[tuple[str, str]] = []
        self.convites: list[tuple[str, str]] = []
        self.codigos: list[tuple[str, str]] = []

    async def enviar_link_de_redefinicao(
        self, email: str, link: str, *, nome: str, empresa: Empresa | None
    ) -> None:
        self.enviados.append((email, link))

    async def enviar_convite(
        self,
        email: str,
        link: str,
        *,
        nome_quem_convidou: str,
        vale_ate: str,
        empresa: Empresa | None,
    ) -> None:
        self.convites.append((email, link))

    async def enviar_codigo(self, email: str, codigo: str, *, empresa: Empresa | None) -> None:
        self.codigos.append((email, codigo))


def obter_correio(configuracoes: Configuracoes) -> Correio:
    """Escolhe o correio pela configuração — e avisa quando cai no silencioso.

    Sem chave, "esqueci minha senha" continua respondendo 202 e ninguém recebe e-mail nenhum
    (RN-103). Em desenvolvimento é o que se quer; em produção é uma falha silenciosa, e o aviso
    no log é o único jeito de ela aparecer antes de um usuário reclamar.
    """
    if not configuracoes.resend_api_key:
        _log.warning(
            "sem RESEND_API_KEY: o link de 'esqueci minha senha' não vai sair de lugar nenhum"
        )
        return CorreioSilencioso()
    return CorreioDoResend(configuracoes)
