# Me Deve — relatório de entrega

O que foi construído, como verificar, e o que ficou de fora e por quê.

---

## 1. O que existe

Um app Android em português brasileiro para anotar dívidas de amigos e família, com backend
próprio. Do zero ao estado atual: 51 módulos Python na API, 64 arquivos Dart no app, 30
operações no contrato, 85 regras de negócio formalizadas e 1 208 testes.

### Backend — `api/`

Python 3.13, FastAPI, SQLAlchemy 2.0 async sobre asyncpg, Pydantic v2, Alembic. Tudo no schema
`medeve` do Postgres, que é compartilhado com outra aplicação do usuário — nenhuma migration sai
dele, e `--autogenerate` continua proibido enquanto não existir o usuário de banco restrito.

- **Domínio puro** (`app/dominio/`): dinheiro em centavos inteiros, status e dias de atraso,
  rateio "mais antiga primeiro", agregações do Resumo. Sem banco e sem rede, com relógio
  injetado e fuso `America/Sao_Paulo`. `float` não aparece em nenhum caminho de dinheiro.
- **Autenticação** escrita à mão: Argon2id, JWT com refresh, sessões revogáveis, "esqueci minha
  senha" por e-mail com página web própria, troca de senha, exclusão de conta pelo app e pela
  web (exigência do Play).
- **Endpoints**: devedores com cursor, dívidas, pagamentos com rateio, quitação, desfazer pelo
  journal, resumo, configurações, assinatura, Téo e exportação em PDF/CSV.
- **Téo**, o assistente: loop server-side com ferramentas, atrás de uma interface de provedor;
  hoje com Gemini. Proposta em duas fases — nada acontece antes da confirmação (RN-171).
- **Assinatura**: o token de compra é validado **no servidor**, contra o Google Play. O cliente
  nunca decide se é Pro.
- **Operação**: uma linha JSON por requisição com rota-molde, status e duração; latência do loop
  do Téo; falha de ferramenta. Nenhum segredo, senha ou id de recurso no log. Limite de
  tentativas em login, "esqueci minha senha", redefinição e cadastro, com balde por origem e
  teto de memória.

### App — `app/`

Flutter 3.41.7, Riverpod, GoRouter, fonte Figtree. As 45 telas do desenho, cada uma com todos os
seus estados: vazio, carregando, erro, sem rede, com dados. Design system tirado dos tokens de
`1b`/`1u` — cores, escala tipográfica de 13 degraus, raios, espaçamento em passos de 4 e alvo
mínimo de 48dp.

Acessibilidade não é enfeite aqui: todo tocável tem rótulo, ação de toque no nó anunciado, anel
de foco de `12d` e 48dp de lado nos dois eixos — e há uma varredura que reprova quem esquecer.

### Fora do código

`docs/regras-de-negocio.md` (85 regras `RN-xxx`, cada uma citada por ao menos um teste),
`docs/decisoes.md` (o que foi decidido sem perguntar, e por quê), `docs/plano.md` (o checklist),
`docs/revisao-adversarial.md` (as rodadas de revisão, achado a achado) e o `README.md` que
sobe tudo numa máquina limpa.

---

## 2. Última execução da suíte

| | Testes | Cobertura | Lint | Tipos |
|---|---|---|---|---|
| API | **581** verdes | **100,00%** linha e ramo | ruff limpo | mypy strict limpo |
| App | **627** verdes | **100,00%** (4 774/4 774 linhas · 1 403/1 403 ramos) | analyze limpo | — |

- Determinismo: a suíte da API passa com `--randomly-seed=1` e `--randomly-seed=2`.
- Contrato: `scripts/verificar_contrato.sh` → *contrato em dia*.
- Goldens: 25 telas, geradas no container com o Flutter fixado → *All tests passed*.
- Cobertura do app com duas dispensas, e só duas: a guarda `if (!mounted) return;` e a linha que
  **declara** um construtor `const`. As duas têm a forma congelada em teste, e o total tem teto.

O gate exige 100% de linha **e de ramo** dos dois lados. O que é sinal — mutantes e a avaliação
do Téo contra o modelo real — roda de madrugada e não reprova ninguém.

---

## 3. Revisão adversarial

Oito rodadas, com revisores que não revisam o que escreveram: fidelidade visual contra o desenho,
conformidade de testes, caça a bugs e completude. **396 achados**, todos fechados, registrados um
a um em `docs/revisao-adversarial.md`.

