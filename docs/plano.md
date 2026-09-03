# Plano e checklist

Inventário completo do que o projeto precisa ter, com o estado de cada item.
`[x]` pronto e verificado · `[ ]` pendente.

Fontes: `design/Me Deve.dc.html`, `docs/estrategia-de-testes.html`, `docs/regras-de-negocio.md`.

---

## Estado hoje

| | Cobertura | Testes | Lint | Tipos |
|---|---|---|---|---|
| API | **100%** linha e ramo | 605 | ruff limpo | mypy strict limpo |
| App | **100%** linha e ramo | 725 | analyze limpo | — |

Onze rodadas de revisão adversarial, 441 achados fechados. O relatório de entrega está em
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

## Pendências de infra (dependem do usuário)

- [x] Versão do Postgres da VM confirmada: `18.3-alpine3.23`, já usada nos testes
- [ ] Usuário de banco restrito ao schema `medeve`; enquanto não existir, `--autogenerate` proibido
- [ ] Verificar se o backup do Postgres cobre este banco
- [ ] Projeto Firebase para FCM (hoje o lembrete é local, reagendado na abertura)
- [ ] IDs reais de AdMob e produto no Play Console (o app roda com os de teste)
- [ ] Chaves de Gemini e Resend em produção
- [ ] Segredo de deploy na VM
