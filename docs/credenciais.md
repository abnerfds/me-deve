# Credenciais e identificadores que faltam

Tudo que hoje roda com valor de teste, vazio ou de exemplo — e o que acontece se ficar assim.

Nada aqui é decisão de implementação pendente: o código dos dois lados está pronto e testado
contra o ambiente de teste de cada fornecedor. O que falta é a chave, que só quem tem a conta
cria.

**Resumo:** são **17 valores** em quatro lugares — 3 no AdMob, 3 no Play, 5 na VM (`.env` da API),
4 nos segredos do GitHub e 2 no Firebase (quando houver push). Sem nenhum deles o app funciona;
cada um destrava uma parte.

**Já resolvidos:** os 3 do AdMob e a `GEMINI_API_KEY` (o Téo responde de verdade).

---

## 1. AdMob — 2 anúncios para criar, 3 identificadores no total

**Você cria duas unidades de anúncio** — uma *Banner* e uma *Interstitial*. O terceiro
identificador, o do app, o AdMob já entrega quando você registra o app lá: não se cria, só se
copia.

Os outros quatro formatos que o painel oferece não servem aqui: *rewarded* e *rewarded
interstitial* exigem dar algo em troca de assistir (não há o quê); *native advanced* precisa de um
layout próprio que o desenho não tem; e *app open* aparece na abertura, atrapalhando justamente
quem abre o app para anotar uma dívida rápido.

Hoje o app usa os **IDs oficiais de teste do Google**, que mostram sempre o anúncio de teste. Isso
é de propósito: publicar com ID real em build de desenvolvimento gera impressão inválida e pode
custar a conta.

| O que | Onde está hoje | Onde entra o real |
|---|---|---|
| **ID do app** — não se cria | ✅ `ca-app-pub-3678564207241079~4598785165` | `app/android/app/src/main/AndroidManifest.xml` |
| **Unidade Banner** — criar | ✅ `ca-app-pub-3678564207241079/3778808888` | `scripts/build_app.sh`, `MEDEVE_ADMOB_FAIXA` |
| **Unidade Interstitial** — criar | ✅ `ca-app-pub-3678564207241079/9294754240` | `scripts/build_app.sh`, `MEDEVE_ADMOB_INTERSTICIAL` |

O ID do app é o único que fica **dentro** do repositório, porque o Android o exige no manifesto —
e ele não é segredo: aparece em qualquer APK. Os dois de unidade entram por `--dart-define`, via
`scripts/build_app.sh`, então o mesmo código serve para teste e produção: `flutter run` continua
mostrando anúncio de teste, e só o build de produção mostra anúncio real. Isso protege de clicar
no próprio anúncio sem querer, que o Google trata como clique inválido.

**Ao criar cada unidade:** deixe *Partner bidding* **desmarcado** (é para quem usa outra
plataforma de mediação, e não dá para desfazer) e não configure limite de frequência no painel —
o app já limita o intersticial a um a cada 3 minutos (RN-151), e os dois limites se somariam.

**Depois de criar:** a unidade pode levar até uma hora para começar a servir anúncios. Espaço em
branco no começo é isso, não o app.

**Feito.** Os três identificadores estão no lugar; o AdMob não pede mais nada. O que falta para o
anúncio render é o app publicado.

**Cuidado:** a faixa é pedida como `largura da tela × 50dp` (`12f`); se você criar a unidade como
"adaptativa ancorada" no painel, tudo bem — o tamanho pedido é o do código, não o do painel.

---

## 2. Google Play — 3 coisas

| O que | Hoje | Onde entra |
|---|---|---|
| **ID do produto** (assinatura) | `pro_mensal` | `--dart-define=MEDEVE_PRODUTO_PRO=...`, e o mesmo valor precisa existir no Play Console |
| **Nome do pacote** | `br.com.medeve.app` | já fixado em `app/android/app/build.gradle.kts` e em `PLAY_PACOTE` na API |
| **Conta de serviço** (JSON) | vazio | `PLAY_CONTA_DE_SERVICO` no `.env` da API — o JSON inteiro, numa linha, entre aspas simples (`jq -c . chave.json`) |

**Como obter a conta de serviço:** no Google Cloud, ativar a *Google Play Android Developer API*
e criar a conta de serviço com uma chave JSON; no Play Console, Users and permissions → convidar o
e-mail dela com *View financial data…* e *Manage orders and subscriptions* no app. O passo a passo
está em `lancamento.md` §1.4.

**Sem isso:** a tela do plano abre e o botão leva ao Play, mas a validação da compra recusa — de
propósito. O servidor **nunca** concede Pro por omissão (RN-140): sem credencial, ninguém vira
assinante nem por engano.

**Ordem importa:** o produto precisa existir no Play Console *antes* de a compra ser testável, e o
app precisa estar publicado em ao menos uma faixa (interna serve) para o fluxo de compra rodar.

---

## 3. VM de produção — `.env` da API, 5 valores

