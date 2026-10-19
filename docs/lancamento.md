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
   publicar por automação um app que ainda é rascunho. O arquivo já está gerado em
   `app/build/app/outputs/bundle/release/app-release.aab`; para gerar de novo,
   `scripts/build_app.sh appbundle`.
7. **Ficha da loja:** política de privacidade `https://medeve.app/privacidade` e exclusão de conta
   `https://medeve.app/excluir-conta`. Elas só respondem depois dos passos 2 e 3. No formulário
   de Segurança dos dados, declare o que a política diz: AdMob (identificador de publicidade,
   IP), voz pelo reconhecimento do Android, Gemini, e-mail pelo Resend.

---

## 2. Domínio — os registros DNS

O DNS é a lista que traduz um nome (`api.medeve.app`) para o endereço da máquina (o IP da VM).
Hoje `medeve.app` aponta para outro servidor (`185.215.4.30`) e `api.medeve.app` não existe.

No painel de onde o domínio foi registrado, crie três registros do tipo **A** com o IP público da
VM: `medeve.app` (às vezes aparece como `@`), `www` e `api`. A propagação leva de minutos a
algumas horas. Confira com:

```
getent hosts medeve.app api.medeve.app
```

**Faça isto antes de subir o Caddy.** Para emitir o certificado HTTPS, o Let's Encrypt acessa o
domínio e confere que ele chega à VM. Com o DNS errado, a emissão falha, e existe um limite de
tentativas por semana.

**O e-mail `suporte@medeve.app`.** As páginas de privacidade e de exclusão de conta mandam o
usuário escrever para ele (`CONTATO` em `api/app/rotas/paginas.py`). Sem caixa nem
encaminhamento, a mensagem some. Crie um encaminhamento para o seu Gmail: o painel do registrador
costuma oferecer de graça, e o Cloudflare Email Routing também. Ele cria registros **MX** e
**TXT**, que convivem com os **A** acima. Teste mandando um e-mail de outra conta. Depois, troque o
e-mail de suporte no perfil de pagamentos do Google, onde ficou o Gmail provisoriamente.

---

## 3. A VM

### 3.1 As portas

Abra no firewall da VM só a **80** e a **443** (TCP, e UDP na 443 para HTTP/3). A 8000 da API
fica presa a `127.0.0.1` pelo compose de produção: quem fala com o mundo é o Caddy.

**O que o Caddy faz, em uma frase:** ele recebe o HTTPS na 443, emite e renova sozinho o
certificado do Let's Encrypt, põe os cabeçalhos de segurança (`Caddyfile`) e repassa o pedido
para a API na rede interna do Docker. A 80 serve para o Let's Encrypt conferir o domínio e para
redirecionar `http://` para `https://`.

### 3.2 O banco — usuário só do schema `medeve`

O Postgres da VM já serve outra aplicação. O Me Deve ganha um usuário próprio, que só enxerga o
próprio schema. Assim, um defeito no Me Deve não alcança as tabelas da outra aplicação. Como
administrador do Postgres:

```sql
CREATE ROLE medeve LOGIN PASSWORD 'troque-por-uma-senha-forte';
CREATE SCHEMA medeve AUTHORIZATION medeve;
GRANT CONNECT ON DATABASE nome_do_banco TO medeve;
```

A `BANCO_URL` usa esse usuário:
`postgresql+asyncpg://medeve:SENHA@HOST:5432/nome_do_banco`. O `HOST` é o Postgres **visto de
dentro do container da API**: o nome do container na mesma rede Docker, ou o IP da VM na rede da
bridge — `localhost` não serve, porque dentro do container ele é o próprio container.

### 3.3 O código e o `.env`

```
sudo mkdir -p /opt/medeve && sudo chown "$USER" /opt/medeve
git clone <url-do-repositório> /opt/medeve
cp /opt/medeve/api/.env.exemplo /opt/medeve/api/.env
chmod 600 /opt/medeve/api/.env
```

No `.env`, preencha:

| Variável | Valor |
|---|---|
| `BANCO_URL` | a do passo 3.2 |
| `JWT_SEGREDO` | `openssl rand -base64 48` |
| `RESEND_API_KEY` | a chave do Resend de produção |
| `GEMINI_API_KEY` | a chave do Gemini de produção |
| `PLAY_CONTA_DE_SERVICO` | `'` + a saída de `jq -c . chave.json` + `'` (aspas simples, uma linha) |
| `ADMIN_EMAIL` | para onde o Let's Encrypt avisa se a renovação do certificado falhar |
| `MEDEVE_DOCS` | **apague a linha** — documentação aberta entrega o mapa da API |

`PROXIES_CONFIAVEIS` não precisa: a produção já confia no endereço fixo do Caddy. Faltando
qualquer uma das obrigatórias, o `docker compose` recusa subir e diz qual é.

### 3.4 Primeira subida

A mesma sequência que o deploy automático faz:

```
cd /opt/medeve
C="docker compose -f api/docker-compose.yml -f api/docker-compose.producao.yml"
$C build api
$C run --rm --no-deps -T api alembic upgrade head   # cria o schema e as tabelas
$C up -d api caddy
./scripts/smoke.sh https://api.medeve.app            # {"status":"ok"} e o banco respondendo
```

A migration vem **antes** de a API subir, num passo separado. É isso que deixa o rollback
seguro (seção AF da revisão).

Abra no navegador `https://medeve.app/privacidade` e `https://medeve.app/excluir-conta`. A partir
daqui, a ficha da loja (passo 1.7) pode ser preenchida.

---

## 4. Backup

No `crontab -e` da VM, uma linha:

```
0 3 * * * . /opt/medeve/api/.env && /opt/medeve/scripts/backup.sh guardar >> /var/log/medeve-backup.log 2>&1
```

E **uma** restauração de verdade, para saber que o backup volta:

```
. /opt/medeve/api/.env && /opt/medeve/scripts/backup.sh restaurar-e-conferir <o-dump-mais-recente>
```

O dump fica na própria VM, então perder a máquina é perder os dois. Levar os dumps para outro
lugar é o passo seguinte da infraestrutura.

---

## 5. GitHub (opcional — para o deploy e o release automáticos)

Crie o repositório remoto, faça o `git push`, e cadastre os segredos listados em
`credenciais.md` §4 e §6. Sem isso, o deploy é a sequência do passo 3.4 rodada à mão, e o `.aab`
sai do `scripts/build_app.sh`.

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
   - tipo **Push**, endpoint `https://api.medeve.app/play/notificacoes`;
   - **Ativar autenticação**, com uma conta de serviço (pode ser a do passo 1.4), e audiência
     `https://api.medeve.app/play/notificacoes`.
4. No **Play Console → Monetização → Configuração de monetização → Notificações em tempo
   real**, informe o tópico `projects/<id-do-projeto>/topics/play-medeve` e use **Enviar
   notificação de teste**.
5. No `.env` da VM:
   ```
   RTDN_AUDIENCIA=https://api.medeve.app/play/notificacoes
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
