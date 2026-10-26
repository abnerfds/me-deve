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
     valer. O JSON vai para o `.env` da VM (passo 3).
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
   IP), voz pelo reconhecimento do Android, Gemini, e-mail pelo Resend.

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

Dois usuários: os comandos marcados **(ubuntu)** precisam de `sudo` e rodam como `ubuntu`, o
administrador; os outros rodam como `deploy`, que está no grupo `docker`.

### 3.1 As portas

Nada a abrir: a 80 e a 443 já estão abertas (são do nginx). A 8000 da API fica presa a
`127.0.0.1` pelo compose de produção, e o banco não publica porta nenhuma.

### 3.2 A pasta

Na VM não há código nem build: o deploy (§5) constrói a imagem no GitHub, publica no registry
da OCI, e a VM só a baixa — junto com os dois arquivos do compose, o `backup.sh` e o
`implantar.sh`, que ele mesmo copia. O que você põe na VM é só a pasta e o `.env`.

```
sudo install -d -o deploy -g deploy -m 750 /opt/medeve /opt/medeve/api                # (ubuntu)
```

### 3.3 O `.env`

O `.env` de produção já está pronto na sua máquina, em `~/.keystores/me-deve/env-producao`. Ele
vai direto para a VM, sem passar por repositório nem por chat:

```
scp ~/.keystores/me-deve/env-producao oci-apps-prod:/tmp/medeve.env                   # sua máquina
sudo install -o deploy -g deploy -m 600 /tmp/medeve.env /opt/medeve/api/.env          # (ubuntu)
sudo rm /tmp/medeve.env                                                                # (ubuntu)
```

O que ele tem que ter:

| Variável | Valor |
|---|---|
| `BANCO_SENHA` | `openssl rand -hex 24` — só letras e números, porque entra na URL do banco |
| `JWT_SEGREDO` | `openssl rand -base64 48` |
| `RESEND_API_KEY` | a chave do Resend |
| `GEMINI_API_KEY` | a chave do Gemini |
| `PLAY_CONTA_DE_SERVICO` | `'` + a saída de `jq -c . chave.json` + `'` (aspas simples, uma linha) |
| `MEDEVE_DOCS` e `BANCO_URL` | **apague as linhas** — a documentação aberta entrega o mapa da API, e a URL do banco é montada pelo compose |

**Duas armadilhas.** O `JWT_SEGREDO` do exemplo tem tamanho suficiente para passar na
validação, e é público: troque-o sempre. E a `BANCO_SENHA` só vale **quando o volume do banco
nasce** — trocá-la depois faz o banco recusar a API. Para trocar a senha de um banco já criado,
`ALTER USER medeve PASSWORD '...'` dentro dele, e só então o `.env`.

`PROXIES_CONFIAVEIS` não precisa: a produção já confia no gateway por onde o nginx chega
(`10.77.0.1`). Faltando qualquer obrigatória, o `docker compose` recusa subir e diz qual — e a
conta de serviço do Play (passo 1.4) é uma delas: faça-a antes.

O deploy não toca no `.env`: trocar uma chave é trocar o arquivo e rodar `$C up -d api` (§3.4).
O commit que está no ar fica em `/opt/medeve/.versao`.

### 3.4 Primeira subida

É o próprio deploy. Antes, o 3.5 (o smoke do deploy chama o endereço público) e os segredos do
§5. Então, em Actions → **Deploy** → *Run workflow*: ele constrói a imagem, a VM baixa, o banco
sobe vazio, a migration cria o schema e as tabelas, e a API sobe. A migration vem **antes** de a
API subir, num passo separado — é isso que deixa o rollback seguro (seção AF da revisão).

Para olhar à mão, como `deploy`:

```
cd /opt/medeve
C="docker compose -f api/docker-compose.yml -f api/docker-compose.producao.yml"
$C ps
$C logs --tail 100 api
curl -s http://127.0.0.1:8000/saude                 # {"status":"ok",...}, direto na API
```

**Cuidado com `down -v`:** o `-v` apaga os volumes — o do banco é onde moram os dados. Para
parar, `$C stop`; para recriar sem perder nada, `$C up -d`.

### 3.5 O nginx e o certificado

O nginx escolhe o site pelo domínio pedido: o arquivo do Atos (`sites-available/api`) fica como
está, e o Me Deve ganha o dele.

