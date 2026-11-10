# Roteiro de lançamento — o que só você pode fazer

O código está pronto para produção (revisões AD a AF em `revisao-adversarial.md`). O que falta
depende das suas contas: Play Console, domínio, a VM e o Google Cloud. Este roteiro está na ordem
em que uma etapa destrava a seguinte. O *quê* de cada credencial está em `credenciais.md`; aqui
está o *como*, com os comandos.

---

## 0. Antes de tudo — a cópia da keystore

Copie `~/.keystores/me-deve/medeve.jks` e `~/.keystores/me-deve/key.properties` para fora desta máquina (cofre de
senhas, pendrive). **Sem eles não há atualização do app publicado, nunca mais** — nem o Google
recupera. São cinco minutos; faça antes de subir o primeiro `.aab`.

---

## 1. Play Console (conta empresarial)

1. **Criar o app** com o pacote `br.com.medeve.app`.
2. **Países:** só Brasil no v1. O app não pede consentimento de anúncios (UMP), que é exigido no
   Espaço Econômico Europeu e no Reino Unido.
3. **Produto `pro_mensal`** (Monetizar → Assinaturas):
   - plano-base mensal, R$ 7,99, renovação automática;
   - uma oferta nesse plano com **fase grátis de 1 mês**, elegível para "novos clientes" →
     "nunca teve nenhuma assinatura" (não só "esta": um produto novo não daria outro mês grátis).
   - **Feito em 2026-10-19:** `pro_mensal` → plano `mensal` (R$ 7,99, só Brasil) → oferta
     `mes-gratis`, os três ativos.
   O app vende a oferta grátis quando o Google a oferece àquela conta, e mostra o preço da fase
   que se repete (`indiceDaOferta` e `precoRecorrente` em `app/lib/dados/loja.dart`).

   **Monte exatamente assim:** um plano-base só (mensal), e uma oferta grátis só, com
   elegibilidade "novos clientes". A escolha do app conta com isso. Uma segunda oferta grátis,
   um plano anual ou uma oferta "determinada pelo desenvolvedor" (que o Google devolve a todos,
   inclusive a quem já usou o teste) fariam o app vender a oferta errada.
4. **Conta de serviço** — o Console não tem mais "Acesso à API"; são duas metades:
   - **Google Cloud** (projeto `me-deve`, o mesmo do Pub/Sub do passo 6): ativar a *Google Play
     Android Developer API*; IAM → Service Accounts → criar `medeve-api`, sem papéis; Keys → JSON.
     Guardar em `~/.keystores/me-deve/play-conta-de-servico.json` (segredo; entra no backup).
   - **Play Console** → Manage account → Users and permissions → Invite new users: o e-mail da
     conta de serviço, com permissão no app Me Deve para *View financial data, orders, and
     cancellation survey responses* e *Manage orders and subscriptions*. Pode levar até 24 h para
     valer. O JSON vai para o `.env` de produção, o secret `ENV_PRODUCAO` (passo 3.3).
5. **Testadores de licença** (Manage account → Play apps settings → License testing): o seu e-mail. Para eles a
   assinatura de teste renova a cada 5 minutos, sem cobrança — é o que permite ver a renovação
   em meia hora (passo 7).
6. **Faixa de teste interno** e o **primeiro `.aab` enviado à mão**. A API do Play recusa
   publicar por automação um app que ainda é rascunho. O `.aab` leva gravado o endereço da API:
   **gere de novo a cada mudança de endereço**, com um `versionCode` maior que o último enviado
   (o Play não aceita repetir) — `MEDEVE_BUILD=2 scripts/build_app.sh appbundle`, e o arquivo sai
   em `app/build/app/outputs/bundle/release/app-release.aab`. O enviado em 2026-10-19 (versão 1)
   aponta para `api.medeve.app`, que não é seu: substitua-o pela versão 2 antes de instalar.
