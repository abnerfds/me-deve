# Plano e checklist

Inventário completo do que o projeto precisa ter, com o estado de cada item.
`[x]` pronto e verificado · `[ ]` pendente.

Fontes: `design/Me Deve.dc.html`, `docs/estrategia-de-testes.html`, `docs/regras-de-negocio.md`.

---

## Estado hoje

| | Cobertura | Testes | Lint | Tipos |
|---|---|---|---|---|
| API | **100%** linha e ramo | 747 | ruff limpo | mypy strict limpo |
| App | **100%** linha e ramo | 746 | analyze limpo | — |

Treze rodadas de revisão adversarial, 486 achados fechados. O relatório de entrega está em
`docs/relatorio-final.md`.

APK de debug construindo, API rodando em container com as migrations aplicadas e o smoke test
passando — e o smoke escreve: cria conta descartável, anota dívida, registra pagamento, lê o
resumo e apaga tudo. Suíte da API verde em seeds diferentes de `pytest-randomly`. 33 goldens
gerados no container com o Flutter fixado, incluindo os estados de carregando, erro, os três
do card, as quatro telas do modo escuro e os dez momentos do Téo. Mutação rodando no noturno,
com o número de mutantes vivos versionado.

---

## Fase 1 — Fundação

- [x] Monorepo `api/` + `app/`, `.gitignore`, `.env.exemplo`
- [x] `uv` com Python 3.13 fixado, ruff, mypy strict, pytest
- [x] Testcontainers: Postgres de sessão, migrations uma vez, isolamento por rollback
- [x] Flutter em `br.com.medeve.app`, Figtree nos cinco pesos
- [x] `scripts/cobertura_app.py` — gate de 100% que também confere a lista de arquivos
- [x] CI em `.github/workflows/ci.yml`: API, app e contrato
- [x] README que sobe tudo em máquina limpa

## Fase 2 — Domínio (100% coberto)

- [x] Dinheiro em centavos, formatação pt-BR, percentual ROUND_HALF_UP (RN-020 a RN-024, RN-042)
- [x] Relógio injetado, fuso `America/Sao_Paulo` (RN-060 a RN-063)
- [x] Saldo, status e dias de atraso, com invariante verificado na construção (RN-040 a RN-055)
- [x] Rateio "mais antiga primeiro", com propriedade em Hypothesis (RN-080 a RN-085)
- [x] Ordenação e paginação por chave completa (RN-070 a RN-072)
- [x] Agregações do Resumo (RN-130 a RN-134)
- [x] Validações de formulário com as mensagens exatas do design (seção 9)

## Fase 3 — Persistência

- [x] Dez tabelas no schema `medeve`, dinheiro em `BIGINT`
- [x] Migration inicial escrita à mão
- [x] Três testes: sobe do zero · sem deriva · não invade fora do schema

## Fase 4 — API

- [x] Cadastro, login, renovação, esqueci/redefinir, trocar senha, sair, excluir conta
- [x] Devedores: lista com cursor, quitados, detalhe, apagar
- [x] Dívidas: criar, editar, apagar, quitar
- [x] Pagamentos com rateio e escolha de dívida
- [x] Desfazer: pagamento, quitação, vencimento e lembrete (RN-120 a RN-123)
- [x] Resumo e configurações
- [x] Exportação CSV do histórico, atrás do Pro (RN-145)
- [x] Varredura de isolamento sobre as 11 rotas com id de recurso, com teste de completude
- [x] Formato único de erro, verificado no contrato
- [x] Validação do token de compra do Google Play (RN-140 a RN-143)
- [x] Lembretes locais de cobrança (RN-146 a RN-148); com FCM eles passam a sair do servidor
- [x] PDF do histórico (`11f`), lido de volta no teste por outra biblioteca

## Fase 5 — Frontend

