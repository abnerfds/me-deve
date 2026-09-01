"""Montagem da aplicação FastAPI.

Os erros do domínio viram respostas HTTP num lugar só. O formato é sempre o mesmo — `mensagem`,
`campo`, `regra` — porque o app desenha a mensagem embaixo do campo indicado (`11b`).
"""

from __future__ import annotations

import time
from collections.abc import AsyncIterator, Awaitable, Callable
from contextlib import asynccontextmanager
from typing import Any

from fastapi import FastAPI, Request, Response, status
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from fastapi.routing import APIRoute

from app.configuracoes import obter_configuracoes
from app.dominio.erros import (
    ErroDeRegra,
    ForaDoPrazo,
    NaoEncontrado,
    PrecisaSerPro,
    ServicoIndisponivel,
)
from app.esquemas.erros import ErroDaApi
from app.infra.limite import Limitador, Teto
from app.infra.observabilidade import registrar
from app.rotas import autenticacao, devedores, pagina, paginas, teo

#: RN-165 — quanta tentativa cabe em cada porta de entrada, por origem.
#:
#: O login é o alvo de força bruta; "esqueci minha senha" é o de enxurrada de e-mail (e de
#: enumeração, se alguém cronometrar as respostas). Os tetos são folgados para o uso normal —
#: quem erra a senha cinco vezes seguidas ainda tem cinco chances no mesmo minuto.
_TETOS = {
    "/auth/login": Teto(tentativas=10, janela_em_segundos=60),
    "/auth/esqueci-senha": Teto(tentativas=5, janela_em_segundos=300),
    "/auth/redefinir": Teto(tentativas=10, janela_em_segundos=300),
}

#: Regras cuja violação é conflito de estado, não entrada inválida.
_CONFLITOS = {"RN-001"}

#: Regras que representam credencial inválida.
_NAO_AUTORIZADO = {"RN-101", "RN-104", "RN-105"}


def _corpo(mensagem: str, campo: str | None = None, regra: str | None = None) -> dict[str, Any]:
    return {"mensagem": mensagem, "campo": campo, "regra": regra}


def _ajustar_contrato(esquema: dict[str, Any]) -> dict[str, Any]:
    """Deixa o OpenAPI dizer a verdade sobre o que a API responde.

    **Erros.** Todo 4xx passa a apontar para `ErroDaApi`. Duas razões: o handler abaixo devolve
    essa forma também para erro de payload, então o contrato precisa refletir isso; e o `loc` do
    `HTTPValidationError` é `anyOf[string, integer]`, que faz o gerador de client Dart produzir
    código que nem compila.

    **Respostas sem corpo.** Uma rota que devolve `Response` sem conteúdo aparece com
    `schema: {}`, e o gerador traduz isso como `Object` — que o client não sabe desserializar,
    transformando um 202 bem-sucedido em erro na tela. Sem corpo no contrato, o método gerado
    vira `Future<void>`, que é o que a rota de fato faz.
    """
    referencia = {"$ref": "#/components/schemas/ErroDaApi"}
    for operacoes in esquema.get("paths", {}).values():
        for operacao in operacoes.values():
            respostas = operacao.get("responses", {})
            for codigo, resposta in respostas.items():
                if codigo.startswith("4") and "content" in resposta:
                    resposta["content"] = {"application/json": {"schema": referencia}}
                    continue
                if codigo.startswith("2") and _sem_corpo(resposta):
                    resposta.pop("content", None)
    componentes = esquema.get("components", {}).get("schemas", {})
    for morto in ("HTTPValidationError", "ValidationError", "LocationInner"):
        componentes.pop(morto, None)
    componentes["ErroDaApi"] = ErroDaApi.model_json_schema()
    return esquema


def _identificador_da_rota(rota: APIRoute) -> str:
    """O nome da função vira o `operationId`.

    O padrão do FastAPI concatena nome, caminho e método, e o gerador transforma isso em nomes
    como `renovarAuthRenovarPost`. Com o nome da função, o client Dart fica `conta.renovar(...)`.
    """
    return rota.name


def _sem_corpo(resposta: dict[str, Any]) -> bool:
    conteudo = resposta.get("content", {}).get("application/json", {})
    return bool(conteudo.get("schema") == {})


@asynccontextmanager
async def _ciclo_de_vida(app: FastAPI) -> AsyncIterator[None]:
    """Confere a configuração **na subida**, não na primeira requisição.

    Sem isto, um container sem `JWT_SEGREDO` subia, respondia `/saude` com 200 — e o health check
    do deploy o dava por saudável — enquanto toda rota autenticada devolvia 500. A promessa do
    `configuracoes.py` ("faltando a variável, a aplicação não sobe") só vale se alguém a ler
    antes de aceitar tráfego.
    """
    obter_configuracoes()
    yield


