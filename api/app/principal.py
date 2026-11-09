"""Montagem da aplicação FastAPI.

Os erros do domínio viram respostas HTTP num lugar só. O formato é sempre o mesmo — `mensagem`,
`campo`, `regra` — porque o app desenha a mensagem embaixo do campo indicado (`11b`).
"""

from __future__ import annotations

import json
import os
import time
from collections.abc import AsyncIterator, Awaitable, Callable
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Any

from fastapi import FastAPI, Request, Response, status
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.routing import APIRoute
from fastapi.staticfiles import StaticFiles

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
from app.infra.observabilidade import gritar, registrar
from app.rotas import acompanhamento, autenticacao, devedores, pagina, paginas, play, teo

#: RN-165 — quanta tentativa cabe em cada porta de entrada, por origem.
#:
#: O login é o alvo de força bruta; "esqueci minha senha" é o de enxurrada de e-mail (e de
#: enumeração, se alguém cronometrar as respostas). Os tetos são folgados para o uso normal —
#: quem erra a senha cinco vezes seguidas ainda tem cinco chances no mesmo minuto.
#: Um endereço IPv6 completo cabe em 45 caracteres; o resto é lixo de quem quer encher memória.
_TAMANHO_DA_ORIGEM = 45

_TETOS = {
    "/auth/login": Teto(tentativas=10, janela_em_segundos=60),
    "/auth/esqueci-senha": Teto(tentativas=5, janela_em_segundos=300),
    "/auth/redefinir": Teto(tentativas=10, janela_em_segundos=300),
    # O cadastro é a porta mais cara: gerar o hash Argon2id custa mais CPU e memória que
    # conferir um, e é chamada sem autenticação nenhuma. Sem teto, ela derruba a instância e
    # ainda serve de oráculo — 409 para e-mail que já tem conta, 201 para o que não tem, o que
    # anula o cuidado de RN-101 e RN-103 em não revelar quem é cliente.
    "/auth/cadastro": Teto(tentativas=10, janela_em_segundos=300),
    # RN-191 — prévia e aceite de convite contam como porta de entrada: ninguém adivinha token
    # no chute, mas também não ganha chutes à vontade. O código de `48d` já morre em 5 erros.
    "/convites/previa": Teto(tentativas=10, janela_em_segundos=60),
    "/convites/aceitar": Teto(tentativas=10, janela_em_segundos=60),
    "/conta/email/confirmar": Teto(tentativas=10, janela_em_segundos=300),
    # RN-190 — e o pedido do código, por origem, além do teto diário por conta.
    "/conta/email/codigo": Teto(tentativas=5, janela_em_segundos=300),
}

#: RN-106 — a porta da web conta no mesmo balde da do app. Com balde próprio, quem força a senha
#: ganharia o dobro de chutes por minuto só alternando as duas.
_MESMA_PORTA = {"/auth/web/login": "/auth/login", "/auth/web/cadastro": "/auth/cadastro"}

#: Os cabeçalhos de segurança de toda resposta — a do JSON do app e a das páginas web (`12f`).
#:
#: Moram na API, e não no proxy da frente: assim valem atrás de qualquer um (na VM é o nginx que
#: já serve outra aplicação), e o teste confere a resposta de verdade em vez de um arquivo de
#: configuração. A CSP é a que as páginas aguentam: script só de arquivo da mesma origem, nenhum
#: inline (`test_paginas_publicas.py` mede isso página a página).
CABECALHOS_DE_SEGURANCA = {
    "Strict-Transport-Security": "max-age=31536000; includeSubDomains",
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "strict-origin-when-cross-origin",
    "X-Frame-Options": "DENY",
    "Content-Security-Policy": (
        "default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; "
        "form-action 'self'; frame-ancestors 'none'; base-uri 'none'"
    ),
    "Permissions-Policy": (
        "geolocation=(), microphone=(), camera=(), payment=(), interest-cohort=()"
    ),
}

#: A web (`web/`) pede o microfone para o Téo: só em `/app`, e só para a própria origem. O resto
#: (páginas, JSON) continua sem ele.
_PERMISSOES_DA_WEB = "geolocation=(), microphone=(self), camera=(), payment=(), interest-cohort=()"


def _pasta_da_web() -> Path:
    """A web compilada, que o `Dockerfile` põe na imagem. Fora dela não existe, e `/app` não monta.

    O smoke (`scripts/smoke.sh`) exige `/app/` no ar: uma imagem sem a web não passa do deploy.
    """
    return Path(os.environ.get("MEDEVE_WEB", "/app/web"))