### Design system
- [x] Tokens de cor, tipografia e medida, com teste que confere contraste AA e escala
- [x] Botões: primário, secundário, destrutivo, texto, WhatsApp; anel de foco de `12d`
- [x] Campo, chip, toggle, alvo de toque de 48dp
- [x] Card de dívida (`5b`) nos três estados, barra de progresso, skeleton (`11a`)
- [x] Barra de abas, FAB, barra do Téo, banner, topo do Início, estado ilustrado
- [x] Campos do formulário: texto, dinheiro em centavos, data, contatos, aviso âmbar
- [x] Cartão de saldo, régua de datas, linha de pagamento, linha de dívida, observação
- [x] Menu "⋯", confirmação destrutiva, tela de erro, rosca e gráfico de meses
- [x] Bottom sheet com alça, véu e valor grande
- [x] Toast do Téo

### Telas
- [x] `1b` Onboarding 1 — o que o app faz
- [x] `1c` Onboarding 2 — nome
- [x] `8a` Onboarding 3 — e-mail
- [x] `8b` Onboarding 4 — senha
- [x] `8c` Entrar
- [x] `11e` Esqueci minha senha, com o estado de confirmação
- [x] `11b` Erros de validação (aplicado em `8a`, `8b`, `8c`)
- [x] `1f` Estado vazio
- [x] `5a` Início · `12a` Início Pro
- [x] `11a` Skeleton do Início
- [x] `1m` Erro de servidor · estado offline
- [x] `1g` Adicionar devedor · `7a` Nova dívida para quem já deve
- [x] `1h` Detalhe · `7b` Detalhe com duas dívidas
- [x] `11d` Editar dívida · `4e` Menu "⋯" · `4c` Confirmação destrutiva
- [x] `1i` Registrar pagamento · `7c` Escolher dívida · `1t` Estados do modal
- [x] `12d` Estados desabilitado, foco e erro de valor
- [x] `1k` Resumo
- [x] `11c` Quitados · `11f` Compartilhar histórico
- [x] `1l` Configurações · `9a` Alterar senha · `9b` Sair · `9c` Excluir conta
- [x] `2a` Plano Pro · `12b` Assinatura ativa · `1j` Intersticial (tela da rede; a frequência é nossa)
- [x] `3b` Conversa com o Téo · `3c` Ouvindo
- [x] `4b` `4c` `4d` `4f` Fluxos do Téo · `12c` Entradas sem Pro e sem microfone
- [x] `12e` Ícones com nome acessível (convenção definida, aplicada nas telas prontas)

### O handoff de design de setembro (`t13` a `t24`)

- [x] `16a`–`16f` Modo escuro "Verde Noite": tokens claro→escuro com contraste medido, Início,
      detalhe e conversa no escuro, e o card "Aparência" no topo de Ajustes (`16d`)
- [x] `13g`/`14a`–`14h`/`22b` O Téo: o orbe de dois anéis, respiração de 3,4s e 1,4s com aviso
- [x] `15a`–`15k` Os dez momentos animados — repouso, escuta, pensar, chegada, pulo, tremida,
      piscada — com o gate que os mede **com movimento ligado**
- [x] `20a`/`24b` A barra de abas a 76dp com o orbe de 56dp inteiro dentro dela
- [x] `11d` reconstruída: `[valor] [data] Remover` numa linha, um pedido só para dívida e
      pagamento, "Trocar" alcançando todas as pessoas, prazo removível
- [x] RN-149 — a aparência escolhida vive **na conta**, não no cofre do aparelho

### Navegação e integração das telas
- [x] Casca com as três abas, empilhamento de telas e recarga do Início no retorno
- [x] Fluxos ligados à API: detalhe, nova dívida, quitados, resumo, ajustes, conta, Pro e Téo
- [x] Fronteiras de plataforma atrás de interface: contatos, fala, loja, links e cofre
- [x] Localização pt-BR (o seletor de data depende dela)

## Fase 6 — Integração

