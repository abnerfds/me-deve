"""Montagem da aplicação FastAPI.

Os erros do domínio viram respostas HTTP num lugar só. O formato é sempre o mesmo — `mensagem`,
`campo`, `regra` — porque o app desenha a mensagem embaixo do campo indicado (`11b`).
"""

from __future__ import annotations

from typing import Any

from fastapi import FastAPI, Request, status
from fastapi.responses import JSONResponse

from app.dominio.erros import ErroDeRegra, ForaDoPrazo, NaoEncontrado, PrecisaSerPro
from app.rotas import autenticacao, devedores

#: Regras cuja violação é conflito de estado, não entrada inválida.
_CONFLITOS = {"RN-001"}

#: Regras que representam credencial inválida.
_NAO_AUTORIZADO = {"RN-101", "RN-104", "RN-105"}


def _corpo(mensagem: str, campo: str | None = None, regra: str | None = None) -> dict[str, Any]:
    return {"mensagem": mensagem, "campo": campo, "regra": regra}


def criar_app() -> FastAPI:
    app = FastAPI(
        title="Me Deve",
        version="1.0.0",
        summary="Controle de dívidas a receber",
        description=(
            "API do app Me Deve. Dinheiro trafega sempre em **centavos inteiros** "
            "(RN-020); os campos `*_formatado` vêm prontos para a tela."
        ),
    )

    @app.exception_handler(ErroDeRegra)
    async def _regra(_: Request, erro: ErroDeRegra) -> JSONResponse:
        if erro.regra in _CONFLITOS:
            codigo = status.HTTP_409_CONFLICT
        elif erro.regra in _NAO_AUTORIZADO:
            codigo = status.HTTP_401_UNAUTHORIZED
        else:
            codigo = status.HTTP_422_UNPROCESSABLE_CONTENT
        return JSONResponse(
            status_code=codigo, content=_corpo(erro.mensagem, erro.campo, erro.regra)
        )

    @app.exception_handler(NaoEncontrado)
    async def _ausente(_: Request, __: NaoEncontrado) -> JSONResponse:
        # RN-091 — 404, nunca 403: 403 confirmaria que o recurso existe.
        return JSONResponse(
            status_code=status.HTTP_404_NOT_FOUND,
            content=_corpo("Não encontramos isso por aqui.", regra="RN-091"),
        )

    @app.exception_handler(ForaDoPrazo)
    async def _tarde(_: Request, __: ForaDoPrazo) -> JSONResponse:
        return JSONResponse(
            status_code=status.HTTP_410_GONE,
            content=_corpo("O prazo para desfazer já passou.", regra="RN-121"),
        )

    @app.exception_handler(PrecisaSerPro)
    async def _pro(_: Request, __: PrecisaSerPro) -> JSONResponse:
        return JSONResponse(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            content=_corpo("Isso faz parte do Me Deve Pro.", regra="RN-145"),
        )

    @app.get("/saude", tags=["operação"])
    async def saude() -> dict[str, str]:
        """Usado pelo health check do deploy e pelo smoke test."""
        return {"status": "ok"}

    app.include_router(autenticacao.rotas)
    app.include_router(devedores.rotas)
    return app


app = criar_app()
