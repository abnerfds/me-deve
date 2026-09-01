"""O contrato que o app consome — forma única de erro e OpenAPI limpo.

É aqui que se prende a ponta solta clássica: as duas suítes verdes e a produção quebrada. O
client Dart é gerado deste esquema, então o que este arquivo garante é o que o app enxerga.
"""

from __future__ import annotations

import json

import pytest
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient
from pydantic import ValidationError

from app.configuracoes import Configuracoes, obter_configuracoes
from app.principal import criar_app
from tests.api.conftest import SEGREDO_DE_TESTE, Conta

#: Chaves obrigatórias de toda resposta de erro.
FORMA_DO_ERRO = {"mensagem", "campo", "regra"}


async def test_campo_faltando_no_corpo_usa_a_forma_padrao(
    cliente: AsyncClient, marina: Conta
) -> None:
    """Erro de payload sai igual a erro de regra — um caminho só de tratamento no app."""
    resposta = await cliente.post("/dividas", json={"nome": "Carlos"}, headers=marina.cabecalho)
    assert resposta.status_code == 422
    corpo = resposta.json()
    assert set(corpo) == FORMA_DO_ERRO
    assert corpo["mensagem"] == "Preencha este campo"
    assert corpo["campo"] in {"valor_centavos", "emprestado_em"}


async def test_tipo_errado_no_corpo_usa_a_forma_padrao(cliente: AsyncClient, marina: Conta) -> None:
    resposta = await cliente.post(
        "/dividas",
        json={
            "nome": "Carlos",
            "valor_centavos": "muito dinheiro",
            "emprestado_em": "2026-06-02",
        },
        headers=marina.cabecalho,
    )
    assert resposta.status_code == 422
    corpo = resposta.json()
    assert set(corpo) == FORMA_DO_ERRO
    assert corpo["mensagem"] == "Valor inválido para este campo"
    assert corpo["campo"] == "valor_centavos"


async def test_data_invalida_no_corpo_usa_a_forma_padrao(
    cliente: AsyncClient, marina: Conta
) -> None:
    resposta = await cliente.post(
        "/dividas",
        json={"nome": "Carlos", "valor_centavos": 1000, "emprestado_em": "trinta de junho"},
        headers=marina.cabecalho,
    )
    assert resposta.json()["campo"] == "emprestado_em"


@pytest.mark.parametrize(
    ("caminho", "esperado"),
    [
        ("/devedores/00000000-0000-0000-0000-000000000009", 404),
        ("/journal/00000000-0000-0000-0000-000000000009/desfazer", 404),
    ],
)
async def test_recurso_ausente_tambem_usa_a_forma_padrao(
    cliente: AsyncClient, marina: Conta, caminho: str, esperado: int
) -> None:
    """RN-091 — 404 com a mesma forma, sem revelar se o recurso existe."""
    metodo = "POST" if caminho.endswith("desfazer") else "GET"
    resposta = await cliente.request(metodo, caminho, headers=marina.cabecalho)
    assert resposta.status_code == esperado
    assert set(resposta.json()) == FORMA_DO_ERRO


def test_openapi_tem_uma_forma_so_de_erro(aplicacao: FastAPI) -> None:
    """O gerador de client Dart lê isto; duas formas de erro viram dois caminhos no app."""
    esquema = aplicacao.openapi()
    componentes = esquema["components"]["schemas"]

    assert "ErroDaApi" in componentes
    for morto in ("HTTPValidationError", "ValidationError", "LocationInner"):
        assert morto not in componentes, f"{morto} continua no contrato"

    for caminho, operacoes in esquema["paths"].items():
        for metodo, operacao in operacoes.items():
            for codigo, resposta in operacao.get("responses", {}).items():
                if not codigo.startswith("4") or "content" not in resposta:
                    continue
                referencia = resposta["content"]["application/json"]["schema"]
                assert referencia == {"$ref": "#/components/schemas/ErroDaApi"}, (
                    f"{metodo.upper()} {caminho} responde {codigo} com outra forma"
                )


def test_resposta_sem_corpo_nao_declara_corpo(aplicacao: FastAPI) -> None:
    """`schema: {}` vira `Object` no client Dart, e o client não sabe desserializar isso.

    O sintoma é cruel: um 202 bem-sucedido de "esqueci minha senha" virava mensagem de erro na
    tela, sem nenhum log dizendo o porquê.
    """
    esquema = aplicacao.openapi()
    for caminho, operacoes in esquema["paths"].items():
        for metodo, operacao in operacoes.items():
            for codigo, resposta in operacao.get("responses", {}).items():
                if not codigo.startswith("2"):
                    continue
                conteudo = resposta.get("content", {}).get("application/json")
                if conteudo is None:
                    continue
                assert conteudo["schema"] != {}, (
                    f"{metodo.upper()} {caminho} declara corpo vazio em {codigo}"
                )