- [x] Client Dart gerado do OpenAPI, versionado, com job de CI que reprova divergência
- [x] Erro de rede distinto de servidor fora (RN-161)
- [x] Jornada de primeiro uso e de login, contra API roteirizada
- [x] Golden test em container Docker com Flutter fixado (`scripts/goldens.sh`)
- [x] Jornadas `integration_test` em emulador contra a API real (job `jornadas` do CI)
- [x] Smoke test em produção após o deploy (`scripts/smoke.sh`, com volta atrás no deploy)
- [x] Mutation testing noturno (`mutmut`) no domínio
- [x] Avaliação do Téo contra o modelo real, noturna (`tests/avaliacao`), com linha de base
      versionada e alerta na queda (`scripts/acerto_do_teo.py`)
- [x] Varredura de alvo de toque de 48dp nas 31 telas, rolando as listas até o fim, com anel de
  foco, travessia de teclado, papel de botão e **quatro geometrias de aparelho** — largura,
  áreas do sistema e fonte grande — no mesmo passe (`app/test/design/alvos_de_toque_test.dart`)
- [x] As cinco páginas web servidas pela API: nova senha (`11e`), termos, privacidade, suporte e
      exclusão de conta (`12f`, exigência do Play)
- [x] Instrumentação de "Depois do deploy": requisição, falha de ferramenta do Téo e latência do
      loop no servidor; crash com a versão marcada no app
- [x] Limite de tentativas em login, "esqueci minha senha" e redefinição (RN-165)

## Téo

- [x] Loop de tool-use server-side com Gemini atrás de interface de provedor (RN-170)
- [x] Padrão de duas fases para criar e apagar (RN-171, RN-172)
- [x] Contador de comandos grátis por dia (RN-144)
- [x] Testes: execução das tools · contrato dos schemas · mecânica do loop

## Revisões adversariais

- [x] Rodadas de quatro revisores (fidelidade, testes, bugs, completude) com o backlog item a
      item em `docs/revisao-adversarial.md`; a contagem de achados e o que ficou aberto vivem lá,
      que é a fonte única

## Fase 7 — o pacote de lançamento

- [x] Chave de publicação (PKCS12, RSA 2048), fora do repositório, com o `.gitignore` recusando
      `*.jks` e `key.properties`; sem ela o release volta para a de debug e o `.aab` é recusado
      antes do build
- [x] Marca a partir do orbe do Téo: ícone adaptativo com camada monocromática, cinco densidades
      legadas, splash claro e escuro, e os dois assets da ficha do Play — com gate que reprova se
      o versionado deixar de ser o que `scripts/marca.py` produz
- [x] R8 ligado, com as regras das três bibliotecas que resolvem classe por nome
- [x] `release.yml`: `.aab` assinado, conferência de que a chave não é a de debug, mapa do R8
      junto e `versionCode` vindo do contador de execuções
- [x] `docker-compose.producao.yml` e `Caddyfile`: TLS automático, porta em `127.0.0.1`, os dois
      serviços voltando sozinhos e log com teto — cada um com gate visto vermelho
- [x] `scripts/backup.sh`: dump do schema `medeve` e restauração conferida num Postgres
      descartável, com a lista de tabelas sob gate
- [x] Backup do sistema e transferência entre aparelhos fechados no manifesto (`allowBackup`,
      `dataExtractionRules`), com gate sobre o manifesto **mesclado** — o que vai no `.aab`,
      com as nove permissões que os plugins acrescentam congeladas
- [x] `PROXIES_CONFIAVEIS` com valor estável: o proxy chega por um endereço fixo numa sub-rede
      própria (hoje o gateway, por onde entra o nginx da VM), e a configuração aceita faixa além
      de endereço solto (RN-165)
- [x] Rodada adversarial sobre tudo isto: 31 achados, 5 críticos, em `docs/revisao-adversarial.md`

## Fase 8 — `12b` refeita contra o desenho

- [x] `12b` reconstruída com a estrutura de `2a`, que é o que o desenho pede: selo e chip,
      manchete, três cards de benefício com ✓ e faixa de preço — no lugar do card verde com lista
      que eu tinha inventado