O que as últimas rodadas ensinaram, e que vale mais que a lista: os defeitos que sobreviveram
mais tempo foram os que a suíte não tinha como ver. Foram encontrados **lendo pixel** (o anel de
foco pintava por trás do botão e o cobria inteiro), **percorrendo a travessia de teclado** (cada
anel virava uma parada morta: 14 TABs sem alcançar o "Entrar" de `8c`), **subindo o
`docker compose` de verdade** (a API subia sem `JWT_SEGREDO` e passava no health check) e
**lendo o arquivo que o deploy usa** em vez do padrão do código (`MEDEVE_DOCS: ${MEDEVE_DOCS:-1}`
ligava a documentação justamente quando a variável não existe, que é o caso da VM).

Cada um desses virou gate: teste que lê os pixels do anel, contagem de paradas de travessia por
tela, teste do `lifespan` e teste do que o `docker compose config` entrega.

A sétima rodada acrescentou a lição mais dura: **três correções da rodada anterior estavam
escritas, revisadas e inertes**. O anel de foco trocava a forma da árvore ao acender e matava o
`FocusNode` que acabara de receber o foco; uma variável declarada dentro do `try` era lida no
`catch` e estourava antes de encerrar a sessão; uma configuração de segurança não chegava ao
container. Os três tinham teste — testes que conferiam a *forma* da correção (a string está lá,
o campo existe), não que ela *acontece*. Os gates foram refeitos para exercitar o
comportamento: o teclado percorre a tela de verdade, o JavaScript servido é executado, e o
`environment:` do compose é conferido contra os campos que precisam vir do ambiente.

---

## 4. Como rodar

Do zero, numa máquina limpa, o `README.md` tem o passo a passo. O resumo:

```bash
# subir tudo
cd api && cp .env.exemplo .env && docker compose up -d --build
# `SMOKE_DOCS_ABERTA=1` porque o `.env.exemplo` liga a documentação para desenvolver; contra a VM
# o smoke roda sem ela e cobra a documentação fechada.
SMOKE_DOCS_ABERTA=1 ../scripts/smoke.sh http://localhost:8000

# o app apontando para a API local
cd ../app && flutter run --dart-define=MEDEVE_API=http://10.0.2.2:8000
```

Verificação completa:

```bash
cd api && uv run ruff check . && uv run mypy . && uv run pytest tests --cov --cov-branch
cd ../app && flutter analyze && flutter test --coverage --branch-coverage
cd .. && python3 scripts/cobertura_app.py && ./scripts/verificar_contrato.sh && ./scripts/goldens.sh
```

O CI em `.github/workflows/ci.yml` roda exatamente isso e bloqueia o merge; `noturno.yml` roda o
que é sinal.

---

## 5. Decisões tomadas sem perguntar

Estão todas em `docs/decisoes.md`, com o motivo. As que mais mudam o resto:

| Decisão | Motivo |
|---|---|
| Package `br.com.medeve.app` | permanente depois de publicar; é o domínio do produto |
| Riverpod + GoRouter | navegação achatada de `1a`, estados de tela explícitos |
| Migrations à mão, sem `--autogenerate` | o usuário de banco restrito ainda não existe |
| `scripts/cobertura_app.py` no lugar do `lcov` | `lcov` ausente na máquina; evita dependência de sistema |
| Postgres 18.3 | fixado na mesma imagem do CI, da VM e dos testes |
| Tema escuro fora do v1 | decisão já registrada no próprio desenho (`12f`) |
| AdMob e Play com IDs de teste | os reais dependem de conta que só o dono cria |

---

## 6. O que ficou de fora, e por quê

Nada disto é escolha de escopo: são coisas que dependem de credencial ou de conta que só o dono
do projeto cria. Cada uma está funcionando de ponta a ponta contra o ambiente de teste do
fornecedor, esperando a chave real:

- Projeto Firebase para FCM — hoje o lembrete é local, reagendado na abertura do app.
- IDs reais de AdMob e o produto no Play Console.
- Chaves de Gemini e Resend em produção.
- Usuário Postgres restrito ao schema `medeve` — enquanto não existir, `--autogenerate` fica
  proibido.
- Confirmar se o backup do Postgres cobre este banco.
- Segredo de deploy na VM: o workflow está escrito e o smoke com volta atrás também.