7. **Ficha da loja:** política de privacidade `https://medeve.atoslogos.com/privacidade` e exclusão de conta
   `https://medeve.atoslogos.com/excluir-conta`. Elas só respondem depois dos passos 2 e 3. No formulário
   de Segurança dos dados, declare o que a política diz: AdMob (identificador de publicidade,
   IP), voz pelo reconhecimento do Android, Gemini, e-mail pelo Resend — e **Contatos**: o nome
   escolhido no seletor da agenda (`1g`) vai para o servidor como nome do devedor. Sem isso, o
   Play rejeitou a versão 29892956 em 2026-11-02 ("Contacts Data Type").

   **Com o acompanhamento (versão que traz o "Eu devo"):** revise três respostas no Console,
   em Política do app → Segurança dos dados, antes de enviar a versão.
   - **Informações pessoais → Endereço de e-mail:** já declarado. Acrescente a finalidade
     *Funcionalidade do app*: o e-mail de quem é convidado fica guardado enquanto o convite
     está aberto, e o próprio e-mail da conta recebe o código de confirmação.
   - **Informações pessoais → Nome:** já declarado. O nome da conta passa a aparecer para a
     outra conta do vínculo, mas por ação de quem convida e de quem aceita. O Play não conta
     transferência iniciada pelo usuário como *compartilhamento*, então a resposta continua
     "coletado, não compartilhado".
   - **Informações financeiras → Outras informações financeiras** (as dívidas e os
     pagamentos): idem, coletadas, não compartilhadas com terceiros. A conta que acompanha vê
     só porque quem emprestou convidou e ela aceitou.

   A política em `/privacidade` já descreve o acompanhamento (seção "Acompanhar dívidas entre
   duas contas"); o Console tem de dizer a mesma coisa que ela.

---

## 2. Domínio — o subdomínio e o e-mail de envio

O Me Deve não tem domínio próprio: mora em subdomínios do domínio que já existe.

| Nome | Para quê |
|---|---|
| `api.medeve.atoslogos.com` | a API — é o que o app chama, e fica gravado no APK |
| `medeve.atoslogos.com` | as páginas da loja (termos, privacidade, exclusão de conta) e, um dia, um site |

Hoje os dois chegam à mesma API. Separados desde já, um site pode ocupar o segundo sem que o app
instalado perceba.

O DNS é a lista que traduz um nome para o endereço da máquina. No painel do domínio (Hostinger →
DNS do `atoslogos.com`), **dois registros A**, os dois com valor `136.248.109.119` (a VM
`oci-apps-prod`): nomes `api.medeve` e `medeve`. Nada do que já existe muda. **Feito em
2026-10-19.** Confira:

```
getent hosts api.medeve.atoslogos.com medeve.atoslogos.com      # os dois em 136.248.109.119
```

**Faça isto antes do certbot (passo 3.5).** Para emitir o certificado, o Let's Encrypt acessa o
domínio e confere que ele chega à VM. Com o DNS errado a emissão falha, e há limite de
tentativas por semana.

**O e-mail que sai.** O "esqueci minha senha" é enviado pelo Resend como
`ola@medeve.atoslogos.com`, e o Resend só envia de domínio verificado. No painel do Resend →
Domains → **Add domain** → `medeve.atoslogos.com`. Ele lista registros (TXT e MX, com nomes
terminando em `.medeve`); crie cada um no DNS da Hostinger, exatamente como ele mostra, e clique
em **Verify**. Os registros ficam todos dentro de `medeve.`: o e-mail do `atoslogos.com` não é
tocado.

**O e-mail de suporte** é, por ora, `abnerferreira84@gmail.com` (`CONTATO` em
`api/app/rotas/paginas.py` e no perfil de pagamentos do Google). Provisório: trocar por um
endereço do domínio quando houver encaminhamento.

---

## 3. A VM (`oci-apps-prod`)

A VM é a mesma do Atos Logos, que **não é tocado**: o Me Deve tem banco próprio (container
`banco`, sem porta publicada) e entra no nginx que já atende a 443 com um arquivo próprio.

Dois usuários: os comandos marcados **(admin)** precisam de `sudo` e rodam como o seu usuário
administrador (`abner`); os outros rodam como `deploy`, que está no grupo `docker`.

### 3.1 As portas

Nada a abrir: a 80 e a 443 já estão abertas (são do nginx). A 8000 da API fica presa a
`127.0.0.1` pelo compose de produção, e o banco não publica porta nenhuma.

### 3.2 A pasta

Na VM não há código, nem build, nem passo à mão: o deploy (§5) constrói a imagem no GitHub,
publica no registry da OCI, e a cada deploy copia para `/home/deploy/medeve` — que ele mesmo cria
no primeiro — os dois arquivos do compose, o `backup.sh`, o `implantar.sh` e o `.env`. A casa do
`deploy` já é `750`: ninguém de fora entra.

### 3.3 O `.env`

Ele mora no GitHub, no secret `ENV_PRODUCAO` do ambiente `producao`, e o deploy o grava na VM
com `600` (só o `deploy` lê). O conteúdo é o `~/.keystores/me-deve/env-producao`, enviado da sua
máquina sem passar pela tela nem pelo chat:

```
gh auth switch -u abnerfds        # a conta dona do repositório
gh secret set ENV_PRODUCAO --env producao --repo abnerfds/me-deve < ~/.keystores/me-deve/env-producao
```

Trocar uma chave é editar o arquivo local, repetir o `gh secret set` e rodar o Deploy de novo —
nunca editar o `.env` na VM, que o deploy seguinte regrava. E o rollback **não** devolve o `.env`
anterior: segredo não anda com versão de código, e uma chave revogada não pode voltar porque a
imagem voltou.

O que ele tem que ter:

| Variável | Valor |
|---|---|
| `BANCO_SENHA` | `openssl rand -hex 24` — só letras e números, porque entra na URL do banco |
| `JWT_SEGREDO` | `openssl rand -base64 48` |
| `RESEND_API_KEY` | a chave do Resend |
| `TEO_PROVEDOR` | quem atende o Téo: `gemini` (padrão), `openai` ou `claude` |
| a chave desse provedor | `GEMINI_API_KEY`, `OPENAI_API_KEY` ou `ANTHROPIC_API_KEY` — só a dele é obrigatória: sem ela a API recusa subir. A do Claude vem de uma organização da empresa; o modelo padrão é o Haiku 5.5 (`ANTHROPIC_MODELO`). A política de privacidade nomeia o provedor sozinha; a Segurança dos dados do Play, não — atualize no Console |
| `PLAY_CONTA_DE_SERVICO` | `'` + a saída de `jq -c . chave.json` + `'` (aspas simples, uma linha) |
| `MEDEVE_DOCS` e `BANCO_URL` | **apague as linhas** — a documentação aberta entrega o mapa da API, e a URL do banco é montada pelo compose |

**Duas armadilhas.** O `JWT_SEGREDO` do exemplo tem tamanho suficiente para passar na
validação, e é público: troque-o sempre. E a `BANCO_SENHA` só vale **quando o volume do banco
nasce**: o Postgres grava a senha dentro do banco na primeira subida e depois ignora a variável.
Trocá-la só no secret faz a API chegar com a senha nova a um banco que só conhece a antiga — e
ser recusada. Para trocar de verdade: `ALTER USER medeve PASSWORD '...'` dentro do banco, depois
o secret, depois o Deploy.

`PROXIES_CONFIAVEIS` não precisa: a produção já confia no gateway por onde o nginx chega
(`10.77.0.1`). Faltando qualquer obrigatória, o `docker compose` recusa subir e diz qual — e a
conta de serviço do Play (passo 1.4) é uma delas: faça-a antes.

O commit que está no ar fica em `/home/deploy/medeve/.versao`.

### 3.4 Primeira subida

É o próprio deploy. Antes, o 3.5 (o smoke do deploy chama o endereço público) e os segredos do
§5. Então, em Actions → **Deploy** → *Run workflow*: ele constrói a imagem, a VM baixa, o banco
sobe vazio, a migration cria o schema e as tabelas, e a API sobe. A migration vem **antes** de a
API subir, num passo separado — é isso que deixa o rollback seguro (seção AF da revisão).

Para olhar à mão, como `deploy`:

```
cd /home/deploy/medeve
C="docker compose -f api/docker-compose.yml -f api/docker-compose.producao.yml"
$C ps
$C logs --tail 100 api
curl -s http://127.0.0.1:8000/saude                 # {"status":"ok",...}, direto na API
```

**Cuidado com `down -v`:** o `-v` apaga os volumes — o do banco é onde moram os dados. Para
parar, `$C stop`; para recriar sem perder nada, `$C up -d`.

### 3.5 O nginx e o certificado

O nginx escolhe o site pelo domínio pedido: o arquivo do Atos (`sites-available/api`) fica como
está, e o Me Deve ganha o dele. O `api/nginx/medeve.conf` do repositório é a cópia que vale,
inteira, com o HTTPS: na VM ele é copiado como está, e **nunca editado lá**.

Uma vez, nesta ordem — o certificado primeiro, porque o arquivo aponta para ele:

```
sudo certbot certonly --nginx --cert-name medeve -d api.medeve.atoslogos.com -d medeve.atoslogos.com --deploy-hook "systemctl reload nginx"   # (admin)
scp api/nginx/medeve.conf oci-apps-prod-abner:/tmp/medeve.conf   # sua máquina, na raiz do repositório
sudo install -m 644 /tmp/medeve.conf /etc/nginx/sites-available/medeve && rm /tmp/medeve.conf   # (admin)
sudo ln -s /etc/nginx/sites-available/medeve /etc/nginx/sites-enabled/medeve          # (admin)
sudo nginx -t && sudo systemctl reload nginx                                           # (admin)
```

- `certonly` só **emite** o certificado e não abre arquivo de configuração nenhum. O `--nginx`
  é o jeito de provar ao Let's Encrypt que o domínio é seu: o certbot põe uma resposta
  temporária no nginx que já está de pé e a tira depois.
- `--cert-name medeve`: o certificado mora em `/etc/letsencrypt/live/medeve/`, o caminho que o
  arquivo usa — e não muda se o domínio mudar.
- `--deploy-hook`: a renovação (o `certbot.timer`, o mesmo que já renova o do Atos) troca os
  arquivos do certificado; o `reload` faz o nginx carregá-los. Fica gravado na configuração do
  certbot, não precisa repetir.
- `nginx -t` confere a configuração **antes** de aplicar: com erro, ele recusa, o `reload` não
  acontece, e o Atos segue no ar.

Mudou algo no `medeve.conf` (um limite, um domínio)? Os três últimos comandos de novo — o
certbot só volta se mudar **domínio**, com o `-d` novo. Antes da primeira subida o domínio
responde 502: o nginx está de pé e a API ainda não.

Depois da primeira subida (3.4), da sua máquina:

```
./scripts/smoke.sh https://api.medeve.atoslogos.com      # {"status":"ok"} e o banco respondendo
```

Abra no navegador `https://medeve.atoslogos.com/privacidade` e `/excluir-conta`. A partir daqui,
a ficha da loja (passo 1.7) pode ser preenchida.

---

## 4. Backup

Nada a fazer à mão: o deploy instala no cron do `deploy` uma linha que roda todo dia às 03:30
(a do Atos é às 03:00):

```
30 3 * * * PATH=/usr/local/bin:/usr/bin:/bin:/snap/bin DESTINO=/home/deploy/medeve/backups /home/deploy/medeve/scripts/backup.sh guardar >> /home/deploy/medeve/backups/backup.log 2>&1 # medeve-backup
```

O dump roda dentro do container do banco — a versão do `pg_dump` é sempre a do servidor — e vai
para `/home/deploy/medeve/backups/` (700), um arquivo por dia, apagado depois de 14 dias. A marca
`# medeve-backup` no fim é o que o deploy procura para trocar só a própria linha: as outras do
crontab (o backup do Atos) não são tocadas. Para conferir, como `deploy`: `crontab -l`.

**A cópia fora da VM.** Depois do dump, o mesmo script o criptografa (GPG, AES-256), confere que a
senha o abre, e o manda ao bucket `medeve-backups` no Cloudflare R2 — a mesma conta do Atos, outro
bucket e outra chave. O bucket apaga sozinho o que passou de 30 dias (regra *Delete After 30
Days*, no painel do R2). Vem tudo do `.env` de produção (§3.3):

```
BACKUP_SENHA=<openssl rand -base64 32 — também no cofre: sem ela, nenhum backup abre>
R2_BACKUP_ACCESS_KEY_ID=<do token "medeve-backup", só Object Read & Write no medeve-backups>
R2_BACKUP_SECRET_ACCESS_KEY=<idem>
R2_BACKUP_ENDPOINT=https://<id-da-conta>.r2.cloudflarestorage.com
R2_BACKUP_BUCKET=medeve-backups
```

Sem nenhuma dessas linhas, fica só a cópia local (e o log diz isso); com parte delas, é erro.
Se a VM se perder: baixe do bucket o `medeve-<data>.dump.gpg` mais recente e abra com
`gpg --decrypt medeve-<data>.dump.gpg > medeve.dump` (a senha é a `BACKUP_SENHA`); o `.dump`
é o que o `restaurar-e-conferir` e o `pg_restore` aceitam.

E **uma** restauração de verdade, depois que houver contas e dívidas de verdade — com o banco
vazio ela reprova de propósito, porque não prova nada:

```
/home/deploy/medeve/scripts/backup.sh restaurar-e-conferir /home/deploy/medeve/backups/<o-dump-mais-recente>
```

**Uma vez, depois de configurar:** rode `~/medeve/scripts/backup.sh guardar` na VM, como
`deploy`, e confira o "enviado ao bucket" — a primeira prova real não pode ser o log da noite. E
baixe o `.gpg` do painel do R2 e abra-o com a senha **do cofre** (`gpg --decrypt`): o script só
prova que a senha do `.env` abre; a do cofre é uma cópia, e a divergência só apareceria no dia do
desastre.

---

## 5. GitHub — o deploy e o release automáticos

O repositório é `abnerfds/me-deve`. O deploy precisa de três coisas fora dele.

**Uma chave SSH só da pipeline**, separada da do Atos — revogar uma não derruba a outra. Na sua
máquina, sem senha (quem a usa é o GitHub, sem ninguém para digitar):

```
ssh-keygen -t ed25519 -N '' -C github-medeve-deploy -f ~/.keystores/me-deve/deploy-vm
```

A pública (`deploy-vm.pub`) entra numa linha nova do `~deploy/.ssh/authorized_keys` da VM; a
privada vai para o segredo `VM_CHAVE_SSH` e depois pode sair da sua máquina. O `.env` também é
um segredo deste ambiente (`ENV_PRODUCAO`, §3.3).

**Um usuário da OCI só da pipeline, `medeve-ci`**, para publicar e baixar a imagem. Ele está no
grupo `medeve-ci` (domínio `Default`), e a política `medeve-ci-registry`, na raiz, diz só isto:

```
Allow group 'Default'/'medeve-ci' to manage repos in compartment me-deve
```

O repositório `medeve-api` (privado) mora no compartimento `me-deve`; o do Atos, em outro — então
um token vazado da pipeline não alcança o Atos. O *auth token* do `medeve-ci` (*Generate token*,
descrição `github-deploy`) aparece uma vez só e vai direto para o segredo `OCI_TOKEN`; o
`OCI_USUARIO` é `grz6egart44y/medeve-ci`. A limpeza do registry é a política global de retenção:
imagem não baixada há 14 dias some, exceto as de etiqueta `latest`.

**Os segredos**, no ambiente `producao` (Settings → Environments → `producao`), listados em
`credenciais.md` §4. Por fim, religue o workflow: Actions → Deploy → *Enable workflow*.

**O Release envia ao Play sem chave guardada** (Workload Identity Federation, 2026-10-23). A
conta `medeve-release` (projeto `exalted-altar-512118-s7`) só tem, no Play Console, *Release apps
to testing tracks*. No Google Cloud há um pool `github` com o provedor `github-actions`, que só
aceita o token do repositório de id `1431459811` num job do ambiente `producao`, e esse
repositório é o único com `roles/iam.workloadIdentityUser` na conta. No GitHub, as variáveis
`GCP_WIF_PROVIDER` e `GCP_CONTA_DE_RELEASE`. Para revogar: apague o provedor no Cloud, ou tire a
permissão da conta no Play — não há chave a trocar.

---

## 6. Avisos do Play (RTDN) — reembolso e revogação

Sem isto o app funciona: as renovações são conferidas quando o período vence. O que o RTDN
acrescenta é o reembolso. Sem ele, quem é reembolsado continua Pro até o fim do mês pago; com
ele, o Pro acaba no momento do aviso (RN-154).

**Como funciona:** o Play publica cada mudança de assinatura num *tópico* do Pub/Sub, o serviço
de mensagens do Google Cloud. Uma *assinatura push* desse tópico entrega a mensagem na API, por
HTTPS, com um token assinado pelo Google. A API confere esse token antes de aceitar o aviso.

No projeto do Google Cloud que você vinculou ao Play Console (passo 1.4):

1. **Pub/Sub → Tópicos → Criar:** por exemplo, `play-medeve`.
2. Nas permissões do tópico, dê o papel *Publicador do Pub/Sub* à conta
   `google-play-developer-notifications@system.gserviceaccount.com`. É ela que o Play usa para
   publicar.
3. **Assinaturas → Criar**, no tópico:
   - tipo **Push**, endpoint `https://api.medeve.atoslogos.com/play/notificacoes`;
   - **Ativar autenticação**, com uma conta de serviço (pode ser a do passo 1.4), e audiência
     `https://api.medeve.atoslogos.com/play/notificacoes`.
4. No **Play Console → Monetização → Configuração de monetização → Notificações em tempo
   real**, informe o tópico `projects/<id-do-projeto>/topics/play-medeve` e use **Enviar
   notificação de teste**.
5. No `~/.keystores/me-deve/env-producao`, acrescente:
   ```
   RTDN_AUDIENCIA=https://api.medeve.atoslogos.com/play/notificacoes
   RTDN_CONTA=<o e-mail da conta de serviço do passo 3>
   ```
   mande o arquivo de novo para o secret `ENV_PRODUCAO` (§3.3) e rode o Deploy. Editar o `.env`
   direto na VM não serve: o próximo deploy o regrava a partir do secret.

A notificação de teste chega e é ignorada (204). O teste de verdade é reembolsar uma compra de
testador pelo Console, marcando "revogar acesso", e ver o Pro sumir do app.

---

## 7. Limite de tentativas — decidido

O login tem limite por **IP** (10 por minuto, RN-165). Contra o ataque espalhado por muitos IPs,
a escolha foi a **senha mínima de 8 caracteres** (RN-004), no lugar de um limite por conta. O
limite por conta chegou a ser implementado e foi retirado: com ele, qualquer pessoa que soubesse
o e-mail trancava a vítima para sempre.

## 8. O teste de ponta a ponta, com o testador de licença

No Galaxy A25, com o app instalado pela faixa interna e o seu e-mail como testador:

1. Assinar: a folha mostra o mês grátis, e o app vira Pro (`12b`).
2. Esperar duas renovações (10 minutos): o Pro continua de pé.
3. Cancelar no Play: o Pro segue até o fim do período e cai depois.
4. Assinar de novo e excluir a conta: a assinatura aparece cancelada no Play.
5. Desinstalar com o Pro ativo, reinstalar e entrar: o Pro volta sozinho, pela restauração.

Estes cinco passos confirmam o que a suíte não alcança: os códigos que o Google devolve de
verdade, a mensagem `itemAlreadyOwned` e a reentrega de compras ao abrir o app.