- [x] RN-145 ganhou o contador: tabela `exportacoes`, registro **na rota** (que é quem entrega e
      quem commita) e a contagem do mês civil de São Paulo em `12b`
- [x] `letterSpacing: 0` nos tokens: o Material empurrava 0,3 por caractere por baixo do desenho,
      em toda tela do app
- [x] Retratos de `12b` nas duas peles — a tela não tinha, e é por isso que a divergência viveu
- [x] Gate novo: rota que escreve e não commita reprova (`tests/qualidade/test_transacao.py`)

## Pendências conhecidas (anotadas em 2026-10-31, para corrigir depois)

Lembretes de cobrança (`1l`, RN-146 a RN-148) — corrigidos em `feb50ac` (2026-11-02):

- [x] Receivers do `flutter_local_notifications` no manifest, com `BOOT_COMPLETED` e
      `MY_PACKAGE_REPLACED`
- [x] `proguard-rules.pro` já protegia o plugin e o Gson 2.12 traz as próprias regras — conferido
      no release minificado
- [x] Ligar em Ajustes pede a permissão e reagenda na hora; desligar cancela; com a notificação
      bloqueada nada é agendado
- [x] Ícone `ic_notificacao` (silhueta do "md"), protegido por `res/raw/keep.xml`
- [x] Filtro ou busca no Início não cancelam mais o lembrete (a contagem é a da lista inteira)
- [x] Provado no emulador (API 34), com o APK release minificado contra a API local: permissão
      negada não agenda; permitida, o alarme vai para as 9h seguintes; a notificação chega com
      o texto e o ícone certos; "só uma vez" não volta; "todo dia" volta no dia seguinte;
      sobrevive a reiniciar e a atualizar por cima; quitar o atrasado cancela na abertura
- [ ] Verificar no A25 (One UI tem economia de bateria própria). O aviso é inexato: pode chegar
      até 1h depois das 9h, junto com o próximo despertar do sistema
- [x] Permissão negada: ligar pede a permissão antes de salvar; recusou, o interruptor não liga
      e o aviso de `1l` diz para liberar nas configurações. Bloqueada depois, no celular, os
      interruptores aparecem desligados até liberar (relido ao voltar para o app)

Bugs dos prints de 2026-10-29 (decisões do dono em 2026-11-02):

- [x] Téo duplicou a dívida do Tom Edi: o histórico que vai ao modelo só leva o texto
      (`servicos/teo.py`), sem dizer que o card foi confirmado, e a instrução diz que criar "só
      devolve proposta" — ele lê o próprio "anotei" como mentira e cria outra. Corrigir o
      histórico **e** dar ao Téo uma ferramenta de editar dívida (observação, valor, data), com
      card de confirmação
- [x] Dívida sem vencimento aparece como "em dia" no detalhe e no aviso da Nova dívida: deve
      dizer "sem prazo"
- [x] Chip de "Abater de" usa só a primeira palavra ("Kit" de "Kit Moto"): duas dívidas que
      começam igual ficam com chips iguais — mostrar a observação inteira; sem observação, "Dívida
      de DD/MM"
- [x] Subtítulo do Téo cortado ("2 de 3 comandos gráti…") pelo botão "Assinar Pro"
- [x] Rodapé de Ajustes com "·" sobrando no fim da linha quando o `Wrap` quebra
- [x] `7a` travava a digitação: ao casar com quem já deve, o campo de nome virava cartão e o
      teclado fechava ("Mãe" não chegava a "Mãe Joana"). Agora o reconhecimento só veste o campo
- [x] Tela do Pro mostrava "Próxima cobrança" depois de cancelada no Play. O servidor guarda o
      cancelamento e `12b` diz "Pro até DD/MM · não renova" (decisão do dono, 2026-11-02). De
      quebra: login e `PATCH /configuracoes` devolviam o perfil sem a assinatura, e mexer num
      interruptor apagava a faixa de carência e o "assinante desde"

