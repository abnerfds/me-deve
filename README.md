# Me Deve

Controle de dívidas a receber. Anote empréstimos para amigos e família, acompanhe os pagamentos e
cobre pelo WhatsApp com uma mensagem pronta.

Monorepo: `api/` (Python 3.13 / FastAPI) e `app/` (Flutter, Android).

---

## Do zero numa máquina limpa

Para instalar e rodar as duas suítes, quatro coisas: **Docker** (o Postgres de teste sobe
sozinho), [**uv**](https://docs.astral.sh/uv/), **Flutter 3.41.7** e **Python 3** — os gates de
`scripts/` são programas de linha de comando.

A verificação completa mais abaixo pede outras duas, que o CI também instala: **Node 24** (o
gerador do client Dart roda por `npx`) e **JDK 17** com o **Android SDK** (para
`flutter build apk`). Sem elas, tudo menos o contrato e o APK continua rodando.

```bash
git clone <este repositório> payme && cd payme

# API — instala tudo e roda a suíte inteira contra um Postgres descartável
cd api && uv sync --all-groups && uv run python -m pytest tests --cov --cov-branch

# App — instala e roda a suíte
cd ../app && flutter pub get && flutter test --coverage --branch-coverage
```

Não é preciso instalar Postgres: os testes sobem o container pelo Testcontainers, na mesma imagem
que roda no CI.

### Subir a API para desenvolver

Com Docker, do jeito que ela roda em produção — a API sobe com um Postgres descartável ao lado:

```bash
cd api
JWT_SEGREDO=$(python3 -c "import secrets; print(secrets.token_urlsafe(48))") docker compose up -d
# `SMOKE_DOCS_ABERTA=1` porque o `.env.exemplo` liga a documentação para desenvolver; contra a
# VM o smoke roda sem ela, e aí cobra a documentação fechada.
SMOKE_DOCS_ABERTA=1 ../scripts/smoke.sh http://localhost:8000
```

Ou direto na máquina, para iterar mais rápido:

```bash
cd api
cp .env.exemplo .env          # preencha BANCO_URL e JWT_SEGREDO
uv run alembic upgrade head   # cria o schema `medeve`
uv run uvicorn app.principal:app --reload
```

A documentação interativa é **fechada por padrão** — configuração de segurança que falha aberta
chega aberta em produção. Para desenvolver, ligue-a e ela aparece em
<http://localhost:8000/docs>:

```bash
MEDEVE_DOCS=1 uv run uvicorn app.principal:app --reload
```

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

# Iterando? `BANCO_DE_TESTE_URL` aponta a suíte para um Postgres já de pé, em vez de subir um
# container por execução. Precisa ser o mesmo minor da imagem do CI — a suíte confere na subida,
# e apaga o que tiver ficado de uma execução anterior.
#   docker run -d -p 55433:5432 -e POSTGRES_USER=test -e POSTGRES_PASSWORD=test \
#     -e POSTGRES_DB=test postgres:18.3-alpine3.23
# BANCO_DE_TESTE_URL=postgresql+asyncpg://test:test@localhost:55433/test uv run pytest tests

# a suíte precisa passar em qualquer ordem
uv run python -m pytest tests -p randomly --randomly-seed=1
uv run python -m pytest tests -p randomly --randomly-seed=2

# App
cd ../app
flutter analyze
dart format --output=none --set-exit-if-changed lib test integration_test
flutter test --coverage --branch-coverage
python3 ../scripts/cobertura_app.py                    # exige 100% de linha e de ramo
flutter build apk --debug

# Contrato app ↔ API
cd .. && ./scripts/verificar_contrato.sh

# Goldens — pixel no container com o Flutter fixado
./scripts/goldens.sh                 # compara
./scripts/goldens.sh --atualizar     # regrava, depois de uma mudança de propósito

# Jornadas em emulador, contra a API de verdade
cd api && MINUTOS_DO_TOKEN_DE_ACESSO=1 docker compose up -d
cd ../app && flutter test integration_test --dart-define=MEDEVE_API=http://10.0.2.2:8000
```

O que é **gate** (bloqueia merge) está no `.github/workflows/ci.yml`; o que é **sinal**
(mutantes e a avaliação do Téo contra o modelo real) roda de madrugada em `noturno.yml` e nunca
reprova ninguém.

### Os dois revisores

Gate pega o que alguém já soube expressar em teste. O que sobra são os dois revisores
adversariais em `.claude/agents/`, invocáveis pelo nome:

| | O que faz |
|---|---|
| `olho-no-desenho` | Mede a tela implementada contra o artboard do Claude Design — renderiza o desenho no navegador, mede o golden pixel a pixel, e não aceita "parece igual". |
| `caca-defeito` | Caça o defeito que a suíte verde não vê: o gate que mede a forma da correção em vez do efeito, a escrita que não commita, o que só quebra fora do ambiente de teste. |

Nenhum dos dois revisa o que escreveu, e nenhum corrige — os dois só relatam, com `arquivo:linha`
e um cenário concreto. As treze rodadas que eles renderam estão em `docs/revisao-adversarial.md`,
achado a achado.

---

## Publicar

```bash
# O que sobe para o Play. Sai assinado com a chave de publicação, minificado pelo R8.
./scripts/build_app.sh                # .aab
./scripts/build_app.sh apk            # APK, para instalar à mão no aparelho

# A marca — ícone, splash e os assets da ficha da loja — sai do orbe do Téo:
python3 scripts/marca.py
```

**A chave de publicação** mora em `~/.keystores/me-deve/medeve.jks`, com a senha em
`~/.keystores/me-deve/key.properties`. Nenhum dos dois entra no repositório, e o `.gitignore` recusa
`*.jks` e `key.properties` por engano. **Perder essa chave significa não conseguir mais
atualizar o app publicado** — não há recuperação; guarde uma cópia fora desta máquina. O Gradle
a procura em `app/android/key.properties` e depois em `~/.keystores/me-deve/`; sem nenhum dos dois, o
release volta a assinar com a chave de debug, para `flutter run --release` continuar
funcionando, e `build_app.sh appbundle` recusa antes de gastar o build.

**O `versionCode`** cresce sozinho: `release.yml` passa o número da execução do workflow, que o
Play exige que suba a cada envio. O `versionName` continua vindo do `pubspec.yaml`, porque esse
é para gente ler.

**O mapa do R8** (`app/build/app/outputs/mapping/release/mapping.txt`) sobe junto com o `.aab`.
Sem ele, o relatório de erro do Play chega com os nomes trocados e não aponta linha nenhuma.

O que ainda falta para publicar de verdade — domínio, TLS, conta de serviço do Play — está em
`docs/credenciais.md`, com a ordem de fazer.

---

## Estrutura

```
api/
  app/dominio/        regras puras — dinheiro, status, rateio, resumo. Sem banco, sem rede.
  app/infra/          Postgres, senhas, tokens, e-mail, Google Play
  app/servicos/       casos de uso
  app/teo/            o agente: provedor, ferramentas e o loop de tool-use
  app/rotas/          endpoints e as cinco páginas web (nova senha, termos, privacidade,
                      suporte e exclusão de conta)
  app/migrations/     Alembic, confinado ao schema `medeve`
  tests/              domínio · api · migrations · unidade · teo · avaliação (noturna)
  Dockerfile          a imagem que roda em produção
  docker-compose.yml  API + Postgres descartável

app/
  lib/design/         tokens, ícones e componentes do "Verde Claro"
  lib/dados/          sessão, erros e as fronteiras de plataforma (contatos, fala, loja,
                      anúncios, lembretes, links)
  lib/estado/         provedores e a chamada autenticada
  lib/telas/          telas e fluxos, uma pasta por área; `casca.dart` liga tudo
  pacotes/medeve_api/ client gerado do OpenAPI (não editar à mão)
  test/               tokens · componentes · telas · dados · goldens
  integration_test/   as quatro jornadas em emulador

contrato/openapi.json  o contrato versionado
design/                o design doc, fonte da verdade do layout
docs/                  regras de negócio, estratégia de testes, plano e decisões
scripts/               geração e verificação do contrato, gate de cobertura do app
```

---

## Como o projeto se defende

- **Dinheiro é inteiro em centavos**, do Postgres ao Dart. `float` é proibido.
- **Depois do deploy dá para enxergar**: uma linha de JSON por requisição (rota, status,
  latência), grito quando uma ferramenta do Téo estoura, latência do loop, e o crash do app
  carimbado com a versão instalada.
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
- **O agente não apaga nada sozinho.** Criar e apagar pelo Téo devolvem uma proposta; quem
  executa é o toque da pessoa, por uma rota que não passa pelo modelo. Nenhuma sequência de
  texto — nem um nome de devedor malicioso — vira comando.
- **Nada de plataforma no meio do código.** Contatos, microfone, loja, anúncios, lembretes e
  links vivem atrás de interface, com um duplo de teste do lado de cá. O que é decisão do app
  tem teste; o que é adaptador de três linhas sobre um plugin fica declarado fora da cobertura.
- **Goldens rodam num container com o Flutter fixado**, a mesma imagem no CI e no comando de
  atualizar — golden gerado em máquina diferente compara ruído, não regressão.

Os documentos que mandam no projeto: `design/Me Deve App 1.dc.html` e `Me Deve App 2.dc.html` (layout),
`docs/regras-de-negocio.md` (regras, identificadas `RN-xxx` e citadas nos testes) e
`docs/estrategia-de-testes.html` (como testar). Divergiu deles? O documento vence.

---

## Onde o projeto está

`docs/plano.md` traz o checklist completo. O que falta depende de conta ou credencial que só o
dono do produto cria: usuário restrito no Postgres compartilhado, projeto Firebase para as
notificações, identificadores reais de AdMob e do produto no Play, chaves de Gemini e Resend em
produção, e o segredo de deploy da VM. Até lá o app roda com os identificadores de teste do
Google, o lembrete é local e a validação de compra recusa — que é o padrão seguro.