#: A documentação interativa (só com `MEDEVE_DOCS=1`, nunca em produção) carrega o Swagger e o
#: ReDoc de CDN, com script inline: sob a CSP acima, abria em branco.
_DOCUMENTACAO = {"/docs", "/docs/oauth2-redirect", "/redoc"}

#: Regras cuja violação é conflito de estado, não entrada inválida.
_CONFLITOS = {"RN-001"}

#: Regras que representam credencial inválida.
_NAO_AUTORIZADO = {"RN-101", "RN-104", "RN-105"}


def _documentacao_aberta() -> bool:
    """A documentação interativa só existe onde alguém a ligou (`MEDEVE_DOCS=1`).

    O padrão é **fechado**: configuração de segurança que falha aberta chega assim em produção,
    porque o esquecimento nunca aparece. Quem desenvolve liga no `.env` (o `docker-compose.yml`
    já repassa a variável), e a suíte liga na `conftest` — `test_contrato.py` precisa de
    `/openapi.json` para conferir que o contrato diz a verdade.

    Lida **na criação da aplicação**, não na importação do módulo: assim ninguém precisa
    recarregar módulo nenhum para mudar de configuração no meio de uma suíte.
    """
    return os.environ.get("MEDEVE_DOCS") == "1"


def _origem(pedido: Request, proxies: frozenset[str]) -> str:
    """De quem veio a requisição, para efeito de teto (RN-165).

    Atrás de um proxy, `client.host` é o do proxy — e o teto passaria a valer para todo mundo
    junto. O primeiro endereço de `X-Forwarded-For` resolve isso, mas **só** quando quem está
    falando é um proxy declarado em `PROXIES_CONFIAVEIS`: aceitar o cabeçalho de qualquer um
    apaga o limite, porque quem quer força bruta manda um endereço diferente por tentativa e
    nunca é barrado. "Liberar a si mesmo" é a própria força bruta.

    O valor sai truncado: a chave do balde é essa string, e um cabeçalho de 3 KB por requisição
    vira memória do processo escolhida por quem chama.
    """
    conhecido = pedido.client.host if pedido.client else "desconhecida"
    if conhecido not in proxies:
        return conhecido[:_TAMANHO_DA_ORIGEM]

    # A lista é lida **da direita para a esquerda**, pulando os proxies declarados.
    #
    # Todo proxy anexa o IP de quem falou com ele ao que já estava no cabeçalho
    # (`$proxy_add_x_forwarded_for`, no nginx). O primeiro elemento é, portanto, o que o
    # **cliente** mandou — e um cliente que inventa um `X-Forwarded-For` diferente a cada
    # requisição ganhava um balde novo a cada tentativa: RN-165 valia só para quem não tentava
    # fugir dele. Medido com nginx de verdade: 14 logins errados, nenhum 429. O primeiro
    # endereço que não é um proxy nosso, vindo do fim, é o cliente de verdade.
    encaminhado = pedido.headers.get("x-forwarded-for", "")
    for parte in reversed(encaminhado.split(",")):
        candidato = parte.strip()
        if candidato and candidato not in proxies:
            return candidato[:_TAMANHO_DA_ORIGEM]
    return conhecido[:_TAMANHO_DA_ORIGEM]