Exportação (`25b`) com o CSV novo (`design/Relatorio CSV.dc.html`):

- [x] Num período, a dívida que já estava aberta no começo entrava na prévia e no PDF e não tinha
      linha no CSV. Decisão do dono (2026-11-02): o CSV abre essa dívida com uma linha "Saldo
      anterior" no primeiro dia, como o PDF
- [x] Nomes de arquivo que o desenho não mostrou: o PDF segue o padrão do CSV; "Este ano" é
      `me-deve_2026`; pessoas com período é `me-deve_3-pessoas_outubro-2026`; março vai sem
      cedilha (`marco`). Aprovados pelo dono em 2026-11-02

Release (`release.yml`):

- [x] `r0adkll/upload-google-play@v1.1.5` avisa "'track' is deprecated … migrate to 'tracks'":
      trocar `track:` por `tracks:`. O aviso sai do código da action em tempo de execução — o
      `action.yml` dela não marca a entrada como obsoleta —, então nem o actionlint o pegaria;
      um teste em `test_implantacao.py` recusando `track:` nessa action impede a volta

## Versão web (React) — desenho `design/Me Deve Web v2.dc.html`

O v2 substitui o `Me Deve Web.dc.html`, que o dono descartou. Decisões do dono (2026-11-05):

- Assinatura: só pelo celular. A web mostra o status do Pro e, para quem não é Pro, manda assinar
  pelo app (link do Play). Nenhum pagamento na web
- Sem anúncio na web por enquanto; o espaço do banner some
- Téo igual ao app: 3 comandos grátis por dia, no mesmo contador do servidor
- Endereço: `medeve.atoslogos.com/app`, no nginx que já existe
- [x] Revisão de equivalência app × web feita; lacunas do desenho vão ao Claude Design antes do
      código (17 itens incorporados no desenho em 2026-11-05)
- Login na web (2026-11-05): token de renovação em cookie `HttpOnly` preso a `/auth/web` (RN-106),
  acesso só na memória da aba. A web chama a API na própria origem (`medeve.atoslogos.com`), sem
  CORS
- Gate: cobertura de 100% na web também (Vitest), tipos gerados do contrato e conferidos no CI
- Código em `web/` (Vite + React + TypeScript), uma tela por vez:
  - [x] Entrar
  - [x] Criar conta
  - [ ] Esqueci minha senha · Excluir conta (de fora)
  - [ ] Início (lista por pessoa, detalhe, Quitados) · Nova dívida · Registrar pagamento · Editar
  - [ ] Resumo · Ajustes · Exportar · Téo · Pro (assinar pelo celular)
  - [ ] Deploy: nginx servindo `web/dist` em `/app`, com os cabeçalhos de segurança da web

## Próximas features (pedidas pelo dono em 2026-11-02)