```
scp api/nginx/medeve.conf oci-apps-prod:/tmp/medeve.conf       # sua máquina, na raiz do repositório
sudo install -m 644 /tmp/medeve.conf /etc/nginx/sites-available/medeve && sudo rm /tmp/medeve.conf   # (ubuntu)
sudo ln -s /etc/nginx/sites-available/medeve /etc/nginx/sites-enabled/medeve          # (ubuntu)
sudo nginx -t && sudo systemctl reload nginx                                           # (ubuntu)
sudo certbot --nginx -d api.medeve.atoslogos.com -d medeve.atoslogos.com            # (ubuntu)
```

`nginx -t` confere a configuração **antes** de aplicar: com erro, ele recusa, e o `reload` não
acontece — o Atos segue no ar. O certbot emite o certificado e escreve no arquivo do Me Deve o
`listen 443 ssl` e o redirecionamento de `http://` para `https://`; a renovação é a mesma
`certbot.timer` que já renova o do Atos. Antes da primeira subida o domínio responde 502 — o
nginx está de pé e a API ainda não —, e o certbot não depende dela.

Depois da primeira subida (3.4), da sua máquina:

```
./scripts/smoke.sh https://api.medeve.atoslogos.com      # {"status":"ok"} e o banco respondendo
```

Abra no navegador `https://medeve.atoslogos.com/privacidade` e `/excluir-conta`. A partir daqui,
a ficha da loja (passo 1.7) pode ser preenchida.

---

## 4. Backup

O dump roda dentro do container do banco — a versão do `pg_dump` é sempre a do servidor. Uma vez,
como **(ubuntu)**, a pasta e o log, de dono `deploy`:

```
sudo install -d -o deploy -g deploy -m 700 /var/backups/medeve
sudo install -o deploy -g deploy -m 600 /dev/null /var/log/medeve-backup.log
```

No `crontab -e` do `deploy`, uma linha (sem senha nenhuma — o compose lê o `.env` sozinho):

```
0 3 * * * /opt/medeve/scripts/backup.sh guardar >> /var/log/medeve-backup.log 2>&1
```

E **uma** restauração de verdade, depois que houver contas e dívidas de verdade — com o banco
vazio ela reprova de propósito, porque não prova nada:

```
/opt/medeve/scripts/backup.sh restaurar-e-conferir /var/backups/medeve/<o-dump-mais-recente>
```

O dump fica na própria VM, então perder a máquina é perder os dois. Levar os dumps para outro
lugar é o passo seguinte da infraestrutura.

---

## 5. GitHub — o deploy e o release automáticos

O repositório é `abnerfds/me-deve`. O deploy precisa de três coisas fora dele.

**Uma chave SSH só da pipeline**, separada da do Atos — revogar uma não derruba a outra. Na sua
máquina, sem senha (quem a usa é o GitHub, sem ninguém para digitar):

```
ssh-keygen -t ed25519 -N '' -C github-medeve-deploy -f ~/.keystores/me-deve/deploy-vm
```

A pública (`deploy-vm.pub`) entra numa linha nova do `~deploy/.ssh/authorized_keys` da VM; a
privada vai para o segredo `VM_CHAVE_SSH` e depois pode sair da sua máquina.

**Um *auth token* da OCI só do Me Deve**, para publicar e baixar a imagem. No Console da OCI:
perfil → *My profile* → *Auth tokens* → *Generate token*, descrição `medeve-deploy`. Ele aparece
uma vez só: vai direto para o segredo `OCI_TOKEN`. Cada usuário tem no máximo dois — se o do
Atos já ocupa um, sobra a vaga. Ele é do Me Deve para **revogar**, mas pode o que o seu usuário
da OCI pode — inclusive apagar as imagens do Atos. Para fechar isso, um usuário da OCI só do Me
Deve, num grupo com política apenas sobre o repositório `medeve-api`. E crie antes o repositório da imagem: *Developer Services* →
*Container Registry* → *Create repository*, nome `medeve-api`, **privado**.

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
5. No `.env` da VM:
   ```
   RTDN_AUDIENCIA=https://api.medeve.atoslogos.com/play/notificacoes
   RTDN_CONTA=<o e-mail da conta de serviço do passo 3>
   ```
   e suba de novo (`$C up -d api`).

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