async def _email_do_login(pedido: Request) -> str | None:
    """O e-mail tentado, comparado como no login (RN-003). O Starlette guarda o corpo lido aqui e
    o entrega de novo à rota; corpo que não é JSON com e-mail fica sem alvo, e não é perdoado."""
    try:
        email = json.loads(await pedido.body()).get("email")
    except (ValueError, AttributeError):
        return None
    return email.strip().lower() if isinstance(email, str) else None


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
        # A documentação interativa serve para desenvolver, e é ligada por variável de ambiente.
        # Aberta em produção, ela entrega o mapa inteiro da API — inclusive as rotas de conta —
        # a quem só passou por ali. O contrato versionado continua em `contrato/openapi.json`.
        docs_url="/docs" if _documentacao_aberta() else None,
        redoc_url="/redoc" if _documentacao_aberta() else None,
        openapi_url="/openapi.json" if _documentacao_aberta() else None,
        generate_unique_id_function=_identificador_da_rota,
        title="Me Deve",
        version="1.0.0",
        summary="Controle de dívidas a receber",
        description=(
            "API do app Me Deve. Dinheiro trafega sempre em **centavos inteiros** "
            "(RN-020); os campos `*_formatado` vêm prontos para a tela."
        ),
    )

    # CORS só quando alguém pede, e só para as origens pedidas.
    #
    # O app é Android e fala com a API direto, sem navegador no meio: em produção a lista fica
    # vazia e o middleware nem entra. Ele existe para `flutter run -d chrome` em desenvolvimento.
    # Aberto para qualquer origem, daria a qualquer página da internet o direito de chamar esta
    # API com as credenciais de quem estivesse logado.
    # Lido do ambiente direto, como `_documentacao_aberta()`: `criar_app()` monta a aplicação e
    # não valida configuração — quem recusa subir sem segredo é o `lifespan`, e passar por
    # `obter_configuracoes()` aqui antecipava esse erro para a montagem.
    origens = [o.strip() for o in os.environ.get("CORS_ORIGENS", "").split(",") if o.strip()]
    if origens:
        app.add_middleware(
            CORSMiddleware,
            allow_origins=origens,
            allow_credentials=True,
            allow_methods=["*"],
            allow_headers=["*"],
        )

    app.state.limitador = Limitador()

    @app.middleware("http")
    async def _limitar(
        pedido: Request, seguir: Callable[[Request], Awaitable[Response]]
    ) -> Response:
        """RN-165 — força bruta contra senha, não.

        A origem é o IP do cliente, ou o primeiro endereço de `X-Forwarded-For` quando há proxy
        na frente: sem isso, atrás de um terminador TLS o balde vira um só para o mundo inteiro,
        e dez requisições de qualquer pessoa fechariam o login do app todo. Contagem em memória:
        a API roda numa instância só.
        """
        porta = _MESMA_PORTA.get(pedido.url.path, pedido.url.path)
        teto = _TETOS.get(porta)
        if teto is None or pedido.method != "POST":
            return await seguir(pedido)

        # As configurações vêm pelo mesmo caminho das rotas: o `dependency_overrides` é o que o
        # teste usa para trocar a lista de proxies sem mexer no ambiente do processo.
        ler = app.dependency_overrides.get(obter_configuracoes, obter_configuracoes)
        origem = _origem(pedido, ler().proxies)
        limitador: Limitador = app.state.limitador
        alvo = await _email_do_login(pedido) if porta == "/auth/login" else None
        if not limitador.permitir(f"{porta}|{origem}", teto, time.monotonic(), alvo):
            # O 429 volta daqui, antes do roteamento, e por isso `scope["route"]` fica vazio: no
            # log, toda força bruta contra o login caía em "(desconhecida)", no mesmo balde das
            # URLs inventadas por scanner. O caminho é literal e está na tabela de tetos — não
            # tem id dentro (RN-164), então pode ir para o log como está.
            pedido.scope["rota_do_limite"] = pedido.url.path
            return JSONResponse(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                content=_corpo(
                    "Muitas tentativas. Espere um pouco e tente de novo.", regra="RN-165"
                ),
                # Sem isto o app reenvia às cegas e gasta as vagas seguintes.
                headers={"Retry-After": str(int(teto.janela_em_segundos))},
            )

        resposta = await seguir(pedido)
        # Quem acertou a senha não paga pelos erros que cometeu contra o próprio e-mail — e um
        # escritório atrás do mesmo IP não se tranca fora. Os chutes contra outros e-mails ficam.
        if alvo is not None and resposta.status_code < 400:
            limitador.perdoar(f"{porta}|{origem}", alvo)
        return resposta

    @app.middleware("http")
    async def _medir(pedido: Request, seguir: Callable[[Request], Awaitable[Response]]) -> Response:
        """Uma linha por requisição: rota, status e quanto demorou (estratégia, seção 09).

        A rota vai como **molde** (`/devedores/{devedor_id}`), não como caminho concreto: com o
        id dentro, cada requisição vira uma série própria e não existe taxa de erro por endpoint
        nenhuma. Sem corpo, sem query e sem cabeçalho — o que sai daqui vai para um lugar com
        outra política de acesso que o banco (RN-164).
        """
        comeco = time.monotonic()
        status = 500
        try:
            resposta = await seguir(pedido)
            status = resposta.status_code
            return resposta
        finally:
            # `finally` porque a exceção não tratada é justamente o evento que importa: sem ele,
            # a taxa de erro por endpoint enxergava 2xx e 4xx e ficava cega para os 5xx.
            rota = pedido.scope.get("route")
            do_limite = pedido.scope.get("rota_do_limite")
            registrar(
                "requisicao",
                metodo=pedido.method,
                # Sem rota casada, o caminho concreto viraria uma série por URL inventada — e um
                # id de recurso entraria no log quando o cliente errasse o endereço (RN-164).
                rota=do_limite or getattr(rota, "path", "(desconhecida)"),
                status=status,
                duracao_ms=round((time.monotonic() - comeco) * 1000, 1),
            )

    @app.middleware("http")
    async def _proteger(
        pedido: Request, seguir: Callable[[Request], Awaitable[Response]]
    ) -> Response:
        """Os cabeçalhos de segurança, em toda resposta — inclusive o 429 do limite.

        Declarado por último, roda por fora dos outros: o 429 de `_limitar` volta antes da rota
        e passa por aqui do mesmo jeito. O 500 de `_imprevisto`, não — ele nasce por fora de todo
        middleware, e por isso põe os cabeçalhos sozinho.
        """
        resposta = await seguir(pedido)
        resposta.headers.update(CABECALHOS_DE_SEGURANCA)
        if pedido.url.path in _DOCUMENTACAO:
            del resposta.headers["Content-Security-Policy"]
        if pedido.url.path.startswith("/app/"):
            resposta.headers["Permissions-Policy"] = _PERMISSOES_DA_WEB
            # Os arquivos de `assets/` têm o hash no nome: mudou, é outro arquivo. O `index.html`
            # sempre pergunta, para uma versão nova chegar no próximo carregamento. Erro não
            # entra em cache nenhum — um 404 "imutável" ficaria preso no navegador.
            if resposta.status_code == 200:
                resposta.headers["Cache-Control"] = (
                    "public, max-age=31536000, immutable"
                    if pedido.url.path.startswith("/app/assets/")
                    else "no-cache"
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

    @app.exception_handler(Exception)
    async def _imprevisto(pedido: Request, erro: Exception) -> JSONResponse:
        """A rede de segurança: nada que escape vira resposta fora do contrato nem log com dado.

        O que motivou isto foi um byte `\x00` num campo de texto: o `asyncpg` recusava a linha
        já montada, a exceção subia até o servidor e o texto dela levava o SQL **com os
        parâmetros** — em `/auth/cadastro`, o hash Argon2id da senha (RN-164). O corpo que o
        cliente recebia era `Internal Server Error` em texto puro, e o app o lia como queda de
        rede, mostrando `1m` para o que era entrada inválida.

        Aqui sai a forma de sempre — `{mensagem, campo, regra}` — e o log leva só o **tipo** da
        exceção e a rota. Quem precisa da pilha é o relatório de falhas do servidor, que tem
        outra política de acesso.
        """
        rota = pedido.scope.get("route")
        gritar(
            "erro.imprevisto",
            rota=getattr(rota, "path", "(desconhecida)"),
            tipo=type(erro).__name__,
        )
        return JSONResponse(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            content=_corpo("Algo deu errado do nosso lado. Tente de novo em instantes."),
            # O handler de `Exception` roda no `ServerErrorMiddleware`, por fora de `_proteger`.
            headers=CABECALHOS_DE_SEGURANCA,
        )

    @app.get("/saude", tags=["operação"])
    async def saude() -> dict[str, str]:
        """Usado pelo health check do deploy e pelo smoke test."""
        return {"status": "ok"}

    app.include_router(autenticacao.rotas)
    app.include_router(devedores.rotas)
    app.include_router(acompanhamento.rotas)
    app.include_router(teo.rotas)
    app.include_router(play.rotas)
    # A página de `11e`, servida pela própria API: é o destino do link do e-mail.
    app.include_router(pagina.rotas)
    # E as quatro que o app abre no navegador: termos, privacidade, suporte e exclusão pela web.
    app.include_router(paginas.rotas)
    # A web (RN-106), na mesma origem da API: o cookie da sessão é preso a ela.
    if _pasta_da_web().is_dir():
        app.mount("/app", StaticFiles(directory=_pasta_da_web(), html=True), name="web")

    def openapi() -> dict[str, Any]:
        if not app.openapi_schema:
            app.openapi_schema = _ajustar_contrato(padrao())
        return app.openapi_schema

    padrao = app.openapi
    app.openapi = openapi  # type: ignore[method-assign]
    return app


app = criar_app()
