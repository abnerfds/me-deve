# Imagem da API — e da web, que ela serve em `/app`. Sem compilador e sem shell de
# desenvolvimento: o que sobe é o que roda.
#
# O contexto é a **raiz** do repositório (a web mora fora de `api/`); o que entra está em
# `Dockerfile.dockerignore`, ao lado.

# A web compila na plataforma de quem constrói, e não no ARM emulado: a saída é estática, igual em
# qualquer máquina, e o QEMU só deixaria o `npm ci` dez vezes mais lento.
FROM --platform=$BUILDPLATFORM node:24.11.1-bookworm-slim AS web
WORKDIR /web
COPY web/package.json web/package-lock.json ./
RUN npm ci
COPY web ./
RUN npx vite build

FROM ghcr.io/astral-sh/uv:0.5.14-python3.13-bookworm-slim AS base

ENV UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_PYTHON_DOWNLOADS=never \
    PYTHONUNBUFFERED=1

WORKDIR /app

# As dependências entram numa camada só delas: mexer no código não reinstala o mundo.
COPY api/pyproject.toml api/uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project

COPY api/alembic.ini ./
COPY api/app ./app
# As ferramentas de mão (`ferramentas.semear`) rodam dentro do container, contra o banco que a
# API usa — é o que o `docker compose exec api python -m ferramentas.semear` do próprio módulo
# documenta. Sem elas aqui, o comando falhava com `ModuleNotFoundError`.
COPY api/ferramentas ./ferramentas
# A web pronta (`PASTA_DA_WEB` em `app/principal.py`).
COPY --from=web /web/dist ./web
RUN uv sync --frozen --no-dev

ENV PATH="/app/.venv/bin:$PATH"

# Roda sem privilégio: um estouro na aplicação não vira root no container.
RUN useradd --system --uid 10001 medeve && chown -R medeve:medeve /app
USER medeve

EXPOSE 8000

# O health check é o mesmo endpoint do smoke test.
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8000/saude')"

CMD ["uvicorn", "app.principal:app", "--host", "0.0.0.0", "--port", "8000"]
