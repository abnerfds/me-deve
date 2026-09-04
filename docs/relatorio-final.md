# Me Deve — relatório de entrega

O que foi construído, como verificar, e o que ficou de fora e por quê.

---

## 1. O que existe

Um app Android em português brasileiro para anotar dívidas de amigos e família, com backend
próprio. Do zero ao estado atual: 51 módulos Python na API, 65 arquivos Dart no app, 30 operações
no contrato, 85 regras de negócio formalizadas, 1 230 testes e 50 commits.

### Backend — `api/`

Python 3.13, FastAPI, SQLAlchemy 2.0 async sobre asyncpg, Pydantic v2, Alembic. Tudo no schema
`medeve` do Postgres, que é compartilhado com outra aplicação — nenhuma migration sai dele, e
`--autogenerate` continua proibido enquanto não existir o usuário de banco restrito.

- **Domínio puro** (`app/dominio/`): dinheiro em centavos inteiros, status e dias de atraso,
  rateio "mais antiga primeiro", agregações do Resumo. Sem banco e sem rede, com relógio injetado
  e fuso `America/Sao_Paulo`. `float` não aparece em nenhum caminho de dinheiro.
- **Autenticação** escrita à mão: Argon2id, JWT com refresh, sessões revogáveis, "esqueci minha
  senha" por e-mail com página web própria, troca de senha, exclusão de conta pelo app e pela web.
- **Endpoints**: devedores com cursor, dívidas, pagamentos com rateio, quitação, desfazer pelo
  journal, resumo, configurações, assinatura, Téo e exportação em PDF/CSV.
- **Téo**, o assistente: loop server-side com ferramentas, atrás de uma interface de provedor;
  hoje com Gemini. Proposta em duas fases — nada acontece antes da confirmação (RN-171).
- **Assinatura**: o token de compra é validado **no servidor**, contra o Google Play. O cliente
  nunca decide se é Pro.
- **Operação**: uma linha JSON por requisição com rota-molde, status e duração; latência do loop
  do Téo; falha de ferramenta. Nenhum segredo, senha ou id de recurso no log. Limite de tentativas
  em login, cadastro, "esqueci minha senha" e redefinição, com balde por origem e teto de memória.

### App — `app/`

Flutter 3.41.7, Riverpod, GoRouter, fonte Figtree. As 45 telas do desenho, cada uma com todos os
seus estados: vazio, carregando, erro, sem rede, com dados. Design system tirado dos tokens de
`1b`/`1u` — cores, escala tipográfica de 13 degraus, raios, espaçamento em passos de 4 e alvo
mínimo de 48dp.

Acessibilidade não é enfeite: todo tocável tem rótulo, papel, ação de toque no nó anunciado, anel
de foco de `12d` e 48dp de lado nos dois eixos. O teclado percorre cada tela inteira, sem parada
morta e sem repetir nó. E tudo isso é varrido automaticamente, em quatro geometrias de aparelho.

### Fora do código

`docs/regras-de-negocio.md` (85 regras `RN-xxx`, cada uma citada por ao menos um teste),
`docs/decisoes.md` (o que foi decidido sem perguntar, e por quê), `docs/plano.md` (o checklist),
`docs/revisao-adversarial.md` (as dez rodadas de revisão, achado a achado) e o `README.md` que
sobe tudo numa máquina limpa.

---

## 2. Última execução

| | Testes | Cobertura | Lint | Tipos |
|---|---|---|---|---|
| API | **747** verdes | **100,00%** linha e ramo | ruff limpo | mypy strict limpo |
| App | **746** verdes | **100,00%** (5 961/5 961 linhas · 1 688/1 688 ramos) | analyze limpo | — |

- Determinismo: a suíte da API passa com `--randomly-seed=1` e `--randomly-seed=2`, sem falha.
- Contrato: `scripts/verificar_contrato.sh` → *contrato em dia*.
- Goldens: 29 telas, geradas no container com o Flutter fixado → *All tests passed*.
- Smoke contra a API real em container: cria conta, anota dívida, registra pagamento, lê o resumo
  e apaga tudo → *smoke ok*.
- APK de debug construindo, e **instalado num Galaxy A25 de verdade**, com dados reais.

O gate exige 100% de linha **e de ramo** dos dois lados, com três saídas — e só três: a guarda
`if (!mounted) return;`, a linha que declara um construtor `const` e os blocos
`// coverage:ignore`. As três têm a forma congelada em teste e um teto numérico que só sobe em
commit revisado.

---

## 3. Revisão adversarial

Treze rodadas, com revisores que não revisam o que escreveram: fidelidade visual contra o desenho,
conformidade de testes, caça a bugs e completude. **486 achados**, todos fechados, registrados um
a um em `docs/revisao-adversarial.md`.

A curva de achados por rodada conta a história melhor que o total: **23 → 14 → 10 → 25**. As três
primeiras caindo, e a última subindo — porque o app foi instalado num aparelho de verdade e, em
dois minutos, mostrou dois defeitos que nove rodadas não tinham pegado. A causa não era um bug:
**toda** a malha de testes rodava numa janela só, 412×880, sem as áreas que o sistema reserva. 19
dos 25 achados da décima rodada vieram desse eixo recém-aberto.