O arquivo nunca entra no repositório. O de produção mora no secret `ENV_PRODUCAO` do GitHub
(§4), e o deploy o grava na VM a cada subida; a cópia de trabalho fica em
`~/.keystores/me-deve/env-producao`. `api/.env.exemplo` é o modelo.

| Variável | Hoje | O que destrava | Obrigatória? |
|---|---|---|---|
| `BANCO_URL` | exemplo local | o banco, rodando fora do compose | só no desenvolvimento — na VM o compose a monta com `BANCO_SENHA` |
| `BANCO_SENHA` | vazio | a senha do Postgres do Me Deve na VM | **sim em produção** — `openssl rand -hex 24`; o compose recusa subir sem |
| `JWT_SEGREDO` | texto de exemplo | assinatura dos tokens | **sim** — mínimo de 32 caracteres, e a API recusa subir sem |
| `RESEND_API_KEY` | vazio | o e-mail de "esqueci minha senha" | **sim em produção** — o compose da VM recusa subir sem |
| `GEMINI_API_KEY` | vazio | as respostas do Téo | **sim em produção** — idem |
| `PLAY_CONTA_DE_SERVICO` | vazio | validar o Pro e cancelar ao excluir a conta | **sim em produção** — idem |
| `PROXIES_CONFIAVEIS` | vazio | o limite de tentativas atrás do proxy | não na VM: o compose de produção já usa o gateway por onde o nginx chega (`10.77.0.1`) |
| `COMANDOS_DO_TEO_PRO_POR_DIA` | `100` | o teto diário do Téo para quem assina (RN-153) | não |
| `RTDN_AUDIENCIA` | vazio | os avisos do Play na hora — reembolso corta o Pro (RN-154) | não; vazio, a reconferência por vencimento segue valendo |
| `RTDN_CONTA` | vazio | idem: a conta de serviço da assinatura do Pub/Sub | idem |
| `ASSETLINKS_SHA256` | as 3 digitais da chave de assinatura do Play, separadas por vírgula (Console → Protected with Play → App signing → "Copy all certificate fingerprints", SHA-256) | o link do convite abrir o app direto (App Link, `49a`) | sim antes de publicar a versão com o convite: no Android 11 ou anterior a verificação só roda na instalação, e quem instalar com a lista vazia fica sem App Link até a próxima atualização. Vazia, o link abre a página `/convite` |
| `BACKUP_SENHA` | vazio | criptografa o backup que vai para fora da VM | sim, com o bucket — **e no cofre**: sem ela, nenhum backup abre |
| `R2_BACKUP_ACCESS_KEY_ID`, `R2_BACKUP_SECRET_ACCESS_KEY`, `R2_BACKUP_ENDPOINT`, `R2_BACKUP_BUCKET` | vazio | a cópia do backup no Cloudflare R2 (`lancamento.md` §4) | sem elas, só a cópia local; com parte delas, o backup da noite dá erro |

Sobre `JWT_SEGREDO` e `PROXIES_CONFIAVEIS`, que são as que mais dão problema se passarem batido:

- **`JWT_SEGREDO`**: gere com `openssl rand -base64 48`. Um segredo versionado assina token que
  qualquer pessoa com acesso ao código forja. A API se recusa a subir com ele vazio ou curto — e
  isso é conferido no health check, não só na primeira requisição.
- **`PROXIES_CONFIAVEIS`**: quem escreve o `X-Forwarded-For` — o nginx da VM, na frente da
  API. Na VM ele já vem certo; só defina se o proxy mudar. **Com o valor errado, o `X-Forwarded-For` é ignorado e o limite de força bruta de RN-165
  passa a valer para o mundo inteiro junto**: dez senhas erradas de qualquer pessoa trancam o
  login do app para todos.

  Com o `docker-compose.producao.yml` deste repositório o valor já vem como **`10.77.0.1`** — o
  gateway da rede `frente`, por onde chega o nginx, que fala com `127.0.0.1:8000` —, sem nada
  no `.env`. A faixa da rede (`/24`) não: ela inclui os containers. Atrás de Cloudflare, defina o
  IP (ou a faixa) dele também, separando por vírgula.

Também no `.env`, opcionais com padrão sensato: `MEDEVE_DOCS` (deixe **fora** do arquivo em
produção — a documentação aberta entrega o mapa da API), `RESEND_REMETENTE`, `URL_DO_APP`,
`GEMINI_MODELO`, `PLAY_PACOTE`.

---

## 4. GitHub — 7 segredos do deploy

Os do deploy no ambiente `producao` (Settings → Environments → `producao`); os dois de sinal, em
Settings → Secrets and variables → Actions. Como criar a chave e o token: `lancamento.md` §5.

