# Me Deve

Controle de dívidas a receber. Anote empréstimos para amigos e família, acompanhe os pagamentos e
cobre pelo WhatsApp com uma mensagem pronta.

Monorepo: `api/` (Python 3.13 / FastAPI) e `app/` (Flutter, Android).

---

## Do zero numa máquina limpa

Precisa de três coisas instaladas: **Docker** (o Postgres de teste sobe sozinho),
[**uv**](https://docs.astral.sh/uv/) e **Flutter 3.41.7**.

```bash
git clone <este repositório> payme && cd payme

# API — instala tudo e roda a suíte inteira contra um Postgres descartável
cd api && uv sync --all-groups && uv run python -m pytest tests --cov --cov-branch

# App — instala e roda a suíte
cd ../app && flutter pub get && flutter test --coverage
```

Não é preciso instalar Postgres: os testes sobem o container pelo Testcontainers, na mesma imagem
que roda no CI.

### Subir a API para desenvolver

```bash
cd api
cp .env.exemplo .env          # preencha BANCO_URL e JWT_SEGREDO
uv run alembic upgrade head   # cria o schema `medeve`
uv run uvicorn app.principal:app --reload
```

A documentação interativa fica em <http://localhost:8000/docs>.

### Rodar o app apontando para a API local

```bash
cd app
flutter run --dart-define=MEDEVE_API=http://10.0.2.2:8000
```

`10.0.2.2` é como o emulador do Android enxerga o `localhost` da máquina.

---

## Verificação

Nenhuma destas etapas admite exceção — é o contrato descrito em `docs/estrategia-de-testes.html`.

```bash
# API
cd api
uv run ruff check . && uv run ruff format --check .
uv run mypy .
uv run python -m pytest tests --cov --cov-branch      # exige 100%

# a suíte precisa passar em qualquer ordem
uv run python -m pytest tests -p randomly --randomly-seed=1
uv run python -m pytest tests -p randomly --randomly-seed=2

# App
cd ../app
flutter analyze
flutter test --coverage
python3 ../scripts/cobertura_app.py                    # exige 100%
flutter build apk --debug

# Contrato app ↔ API
cd .. && ./scripts/verificar_contrato.sh
```

---

## Estrutura

```
api/
  app/dominio/        regras puras — dinheiro, status, rateio, resumo. Sem banco, sem rede.
  app/infra/          Postgres, senhas, tokens, e-mail
  app/servicos/       casos de uso
  app/rotas/          endpoints
  app/migrations/     Alembic, confinado ao schema `medeve`
  tests/              domínio · api · migrations · unidade

app/
  lib/design/         tokens e componentes do "Verde Claro"
  lib/dados/          sessão e tradução de erros
  lib/telas/          telas, uma pasta por fluxo
  pacotes/medeve_api/ client gerado do OpenAPI (não editar à mão)
  test/               tokens · componentes · telas · dados · estado

contrato/openapi.json  o contrato versionado
design/                o design doc, fonte da verdade do layout
docs/                  regras de negócio, estratégia de testes, plano e decisões
scripts/               geração e verificação do contrato, gate de cobertura do app
```

---

## Como o projeto se defende

- **Dinheiro é inteiro em centavos**, do Postgres ao Dart. `float` é proibido.
- **Cobertura de 100%** de linha e de branch nos dois lados, verificada no CI. No app, o gate
  confere também a *lista de arquivos*: um arquivo sem nenhum teste não aparece no `lcov` e
  passaria despercebido.
- **Varredura de isolamento** parametrizada sobre todas as rotas com id de recurso, com um teste
  de completude que reprova quando alguém adiciona um endpoint e esquece de incluí-lo. Recurso de
  outro usuário responde 404, nunca 403.
- **Migrations não saem do schema `medeve`.** O Postgres é compartilhado com outra aplicação; há
  teste que varre o texto de cada migration.
- **O contrato é gerado, não escrito.** Mudar o payload sem regenerar o client deixa o PR
  vermelho no mesmo commit.
- **Tempo é injetado.** Nada no domínio lê o relógio do sistema; o fuso é `America/Sao_Paulo`.

Os documentos que mandam no projeto: `design/Me Deve.dc.html` (layout),
`docs/regras-de-negocio.md` (regras, identificadas `RN-xxx` e citadas nos testes) e
`docs/estrategia-de-testes.html` (como testar). Divergiu deles? O documento vence.

---

## Onde o projeto está

`docs/plano.md` traz o checklist completo com o que já está pronto e o que falta.