def criar_app() -> FastAPI:
    app = FastAPI(
        lifespan=_ciclo_de_vida,
        generate_unique_id_function=_identificador_da_rota,
        title="Me Deve",
        version="1.0.0",
        summary="Controle de dívidas a receber",
        description=(
            "API do app Me Deve. Dinheiro trafega sempre em **centavos inteiros** "
            "(RN-020); os campos `*_formatado` vêm prontos para a tela."
        ),
    )

    app.state.limitador = Limitador()

    @app.middleware("http")
    async def _limitar(
        pedido: Request, seguir: Callable[[Request], Awaitable[Response]]
    ) -> Response:
        """RN-165 — força bruta contra senha de seis caracteres, não.

        A origem é o IP do cliente. Atrás de proxy ela vira o do proxy, e aí o teto passa a valer
        para todo mundo junto — por isso os números são folgados para o uso normal e apertados
        para quem insiste. Contagem em memória: a API roda numa instância só.
        """
        teto = _TETOS.get(pedido.url.path)
        if teto is None or pedido.method != "POST":
            return await seguir(pedido)

        origem = pedido.client.host if pedido.client else "desconhecida"
        limitador: Limitador = app.state.limitador
        if not limitador.permitir(f"{pedido.url.path}|{origem}", teto, time.monotonic()):
            return JSONResponse(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                content=_corpo(
                    "Muitas tentativas. Espere um pouco e tente de novo.", regra="RN-165"
                ),
            )
        return await seguir(pedido)

    @app.middleware("http")
    async def _medir(pedido: Request, seguir: Callable[[Request], Awaitable[Response]]) -> Response:
        """Uma linha por requisição: rota, status e quanto demorou (estratégia, seção 09).

        A rota vai como **molde** (`/devedores/{devedor_id}`), não como caminho concreto: com o
        id dentro, cada requisição vira uma série própria e não existe taxa de erro por endpoint
        nenhuma. Sem corpo, sem query e sem cabeçalho — o que sai daqui vai para um lugar com
        outra política de acesso que o banco (RN-164).
        """
        comeco = time.monotonic()
        resposta = await seguir(pedido)
        rota = pedido.scope.get("route")
        registrar(
            "requisicao",
            metodo=pedido.method,
            rota=getattr(rota, "path", pedido.url.path),
            status=resposta.status_code,
            duracao_ms=round((time.monotonic() - comeco) * 1000, 1),
        )
        return resposta

    @app.exception_handler(RequestValidationError)
    async def _payload(_: Request, erro: RequestValidationError) -> JSONResponse:
        """Erro de formato do corpo sai com a mesma forma de um erro de regra."""
        primeiro = erro.errors()[0]
        partes = [p for p in primeiro.get("loc", ()) if isinstance(p, str) and p != "body"]
        campo = partes[-1] if partes else None
        mensagem = (
            "Preencha este campo"
            if primeiro.get("type") == "missing"
            else "Valor inválido para este campo"
        )
        return JSONResponse(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            content=_corpo(mensagem, campo, "RN-160"),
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
    async def _pro(_: Request, erro: PrecisaSerPro) -> JSONResponse:
        return JSONResponse(
            status_code=status.HTTP_402_PAYMENT_REQUIRED,
            content=_corpo(erro.mensagem, regra=erro.regra),
        )

    @app.exception_handler(ServicoIndisponivel)
    async def _indisponivel(_: Request, __: ServicoIndisponivel) -> JSONResponse:
        # 503, não 500: dá para tentar de novo, e nada do que já existe foi revogado.
        return JSONResponse(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            content=_corpo(
                "Não conseguimos falar com o Google Play agora. Tente de novo em instantes.",
                regra="RN-140",
            ),
        )

    @app.get("/saude", tags=["operação"])
    async def saude() -> dict[str, str]:
        """Usado pelo health check do deploy e pelo smoke test."""
        return {"status": "ok"}

    app.include_router(autenticacao.rotas)
    app.include_router(devedores.rotas)
    app.include_router(teo.rotas)
    # A página de `11e`, servida pela própria API: é o destino do link do e-mail.
    app.include_router(pagina.rotas)
    # E as quatro que o app abre no navegador: termos, privacidade, suporte e exclusão pela web.
    app.include_router(paginas.rotas)

    def openapi() -> dict[str, Any]:
        if not app.openapi_schema:
            app.openapi_schema = _ajustar_contrato(padrao())
        return app.openapi_schema

    padrao = app.openapi
    app.openapi = openapi  # type: ignore[method-assign]
    return app


app = criar_app()