- [ ] **"Eu devo" — para logo.** Hoje o app só anota quem deve para mim. O dono quer também um
      fluxo para registrar o que eu devo a outras pessoas. Atravessa tudo: o modelo (a dívida
      ganha um sentido, a receber ou a pagar), os totais do Início e do Resumo, o Téo ("peguei
      50 com o João"), os lembretes, o CSV e o PDF. As telas novas saem do Claude Design antes
      do código
- [ ] **Acompanhamento pelos dois lados — regras fechadas em 2026-11-09.** Quem emprestou e quem
      pegou emprestado acompanham os mesmos pagamentos, cada um na sua conta. Decidido (seção 16
      de `regras-de-negocio.md`, RN-185 a RN-198): convite por e-mail ou link, com aceite; só quem
      emprestou escreve; quem deve não vê apelido nem observação. Falta: telas no Claude Design, API,
      deep link e app
- [ ] **Horário do lembrete.** Hoje é fixo às 9h e só sai com alguém já atrasado (RN-147). O dono
      quer escolher o horário. A data seria a do prazo da dívida; se não for ela, os termos ficam
      para estudar
- [ ] **Cobrança automática ao devedor.** A mensagem chega sozinha para quem deve, não
      necessariamente pelo app — pelo WhatsApp, por exemplo. Hoje "Cobrar no WhatsApp" só abre a
      conversa com o texto pronto, e quem envia é o dono. Envio automático pelo WhatsApp é a API
      oficial da Meta: paga por conversa, com modelo de mensagem aprovado, o telefone do devedor e
      o consentimento dele (LGPD)
- [ ] **Anúncios — reestudar para render mais.** Hoje: faixa de largura × 50dp no Início e no
      Resumo, intersticial a cada 3 pagamentos (RN-150 a RN-152), só AdMob. Candidatos a estudar:
      premiado (o de maior eCPM; a pessoa escolhe assistir, ex.: um comando a mais do Téo — mas o
      prêmio tem de pagar a chamada ao modelo e não pode canibalizar o Pro), nativo na lista do
      Início (precisa de desenho), abertura do app, mediação com outras redes (AppLovin, Meta,
      Unity) e a faixa adaptativa no lugar do tamanho fixo. Decidir olhando o relatório do AdMob
      (eCPM, preenchimento) e sem ferir as regras do Play contra clique acidental
- [ ] **Observabilidade — só planejado, nada implementado.** Hoje: a API escreve eventos em JSON
      (`api/app/infra/observabilidade.py`, sem dado de usuário, RN-164), mas eles ficam só no
      `json-file` da VM; `/saude` existe e ninguém de fora a consulta; crash do app só no Android
      vitals do Play Console, sem aviso. Falta onde ver, métricas da VM e alerta. Proposta, nesta
      ordem, tudo em plano grátis e **fora da VM** (se ela cai, um monitor dentro dela cai junto):
      1. Monitor externo da `/saude` (UptimeRobot ou Better Stack), com aviso por e-mail/Telegram
      2. Sentry no app e na API: crash com stack trace e aviso; o `gritar()` passa a acordar
         alguém. No lugar do Crashlytics, que depende do Firebase. Sem PII
      3. Grafana Cloud (logs via Loki, métricas da VM, alertas), com o agente Alloy na VM
      Descartados: ELK/Kibana (o Elasticsearch pesa mais que o Me Deve na VM) e Zabbix (só
      servidor, sem log nem crash). As contas nos serviços são do dono

## Pendências de infra (dependem do usuário)

Confirmadas pelo dono em 2026-11-02, inclusive o backup no cron com uma restauração feita e a
cópia da keystore fora desta máquina.

- [x] Versão do Postgres da VM confirmada: `18.3-alpine3.23`, já usada nos testes
- [x] Registro A de `medeve.atoslogos.com` apontando para a VM (`docs/lancamento.md` §2)
- [x] `.env` de produção na VM: `BANCO_SENHA`, `JWT_SEGREDO`, `RESEND_API_KEY`, `GEMINI_API_KEY` e
      `PLAY_CONTA_DE_SERVICO` (`docs/lancamento.md` §3.3)
- [x] Banco isolado da outra aplicação: em vez de usuário restrito num Postgres compartilhado, o
      Me Deve tem Postgres próprio na VM (2026-10-19)
- [x] Pôr `scripts/backup.sh guardar` no cron da VM, e rodar a restauração uma vez
- [x] Guardar cópia da keystore e da senha fora desta máquina — sem elas não há atualização do app
- [x] Conta de serviço do Play e o produto `pro_mensal` no Console
- [x] Segredos do GitHub: `VM_HOST`, `VM_USUARIO`, `VM_CHAVE_SSH`, `MEDEVE_API_URL`,
      `ANDROID_KEYSTORE`, `ANDROID_KEYSTORE_SENHA`, e o environment `producao`
- [x] Chaves de Gemini e Resend em produção
- [ ] Projeto Firebase para FCM — fora do v1 por decisão; hoje o lembrete é local