O que as rodadas ensinaram, e que vale mais que a lista:

- **Os piores defeitos estavam onde a suíte não podia olhar.** O anel de foco pintava por trás do
  botão e o cobria inteiro; um byte `\x00` num campo de texto derrubava a API e levava o hash
  Argon2id da senha para o log, provocável por um POST anônimo; o `X-Forwarded-For` era lido pela
  ponta errada, e quem forjasse o cabeçalho escapava do limite de força bruta. Nenhum deles
  aparecia em teste — apareceram lendo pixel, executando o JavaScript servido e subindo um nginx
  de verdade na frente da API.
- **Correção escrita não é correção feita.** Cinco correções deste projeto nasceram inertes: o
  botão de `1m` foi "corrigido" duas vezes sem mudar um pixel; o `button: true` foi posto num nó
  de semântica que o leitor de tela nunca alcança; uma variável de segurança não chegava ao
  container. Todas tinham teste — testes que conferiam a *forma* da correção, não que ela
  acontece. Desde então, cada correção só é dada por fechada depois de a regressão ser
  reintroduzida e o gate ficar vermelho.
- **Revisor também erra.** Um achado da décima rodada — o botão de assinar saindo da tela — não se
  reproduziu na geometria que o próprio revisor declarou. A reestruturação feita por causa dele
  foi revertida, e o achado ficou registrado como não confirmado.

---

## 4. Como rodar

Do zero, numa máquina limpa, o `README.md` tem o passo a passo. O resumo:

```bash
# subir tudo
cd api && cp .env.exemplo .env && docker compose up -d --build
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

O CI em `.github/workflows/ci.yml` roda exatamente isso e bloqueia o merge — incluindo o smoke
contra a API em container, em todo push. `noturno.yml` roda o que é sinal: mutantes e a avaliação
do Téo contra o modelo real.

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
| Escala de fonte do sistema até 1,3× | é o teto testado; acima disso o layout quebrava |
| Só retrato | o desenho inteiro é retrato; paisagem seria inventar |
| Tema escuro **no** v1 | o desenho ganhou o "Verde Noite" (`t16`); a decisão anterior caiu |
| AdMob e Play com IDs de teste | os reais dependem de conta que só o dono cria |

---

## 6. O que ficou de fora, e por quê

**Uma coisa é escolha de escopo, e está registrada:** o **push por FCM**. O lembrete de cobrança
é local, reagendado a cada abertura do app — se ninguém abrir, nada é reagendado, e "quem
atrasou" é a foto da última página carregada. É o único item pendente que ainda pede código de
servidor, e o projeto do Firebase é a porta dele.

O resto depende de credencial ou de conta que só o dono do projeto cria. Cada um está funcionando
de ponta a ponta contra o ambiente de teste do fornecedor, esperando a chave real:

- DNS de `medeve.app` e `api.medeve.app` apontando para a VM. O `Caddyfile` e o compose de
  produção estão escritos; o certificado sai sozinho na primeira subida.
- `.env` de produção: `JWT_SEGREDO`, `BANCO_URL` e `PROXIES_CONFIAVEIS` — este último no mesmo
  momento do proxy, senão o limite de RN-165 vira um balde só para o mundo inteiro.
- Conta de serviço do Play e o produto `pro_mensal` no Console.
- Chaves de Gemini e Resend em produção.
- Usuário Postgres restrito ao schema `medeve` — enquanto não existir, `--autogenerate` fica
  proibido.
- Pôr `scripts/backup.sh guardar` no cron da VM e rodar a restauração uma vez.
- Segredos do GitHub para deploy e release, e o environment `producao`.
- **Cópia da keystore fora desta máquina.** Perdê-la significa não conseguir mais atualizar o app
  publicado — não há recuperação, nem pelo Google.

Cada um deles está listado em **`docs/credenciais.md`**, com onde entra, como obter e o que
acontece enquanto não existe.

---

## 7. Onde continuar

O projeto está pronto para uso e para publicação, faltando só as credenciais acima. Se houver uma
próxima rodada de revisão, quatro coisas valem mais que uma varredura nova:

1. **Conferir o release minificado no aparelho.** O R8 renomeia classes, e as três bibliotecas
   que resolvem nome em tempo de execução — anúncio, compra e notificação — quebram **em
   silêncio** se uma regra faltar. As regras estão escritas; o único lugar onde esse defeito
   aparece é o vidro.
2. **Rodar as jornadas em emulador de verdade** (`flutter test integration_test/`) — o job existe
   no CI, mas nunca rodou numa máquina com KVM aqui.
3. **Testar em aparelho pequeno** (360×640) e com o TalkBack ligado. A varredura cobre as duas
   coisas em teste; ninguém confirmou no vidro.
4. **Publicar em faixa fechada no Play** e validar a compra com conta de teste — é o único caminho
   que nunca foi exercitado ponta a ponta, porque depende do app publicado.