def test_openapi_e_estavel_entre_montagens(aplicacao: FastAPI) -> None:
    """Duas montagens do zero têm de dar o mesmo esquema, byte a byte.

    Pedir o esquema duas vezes da **mesma** aplicação não prova nada: o FastAPI memoriza em
    `openapi_schema` e devolve o mesmo objeto. Quem regenera o contrato é o CI, num processo
    novo — o que precisa ser estável é a montagem, e ordem de dicionário ou `set` no meio do
    caminho faria o job de contrato acusar deriva sem ninguém ter mexido em nada.
    """
    primeiro = aplicacao.openapi()
    segundo = criar_app().openapi()
    assert json.dumps(segundo, sort_keys=False) == json.dumps(primeiro, sort_keys=False)

    # E, dentro da mesma aplicação, o esquema é memorizado: montar de novo a cada `/openapi.json`
    # custaria caro à toa numa rota que a documentação chama a todo instante.
    assert aplicacao.openapi() is primeiro


async def test_a_aplicacao_recusa_subir_sem_segredo(monkeypatch: pytest.MonkeyPatch) -> None:
    """A promessa de `configuracoes.py` vale na **subida**, não na primeira requisição.

    Sem isto, um container sem `JWT_SEGREDO` subia, respondia `/saude` com 200 — e o health check
    do deploy o dava por saudável — enquanto toda rota autenticada devolvia 500.
    """
    monkeypatch.setenv("JWT_SEGREDO", "")
    monkeypatch.setenv("BANCO_URL", "postgresql+asyncpg://nao-usado/nao-usado")
    obter_configuracoes.cache_clear()
    monkeypatch.setattr(
        Configuracoes, "model_config", {**Configuracoes.model_config, "env_file": None}
    )

    # `try/finally`: falhando a asserção do meio, o cache global ficava com o segredo vazio e o
    # banco falso, e com `pytest-randomly` o próximo teste herdava isso — o vermelho passava a
    # apontar para o lugar errado.
    try:
        app = criar_app()
        with pytest.raises(ValidationError):
            async with app.router.lifespan_context(app):
                pass  # pragma: no cover -- o `lifespan` estoura antes de entrar no corpo
    finally:
        obter_configuracoes.cache_clear()


async def test_a_aplicacao_sobe_com_a_configuracao_completa(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """E o outro lado: com o segredo no lugar, o ciclo de vida abre e fecha sem reclamar."""
    monkeypatch.setenv("JWT_SEGREDO", SEGREDO_DE_TESTE)
    monkeypatch.setenv("BANCO_URL", "postgresql+asyncpg://nao-usado/nao-usado")
    obter_configuracoes.cache_clear()

    try:
        app = criar_app()
        async with app.router.lifespan_context(app):
            pass
    finally:
        obter_configuracoes.cache_clear()


async def test_a_documentacao_interativa_e_fechada_por_padrao(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    """Sem `MEDEVE_DOCS`, `/docs` não existe — é assim que a VM roda.

    Configuração de segurança que falha aberta chega aberta em produção: o esquecimento nunca
    aparece. O contrato que o app usa continua versionado em `contrato/openapi.json`; o que some
    é a página, não a verdade sobre a API.
    """
    monkeypatch.delenv("MEDEVE_DOCS", raising=False)

    fechada = criar_app()
    assert fechada.docs_url is None
    assert fechada.redoc_url is None
    assert fechada.openapi_url is None

    monkeypatch.setenv("MEDEVE_DOCS", "1")
    aberta = criar_app()
    assert aberta.docs_url == "/docs"
    assert aberta.openapi_url == "/openapi.json"


async def test_sem_origens_declaradas_nao_ha_cors(monkeypatch: pytest.MonkeyPatch) -> None:
    """O padrão é o de produção: o app é Android e não passa por navegador.

    CORS aberto daria a qualquer página da internet o direito de chamar esta API com as
    credenciais de quem estivesse logado.
    """
    monkeypatch.setenv("JWT_SEGREDO", SEGREDO_DE_TESTE)
    monkeypatch.setenv("BANCO_URL", "postgresql+asyncpg://nao-usado/nao-usado")
    monkeypatch.delenv("CORS_ORIGENS", raising=False)
    obter_configuracoes.cache_clear()
    try:
        app = criar_app()
        transporte = ASGITransport(app=app)
        async with AsyncClient(transport=transporte, base_url="http://teste") as c:
            resposta = await c.get("/saude", headers={"Origin": "https://qualquer-lugar.example"})
        assert "access-control-allow-origin" not in resposta.headers
    finally:
        obter_configuracoes.cache_clear()


async def test_a_origem_declarada_e_liberada(monkeypatch: pytest.MonkeyPatch) -> None:
    """E com a origem declarada — o caso de `flutter run -d chrome` — ela passa, só ela."""
    monkeypatch.setenv("JWT_SEGREDO", SEGREDO_DE_TESTE)
    monkeypatch.setenv("BANCO_URL", "postgresql+asyncpg://nao-usado/nao-usado")
    monkeypatch.setenv("CORS_ORIGENS", "http://localhost:5000")
    obter_configuracoes.cache_clear()
    try:
        app = criar_app()
        transporte = ASGITransport(app=app)
        async with AsyncClient(transport=transporte, base_url="http://teste") as c:
            liberada = await c.get("/saude", headers={"Origin": "http://localhost:5000"})
            outra = await c.get("/saude", headers={"Origin": "https://outra.example"})
        assert liberada.headers["access-control-allow-origin"] == "http://localhost:5000"
        assert "access-control-allow-origin" not in outra.headers
    finally:
        obter_configuracoes.cache_clear()