| Segredo | Para quê | Sem ele |
|---|---|---|
| `VM_HOST` | endereço da VM | o job de deploy não roda |
| `VM_USUARIO` | usuário SSH — `deploy` | idem |
| `VM_CHAVE_SSH` | chave privada só da pipeline (`deploy-vm`) | idem |
| `MEDEVE_API_URL` | `https://api.medeve.atoslogos.com`, para o smoke pós-deploy | idem |
| `OCI_USUARIO` | login do registry: `grz6egart44y/medeve-ci` | a imagem não é publicada nem baixada |
| `OCI_TOKEN` | *auth token* do usuário `medeve-ci` da OCI | idem |
| `ENV_PRODUCAO` | o `.env` de produção inteiro (§3) — `gh secret set ... < env-producao` | o deploy não sobe: a API fica sem senhas |
| `GEMINI_API_KEY` | avaliação noturna do Téo contra o modelo real | o job noturno pula |
| `DUMP_ANONIMIZADO_URL` | dump para testar migration sobre dados reais | o job pula, com aviso |

Os dois últimos são **sinal**, não gate: não bloqueiam merge nenhum.

---

## 5. Firebase — 2 arquivos, quando houver push

Hoje o lembrete de cobrança é **local**, reagendado na abertura do app. Funciona, com uma
limitação honesta: só reagenda quando alguém abre o app.

Para push de verdade (o servidor avisando a qualquer hora quem está atrasado):

1. Criar projeto no Firebase, adicionar app Android com o pacote `br.com.medeve.app`.
2. Baixar `google-services.json` → `app/android/app/`.
3. Chave do servidor (ou credencial do Admin SDK) → nova variável no `.env` da API.

Isso é o único item da lista que ainda **pede código**: o envio pelo servidor não existe.

---

## 6. Assinatura do APK — feito, com uma coisa para você fazer

A chave de publicação existe: `~/.keystores/me-deve/medeve.jks` (PKCS12, RSA 2048, válida por 10 000 dias,
alias `medeve`), com a senha em `~/.keystores/me-deve/key.properties`. O Gradle a procura primeiro em
`app/android/key.properties` e depois em `~/.keystores/me-deve/`; sem nenhum dos dois, o release volta a
assinar com a de debug para `flutter run --release` continuar funcionando, e
`scripts/build_app.sh appbundle` recusa antes de gastar o build. `.gitignore` recusa `*.jks` e
`key.properties`.

Impressão SHA-256 do certificado:
`BD:BB:76:A6:64:F6:5E:5D:13:A0:4D:A2:0F:87:53:47:C4:28:CC:B3:37:D4:DB:A9:0B:50:B9:23:3A:D3:9E:C2`

**O que falta é seu, e não dá para eu fazer: guardar uma cópia dos dois arquivos fora desta
máquina.** Perder a keystore significa não conseguir mais atualizar o app publicado — não há
recuperação, nem pelo Google. Um pendrive ou um cofre de senhas resolve.

**Para o CI publicar sozinho**, `release.yml` pede dois segredos no GitHub:

| Segredo | Como obter |
|---|---|
| `ANDROID_KEYSTORE` | `base64 -w0 ~/.keystores/me-deve/medeve.jks` |
| `ANDROID_KEYSTORE_SENHA` | a linha `storePassword` de `~/.keystores/me-deve/key.properties` |

---

## 7. Endereços `api.medeve.atoslogos.com` e `medeve.atoslogos.com`

O Me Deve não tem domínio próprio: são subdomínios do domínio que já existe — `api.` para o app,
o outro para as páginas —, e hoje os dois chegam à mesma API.

O app e o e-mail já usam estes endereços; eles precisam existir quando o app for publicado, porque
o Play exige política de privacidade acessível:

- `https://medeve.atoslogos.com/termos` e `/privacidade` — exigência do Play
- `https://medeve.atoslogos.com/suporte`
- `https://medeve.atoslogos.com/excluir-conta` — exigência do Play (exclusão de conta pela web)
- `https://api.medeve.atoslogos.com` — o app aponta para cá por padrão

**As quatro páginas já existem** e são servidas pela própria API (`app/rotas/paginas.py`) — basta
os dois registros A apontarem para a VM. O e-mail sai como `ola@medeve.atoslogos.com`, depois de o
subdomínio ser verificado no Resend (`lancamento.md` §2).

---

## Ordem sugerida

O passo a passo, com os comandos, está em `lancamento.md`. Resumindo a ordem:

1. **Cópia da keystore** fora desta máquina.
2. **Play Console**: app, produto `pro_mensal` com a oferta do mês grátis, conta de serviço,
   testadores e a faixa interna com o primeiro `.aab` à mão.
3. **Subdomínio** apontando para a VM, antes do certbot.
4. **VM**: o Postgres próprio do Me Deve e o `.env` com `BANCO_SENHA`,
   `JWT_SEGREDO`, `RESEND_API_KEY`, `GEMINI_API_KEY` e `PLAY_CONTA_DE_SERVICO`. Desde a Fase 3,
   **a produção não sobe sem qualquer uma delas**.
5. **Backup** no cron, e uma restauração de verdade.
6. **AdMob**: os três IDs — os anúncios passam a render.
7. **GitHub**, para o deploy e o release automáticos.
8. **Firebase**, se e quando o push valer o trabalho.
