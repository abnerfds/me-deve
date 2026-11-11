# Revisão adversarial — achados e estado

Quatro revisores independentes leram o projeto contra os documentos: fidelidade visual,
conformidade da suíte, caça a bugs e completude. Este arquivo é a lista de trabalho: `[x]` já
corrigido e verificado, `[ ]` pendente. Cada item traz onde dói e por quê.

---

## A. Backend — correção

- [x] **A1. Pagamento e quitação simultâneos furavam o invariante de RN-041.**
  `registrar_pagamento`/`quitar` liam o saldo, calculavam o rateio e inseriam sem trava. Dois
  toques em "Marcar tudo como quitado" gravavam o valor cheio duas vezes; a partir daí o modelo
  recusava carregar (422 em Início, Resumo, Téo e exportações) sem conserto pelo app.
  Correção: `buscar_linha_do_devedor(..., travar=True)` com `SELECT ... FOR UPDATE` nas escritas.

- [x] **A2. RN-011 comparava nome de dois jeitos.** Python usa `casefold` + espaços colapsados;
  o índice único e a consulta usavam `lower(nome)`. "Carlos  Silva" virava pessoa nova; "Weiß"
  estourava `IntegrityError` → 500. Correção: coluna `nome_normalizado` (migration 0003), índice
  e consulta sobre ela, e `IntegrityError` na criação anexa à pessoa existente.

- [x] **A3. `Content-Disposition` com nome fora do latin-1 vira 500.** `exportacao.py` monta
  `filename="{nome}"` e Starlette codifica header em latin-1. Devedor "Ana 💜" derruba a
  exportação com `UnicodeEncodeError` depois de o PDF já ter sido gerado.

- [x] **A4. Contador de comandos grátis do Téo (RN-144) sem atomicidade.** SELECT-then-INSERT e
  leitura-incremento sem lock: duas mensagens simultâneas gastam um comando só, e o primeiro
  comando do dia em paralelo viola `uq_teo_comandos_usuario_dia` → 500.

- [x] **A5. `int(float(valor))` no Téo.** `float` em caminho de dinheiro (RN-020 proíbe) e
  `OverflowError` de `float("inf")` escapa do `except` → 500. `10000.7` trunca em silêncio.

- [x] **A6. Rotação do refresh token com corrida.** Lê `revogada_em is None` e só depois grava:
  o mesmo token usado duas vezes em paralelo abre duas cadeias de sessão, anulando a detecção de
  reuso.

- [x] **A7. Injeção de fórmula no CSV.** Nome/observação começando com `=`, `+`, `-` ou `@`
  entram crus na célula; o arquivo é feito para ser mandado no WhatsApp.

- [x] **A8. RN-132 conta devedor órfão.** `resumo.calcular` filtra só `not d.quitado`;
  `ordenar_para_lista` exige `d.dividas`. Quem ficou sem dívidas some das listas e continua em
  "Devedores ativos".

- [x] **A9. Exportação não entrega arquivo.** As rotas devolvem `Response` cru e o
  `_ajustar_contrato` tira o `content` do 200, então o client Dart gerado é `Future<void>` e
  descarta os bytes. Corrigir devolvendo JSON tipado (nome, conteúdo, resumo).

- [x] **A10. `12b` mostra data inventada.** O app calcula "assinante desde" como `pro_ate - 30
  dias`. O servidor tem `Assinatura.inicia_em`; falta expor no perfil.

## B. App — correção

- [x] **B1. `dividas.first` em editar/apagar/quitar.** Com duas dívidas (`7b`) a segunda é
  inalcançável e a ação cai na mais antiga; com zero dívidas, `StateError` no toque.
- [x] **B2. "Marcar como quitada" do menu chama `quitarTudo`.** RN-055 vira RN-056; o endpoint
  `POST /dividas/{id}/quitar` não é chamado por ninguém.
- [x] **B3. Lista não pagina (RN-072, `12f`).** `listar()` sem cursor e sem detecção de fim de
  rolagem: acima de 30 devedores a lista para.
- [x] **B4. "Falar com o suporte" morto em 5 telas (RN-162).** `aoFalarComSuporte` nulo em
  Início, Quitados, Resumo, Téo e Detalhe → `TextButton` desabilitado.
- [x] **B5. Falha de rede na renovação apaga a sessão (RN-102).** `_renovarAgora` devolve `false`
  tanto para 401 quanto para timeout; o app limpa o token de 60 dias e exige login.
- [x] **B6. Lembrete agendado em UTC.** `tz.setLocalLocation` só roda em `preparar()`, que só é
  chamado quando o toggle já está ligado; nos outros caminhos `tz.local` é UTC → 6h em vez de 9h.
- [x] **B7. Formatação de dinheiro divergente.** `_compacto` do Resumo descarta centavos
  (R$ 500,50 vira "R$ 500") e o toast do detalhe não põe separador de milhar.
- [x] **B8. `StreamSubscription` da loja vaza** quando `buyNonConsumable` lança.
- [x] **B9. Detalhe usa spinner de tela cheia** onde RN-163 pede esqueleto.
- [x] **B10. `11f` é fachada:** "Mandar no WhatsApp" manda o texto de cobrança, "Salvar no
  celular" só fecha o sheet, e o estado `gerando` nunca acontece.
- [x] **B11. Apagar a última dívida deixa devedor fantasma.** Usar `DELETE /devedores/{id}`.
- [x] **B12. `9a`/`9c` sem o olho de mostrar senha** (o `BotaoDeVisibilidade` existe e nunca é
  usado) e "Esqueci minha senha" abre o suporte em vez do fluxo `11e`.
- [x] **B13. `12f`: falta o link web de exclusão de conta** em Ajustes (exigência do Play).

### Achados novos, abertos por este bloco

- [x] **B14. `traduzirFalha` não olhava dentro do `ApiException`.** O client gerado embrulha toda
  falha de conexão em `ApiException(400, "Socket operation failed: …")`, então RN-161 nunca
  disparava: ficar sem internet aparecia como erro de campo com frase em inglês. Corrigido — mas
  vale varrer se há outro ponto que confie no `code` do client.
  **Varredura feita (2026-09-03):** as quatro leituras de `erro.code` no app inteiro estão dentro
  da própria `traduzirFalha` (`app/lib/dados/erros.dart`), e todas depois do desembrulho do
  `innerException` que a correção acrescentou. Nenhum outro ponto do app lê `code`, e nenhum lê
  `ApiException` direto. A ressalva fecha sem mudança de código.

## C. Fidelidade visual

Alta:
- [x] **C1. FAB cobria a barra de abas.** Saiu de `floatingActionButton` para a pilha,
  posicionado acima das barras: `faixaDaBarraDoTeo + anúncio + abas + folga`, que reproduz o
  `bottom:196` de `5a` e o `146` de `12a`. (`1f` está desenhado a 158 no mock, com a mesma pilha
  de `12a`; seguimos a regra, não os 12px de diferença — registrado em `decisoes.md`.)
- [x] **C2. Glifos que a Figtree não tem.** Confirmado lendo a `cmap` das cinco fontes: os cinco
  faltam em todos os pesos. Viraram forma desenhada (`design/componentes/marcas.dart`) ou ícone
  do set. **A API mandava o `✓` dentro do campo `inicial`** — glifo em campo de dados, e era isso
  que tornava o bug inevitável; agora ela manda a letra e quem desenha o ✓ é o avatar, pelo
  status. `test/design/glifos_test.dart` lê a fonte e reprova qualquer literal fora dela.
- [x] **C3. Nenhum sheet usava o véu `#202124` a 55% nem os 240ms.** `abrirSheet` existia sem
  nenhuma chamada — e mesmo ele passava `transitionAnimationController: null`, então nem os
  240ms aplicava. Agora usa `sheetAnimationStyle`, e as 10 aberturas cruas passam por ele. Um
  teste em `tests/qualidade/` reprova quem chamar `showModalBottomSheet` fora do helper.
- [x] **C4. Anel de foco invertido.** Dois `Container` aninhados dizem o contrário do CSS: o de
  fora envolve o de dentro. Virou sombra com `spreadRadius`, que reproduz
  `0 0 0 3px #fff, 0 0 0 6px #197A34` — e, por ser sombra, não empurra mais o layout 12dp a cada
  troca de foco.
- [x] **C5. Chips de atalho de `1i` empilhavam** em largura total: `Container` com `alignment`
  expande até o máximo, e num `Wrap` o máximo é a largura toda.
- [x] **C6. `1i`: "Pagou tudo" perdia a ênfase verde permanente.** O chip ganhou `enfase`,
  separada de `selecionado`: o fundo marca a ênfase, a borda marca a escolha.
- [x] **C7. `1t`: a celebração dizia o total emprestado no lugar do saldo quitado.** O app não
  tinha como derivar o número: o devedor devolvido já vem com o saldo novo, e em RN-056 ninguém
  pagou nada. `PagamentoRegistrado` passou a trazer `quitado_centavos`/`quitado_formatado`.
- [x] **C8. `1t`: faltava a faixa ATRASADO no modal de pagamento** — "12 dias de atraso ·
  faltam R$ 450", container vermelho. Sem ela o modal de quem atrasou era idêntico ao de quem
  está em dia, e o desenho tem os dois como estados diferentes da mesma tela.
- [x] **C9. Sheets não recuavam com o teclado.** O recuo entrou no `SheetMeDeve`, então vale
  para todos de uma vez, e `abrirSheet` passa `isScrollControlled: true` — sem ele o sheet para
  em 9/16 da tela e o campo de `1i` fica embaixo do teclado, sem para onde rolar.
- [x] **C10. `9a` usava a moldura do onboarding.** Ela empilha a seta acima de um título 30/800
  e exige um subtítulo que o desenho não tem. Entrou `MolduraDeConta` — seta e título 22/800 na
  mesma linha, padding 16/24/20 — e `CampoRotulado`, com o rótulo 13/600 **acima** do campo: como
  placeholder ele sumia no primeiro caractere digitado.
- [x] **C11. `9c`: o aviso e as perdas estavam soltos na página**, o cabeçalho empilhado e a
  confirmação brotava no meio do texto. Agora o aviso e as três perdas ficam no container
  vermelho do desenho, o cabeçalho usa a mesma `MolduraDeConta`, e a confirmação é sheet (`4c`)
  — inline ela empurrava a página e tirava de vista o botão que a pessoa acabou de tocar.
- [x] **C12. `9b`: "Cancelar" era botão de texto** onde o desenho pede contornado de 56dp — o
  mesmo de "Gerenciar no Google Play". Sair e ficar têm o mesmo peso ali: nada se perde.
- [x] **C13. `12c`: a barra do Início não tem os dois estados de microfone** ("Permitir" e
  "Abrir ajustes"); `microfoneDisponivel` nem é passado.
- [x] **C14. `4b`/`4d`: o card verde ignora `rotuloDaAcao`** — "Ver na lista" e "Compartilhar"
  nunca aparecem. O rótulo e o alvo agora vêm do bloco; "Ver na lista" fecha `4b`.
  "Compartilhar" nasce com a ferramenta de exportação, em C16.
- [x] **C15. `11a`: cabeçalho não é esqueleto** (mostra "Oi, Marina" e "R$ 0,00"), barra do Téo
  aparece, 4 cards em vez de 3, faixas invertidas e barra a mais.

- [x] **C16. `4a`: paridade manual × agente incompleta.** Entraram no Téo `exportar_mes` (o card
  "PDF de agosto pronto" com "Compartilhar", `4d`) e `mudar_lembrete` ("Lembrete diário
  desligado" com "Desfazer", `4d`). Levar ao plano (`2a`) já existia: sem Pro a conversa
  responde 402 e o app abre `4f`.

### C17. A varredura completa do revisor de fidelidade

Lista fechada, 46 itens, todos confirmados no código. Alta primeiro.

**Alta**

- [x] C17-01 `5b`/`5a` — card atrasado tem `border:1.5px solid #FADAD7`; `CardDeDevedor` não tem
  borda nenhuma. `cartoes.dart:158`
- [x] C17-02 `1h`/`7b` — a barra do card de saldo é 10dp raio 5; usa a de 8. `detalhe.dart:182`
- [x] C17-03 `7b` — a barra de cada dívida é 7dp raio 4; usa a de 8. `detalhe.dart:416`
- [x] C17-04 `1m` — o losango é um quadrado 52 raio 16 `#C5221F` girado 45° dentro do círculo
  `#FCE8E6`; hoje é um retângulo 56 raio 18 com ícone branco. `inicio.dart:540`
- [x] C17-05 `4d` — o mini-gráfico é card próprio (borda `#E8EAED`, raio 16, padding 14/16,
  altura 64, gap 8, barras raio 6); usa o card de `1k`. `resumo.dart:181`
- [x] C17-06 `11d` — "Quanto?" é campo de texto 17/600, borda 1,5; usa o `CampoDeDinheiro` de
  `1g`. `tela_editar_divida.dart:127`
- [x] C17-07 `9c` — o campo de senha tem borda 2 `#B3261E`; `CampoDeOnboarding` não tem estado
  destrutivo. `telas_de_conta.dart:217`
- [x] C17-08 `1t` — o card QUITADO é centralizado inteiro; só o círculo está.
  `sheet_pagamento.dart:301`
- [x] C17-09 `3b`/`4d` — os balões do Téo têm rich text (valor em negrito, verde no recebido);
  `BalaoDoTeo` pinta tudo igual. `teo.dart:176`
- [x] C17-10 `11c`/`11d` — cabeçalho com gap 8, título 20/800 e círculo branco em `11c`;
  `CabecalhoDeTela` usa gap 12, 22/800 e `#F1F3F4`. `formulario.dart:451`

**Média**

- [x] C17-11 `7b` — "2 dívidas · 1 atrasada" é 12/600 `#5F6368`; sai colorido pelo status.
  `detalhe.dart:46`
- [x] C17-12 `1l` — linha de lembrete é 16/600 + 13/400; usa 16/700 + 14/400. `campos.dart:263`
- [x] C17-13 `12c` — o contador de comandos é 12/600 `#5F6368`; usa 12/700 `#197A34`.
  `teo.dart:95`
- [x] C17-14 `3b` — chips da conversa têm padding 11/18 (altura ~40); o container visível está
  com `minHeight: 48`. `teo.dart:261`
- [x] C17-15 `12f` — a troca de aba é fade de 150ms; hoje é um `switch` seco. `casca.dart:134`
- [x] C17-16 `1h`/`7b` — "Registrar pagamento" tem 58dp; usa 56. `tela_detalhe.dart:236`
- [x] C17-17 `5b`/`11c` — a trilha da barra no quitado é `#E8EAED`; usa `#E6F4EA`.
  `cartoes.dart:27`
- [x] C17-18 `3c` — a transcrição pinta o valor em verde; sai sem destaque.
  `sheet_de_escuta.dart:44`
- [x] C17-19 `3b`/`4c` — chip contornado tem borda `#82898A` e texto `#5F6368`, e "Cancelar" tem
  texto `#202124`; hoje borda e texto usam a mesma cor. `tela_conversa.dart:251`
- [x] C17-20 `4c` — "Não dá pra desfazer." vai em negrito dentro do aviso. `teo.dart:564`
- [x] C17-21 `5a` — o mic da barra abre `3c`, não `3b`: `aoFalarComTeo` recebe o callback de
  `aoAbrirTeo`. `fluxo_inicio.dart:196`
- [x] C17-22 `1u`/`9b`/`11f` — a alça do sheet é 40×4 raio 2 (36×4 em `9b`); é 40×5 raio 3.
  `sheet.dart:56`

**Baixa**

- [x] C17-23 `11b` — o spinner do botão vem antes do rótulo, 20dp, gap 8; vem depois, 18, gap 12.
  `botoes.dart:210`
- [x] C17-24 `1h`/`7b` — "Marcar como quitado" é 14/600; usa 14/700. `tela_detalhe.dart:245`
- [x] C17-25 `12b` — o círculo de voltar é branco. `tela_assinatura_ativa.dart:48`
- [x] C17-26 `1f` — o zero é `R$ 0,00` inteiro em 38/800 `#6B7570`; parte os centavos.
  `inicio.dart:96`
- [x] C17-27 `1m` — "Tentar de novo" é 16/700 com padding 0/40. `erro.dart:45`
- [x] C17-28 `4f` — "Assinar Pro · 1 mês grátis" é 16/700. `tela_convite.dart:62`
- [x] C17-29 `1k` — a rosca é raio 45 com traço 14 dentro de 110; enche os 110. `resumo.dart:118`
- [x] C17-30 `1k` — "recebido" dentro da rosca é `#5F6368`; usa `#6B7570`. `resumo.dart:99`
- [x] C17-31 `2a` — "1º MÊS GRÁTIS" é 12/700; usa 12/800. `pro.dart:142`
- [x] C17-32 `1l` — o rodapé de links é 12/600; usa 12/700. `tela_ajustes.dart:191`
- [x] C17-33 `9a` — "Esqueci minha senha" é 13/700; usa 14/700. `telas_de_conta.dart:96`
- [x] C17-34 `9b` — o corpo fica a 8 do título; usa 12. `telas_de_conta.dart:153`
- [x] C17-35 `11d` — rótulos de campo são 13/700 (13/600 em `1g`). `formulario.dart:25`
- [x] C17-36 `11d` — "Quando emprestei" e "Observação" são 17/600 com padding 14/16.
  `tela_editar_divida.dart:135`
- [x] C17-37 `3b` — o miolo do losango do cabeçalho é 14 num círculo de 40; usa 16. `teo.dart:26`
- [x] C17-38 `12c` — a pílula "Assinar Pro" tem padding 10/16; usa 14. `teo.dart:133`
- [x] C17-39 `3b` — a barra de escrever tem gap 12 e padding 0/8/0/16; usa gap 8 e 3 à direita.
  `teo.dart:598`
- [x] C17-40 `3b` — a inicial do avatar na conversa é 15/700; usa 14/700. `teo.dart:337`
- [x] C17-41 `4b`/`4c`/`4d` — o ✓ do card verde é `#197A34` a 18dp; é `#15662D` a 16.
  `teo.dart:406`
- [x] C17-42 `3b`/`4c` — os balões são 78% e 88–90% da largura; são 300 e 340 fixos.
  `teo.dart:156`
- [x] C17-43 `3c` — o "Aa" é 15/800 `#5F6368`; usa 13/700. `sheet_de_escuta.dart:68`
- [x] C17-44 `3c` — o rodapé é 13/400 `#6B7570`; usa `#5F6368`. `sheet_de_escuta.dart:86`
- [x] C17-45 `11f` — o sheet tem gap 16 entre todos os blocos; usa 8 entre os dois botões.
  `sheet_compartilhar.dart:57`
- [x] C17-46 `12f` — o valor do card encolhe acima de R$ 99.999; o corte por comprimento pega
  "R$ 99.999,00" (12 caracteres) e já encolhe o limite. `cartoes.dart:151`

## D. Testes e infraestrutura

- [x] **D1. O gate do app não media branch.** `scripts/cobertura_app.py` lia só `DA:`, e o CI
  gerava `--branch-coverage` para o script jogar fora. Agora lê `BRDA:`, reprova quando rodam sem
  a flag e exige 100% também aí. Os 66 ramos que isso revelou foram cobertos ou eliminados por
  construção — e quatro bugs estavam escondidos atrás deles. Sobram 52 guardas
  `if (!mounted) return;`, dispensadas com motivo escrito e forma conferida por teste.
- [x] **D2. Faltava o teste que segura as exclusões.** `api/tests/qualidade/test_exclusoes.py`
  exige motivo em cada `# pragma: no cover`, parágrafo `// Fora da cobertura:` acima de cada
  bloco Dart, blocos balanceados, `omit` congelado, e que a dispensa de ramo do gate não alcance
  nada além da guarda de ciclo de vida.
- [x] **D3. Exclusões escondiam lógica real:** RN-146 saiu do adaptador de lembretes para
  `agendamentoDoLembrete` + `fusoDoLembrete` (e foi assim que apareceu o fuso em UTC), o filtro
  do `purchaseStream` virou `lerCompra`, e a URL do WhatsApp já tinha teste. Os três estão
  cobertos.
- [x] **D10. O duplo da API do app descartava a query string** e não exigia consumo da fila.
  Agora roteia por caminho **mais** query e reprova roteiro que sobra — o que pegou cinco testes
  que asseguravam coisas que a tela nunca fazia, entre eles um "recusado pelo servidor" que na
  verdade passava pela validação local e um `12b` que não abria o Play.
- [x] **D4. Jornada "duas dívidas" não escolhe dívida** e assere um valor que já estava na tela.
- [x] **D5. Jornada "sessão" não prova expiração** — depende de `MINUTOS_DO_TOKEN_DE_ACESSO=1`
  chegar no container, e passa igual se não chegar.
- [x] **D6. Falta a camada de contrato dos schemas do Téo** (varredura sobre `CATALOGO`, forma do
  schema, descrição obrigatória) e a varredura de RN-174 por tool.
- [x] **D7. Smoke test não escreve nada** — a estratégia pede criar devedor, pagar, consultar
  resumo e apagar. É ele que dispara o rollback.
- [x] **D8. Trava de migration aceita `schema="public"`** (checa presença de `schema=`, não o
  valor) e os dois testes são laços que hoje não iteram.
- [x] **D9. Testes tautológicos:** `callable(command.upgrade)`, `enderecoProvider == enderecoDaApi`,
  `RelogioDoSistema` comparado consigo mesmo (lê o relógio da máquina).
- [x] **D11. Fixtures JSON do app não são validadas contra o OpenAPI versionado.**
- [x] **D12. Goldens só do caminho feliz** — faltam carregando, erro (`1m`) e os três estados do
  card `5b`.
- [x] **D13. Dez RNs sem teste que as cite:** RN-054, RN-090, RN-093, RN-146, RN-147, RN-148,
  RN-150, RN-162, RN-163, RN-174.
- [x] **D14. Menores:** contraprova de isolamento aceita 3xx; `if` decorativo no noturno;
  exclusão por caminho de `cores.dart`/`medidas.dart`; `ProvedorRoteirizado` responde "Pronto!"
  quando o roteiro acaba, em vez de reprovar.

## E. Código morto

- [x] **E1. `ParDeTokens`** (`api/app/infra/seguranca.py`) nunca construído.
- [x] **E2. `AlvoDeToque` e `BotaoDeVisibilidade`** só apareciam em teste. O segundo virou o
  olho dos campos de senha, que tinham uma cópia inline, e passou a ser construído sobre o
  primeiro. Também saiu o `acao` do `CabecalhoDeTela`, que nenhuma tela passava.
- [x] **E3. `Tempos.sheet` e `Tempos.desfazer`** declarados e nunca usados. `Tempos.sheet`
  passou a ser usado por `abrirSheet`; `Tempos.desfazer` saiu — a janela é do servidor.
- [x] **E4. Endpoints sem cliente** — resolvidos: apagar a última dívida apaga a pessoa, o selo
  de `11f` troca para CSV e o menu quita a dívida. Sobra `POST /auth/redefinir`, que depende da
  página web de redefinição.
- [x] **E5. `SheetDeCompartilhar` mora em `telas/quitados/`** e só é usado pelo detalhe.

---

# Segunda rodada — os quatro revisores no fim

Rodados sobre `fa9b1b1`, com a suíte verde e o backlog A–E zerado.

## F. Fidelidade visual (19)

- [x] F01 [ALTA] `4c`/`9c` — `ConfirmacaoDestrutiva` já é um `SheetMeDeve` e os dois chamadores a
  embrulhavam em outro: duas alças, padding dobrado.
- [x] F02 [MÉDIA] `1g`/`7a` — o foco inicial está invertido: em `1g` o campo "Quanto?" nasce em
  foco; em `7a`, quem nasce em foco é a pessoa. `tela_nova_divida.dart:210`
- [x] F03 [MÉDIA] `8a`/`8b` — as duas telas não têm seta de voltar no desenho. `passos.dart:136`
- [x] F04 [MÉDIA] `11b` — o erro de campo traz a saída sublinhada dentro da mensagem ("Esse
  e-mail já tem conta · _Entrar_"). Hoje é texto liso, sem toque.
- [x] F05 [MÉDIA] `3b` — a conversa fica ancorada embaixo; hoje a resposta nova nasce fora da
  tela depois da dobra. `tela_conversa.dart:155`
- [x] F06 [BAIXA] `9b` — gap 16 entre o subtítulo e "Sair", não 24.
- [x] F07 [BAIXA] `11b`/`12d` — a mensagem de erro fica 8 abaixo do campo, não 6.
- [x] F08 [BAIXA] `1l` — gap 12 entre os links e a linha da versão, não 4.
- [x] F09 [BAIXA] `2a` — 16 entre a seta e o bloco da marca, não 4.
- [x] F10 [BAIXA] `1t` quitado — gap 12 uniforme, inclusive antes de "Agradecer no WhatsApp".
- [x] F11 [BAIXA] `1m` — "Tentar de novo" com padding lateral 40.
- [x] F12 [BAIXA] `1c`/`8c` — o rodapé fica a 24 em `1c` e 16 em `8c`, não 12 nos dois.
- [x] F13 [BAIXA] `4f` — gap 16 entre o botão e "Usar comando grátis".
- [x] F14 [BAIXA] `7c`/`1t` — a caixa do valor tem padding 16 (só `1i` usa 18).
- [x] F15 [BAIXA] `12c` — o texto das barras sem microfone é `#5F6368`.
- [x] F16 [BAIXA] `1k` — a inicial do avatar de 40 é 16/700, não 18/700.
- [x] F17 [BAIXA] `1l` — falta o link da exclusão pela web no rodapé de Ajustes.
- [x] F18 [BAIXA] `12b` — na carência o selo continua "ATIVA"; só entra a faixa âmbar.
- [x] F19 [BAIXA] `1h`/`7b` — gap 12 antes do "⋯", não 8.

## G. Bugs (9)

- [x] G01 [ALTA] `editar_divida` sem trava do devedor: edição e pagamento simultâneos passavam os
  dois e a dívida ficava com `pagamentos > valor` — 422 em toda leitura, sem conserto pelo app.
- [x] G02 [MÉDIA] falha do Resend virava 500 em `/auth/esqueci-senha`, e isso é um oráculo de
  contas: 202 para quem não tem conta, 500 para quem tem (RN-103).
- [x] G03 [MÉDIA] proposta do Téo confirmada duas vezes em paralelo cria a dívida duas vezes;
  o card também continua tocável durante a chamada.
- [x] G04 [MÉDIA] trocar a senha derruba a própria sessão e o app expulsa a pessoa em até 15 min.
- [x] G05 [MÉDIA] não há caminho para limpar uma observação já gravada (`11d`).
- [x] G06 [MÉDIA] `_hoje` do app é `DateTime.now()` no fuso do aparelho e vira `pago_em` /
  `emprestado_em`: aparelho à frente de São Paulo leva 422 num campo que ninguém preencheu.
- [x] G07 [MÉDIA] o sheet de pagamento fecha antes da resposta: a recusa do servidor vira toast e
  o valor digitado se perde, em vez do erro embaixo do campo (`11b`/`12d`).
- [x] G08 [BAIXA] perder a sessão cai no onboarding `1b` em vez de `8c` (RN-102).
- [x] G09 [BAIXA] todo 402 na conversa zera o contador de comandos grátis, inclusive o 402 de
  RN-145 (exportação), que não gasta comando nenhum.

## H. Conformidade de testes (37)

- [x] H01 [ALTA] as quatro jornadas tocam em "Criar minha conta"; o botão de `8b` é "Criar conta".
  Nenhuma delas pode ter rodado verde.
- [x] H02 [ALTA] os dois testes de paginação de PDF aceitam `count(b"/Page") >= 2`, que qualquer
  PDF de uma página satisfaz.
- [x] H03 [ALTA] a jornada 2 afirma `textContaining('0,00')` depois de quitar — casa com
  "R$ 400,00" e passa sem quitação nenhuma.
- [x] H04 [ALTA] o percentual recebido é recalculado no app; o teste consagra a duplicação.
- [x] H05 [ALTA] `abrirTeo` toca no convite "se estiver na tela": ramo que se adapta em vez de
  asserção.
- [x] H06 [ALTA] o rollback do toggle só assere o rótulo da seção, que já estava na tela.
- [x] H07 [ALTA] a jornada 2 deveria entrar por `8c` e verificar a barra; cria conta nova.
- [x] H08 [MÉDIA] `test_exclusoes.py` tem uma condição insatisfazível: metade do teste nunca roda.
- [x] H09 [MÉDIA] `test_autenticacao.py:84` compara o campo `regra` consigo mesmo.
- [x] H10 [MÉDIA] `sessao_test.dart:161` lê um cofre novo e vazio para provar preservação.
- [x] H11 [MÉDIA] `mutmut run --paths-to-mutate` não existe no mutmut 3.x: o sinal noturno de
  mutação nunca gerou um mutante.
- [x] H12 [MÉDIA] a avaliação do Téo não registra taxa de acerto nem alerta na queda.
- [x] H13 [MÉDIA] `divida()` fixa valores formatados que ignoram os parâmetros.
- [x] H14 [MÉDIA] `detalhe(saldo:)` congela `total_pago_formatado` e `percentual_pago`.
- [x] H15 [MÉDIA] `confereContrato` compara só as chaves de primeiro nível.
- [x] H16 [MÉDIA] Hypothesis sem perfil: `deadline` e seed variável deixam o vermelho
  irreprodutível.
- [x] H17 [MÉDIA] as exclusões do app não têm o equivalente ao congelamento do `omit`.
- [x] H18 [MÉDIA] `LojaDoPlay.comprar` tem lógica de verdade sob `coverage:ignore`.
- [x] H19 [MÉDIA] a jornada de sessão dorme 70 segundos e não verifica a variável do compose.
- [x] H20 [MÉDIA] "selecionado e em repouso têm a mesma altura" não compara altura nenhuma.
- [x] H21 [MÉDIA] "12b — assinante vê a assinatura e o atalho do Play" não abre `12b`.
- [x] H22 [MÉDIA] RN-092 é verificada por dois 401; linhas órfãs passariam.
- [x] H23 [MÉDIA] `quitado_centavos > 0` onde o valor exato é o que importa.
- [x] H24 [MÉDIA] RN-084/RN-030/RN-110 revalidadas dentro do widget, com teste que consagra a
  duplicação.
- [x] H25 [MÉDIA] os três "desistir do seletor não muda nada" asseram o estado anterior.
- [x] H26 [MÉDIA] os testes de RN-163 não asseram a ausência do spinner de tela cheia.
- [x] H27 [MÉDIA] `campo`/`campoComErro` nunca é verificado: ninguém confere que o erro sai
  embaixo do campo certo (`11b`).
- [x] H28 [MÉDIA] `ApiRoteirizada` não reprova roteiro que sobra, e o RN-152 não passa pelo login.
- [x] H29 [MÉDIA] "login com corpo vazio não trava a tela" assere o que já estava na tela.
- [x] H30 [MÉDIA] "do mais recente ao mais antigo" e "0%/100%" não verificam o que prometem.
- [x] H31 [BAIXA] faltam goldens de `1g`, `1c`/`8a`/`8b`, `7b`/`7c`, `11c`, `9b`, `4b`/`4c`, `12d`.
- [x] H32 [BAIXA] o job de jornadas roda em todo pull request.
- [x] H33 [BAIXA] citação de RN sem relação com o que o teste faz.
- [x] H34 [BAIXA] RN-170 e RN-090 citadas sem teste que as verifique.
- [x] H35 [BAIXA] `expect(tokenInicial, isNotNull)` e `DateTime.now()` nas jornadas.
- [x] H36 [BAIXA] chamadas sem asserção em `adaptadores_test.dart`.
- [x] H37 [BAIXA] `icones_test.dart` não pega a troca de set que diz guardar.

## I. Completude (14)

- [x] I01 [ALTA] `POST /auth/redefinir` é inalcançável: falta a página web e o deep link.
- [x] I02 [MÉDIA] sem `RESEND_API_KEY`, o correio silencioso engole o envio sem log.
- [x] I03 [MÉDIA] o README diz que bastam Docker, uv e Flutter; o bloco de verificação exige
  Node, JDK e Android SDK.
- [x] I04 [MÉDIA] `docs/plano.md` traz contagens antigas de teste e omite o gate de ramo.
- [x] I05 [MÉDIA] `go_router` declarado no `pubspec.yaml` e nunca importado.
- [x] I06 [MÉDIA] `docs/decisoes.md` diz "uma exclusão a mais no Dart"; são sete blocos.
- [x] I07 [BAIXA] `docs/decisoes.md` ainda fala em WeasyPrint; o PDF é ReportLab e já existe.
- [x] I08 [BAIXA] `api/app/__main__.py` está no `omit` e não existe.
- [x] I09 [BAIXA] `docs/plano.md` diz 9 rotas com id de recurso; são 11.
- [x] I10 [BAIXA] `scripts/*.py` ficam fora do lint e do type-check.
- [x] I11 [BAIXA] `app/README.md` é o boilerplate do Flutter.
- [x] I12 [BAIXA] o rollback do deploy volta para `HEAD~1` e não roda smoke depois.
- [x] I13 [BAIXA] `1j` não tem contrapartida no app (decisão registrada, sem teste que a fixe).
- [x] I14 — baseline: a auditoria rodou antes das correções de F01 e G01.

---

# Terceira rodada

Rodada sobre `2daa9a4`, com F, G, H e I zerados.

## J. Fidelidade (31)

- [x] J01 [ALTA] `12c` — o microfone nunca era detectado: `isAvailable` só liga depois de
  `initialize()`, e ninguém chamava.
- [x] J02 [ALTA] `12f` — a faixa de anúncio é adaptativa, não 320×50 fixo.
- [x] J03 [ALTA] `7a` — nenhum caminho de produção construía `DevedorReconhecido`.
- [x] J04 [MÉDIA] `11b`/`8c` — no envio o botão troca o rótulo para "Entrando…".
- [x] J05 [MÉDIA] `12e` — a aba ativa usa o glifo preenchido; as outras, o contornado.
- [x] J06 [MÉDIA] `12d` — o anel de foco vale para todo componente, não só o botão.
- [x] J07 [MÉDIA] `12d`/`1i` — "Maior que os R$ 450 em aberto" na forma curta.
- [x] J08 [MÉDIA] `9a` — "Senha atual" não tem o olho de mostrar/ocultar.
- [x] J09 [MÉDIA] `9c` — o campo da exclusão também não tem o olho.
- [x] J10 [MÉDIA] `9c` — o link da exclusão pela web mora em `1l`, não como quinto bloco aqui.
- [x] J11 [MÉDIA] `4d` — o valor da resposta de consulta sai em negrito **verde**.
- [x] J12 [MÉDIA] `2a` — o microfone do benefício tem a cápsula **e** o arco.
- [x] J13 [MÉDIA] `1u` — quatro alvos de toque abaixo de 48dp.
- [x] J14 [BAIXA] `11b` — o botão em envio vem a 85% de opacidade.
- [x] J15 [BAIXA] `9b` — o "Cancelar" contornado é 17/700.
- [x] J16 [BAIXA] `11b` — a mensagem de erro é recuada 4 à direita.
- [x] J17 [BAIXA] `11d` — o rótulo fica 8 acima do campo.
- [x] J18 [BAIXA] `11e` — o círculo da seta é puxado para fora da margem.
- [x] J19 [BAIXA] a seta dentro do círculo de 48 é 20, não 24.
- [x] J20 [BAIXA] `11f` — o spinner de "Mandar no WhatsApp" vem antes do rótulo, 20/traço 3.
- [x] J21 [BAIXA] `1h`/`7b` — o herói de 34 tem `letter-spacing:-1`.
- [x] J22 [BAIXA] `7a` — a inicial do avatar de 32 é 14.
- [x] J23 [BAIXA] `7a` — o container usa gap 12 (contra 16 de `1g`).
- [x] J24 [BAIXA] `7a` — a observação aberta é 16px com padding 15/14.
- [x] J25 [BAIXA] `4e` — o sheet do menu tem gap 4 entre os blocos.
- [x] J26 [BAIXA] `8b` — o rodapé dos termos fica a 12 do botão.
- [x] J27 [BAIXA] `9a`/`9c` — o cabeçalho tem `margin-left:-4px`.
- [x] J28 [BAIXA] `2a` — o bloco de benefícios abre 18 abaixo do título.
- [x] J29 [BAIXA] `2a` — a descrição do card em destaque é `#15662D` a 85%.
- [x] J30 [BAIXA] `1l` — a lista de benefícios do card do Pro é `#15662D` a 90%.
- [x] J31 [BAIXA] `4c` — os chips da confirmação destrutiva têm padding lateral 20.

## K. Bugs (7)

- [x] K01 [ALTA] compra paga e perdida quando a validação falha — sem restauração.
- [x] K02 [MÉDIA] `11d` engole o erro de campo que não seja valor, data ou observação.
- [x] K03 [MÉDIA] `_reverter_vencimento` pode violar o check de datas e virar 500.
- [x] K04 [BAIXA] editar `emprestado_em` não confere os pagamentos já registrados (RN-031).
- [x] K05 [BAIXA] `lazy="selectin"` carrega o grafo inteiro em toda rota autenticada.
- [x] K06 [BAIXA] token de acesso aceito depois da sessão revogada.
- [x] K07 [BAIXA] sair derrubava todos os aparelhos.

## L. Completude (7)

- [x] L01 [ALTA] `flutter analyze` acusava um issue e o CI reprovaria.
- [x] L02 [MÉDIA] o job do Téo no noturno rodava o pytest na raiz.
- [x] L03 [MÉDIA] `working-directory` num passo `uses:`.
- [x] L04 [MÉDIA] faltava o job de migrations sobre dump anonimizado.
- [x] L05 [BAIXA] faltava auditoria de dependências no noturno.
- [x] L06 [BAIXA] o README não declarava o Python 3 que os gates usam.
- [x] L07 — os dois "ALTA" restantes do relatório eram do estado transitório da árvore.

## M. Conformidade de testes — terceira rodada (29)


- [x] M01 [MÉDIA] `ProvedorRoteirizado` descarta em silêncio o roteiro que sobra.
- [x] M02 [MÉDIA] o teto de rodadas é comparado com a própria constante.
- [x] M03 [MÉDIA] `openapi() == openapi()` compara o esquema memorizado consigo mesmo.
- [x] M04 [MÉDIA] RN-123 citada sem teste que prove que apagar não é desfazível.
- [x] M05 [MÉDIA] RN-101 — nada prova que o Argon2 roda contra o hash falso.
- [x] M06 [MÉDIA] faltam três dos quatro caminhos tortos das tools do Téo.
- [x] M07 [MÉDIA] `monkeypatch` sobre código nosso em `test_concorrencia`.
- [x] M08 [MÉDIA] o teste de RN-060 no app lê o relógio real dos dois lados.
- [x] M09 [MÉDIA] "o ▲ repinta quando a cor muda" não olha `shouldRepaint`.
- [x] M10 [MÉDIA] "repouso, foco e erro mudam a borda" não confere borda nenhuma.
- [x] M11 [MÉDIA] "a barra é sempre verde; a trilha avisa o atraso" não olha cor.
- [x] M12 [MÉDIA] RN-163 no detalhe (`1h`) não tem teste do esqueleto.
- [x] M13 [MÉDIA] quatro testes passam `campoComErro` e não conferem onde a mensagem sai.
- [x] M14 [MÉDIA] a cota de comandos grátis está escrita em duro no app.
- [x] M15 [MÉDIA] o duplo responde 401/RN-105 onde a API responde 422/RN-092.
- [x] M16 [MÉDIA] duplo roteiriza 402 numa rota que nunca o produz.
- [x] M17 [MÉDIA] `11f` só confere que os bytes existem, não o que eles são.
- [x] M18 [MÉDIA] `detalhe_test.divida()` monta corpo impossível (saldo formatado × centavos).
- [x] M19 [MÉDIA] `resumo_test` fixa um total atrasado que não fecha com a lista.
- [x] M20 [MÉDIA] a taxa de acerto do Téo não tem linha de base nem alerta na queda.
- [x] M21 [BAIXA] `tz.setLocalLocation` restaurado sem `addTearDown`.
- [x] M22 [BAIXA] "percentual fora da faixa" não confere o corte.
- [x] M23 [BAIXA] `verificar_contrato.sh` não enxerga arquivo novo não rastreado.
- [x] M24 [BAIXA] a completude das rotas lê o OpenAPI, não o roteador.
- [x] M25 [BAIXA] RN-164 citada num teste de rotação de token.
- [x] M26 [BAIXA] RN-132 citada num teste do menu de editar dívida.
- [x] M27 [BAIXA] "usa o mês corrente por padrão" manda o mês explícito.
- [x] M28 [BAIXA] dois testes de concorrência chamam funções privadas.
- [x] M29 [BAIXA] a propriedade do rateio não pode falhar pelo motivo que anuncia.

### Fora dos quatro blocos — a auditoria da camada de API que chegou depois

Um quinto passe sobre a suíte da API entregou o relatório já com J e M em andamento. O que ele
trouxe de novo foi corrigido junto:

- [x] N01 [ALTA] a cobertura caíra abaixo de 100% (linha **e** ramo) nos componentes novos: o
  `onFocusChange` do anel de foco, o `shouldRepaint` do arco do microfone e dois construtores
  `const` que nenhum teste chamava em tempo de execução.
- [x] N02 [MÉDIA] `detalhe(saldo: 0)` montava dívida "atrasada" com saldo zero — RN-050 diz
  quitada, e a transição da tela de detalhe nunca era exercitada com um corpo real.
- [x] N03 [MÉDIA] `hojeEmSaoPaulo() == diaEmSaoPaulo(DateTime.now())` comparava o relógio com ele
  mesmo; virou asserção sobre a data pura.
- [x] N04 [MÉDIA] o helper de RN-162 não conferia a **ausência** do "Falar com o suporte" na
  primeira falha, que é a metade que a regra realmente promete.
- [x] N05 [BAIXA] `outroNaLista` herdava `quantidade_atrasadas: 1` em quem está em dia, e um
  teste montava "quitada" com R$ 450 de saldo em aberto.

---

# Quarta rodada

Rodada sobre `bdb1aeb`, com J, K, L, M e N zerados.

## O. Fidelidade (19)

- [x] O01 [ALTA] `1h`/`7b` — "Cobrar pelo WhatsApp" é bloco de largura cheia, não pílula do tamanho
  do texto.
- [x] O02 [ALTA] `1t` — "Agradecer no WhatsApp" só fecha o sheet; nada abre o WhatsApp.
- [x] O03 [MÉDIA] `3b` — o valor no balão é negrito **preto**; o verde é só de `4d`.
- [x] O04 [MÉDIA] `12d` — o botão desabilitado até o campo obrigatório ser preenchido não existe.
- [x] O05 [MÉDIA] `12b` — mexer num toggle de `1l` apaga `assinante_desde` e a tela mostra "—".
- [x] O06 [MÉDIA] `12d` — o anel de foco ainda não chega a chip de valor, toggle, linhas de `1l`,
  "Cobrar →" e itens do menu de `4e`.
- [x] O07 [MÉDIA] `1b`/`12d` — sete alvos abaixo de 48dp que a varredura não pega, porque
  `excludeSemantics` sobre `InkWell` apaga a ação de toque do nó.
- [x] O08 [BAIXA] `11e` — do círculo da seta ao título são 18, não 24.
- [x] O09 [BAIXA] `11b` — o spinner do botão tem trilha branca a 35%.
- [x] O10 [BAIXA] `1i`/`7c` — a mensagem de erro do valor também é recuada 4.
- [x] O11 [BAIXA] `7b` — a barra do card de saldo abre 12 abaixo do valor (14 é só de `1h`).
- [x] O12 [BAIXA] `11d` — a inicial do avatar de 34 é 14.
- [x] O13 [BAIXA] `1l` — a linha do toggle tem gap 12.
- [x] O14 [BAIXA] `4b`/`4c`/`4d` — a ação do card verde cresce a área sem crescer o card: sem
  equivalente estável no Flutter; o alvo de 48dp vence, decisão registrada.
- [x] O15 [BAIXA] `3c` — o sheet fecha com 24, não 28.
- [x] O16 [BAIXA] `3c` — o anel do botão de voz é sombra, fora do layout.
- [x] O17 [BAIXA] `3c` — o ✕ do rodapé herda a cor da linha.
- [x] O18 [BAIXA] `9a`/`9c` — as duas telas são desenhadas com o teclado aberto.
- [x] O19 [BAIXA] `1k` — o gráfico do desenho tem 5 colunas e RN-134 escreve 6: vale a regra,
  decisão registrada.

## P. Bugs (20)

- [x] P01 [ALTA] `editar_divida` muda a linha antes de validar; no Téo a `ErroDeRegra` é engolida e
  o flush seguinte estoura 500.
- [x] P02 [ALTA] `mudar_vencimento` não tira a data, e o Téo diz que tirou.
- [x] P03 [ALTA] o token de redefinição vai na query string e cai no log de acesso.
- [x] P04 [MÉDIA] a proposta de dívida do Téo não valida nada: o card nasce impossível de confirmar.
- [x] P05 [MÉDIA] RN-104 — o link de uso único aceita dois usos simultâneos.
- [x] P06 [MÉDIA] o sheet de escuta não tem `dispose`: o microfone continua ligado.
- [x] P07 [MÉDIA] escolher um contato recria a tela e apaga o formulário inteiro.
- [x] P08 [MÉDIA] dois toques em "Marcar como quitado" trocam o toast com "Desfazer" por um erro.
- [x] P09 [MÉDIA] trocar o formato em `11f` dispara gerações concorrentes; a última a chegar vence.
- [x] P10 [MÉDIA] a revalidação da compra pendente lança para a zona e a tela não diz nada.
- [x] P11 [MÉDIA] o convite de `4f` se empilha sobre o sheet de escuta já aberto.
- [x] P12 [MÉDIA] `JWT_SEGREDO` tem padrão versionado que passa no `min_length`.
- [x] P13 [MÉDIA] nenhuma limitação de taxa em `/auth/login`, `/auth/esqueci-senha` e
  `/auth/redefinir`.
- [x] P14 [BAIXA] `pro_ate` é sobrescrito sem comparar com o que já estava lá.
- [x] P15 [BAIXA] `atualizar_configuracoes` só registra a primeira mudança no journal.
- [x] P16 [BAIXA] o toggle de `1l` volta sozinho, em silêncio, quando a rede falha.
- [x] P17 [BAIXA] `esquecer_senha` não invalida os links anteriores.
- [x] P18 [BAIXA] "Desfazer" e "Compartilhar" do card verde sem trava de reentrância.
- [x] P19 [BAIXA] `journal` escreve em coluna vinda do payload, sem allowlist.
- [x] P20 [BAIXA] `ControladorDeDinheiro` estoura o int64 e zera o campo enquanto se digita.

## Q. Completude (10)

- [x] Q01 [ALTA] as quatro páginas públicas (`/termos`, `/privacidade`, `/suporte`,
  `/excluir-conta`) não existem em lugar nenhum.
- [x] Q02 [ALTA] nenhum dos quatro pontos de instrumentação de "Depois do deploy" existe.
- [x] Q03 [MÉDIA] faltam os goldens de `8a`, `8b`, `4b`, `4c` e `12d`, com H31 marcado como fechado.
- [x] Q04 [MÉDIA] o preço do Pro no card de `1l` está escrito em duro.
- [x] Q05 [MÉDIA] a versão exibida em `1l` está em duro e não vem do build.
- [x] Q06 [MÉDIA] o rollback do deploy não desfaz a migration.
- [x] Q07 [MÉDIA] o noturno não abre issue quando o acerto do Téo cai.
- [x] Q08 [MÉDIA] `docs/plano.md` traz contagens antigas e uma rodada a mais.
- [x] Q09 [BAIXA] nenhuma execução roda a suíte em ordem nova.
- [x] Q10 [BAIXA] a justificativa de não ter roteador declarativo já não vale.

## R. Conformidade de testes (7)

- [x] R01 [MÉDIA] as seis corridas de `test_concorrencia` chamam o serviço, não o endpoint HTTP:
  todas passaram a correr por dois clientes HTTP, cada um na sua conexão. O único que continua no
  serviço é o conflito sem pessoa na releitura — ele não tem porta HTTP, porque exige um usuário
  que já não existe.
- [x] R02 [MÉDIA] "renovação atualiza a mesma assinatura" não conta linhas na tabela.
- [x] R03 [MÉDIA] "do mais recente ao mais antigo" no detalhe não compara posição.
- [x] R04 [BAIXA] a segunda asserção da varredura do Téo é tautológica.
- [x] R05 [BAIXA] `9c` — "senha errada aparece embaixo do campo" não olha onde a mensagem sai.
- [x] R06 [BAIXA] `TopoDoInicioCarregando(key: UniqueKey()).key` só lê de volta o argumento.
- [x] R07 [BAIXA] `LinhaDeBeneficioAtivo(...).ultima` idem.
- [x] R08 — `casca_test.dart` e `fluxo_test.dart` auditados linha a linha na volta: sem achado.

## S. Conformidade de testes — `casca_test` e `fluxo_test` (8)

- [x] S01 [ALTA] `print` de depuração no lugar da asserção do erro da compra pendente — era um
  estado transitório da árvore; o `expect` já estava lá quando o relatório chegou.
- [x] S02 [MÉDIA] `fluxo_test` — RN-102 é forçada pelo provider, sem passar pela renovação.
- [x] S03 [MÉDIA] `fluxo_test` — o teste de RN-161 verifica RN-160.
- [x] S04 [MÉDIA] `ApiRoteirizada` roteia sem a query string.
- [x] S05 [MÉDIA] os corpos do Téo e da exportação escritos à mão não passam pelo contrato.
- [x] S06 [BAIXA] RN-080 citada num teste do seletor de data.
- [x] S07 [BAIXA] RN-085 citada num teste do rótulo do chip.
- [x] S08 [BAIXA] `fluxo_test` mantém cópia paralela dos fixtures, fora do `confereContrato`.

### Fora das listas — o que a subida real do container mostrou

Provar as correções num `docker compose up` de verdade rendeu dois achados que nenhuma das
quatro rodadas tinha pego:

- [x] T01 [ALTA] a API subia sem `JWT_SEGREDO` e respondia `/saude` com 200 — o health check do
  deploy a dava por saudável — enquanto toda rota autenticada estourava 500. A configuração só
  era lida na primeira requisição; agora é lida no ciclo de vida, e o container morre na subida,
  que é o que `configuracoes.py` sempre prometeu.
- [x] T02 [MÉDIA] a forma obrigatória do compose (`${JWT_SEGREDO:?...}`) quebrava **todo**
  comando do arquivo, inclusive o `logs` — que é justamente o que se chama quando algo deu
  errado. A variável volta a ser opcional no compose; quem recusa é a aplicação.
- [x] T03 [BAIXA] o teste da cascata de RN-090 contava linhas da tabela inteira; passou a seguir
  a cadeia até o dono, para não responder por dados de outra conta.

---

# Quinta rodada

Rodada sobre `241af5b`. Três revisores; o que veio dela, todo fechado:

## U. Acessibilidade e segurança (as duas classes que a rodada revelou)

- [x] U01 [ALTA] `Semantics(excludeSemantics: true)` sobre `InkWell` apaga a ação de toque do nó:
  o TalkBack anunciava ~25 botões e o duplo-toque não chamava nada. A ação passou para o nó
  anunciado, e `alvos_de_toque_test.dart` ganhou a varredura que reprova qualquer nó com
  `isButton` e sem `tap` — em 21 telas.
- [x] U02 [ALTA] `12d` pede o anel de foco em **tudo**: 37 tocáveis não o tinham. O mesmo teste
  agora exige um `AnelDeFoco` acima de todo `InkWell`/`InkResponse`.
- [x] U03 [ALTA] a página de `11e` era servida com as chaves do CSS e do JavaScript **dobradas**
  — resto de quando ela era um molde de `.format()`. A página subia sem estilo, o `submit` nunca
  era registrado e "Salvar nova senha" não fazia nada: `POST /auth/redefinir` tinha voltado a ser
  inalcançável. Há teste do HTML servido, nas cinco páginas.
- [x] U04 [ALTA] o middleware de medição não tinha `finally`, então **nenhum 500 virava linha de
  log** — a taxa de erro por endpoint enxergava 2xx e 4xx e era cega para o que importa.
- [x] U05 [ALTA] a poda do limitador não podava (o `del` era desfeito na linha seguinte), e o
  teste que a "provava" asseria justamente que nada era esquecido.
- [x] U06 [ALTA] `MEDEVE_DOCS` tinha padrão **aberto**: a VM subiria com `/docs` público, ao
  contrário do que o comentário ao lado dizia. Configuração de segurança falha fechada.
- [x] U07 [ALTA] `_limpar` das corridas não apagava nada — commitava dentro do savepoint do teste
  — e deixava sete contas por execução no banco. Agora limpa pela conexão que criou.
- [x] U08 [MÉDIA] cursor forjado com fuso derrubava `GET /devedores` com 500.
- [x] U09 [MÉDIA] `/auth/cadastro` ficou fora dos tetos, sendo a porta mais cara (Argon2id) e um
  oráculo de enumeração.
- [x] U10 [MÉDIA] `validar` de assinatura fazia check-then-insert em coluna `UNIQUE`: duas
  validações simultâneas do mesmo token davam 500 em quem acabou de pagar.
- [x] U11 [MÉDIA] o teto usava só `client.host`: atrás de proxy, dez requisições de qualquer
  pessoa fechariam o login do app inteiro.
- [x] U12 [MÉDIA] a rota ia para o log como caminho concreto quando não casava rota nenhuma —
  série por URL inventada, e id de recurso no log.
- [x] U13 [MÉDIA] `mudar_vencimento` sem `vence_em` no pedido apagava o prazo em silêncio.
- [x] U14 [MÉDIA] `PrecisaSerPro` caía no `except Exception` do loop e gritava como bug de
  código a cada pedido de PDF de quem não é Pro.
- [x] U15 [MÉDIA] o congelamento das exclusões cobria metade: o alcance da dispensa de `const`
  não era guardado, e o caso de prova era o único que a fazia parecer apertada.
- [x] U16 [MÉDIA] a varredura media só `InkWell` (`byType` é exato) e cobria 14 telas; agora
  mede `InkResponse` também e cobre 21, com `4e`, `11d`, `11f`, `1t`, `12c`, `4f` e `11e`.
- [x] U17 [MÉDIA] o teste dos endereços públicos repetia os literais em vez de ler `links.dart`.
- [x] U18 [BAIXA] `Retry-After` no 429; `exclude_also` congelado; `expira_em` do desfazer virou
  instante completo; a exclusão pela web encerra a sessão que abriu quando falha; `/docs` fora
  do ar em produção; contagens do plano atualizadas.

## Bloco V — sexta rodada: pixel, teclado e o que o compose entrega

Rodada com os três revisores. Dois defeitos ALTA vieram das correções da quinta rodada — o anel
de foco que ela espalhou por 46 pontos era, ele mesmo, o problema. Os achados que nenhuma
verificação da suíte pegava saíram de ler **pixel** (a imagem final do anel) e de percorrer a
**travessia de teclado**; e, do lado da API, de olhar o arquivo que o deploy usa em vez do padrão
do código.

- [x] V01 [ALTA] `AnelDeFoco` pintava as duas cores como `BoxShadow`, que fica **atrás** do
  filho. Nos 13 anéis dentro de um `Material` colorido o filho é transparente — a cor mora no
  `Material` acima —, então o branco de 3dp cobria o botão inteiro: o primário focado ficava
  branco e sem rótulo, e "Assinar Pro", "Mandar no WhatsApp" e o FAB sumiam igual. Virou
  `CustomPaint` com contorno à frente, desenhado só para fora da borda. O teste novo lê os
  pixels da imagem: miolo intacto, branco de 0 a 3, verde de 3 a 6, nada além de 6.
- [x] V02 [ALTA] `_ComAnelDeFoco` e `_BotaoMeDeveState` criavam um `Focus` focável cada, acima do
  `Focus` que o próprio `InkWell` já tem: três paradas por botão, duas sem nada para acionar. Em
  `8c`, 14 TABs sem alcançar "Entrar". Agora o `Focus` do anel é `canRequestFocus: false,
  skipTraversal: true` e o botão não tem `Focus` próprio. Gate novo na varredura: nenhuma tela
  pode ter mais paradas de travessia do que coisas para acionar.
- [x] V03 [ALTA] `validar` conferia o dono do token de compra **antes** do insert; quem perdia a
  corrida do índice único relia a linha da outra conta e escrevia por cima. O mesmo token dava
  Pro a duas pessoas, e a segunda ficava invisível para RN-142 e RN-143.
- [x] V04 [ALTA] `docker-compose.yml` tinha `MEDEVE_DOCS: ${MEDEVE_DOCS:-1}`: variável não
  definida é exatamente o caso da VM, e era o caso em que o `:-1` entrava. O padrão da aplicação
  é fechado e havia teste disso — só que ninguém testava o que o compose entrega.
- [x] V05 [ALTA] `scripts/smoke.sh` exigia `/openapi.json` público, então fechar a documentação
  reprovava todo deploy e o rollback devolvia a versão que a publicava. Agora o smoke confere que
  ela está **fechada**; as rotas do app são provadas usando-as, no passo de escrita.
- [x] V06 [ALTA] o teste que varre o lcov e prova que toda dispensa do gate do app cai numa das
  duas formas congeladas pulava quando não havia cobertura gerada — e no CI nunca havia, porque o
  job da API não roda `flutter test`. A parte que precisa do lcov virou um teto de dispensas
  dentro de `scripts/cobertura_app.py`, que é gate no job do app.
- [x] V07 [MÉDIA] anel duplo no `BotaoMeDeve`: halo de 12dp em vez dos 3 brancos e 3 verdes.
- [x] V08 [MÉDIA] `Limitador` sem teto de chaves. A poda por tempo não basta: dentro da janela
  nada é liberado, e quem enche a memória manda tráfego, não espera. Balde de 10 000 origens,
  descartando a menos recente — e quem está martelando agora nunca é a menos recente.
- [x] V09 [MÉDIA] oito pontos com `Semantics(onTap:)` sem `excludeSemantics`: o `InkWell`
  publicava um segundo nó tocável dentro do primeiro. `8c` anunciava "Esqueci minha senha" duas
  vezes; `7c` duplicava as três linhas de dívida; `1l`, os dois toggles.
- [x] V10 [MÉDIA] `/excluir-conta` não encerrava a sessão no `catch` de rede — o ramo mais
  provável dos dois. Um token de 60 dias ficava vivo num navegador que pode não ser o da pessoa.
- [x] V11 [MÉDIA] todo 429 de RN-165 ia para o log como `rota: "(desconhecida)"`: o middleware
  curto-circuita antes do roteamento. Força bruta contra o login caía no mesmo balde das URLs
  inventadas por scanner.
- [x] V12 [MÉDIA] a varredura de alvos cobria 21 telas e deixava de fora justamente as que têm
  tocável que nenhuma outra renderiza: `3c`, `12b` com a faixa de carência, os blocos `4b`/`4c`/
  `4d`, `1b`, `8a`, `8b` e os estados `1f`, `1m`, `11a`. São 30 agora — e ela rola a lista até o
  fim, porque `find` não enxerga o que a viewport não montou.
- [x] V13 [MÉDIA] o anel aceito pela varredura era o de qualquer ancestral, casado por
  `contains('AnelDeFoco')` no nome do tipo: um segundo tocável dentro de um card já envolvido
  passava sem anel próprio. Agora a subida para no primeiro tocável acima e o casamento é por
  tipo.
- [x] V14 [MÉDIA] duas pílulas cresciam o **desenho** junto com o alvo, porque o `minHeight: 48`
  estava no mesmo widget que pinta o fundo: "Permitir" ia a 53dp e encostava na borda da barra de
  56, e "Assinar Pro" a 48. O 48 é do `SizedBox` de fora; quem pinta mantém a medida desenhada.
- [x] V15 [MÉDIA] `4b` jogava fora a `nota` do campo da proposta: o desenho escreve "**ontem,
  26/08**" e a tela mostrava "26/08". É a nota que deixa conferir a data sem fazer conta de
  calendário — a razão de a proposta existir.
- [x] V16 [MÉDIA] `1h` punha a caixa de observação depois do `Expanded`, e ela flutuava na base da
  tela com ~200dp de vazio no meio. Agora anda com a lista, 10 abaixo do último pagamento.
- [x] V17 [MÉDIA] com `BANCO_DE_TESTE_URL`, o que os testes de concorrência commitam sobrevivia à
  execução — duas contas e duas sessões medidas de uma execução anterior — e a versão do servidor
  não era conferida contra a imagem do CI. As duas coisas agora acontecem na subida da sessão.
- [x] V18 [MÉDIA] o golden de `12d` não retratava o foco visível, que é a razão de `12d` existir,
  e montava o erro de valor com o campo de texto comum em vez do campo de `1i`/`7c`.
- [x] V19 [BAIXA] `token_de_compra` cru no caminho da URL consultada no Google, com a credencial
  da conta de serviço: um token com `/` ou `..` pedia outro endpoint. Forma fechada em base64url
  no esquema, mais `quote(safe="")` na montagem.
- [x] V20 [BAIXA] o anel não seguia a forma do componente: raio 8 em volta do "Voltar" redondo, do
  FAB de raio 20 e do mic. São oito sítios, cada um com o raio do que envolve.
- [x] V21 [BAIXA] a varredura media só a altura do alvo, com a justificativa de que largura
  pequena é legítima — o desenho diz o contrário, nome por nome ("voltar, mic do chat, chips,
  'Desfazer' e ✕ com alvo 48dp"). Mede os dois lados.
- [x] V22 [BAIXA] goldens de `8a` e `8b` congelavam o campo vazio e o botão cinza; o desenho
  mostra os dois preenchidos, com o botão verde. E `1l` guardava o texto de reserva do card Pro —
  o ramo de quando a loja não respondeu — em vez de "depois R$ 7,99/mês".
- [x] V23 [BAIXA] `obter_configuracoes.cache_clear()` como última linha em vez de `finally`: a
  asserção do meio falhando deixava o cache global envenenado, e com `pytest-randomly` o vermelho
  passava a apontar para o teste seguinte.

## Bloco W — sétima rodada: a correção que não corrigia

Rodada inteira sobre o bloco V. Três dos dez achados são correções da sexta rodada que estavam
**inertes** — o código certo, escrito, revisado, e sem efeito nenhum. É o padrão que esta rodada
deixa registrado: um teste que confere a *forma* da correção (a string está lá, o widget está
lá, o campo existe) não prova que ela *acontece*.

- [x] W01 [ALTA] `AnelDeFoco` trocava a forma da árvore ao acender — sem foco devolvia o filho,
  com foco embrulhava num `CustomPaint`. `Widget.canUpdate` falha, o Flutter desmonta a subárvore
  e reinfla, e o `FocusNode` do `InkWell` que **acabou** de receber o foco morre junto. Metade
  dos TABs não pousava em nada, o Enter não acionava, e o anel ficava aceso sem foco. O
  `CustomPaint` agora está sempre na árvore e só o pintor muda.
- [x] W02 [ALTA] Com o anel aceso preso, os anéis acumulavam: três acesos ao mesmo tempo em `8c`.
  E `hasFocus` é verdadeiro para a subárvore inteira — a barra do Téo, que é tocável e contém o
  mic, acendia junto com ele e não era avisada quando o foco andava lá dentro. O `Focus` do anel
  saiu: quem decide é o **foco primário**, e o dono é o `_ComAnelDeFoco` mais próximo do nó
  focado.
- [x] W03 [ALTA] O gate de travessia contava nós em repouso e nunca apertava TAB — por isso não
  viu nada de W01. Agora percorre a tela inteira com TAB e exige, a cada parada, que o foco
  pouse num componente (e não caia no escopo da rota) e que exatamente um anel esteja aceso.
- [x] W04 [ALTA] O card `feito` da conversa (`4c`, RN-120) tinha 46dp — o último tocável do app
  abaixo do mínimo. Nenhuma das 30 telas varridas o renderizava; o teste que dizia medi-lo media
  o toast. O bloco entrou na varredura.
- [x] W05 [ALTA] A correção V10 nunca rodou: `const sessao` era declarada dentro do `try` e lida
  no `catch`, e `const` é escopado ao bloco. A linha estourava `ReferenceError` antes de encerrar
  a sessão — o token de 60 dias continuava vivo, e o botão ficava travado até recarregar a
  página. O teste conferia a substring `encerrarSessao` no `catch`, e ela estava lá. Agora o
  `<script>` servido é **executado** no Node, com `fetch` roteirizado e DOM mínimo, nos três
  caminhos: rede caindo antes do login, rede caindo depois, e exclusão recusada.
- [x] W06 [MÉDIA] `PROXIES_CONFIAVEIS` não chegava ao container: o `environment:` do compose lista
  as variáveis uma a uma, o `Dockerfile` não copia o `.env`, e o campo ficava vazio para sempre.
  Atrás do terminador TLS da VM, `X-Forwarded-For` era ignorado e o balde de RN-165 virava um só
  para o mundo inteiro — dez senhas erradas de qualquer pessoa trancavam o login do app. A
  correção U11 era código morto em produção. Gate novo: toda configuração que nasce vazia — as
  que **precisam** vir do ambiente — tem que aparecer no compose.
- [x] W07 [MÉDIA] A margem `+ rolaveis` do gate de travessia era falsa: `Scrollable` não cria nó
  de foco nenhum, e a conta ainda somava o `Scrollable` interno de cada campo de texto. Toda tela
  com campo ganhava uma parada morta de graça, e `8c` ganhava três — a classe exata de V02, na
  tela onde V02 foi diagnosticado. A margem saiu; a contagem passou a incluir o que está montado
  fora da tela, que era a folga real.
- [x] W08 [MÉDIA] `scripts/smoke.sh` não era executado por job nenhum — só pelo `deploy.yml`, que
  espera um segredo de VM que ainda não existe. Uma inversão na condição da documentação passava
  por todos os gates. Agora o job `jornadas` o roda contra a API que acabou de subir, sem
  `MEDEVE_DOCS`, que é como a VM roda. Rodando isso de verdade apareceu outra coisa: o container
  precisa ser reconstruído para a mudança valer — `up -d` sozinho reaproveita a imagem antiga.
- [x] W09 [MÉDIA] O teste da trava do banco reaproveitado tomava a trava sozinho e provava só a
  recusa sob contenção: soltá-la cedo demais — o defeito que ela existe para evitar — passava. O
  `assert not tomei` no caminho externo é o que distingue.
- [x] W10 [MÉDIA] `4b` — os valores da proposta não alinhavam à direita. `Spacer()` + `Flexible()`
  dividem a folga meio a meio; o desenho é `space-between`, com os três valores numa coluna
  colada à borda do card.
- [x] W11 [MÉDIA] `1i`/`7c` — o cursor do campo de valor caía **dentro** do número. O campo
  guarda os dígitos crus (`50000`) e quem aparece é o texto formatado (`R$ 500,00`); os dois são
  centrados, de larguras diferentes. O valor pintado é a interface, o campo só captura teclas:
  `showCursor: false`.
- [x] W12 [BAIXA] Id de recurso no **corpo** ficava fora da varredura de isolamento, que só olha
  id de caminho: `divida_id` em `POST /devedores/{id}/pagamentos` não tinha teste nenhum
  cruzando devedores ou contas. O comportamento estava certo; o que faltava era a guarda.
- [x] W13 [BAIXA] O golden de `8a` congelava a alça de seleção de texto — artefato de subir com
  `autofocus` e o controlador já preenchido. O texto passou a ser digitado no retrato.
- [x] W14 [BAIXA] O teste que varria o lcov era tautológico (a condição do `if` era a própria
  asserção) e pulava sem cobertura gerada. O que ele deveria provar já mora em dois lugares que
  rodam sempre: a forma de cada dispensa, congelada, e o tamanho, no teto do gate do app.

## Bloco X — oitava rodada: gate que não pega regressão

Dez achados. Nenhum é funcionalidade faltando; quase todos são **gate que passaria verde com o
defeito de volta**. Foi a rodada em que os revisores começaram a provar isso do jeito certo:
reintroduzindo a regressão e mostrando a suíte verde.

- [x] X01 [ALTA] `/nova-senha` (`11e`) tinha a doença W05 intacta: o único teste do `<script>`
  contava chaves e procurava a substring `fetch('/auth/redefinir', {`. `POST /auth/redefinir` só é
  alcançável por essa página — travar o botão é deixar a pessoa sem caminho para trocar a senha.
  A bancada de execução em Node passou a cobrir as duas páginas, nos três caminhos de cada uma.
- [x] X02 [MÉDIA] O TAB não percorria a tela: em `1l` havia 12 paradas e o teclado alcançava 10 —
  parava três vezes em "Início" e deixava "Resumo" e "Ajustes" para trás. A barra de abas e os
  links de rodapé caem na mesma faixa vertical, e a ordem de leitura os intercala. A barra virou
  um grupo de travessia e o conteúdo outro. O gate passou a exigir **paradas distintas**: em N
  TABs, N nós diferentes.
- [x] X03 [MÉDIA] O gate da trava do banco reaproveitado era inerte no caminho do CI: a asserção
  que distingue "soltou a trava cedo demais" só rodava com `BANCO_DE_TESTE_URL`, que workflow
  nenhum define. Agora a conferência roda com uma trava própria e exige que a conexão continue
  segurando o cadeado — a regressão foi reintroduzida e o teste falhou, como tem que falhar.
- [x] X04 [MÉDIA] O gate de configurações errava dos dois lados: o critério `default == ""` não
  alcançava campo obrigatório — que é justamente o estilo prescrito para segredo — nem
  `default=None`; e conferia só a **chave** no `environment:`, de modo que
  `PROXIES_CONFIAVEIS: ${PROXY_CONFIAVEL:-}` passava, renderizando vazio para sempre. Os dois
  buracos foram fechados e provados com o defeito de volta.
- [x] X05 [MÉDIA] `// coverage:ignore-line` era a **terceira** saída do gate de 100%, sem forma
  exigida, sem teto e sem teste: o `package:coverage` apaga a linha antes de escrever o lcov, e
  nada aqui a via passar. Hoje são 236 linhas dentro de blocos ignorados, mais que o teto das
  outras duas dispensas somadas, e não havia número nenhum. Teto declarado no gate do app.
- [x] X06 [MÉDIA] O smoke só era executado depois do merge (`if: github.event_name !=
  'pull_request'`), então o defeito que W08 corrigiu passaria por qualquer PR — o que segurava o
  PR era a asserção de substring. O job `api` agora sobe a API e roda o smoke em todo push.
- [x] X07 [MÉDIA] `1g` e `11d` — o cursor caía dentro do número no campo de valor do formulário: a
  correção W11 tinha sido aplicada só no campo do sheet. O desenho mostra os dois sem caret.
- [x] X08 [MÉDIA] `8c` abria com o foco no campo de **senha**, com o e-mail vazio: as primeiras
  teclas de quem chega iam para o campo errado. `9a` sempre fez o certo — primeiro campo com
  `autoFoco`, segundo sem.
- [x] X09 [MÉDIA] `12d`/`11b` — enviando, o botão saía da travessia (`onTap: null`), o anel
  apagava, o foco caía no escopo da rota e não voltava quando o envio terminava: o próximo TAB
  recomeçava do topo da tela. Agora o botão segue focável e apenas ignora o toque; desabilitado
  de verdade continua fora da travessia, como `12d` desenha.
- [x] X10 [BAIXA] O comentário de `PROXIES_CONFIAVEIS` no compose estava duplicado literalmente.

## Bloco Y — nona rodada: o byte que vazava a senha

Onze achados. O padrão da rodada anterior se repetiu — gate que não pega regressão —, mas apareceu
também a coisa mais grave de todas as nove rodadas: um byte que qualquer pessoa pode mandar, sem
conta, derrubava a requisição e levava o hash da senha para o log.

- [x] Y01 [ALTA] Um `\x00` em qualquer campo de texto virava 500 não tratado. Postgres não guarda
  esse byte, e quem descobria era o `asyncpg` com a linha já montada: a resposta saía como
  `Internal Server Error` em texto puro — fora do contrato, e o app a lia como queda de rede,
  mostrando `1m` para o que era entrada inválida — e o texto da exceção levava o SQL **com os
  parâmetros** para o log. Em `/auth/cadastro`, isso significa o hash Argon2id da senha indo para
  um lugar com outra política de acesso que o banco (RN-164). Um POST anônimo bastava. O byte é
  recusado como qualquer outra entrada, e um `exception_handler(Exception)` garante que nada mais
  escape com detalhe interno.
- [x] Y02 [ALTA] A bancada que executa as páginas web registrava só a **URL** chamada. Duas
  regressões passavam verdes: trocar a chave do token lido do fragmento — matando o "esqueci
  minha senha" inteiro, que é a única porta de `POST /auth/redefinir` — e parar de mandar a senha
  no corpo da exclusão de conta, que é a segunda conferência que `12f` exige. Agora registra
  método, cabeçalhos e corpo, e os testes conferem os três.
- [x] Y03 [ALTA] `7c` estourava com o teclado aberto: o campo de valor abre com `autofocus`,
  então o teclado sobe sempre, e com duas dívidas o conteúdo mede 616dp. Com um teclado de 320 —
  a altura comum num aparelho de 412 — metade do "Confirmar pagamento" ficava atrás dele, sem
  como alcançá-lo. O sheet passou a rolar quando não cabe; o gate que existia usava um sheet de
  duas linhas, que nunca chega no limite.
- [x] Y04 [ALTA] Com a fonte grande do sistema (1,3×, o maior passo dos ajustes do Android),
  cinco telas estouravam — e em `1h` o "Marcar como quitado" ficava **inteiro** abaixo da borda
  da tela, sem rolagem que o alcançasse: quem usa fonte grande perdia a ação de RN-055. A
  varredura das 30 telas passou a rodar também em 1,3×, e a escala é limitada nesse ponto, com a
  decisão registrada em `docs/decisoes.md`.
- [x] Y05 [MÉDIA] `BotaoMeDeve` nunca declarava `button: true`: o TalkBack lia "Entrar", "Apagar
  dívida" e "Excluir minha conta" sem dizer que são botões — e nos destrutivos o papel **é** o
  aviso. Todo o resto do app declarava; o gate conferia a direção contrária ("nó com papel de
  botão precisa ter ação"), então a ausência passava.
- [x] Y06 [MÉDIA] `// coverage:ignore-line` continuava sendo saída livre: o teto criado na rodada
  anterior contava só blocos. Seis linhas escondiam uma função inteira com decisão dentro sem
  mexer em nenhum contador.
- [x] Y07 [MÉDIA] O teto de linhas ignoradas era o único sem teste — e um contador quebrado é
  silencioso: um erro de digitação no marcador faria a conta cair de 236 para zero sem sinal
  nenhum. Agora o contador tem teste sobre fonte sintética, e o teto tem o seu.
- [x] Y08 [MÉDIA] `1m` — "Tentar de novo" saía com a largura toda (330dp) em vez de abraçar o
  texto (~191dp): o desenho não põe `width:100%` aqui, e um `Container` com `alignment` se estica
  até a restrição. A correção anterior tinha nascido inerte.
- [x] Y09 [BAIXA] O gate do compose casava o nome da variável por **prefixo**, então
  `PROXIES_CONFIAVEIS: ${PROXIES_CONFIAVEIS_ANTIGO:-}` passava — renderizando vazio para sempre,
  o mesmo efeito de não estar lá.
- [x] Y10 [BAIXA] `1k` — a linha "Quem está atrasado" estourava o card à direita: o lado esquerdo
  tinha `Expanded` com truncamento, o direito não. Acontecia também em escala normal, com três
  atrasados somando valores grandes.
- [x] Y11 [BAIXA] `1f` — o FAB fica 12dp abaixo do que `#1f` desenha. **Não corrigido, de
  propósito**: o desenho se contradiz. `#12a`, que ele mesmo chama de "layout de referência",
  desenha 146 no mesmo estado, e `#5a` desenha 196 — os dois batem com a fórmula do código. Só
  `1f` destoa, e mudar por ele quebraria os outros dois.

## Bloco Z — décima rodada: o eixo que ninguém tinha olhado

A curva vinha caindo — 23, 14, 10 achados — enquanto os revisores olhavam as mesmas dimensões.
Aí o app foi instalado num Galaxy A25 de verdade e, em dois minutos, apareceram dois defeitos que
nove rodadas não pegaram: a barra de abas atrás da navegação do Android e o FAB por cima de um
botão. A causa não era um bug: **toda** a malha de teste rodava numa janela só — 412×880, sem as
áreas que o sistema reserva, numa densidade e numa largura. Esta rodada apontou os três revisores
para lá, e por isso o número subiu de volta: 25 achados, 19 deles do eixo novo.

- [x] Z01 [ALTA] `X-Forwarded-For` era lido pelo **primeiro** elemento — que é o que o cliente
  mandou. Todo proxy anexa o IP de quem falou com ele, então o verdadeiro é o último. Um cliente
  que inventasse o cabeçalho a cada requisição ganhava um balde novo a cada tentativa: RN-165
  valia só para quem não tentava fugir dele. Medido com nginx de verdade: 14 logins errados,
  nenhum 429. A lista passou a ser lida da direita para a esquerda, pulando os proxies
  declarados.
- [x] Z02 [ALTA] `email` sem limite de tamanho: 411 caracteres chegavam ao `INSERT` e repetiam o
  vazamento de Y01 inteiro — 500 anônimo, fora do contrato, com o hash Argon2id no log.
- [x] Z03 [ALTA] Surrogate solitário (`U+D800`) tinha o mesmo efeito: o JSON aceita, o UTF-8 não
  codifica, e quem descobria era o driver. A conferência virou a própria codificação — se não
  vira bytes UTF-8, não entra no banco.
- [x] Z04 [ALTA] O botão de `1m` estava inerte pela **segunda** vez: `Center(widthFactor: 1)`
  afrouxa a restrição, mas o `Container` alinhado do botão continua se esticando até o máximo
  dela. Medido: 332dp com e sem a correção. `IntrinsicWidth` aperta de verdade, e o gate agora
  compara a largura do botão com a do rótulo, não com um número.
- [x] Z05 [ALTA] O `button: true` de Y05 estava no nó errado: sem `container`/`excludeSemantics`,
  o papel ficava num nó vazio e o `InkWell` publicava outro, com o rótulo e sem o papel — o
  TalkBack pousava no de dentro. O gate novo confere a direção que faltava: todo `BotaoMeDeve`
  declara o papel no mesmo nó que leva o rótulo.
- [x] Z06 [ALTA] Cinco telas estouravam em aparelho estreito com a fonte grande do sistema —
  `1f`, `1h`, `2a`, `11d` e o card de `5a`/`5b`. A varredura das 30 telas passou a rodar em
  quatro geometrias: A25 (393×851 com áreas do sistema), A25 com fonte 1,3×, comum (360×800 a
  1,3×) e pequeno (360×640).
- [x] Z07 [MÉDIA] `casefold` **triplica** em ligaduras — "ﬃ" vira "ffi" —, e a coluna
  normalizada tem 120: um nome de 60 caracteres, válido por RN-002, estourava a coluna.
- [x] Z08 [MÉDIA] O provedor do Gemini só tratava `httpx.HTTPError`, e o `resposta.json()` roda
  dentro do `try`: um 200 com HTML de proxy, ou `args` que veio como lista, viravam 500 — com o
  comando grátis do Téo já gasto.
- [x] Z09 [MÉDIA] `_pessoa` era o único texto do Téo que chegava ao banco sem passar por
  `exigir_nome`.
- [x] Z10 [MÉDIA] O que vem do Play não era revalidado: `productId` sem limite e `expiryTime` sem
  fuso viravam 500 em quem acabou de pagar.
- [x] Z11 [MÉDIA] Os dois toasts eram posicionados a partir da borda física: o de `1h` deixava 24
  dos 48dp do "Desfazer" (RN-120) sobre os botões do Android, e o de `1l` cobria 36dp das abas.
- [x] Z12 [MÉDIA] A correção do FAB — o segundo defeito do aparelho — não tinha gate nenhum:
  removê-la deixava a suíte inteira verde. Agora o passe de geometria confere que o FAB não entra
  na barra do Téo.
- [x] Z13 [BAIXA] O gate do compose casava o nome da variável por prefixo:
  `${PROXIES_CONFIAVEIS_ANTIGO:-}` passava.
- [x] Z14 [BAIXA] `// coverage:ignore-line` continuava fora do teto criado na rodada anterior, que
  contava só blocos.

**Não confirmado.** O revisor de fidelidade relatou o "Experimentar 1 mês grátis" de `2a` saindo
inteiro da tela num A25 com fonte 1,3×, com os fixos somando 810dp. Reestruturei a tela por causa
disso e quebrei sete testes; ao medir na mesma geometria declarada, com a janela e o `MediaQuery`
ajustados juntos, **a tela passa** — antes e depois. A reestruturação foi revertida e o achado
fica registrado como não reproduzido.

**A listra clara na borda direita**, vista no aparelho, **não é do app**: não há `Scrollbar` na
árvore (`MaterialScrollBehavior` só a adiciona em desktop), e a varredura de `RenderBox` naquela
faixa não devolve nada. É a alça do Edge panel do One UI.

### Encerramento dos achados abertos do bloco Z

Os quatro que ficaram da décima rodada, fechados sem rodada nova:

- [x] Z15 [MÉDIA] O sheet encostava no topo com o teclado aberto — a alça de 40×4 e os cantos de
  raio 28 sumiam atrás da barra de status. `useSafeArea: true` no `abrirSheet`, que é por onde
  **toda** abertura de sheet do app passa.
- [x] Z16 [MÉDIA] Nada travava a orientação, e não existe desenho de paisagem: deitadas, `5a`
  estourava 34dp e `1f`, 179dp. Travado em retrato, com a decisão registrada.
- [x] Z17 [MÉDIA] A barra de status não recebia estilo nenhum: o app desenha sob ela, e os ícones
  claros do Android sumiam no cabeçalho branco de todas as telas.
- [x] Z18 [MÉDIA] O banner pedia o tamanho adaptativo "large" — até 15% da altura da tela — para
  uma faixa que o desenho fixa em 50dp. O anúncio saía espremido e o FAB, posicionado a partir
  dessa altura, ficava no lugar errado.

**Critério de parada.** Revisão adversarial não converge para zero sozinha: cada eixo novo que se
abre rende achados, e sempre há outro eixo. O critério adotado para encerrar é o único que fecha —
**todo eixo conhecido tem gate automático**: dinheiro em centavos, isolamento entre contas,
contrato tipado, cobertura de linha e ramo com teto nas dispensas, alvo de toque, anel de foco,
travessia de teclado, papel de leitor de tela, teclado do sistema aberto, escala de fonte, áreas
do sistema e quatro geometrias de aparelho. O que aparecer daqui em diante entra como item de
backlog, não como rodada nova.

---

## AA. Décima primeira rodada — o handoff de design de `t20`, `t22`, `t24`

O critério de parada acima manda tratar achado novo como backlog. Esta rodada é a exceção que ele
próprio prevê: **um eixo novo se abriu** — o desenho ganhou três turnos (a barra de 76dp com o Téo
dentro, o orbe animado e a reconstrução de `11d`), e código novo não tem gate herdado. Dois
revisores independentes leram tudo que mudou desde o handoff: **32 achados de fidelidade e 17 de
funcionamento, dois deles críticos**. Todos fechados em `3eb2537`, `7364353` e `da4008b`.

### Os dois críticos

- [x] AA01 [CRÍTICA] **Apagar depois de "Trocar" apagava a pessoa errada.** A tela usava o devedor
  capturado na abertura da rota; depois de mover a dívida para outra pessoa ela continuava falando
  da primeira — a confirmação dizia o nome errado, e apagar a "última dívida" apagava quem não
  devia, deixando a dívida de pé.
- [x] AA02 [CRÍTICA] **Apagar de dentro de `11d` derrubava a rota errada.** O `pop` era do fluxo do
  detalhe e caía sobre a rota do topo, que é a edição; o detalhe ficava aberto mostrando alguém que
  já não existia. Quem fecha uma tela passou a ser quem a abriu.

### Funcionamento

- [x] AA03 [ALTA] A dívida e o pagamento iam em **duas chamadas**, cada uma julgada contra o estado
  que a outra ainda não tinha mudado: subir os dois juntos era sempre recusado, e baixar os dois
  também. `11d` tem um ponto de confirmação só, então virou um pedido só, com RN-110 e RN-113
  conferidas sobre o conjunto **antes** de escrever — gravar primeiro deixaria a dívida um instante
  fora de RN-041.
- [x] AA04 [ALTA] Remover um pagamento deixava o id morto no estado, e o "Salvar" seguinte mandava
  corrigir um pagamento apagado: 404, e a dívida não salvava.
- [x] AA05 [ALTA] Mover a última dívida de alguém deixava a **pessoa órfã** — fora da lista, fora
  dos quitados, sem caminho para ser removida. Ela vai junto (RN-111).
- [x] AA06 [ALTA] O toast morava dentro da tela que o levantava, e a edição fica empilhada por cima
  do detalhe: quem registrava pagamento por "+ Registrar" **não via confirmação nenhuma**, e o
  "Desfazer" de RN-120 ficava inalcançável nesse caminho. Passou para o `Overlay` da raiz.
- [x] AA07 [ALTA] "Trocar" só alcançava 30 pessoas e nenhuma que já tivesse quitado — a lista pagina
  de 30 em 30 e filtra quem tem saldo aberto. A busca passou a percorrer as páginas e juntar os
  quitados.
- [x] AA08 [MÉDIA] Nenhuma ação de linha era bloqueada durante o "Salvar": com o spinner girando,
  "Trocar", "+ Registrar", "Editar", "Remover" e "Apagar esta dívida" seguiam tocáveis, e dois
  writes sobre a mesma dívida eram alcançáveis.
- [x] AA09 [MÉDIA] Não havia como **tirar um prazo**: `limparVencimento` existia no contrato e
  nenhum controle da tela chegava nele.

### Fidelidade

- [x] AA10 [ALTA] O botão **"Pronto"** na linha de pagamento era invenção minha — `11d` desenha
  `[valor] [data] Remover` numa linha só, e não um botão abaixo dos campos.
- [x] AA11 [MÉDIA] A marca do topo de `2a` tinha virado o Téo; ali a marca é o selo do produto.
- [x] AA12 [MÉDIA] Os gestos do orbe não seguiam os keyframes: a piscada estava presa ao relógio da
  respiração e virava um tique a cada 1,4s com o Téo apressado (agora tem os 6s dela), a chegada
  espalhava o overshoot pelos 420ms em vez de fazê-lo no primeiro quarto, o pulo de `15h` só
  inchava o corpo em vez de tirá-lo do chão, e os momentos de reação não usavam os anéis parados
  nas opacidades que o desenho fixa.
- [x] AA13 [MÉDIA] Caixas da linha de pagamento maiores que o desenho, valor da linha fechada com
  um estilo só (o desenho usa dois), rótulos de campo em preto no lugar do cinza secundário,
  "+ Registrar" apontando para a dívida errada, e a barra de abas usando a cor de dica no escuro.
- [x] AA14 [BAIXA] Glifos de `4e`, `24b` e `1g` fora dos tamanhos do desenho.

### Os dois que só existiam fora do teste

Estes não vieram dos revisores: vieram do aparelho, e valem mais que a lista.

- [x] AA15 [CRÍTICA] **O Téo sumiu da barra.** O `AnimatedSwitcher` do crossfade empilha os filhos
  com restrições frouxas, e um `CustomPaint` sem `size` colapsa para zero. O widget seguia medindo
  56dp — alvo de toque e semântica intactos — mas o desenho tinha tamanho zero. A suíte roda com
  movimento desligado, e sem ele o `AnimatedSwitcher` nem entra na árvore: nada ficou vermelho. O
  gate novo mede o `RenderCustomPaint` dos dez momentos **com movimento ligado**.
- [x] AA16 [CRÍTICA] **O detalhe do devedor parou de abrir.** `origem` entrou como campo obrigatório
  em `PagamentoLido`, e o cliente gerado recusa o corpo inteiro quando ele falta — que é o que
  qualquer servidor ainda não atualizado devolve. A lista continuava funcionando porque não lê
  pagamentos. `tests/qualidade/test_compatibilidade.py` nasceu daqui e congela os campos
  obrigatórios de cada esquema de resposta.

**O que a rodada ensinou.** As três famílias de defeito desta rodada têm a mesma raiz: **o teste
roda num mundo mais arrumado que o aparelho**. Movimento desligado esconde o que só existe animado;
fixtures atualizadas junto com o código escondem o servidor de ontem; e uma tela medida sem o
rodapé fixo esconde o botão que fica atrás dele. Cada família ganhou gate próprio.

---

## AB. Décima segunda rodada — o tema na conta e o pacote de lançamento

Outro eixo novo, outra exceção prevista pelo critério de parada: RN-149 mexeu no caminho do
perfil, e o pacote de lançamento (chave, marca, R8, TLS, backup) é código que nunca tinha sido
revisado por ninguém. Dois revisores, um por frente. **Trinta e um achados, cinco deles críticos.**

### O que o revisor do tema achou

- [x] AB01 [ALTA] **Mexer num lembrete desfazia a aparência.** O perfil em memória guardava o
  `tema` da abertura, e `_mudarLembretes` o remontava com esse valor velho; a raiz sincroniza a
  pele pelo perfil, então um toque no interruptor devolvia o app ao tema anterior — sem erro
  nenhum, e gravando o valor errado no cofre junto. Reproduzido pelo revisor em três toques.
  A correção é a mesma para os dois caminhos: **o que ficou guardado é o que o servidor devolve**,
  e não o que a tela montou.
- [x] AB02 [MÉDIA] **Servidor anterior a RN-149 ignorava o campo e respondia 200.** A escolha
  morria no cofre, e a primeira recarga de perfil a desfazia sem nada dizer. Agora a tela confere
  o que voltou: tema diferente do pedido é falha, com a mesma volta atrás de qualquer recusa.
- [x] AB03 [MÉDIA] **O cofre respondendo tarde atropelava a conta.** A primeira leitura do
  Keystore inicializa o provedor de cripto do Android e pode chegar depois do perfil — quem
  trocou de tema noutro aparelho abria este no tema velho, que é o defeito que RN-149 existe para
  corrigir.
- [x] AB04 [MÉDIA] **Dois toques seguidos deixavam a pele num terceiro estado.** O primeiro a
  falhar voltava para o que estava antes *dele*, e não para a escolha mais recente. A reversão
  agora só acontece se ninguém escolheu outra coisa no meio.
- [x] AB05 [BAIXA] **A mensagem de falha morria com a tela.** A casca reconstrói Ajustes a cada
  troca de aba, então o `State` some — e a pele voltava sem explicação nenhuma. A falha saiu do
  `State` e virou estado de fora da tela.
- [x] AB06 [BAIXA] **Sair da conta deixava a pele da pessoa anterior** na tela de entrar e nos
  primeiros quadros da sessão seguinte.
- [x] AB07 [BAIXA] **Tema desconhecido apagava o cache.** Um servidor mais novo mandando uma pele
  que este app não sabe pintar fazia o app gravar "sistema" por cima da escolha real.
- [x] AB08 [ALTA] **E o motivo de nada disso estar vermelho:** o arnês de `casca_test` montava um
  `MaterialApp` próprio **sem `themeMode`**. O revisor apagou a pintura otimista inteira de
  `_mudarAparencia` e rodou a suíte completa: 729 testes, todos verdes. O arnês passou a pintar
  como a raiz do app, e o gate de AB01 foi visto vermelho com o defeito de volta.
- [x] AB09 [BAIXA] O modelo declarava `default` (lado Python) onde a migration grava
  `server_default`; `compare_metadata` não compara defaults, então o teste de deriva não veria.

### O que o revisor do lançamento achou

- [x] AB10 [CRÍTICA] **Em produção a API apontava para o Postgres descartável do container.**
  `BANCO_URL` era valor literal no compose, e o Compose só usa o `.env` para **interpolar**: o
  arquivo da VM era ignorado em silêncio. Os dados de produção iriam para um volume efêmero
  enquanto o backup tirava dump do banco certo, vazio. Backup de um banco, dados em outro.
- [x] AB11 [CRÍTICA] **O Postgres descartável subia junto em produção**, com senha `medeve` e a
  porta publicada em todas as interfaces. Não bastava não citá-lo no `up`: o `depends_on` do
  arquivo base o arrastava. E nenhum dos quatro gates anteriores olhava para esse serviço.
- [x] AB12 [CRÍTICA] **O `release.yml` abortava sempre.** O `keytool` imprime `SHA256:`, e o passo
  procurava `SHA-256:`; com `pipefail`, o `grep` sem casamento derrubava o job antes do envio. O
  workflow de publicação inteiro estava morto sem nunca ter rodado.
- [x] AB13 [CRÍTICA] **E a conferência que ele abortava não conferia nada.** Ela lia a impressão
  da keystore que o próprio workflow acabara de escrever a partir do segredo, e comparava com um
  `debug.keystore` que não existe num runner limpo. Se o Gradle tivesse caído no fallback de
  debug, o passo passaria verde. Agora a conferência é do **certificado dentro do `.aab`** — e foi
  vista reprovando um bundle assinado com a chave de debug, construído de propósito.
- [x] AB14 [CRÍTICA] **Chave duplicada no `ci.yml`.** Um `working-directory:` repetido no mesmo
  passo: o PyYAML fica com o último e o GitHub **recusa o arquivo inteiro** — o que deixaria o
  `wait-on-check-action` do deploy e do release esperando para sempre por um check que nunca
  aparece. Gate novo carrega os workflows como o GitHub os carrega.
- [x] AB15 [ALTA] **`PROXIES_CONFIAVEIS` não tinha como ser preenchido.** O endereço de um
  container é sorteado na subida, e a comparação era de igualdade exata de string. Depois de um
  `down && up` a API deixaria de reconhecer o proxy e passaria a usar o IP **dele** como origem de
  todo mundo — o balde único que a variável existe para impedir. O Caddy ganhou endereço fixo numa
  sub-rede própria, e a configuração passou a aceitar faixa além de endereço solto.
- [x] AB16 [ALTA] **`MEDEVE_CHAVE` furava o próprio gate.** O script aceitava qualquer caminho como
  prova de que havia chave — e a mensagem de erro mandava fazer exatamente isso —, mas o Gradle só
  procura em dois lugares. O build sairia assinado com a chave de debug sem aviso nenhum.
- [x] AB17 [MÉDIA] **`build_app.sh apk` embutia os anúncios reais com assinatura de debug**, que é
  a impressão inválida que derruba a conta do AdMob. A guarda passou a valer para os dois alvos.
- [x] AB18 [ALTA] **O primeiro deploy não podia dar certo.** O `alembic current` com `--no-deps`
  falha quando nada está no ar, e o `set -e` matava o passo antes do `git reset` — o deploy só
  funcionava se já estivesse funcionando.
- [x] AB19 [MÉDIA] **O rollback morria antes de verificar a si mesmo.** Um `downgrade` que falhasse
  derrubava o passo, e a verificação do rollback — condicionada a ele ter dado certo — nunca
  rodava: o deploy terminava com o código quebrado no ar e ninguém conferindo.
- [x] AB20 [ALTA] **O dump nascia 0644**, com nome, e-mail, hash de senha e todas as dívidas de
  todo mundo, legível por qualquer conta local da VM — inclusive a da outra aplicação que divide a
  máquina.
- [x] AB21 [ALTA] **A restauração de conferência publicava os dados de produção em `0.0.0.0:55434`**
  com a senha `teste`, e o cabeçalho manda rodar isso na VM.
- [x] AB22 [MÉDIA] **A senha do banco ia na linha de comando** do `pg_dump`, visível a qualquer
  `ps aux` durante todo o dump, e no crontab sugerido.
- [x] AB23 [MÉDIA] **A conferência do backup dizia mais do que provava:** só `usuarios` tinha piso,
  e o script imprimia "conferida" com as outras dez vazias.
- [x] AB24 [ALTA] **O splash noturno saía com os anéis misturados contra o fundo claro** — dois
  anéis verde-menta sobre um fundo quase preto. E o arquivo "para conferência" era o único gerado
  certo, então olhar para ele escondia o defeito.
- [x] AB25 [MÉDIA] **A camada monocromática não era monocromática.** O Android 13+ tinge pelo
  **alfa**, e a frente reaproveitada tem alfa 255 em tudo, inclusive nos olhos: o ícone temático
  virava um disco chapado sem rosto.
- [x] AB26 [MÉDIA] **O gate da marca não via arquivo novo.** `git diff` sozinho ignora o que não
  está rastreado — uma densidade a mais que o gerador passasse a produzir passaria batido.
- [x] AB27 [MÉDIA] **Os testes do manifesto liam a entrada do merger, não a saída.** O `.aab`
  carrega o manifesto mesclado com o dos plugins: nove permissões e três componentes exportados a
  mais, incluindo o `AD_ID` que o Play exige declarar na ficha. Os testes passaram a congelar a
  lista mesclada.
- [x] AB28 [MÉDIA] **Segredo interpolado direto no shell** em dois passos do `release.yml`. O
  conteúdo do segredo vira código: o JSON da conta de serviço fazia o `[` reclamar de "too many
  arguments" e cair no ramo certo por acidente. Foi para `env`, e o `key.properties` deixou de ser
  escrito por heredoc sem aspas, que truncaria uma senha com `$`.
- [x] AB29 [MÉDIA] **Nenhum dos workflows restringia o `GITHUB_TOKEN`**, e os dois entregam
  credencial a action de terceiro.
- [x] AB30 [BAIXA] **`github.run_number` não é monotônico** — reinicia se o arquivo for renomeado,
  e um "re-run" repete o número, que é justamente o que o Play recusa. Trocado por minutos desde
  1970.
- [x] AB31 [BAIXA] **Faltavam CSP e `Permissions-Policy`** nas páginas públicas de `12f`, e teto de
  corpo no proxy — o `X-Forwarded-For` é lido separando por vírgula, e um cabeçalho de 1 MB vira
  dezenas de milhares de pedaços com o custo escolhido por quem chama.

### Um achado que não se reproduziu

O revisor apontou [ALTA] que `flutter_secure_storage` ficaria sem regra de R8, e que o
round-trip do nome do enum pelas SharedPreferences (`valueOf(name())`) perderia o token de sessão
de quem atualizasse para a primeira build minificada. O mecanismo existe e está no código da
biblioteca, que de fato não traz regras de consumidor. **Só que não acontece:** construí o release
sem regra nenhuma e o nome literal `RSA_ECB_PKCS1Padding` continua no APK — o R8 do AGP preserva
nomes de constante de enum por conta própria. A regra explícita entrou assim mesmo, porque é
barata e documenta o mecanismo, mas o achado fica registrado como **não reproduzido**, e não como
defeito corrigido.

### O que a rodada ensinou

As duas frentes falharam pelo mesmo motivo, em linguagens diferentes: **o gate media a forma da
correção, não o efeito dela**. O arnês de teste montava um `MaterialApp` sem `themeMode`, então a
pele era inobservável; a conferência da assinatura lia a keystore em vez do bundle, então o
fallback de debug passaria. Nos dois casos havia teste, os dois estavam verdes, e nenhum dos dois
podia ficar vermelho nem em princípio. Todo gate desta rodada foi visto reprovando com o defeito
de volta antes de ser dado por pronto.


---

## AC. Décima terceira rodada — `12b` contra o desenho

O usuário abriu `12b` e disse que estava diferente do layout. Estava — e a comparação foi feita
renderizando o artboard do Claude Design no navegador e medindo elemento por elemento, em vez de
conferir de olho. Dois revisores depois: um de fidelidade, um de funcionamento.

### O que estava errado antes de qualquer revisor

- [x] AC01 [ALTA] **A tela tinha outra estrutura.** O desenho diz que `12b` é o `2a` com o
  conteúdo trocado de oferta para confirmação — selo e chip, manchete, três cards de benefício,
  faixa de preço. O app tinha um card verde com selo e uma lista de linhas, e a `LinhaDeBeneficioAtivo`
  era um componente que eu inventei: o desenho não o tem.
- [x] AC02 [ALTA] **Faltava um dado que o servidor não guardava.** O card "CSV e PDF ilimitados"
  mostra "4 relatórios gerados este mês" — a nota do desenho diz "um dado real da conta". Não
  havia contador nenhum, e sem ele o número teria de ser inventado na tela.
- [x] AC03 [MÉDIA] **`12b` não tinha retrato.** É por isso que a divergência viveu tanto tempo:
  nenhum gate olhava para essa tela.

### O achado que valia para o app inteiro

- [x] AC04 [ALTA] **A tipografia do Material empurrava `letterSpacing: 0.3` por baixo de todo
  token do desenho.** O `Text` mescla o estilo do tema por baixo do que a tela passa, e sem um
  zero explícito nos tokens esse 0,3 entrava em toda linha do app. Medido: a linha "tudo liberado
  desde 27/08" ocupa 370,5 de 372 no desenho — folga de um pixel e meio; com o 0,3 ela ia a
  376,8, quebrava numa terceira linha e empurrava tudo abaixo dela em 35dp. **Os 33 goldens foram
  regravados**: o desvio estava em todas as telas, sempre pequeno demais para alguém notar.
  Efeito colateral bom: o rodapé legal de `2a`, que vivia dentro da lista porque com a fonte
  grande do sistema as três linhas empurravam a coluna para fora da tela, voltou para o fim da
  coluna, onde o desenho o põe — a folga que faltava era a que o espaçamento comia.

### O que o revisor de fidelidade achou (medindo o golden pixel a pixel)

- [x] AC05 [ALTA] Descrição dos cards 2 e 3, "cancele quando quiser", o "/mês" e o rodapé saíam
  em `#202124` — a cor do texto principal. O desenho pede `#5F6368` nos três primeiros e
  `#6B7570` no rodapé. Os tokens não trazem cor e o `bodyColor` do tema é o texto principal;
  faltava a cor no lugar de uso, como o resto do app faz. Valia igual em `2a`: nos dois goldens
  não havia **um único pixel** `#5F6368` ou `#6B7570`.
- [x] AC06 [MÉDIA] Faltava o `gap:12` entre o texto e o ✓ — com descrição mais longa ou fonte
  ampliada, o texto encostava na marca.
- [x] AC07 [BAIXA] O ✓ saía em 20 onde o desenho pede 17.
- [x] AC08 [MÉDIA] O rodapé legal de `2a` estava dentro da lista, e o desenho o põe por último,
  depois do botão — a mesma peça montada de dois jeitos nas duas telas.
- [x] AC09 [BAIXA] Comentário de doc órfão em `tipografia.dart`, documentando um token que não
  existia mais.

### O que o revisor de funcionamento achou — e os dois críticos

- [x] AC10 [CRÍTICA] **As três rotas de exportação não commitavam.** O registro do contador ia
  para o lixo no `close()` da sessão: a pessoa recebia o arquivo e `12b` dizia "0 relatórios
  gerados este mês", para sempre. Provado rodando contra o Postgres com o ciclo de vida real da
  sessão. A suíte não podia ver: o conftest injeta **uma** sessão para o teste inteiro, então
  "gravado" e "gravado e commitado" são indistinguíveis ali.
- [x] AC11 [CRÍTICA] **E o registro contava o relatório que ninguém recebeu.** A ferramenta do
  Téo chama `exportar_mes` por dentro só para montar a linha de resumo do card, e **joga o PDF
  fora** — e essa rota commita. Somando os dois: o contador registrava exatamente as exportações
  que a pessoa não recebeu, e descartava todas as que ela recebeu. O oposto literal do que RN-145
  promete. O registro saiu do serviço e foi para a **rota**, que é quem entrega e quem commita.
- [x] AC12 [ALTA] **O sheet de `11f` pedia o arquivo ao abrir e a cada troca de formato.** Abrir,
  ver o CSV e voltar ao PDF somava três "relatórios gerados" para quem fechou sem mandar nada.
  Agora cada formato é pedido uma vez por abertura.
- [x] AC13 [MÉDIA] **A ligação `perfil.relatoriosNoMes → tela` não tinha teste.** Trocar a linha
  por um literal deixava a suíte inteira verde, inclusive os goldens — que também passam o número
  na mão.
- [x] AC14 [BAIXA] O contador não tinha teste de isolamento entre contas, e `TABELAS_ESPERADAS`
  de `test_escopo.py` estava dois nomes atrás com asserção de superconjunto: uma migration que
  não criasse a tabela nova passava. A lista agora sai do metadata, e a comparação é exata.

### Gates que nasceram desta rodada

- `tests/qualidade/test_transacao.py` — rota que escreve e não commita reprova. Visto vermelho
  com o `commit()` removido de uma das três.
- Dois em `tokens_test.dart` — o estilo efetivo dentro de um `Material` não pode trazer
  espaçamento herdado, e só os tokens que o desenho aperta têm espaçamento próprio.
- Retratos de `12b` nas duas peles, e o teste que abre a tela pelo fluxo real com o número vindo
  do perfil.

**O que a rodada ensinou.** Duas coisas, e as duas sobre onde o gate mede. O `letterSpacing`
mostrou que medir o token solto não vê o que o tema faz com ele — a conferência tem de ser do
**estilo efetivo, dentro de um `Material`**. E o commit ausente mostrou que uma suíte que usa uma
transação por teste não distingue gravar de gravar-e-commitar: essa diferença só existe na camada
do código, e por isso o gate novo é sobre o código.

## AD. Décima quarta rodada — o review de lançamento e a CSP do Caddy

Antes de publicar, um review de prontidão de produção sobre `0876a93`. O `caca-defeito` achou que
as páginas web não rodavam em produção: o `Caddyfile` manda `default-src 'self'` sem
`script-src`, e o navegador recusava todo `<script>` escrito dentro do HTML. A suíte não podia ver
— o Caddy não existe em teste, e o gate conferia só que a linha estava no arquivo.

### O que estava errado antes da correção

- [x] AD01 [CRÍTICA] **`/excluir-conta` não fazia nada.** É a URL de exclusão pela web que o Play
  exige. Provado no Chrome headless com a CSP do `Caddyfile`: "Executing inline script violates
  … The action has been blocked."
- [x] AD02 [CRÍTICA] **`/nova-senha` não trocava a senha, e a mandava para o log.** O `<form>` não
  tinha `method`: sem o script, virava GET, e `/nova-senha?senha=…` ia em texto puro para
  `/var/log/caddy/api.log`. O token também ficava na barra, porque o `replaceState` não rodava.

A correção: o script virou arquivo da mesma origem (`/nova-senha.js`, `/excluir-conta.js`, com
`text/javascript` por causa do `nosniff`), os formulários são `method="post"` sem `name` em campo
nenhum, e o botão nasce desligado — quem o liga é o script. A CSP ficou como estava.

### O que o revisor de funcionamento achou nas cinco rodadas sobre a correção

- [x] AD03 [MÉDIA] O gate novo só conferia que o HTML não tinha script inline: aprovava
  `default-src 'none'`, `connect-src 'none'` e `style-src` sem `'unsafe-inline'`, que matam as
  páginas. Agora resolve a cadeia de recuo de cada diretiva e exige o que a página usa.
- [x] AD04 [MÉDIA] A lista de páginas do gate nascia do mesmo filtro que ela deveria conferir.
  Agora vem da aplicação inteira — qualquer tipo de rota, por declaração ou por resposta — e de
  uma regra de código: HTML (`HTMLResponse`, `text/html`, `FileResponse`, `StaticFiles`, molde)
  só nasce em `pagina.py` e `paginas.py`, e toda rota deles é uma página conhecida ou o script
  dela.
- [x] AD05 [BAIXA] Formulário enviado antes de o `.js` chegar caía num 405 em JSON cru. O botão
  nasce desligado, e o aviso nasce dizendo o que fazer — escondido por 4 s, para não piscar numa
  visita normal.
- [x] AD06 [BAIXA] A bancada Node criava qualquer elemento que o script pedisse: renomear um `id`
  no HTML quebrava a página com a suíte verde. Agora só existe o que o HTML declara.
- [x] AD07 [BAIXA] O gate aceitava políticas que o navegador usa para bloquear: `sandbox`,
  `'strict-dynamic'`, nonce ao lado de `'unsafe-inline'`, diretiva repetida.
- [x] AD08 [BAIXA] `test_correio_padrao_segue_a_configuracao` herdava `RESEND_API_KEY` do `.env`
  de quem roda — passava enquanto a chave local estava vazia.

Rodadas: 4, 3, 2, 1 e 0 achados. Cada gate foi visto vermelho com cópia e reposição. Na última, o
revisor subiu o `caddy:2.10-alpine` com o bloco de `api.medeve.app` na frente da API: as páginas
e os scripts saem com o tipo certo, gzip, `nosniff` e a CSP.

**O que a rodada ensinou.** Cabeçalho de segurança tem de ser testado pelo **efeito** sobre o que
a aplicação serve, não pela presença no arquivo de configuração — a mesma lição do `letterSpacing`
de AC, numa camada que a suíte nem roda.

## AE. Décima quinta rodada — o Pro que se mantém (Fase 2 do lançamento)

O review de lançamento achou que o Pro pago não sobrevivia ao primeiro mês: o servidor só sabia
do período validado na compra, o app só ouvia o Play com a tela do plano aberta e confirmava a
compra antes de validar, e excluir a conta apagava o usuário com a cobrança de pé. A fase foi
feita em três partes — 2a (renovação), 2b (vigia de compras no app), 2c (cancelar ao excluir) —
e revista pelo `caca-defeito` em oito rodadas: servidor 8, 6, 1; app 7, 4, 1, 1, 0.

### O que a fase entregou

- [x] AE01 **Renovação (RN-141, RN-143).** Período vencido ou em carência: o servidor pergunta
  ao Google antes de responder qualquer rota autenticada (`obter_usuario`). A cada minuto na
  primeira hora após o vencimento, a cada 15 depois; nunca para a compra encerrada (EXPIRED ou
  410). A vez de perguntar é reservada num `UPDATE` atômico e commitada antes do HTTP. Migration
  `0007`: `assinaturas.conferida_em` e `assinaturas.encerrada`.
- [x] AE02 **Exclusão cancela a cobrança (RN-093).** Toda assinatura não encerrada, vencida ou
  não, tem a renovação cancelada no Play antes do `DELETE`. Recusa do Google só libera a
  exclusão se ele confirmar que a compra acabou ou que a renovação já está desligada; qualquer
  outra coisa é 503, com produto e o começo do token no log.
- [x] AE03 **Vigia de compras no app (RN-140).** Um ouvinte só, desde a abertura, com
  restauração; a confirmação ao Play só depois do servidor. Pendente (Pix, boleto) tem estado
  próprio em `2a`, aprovado pelo dono: texto neutro, botão desligado.
- [x] AE04 **Dono da compra.** A folha abre com `obfuscatedAccountId` = id da conta; o servidor
  recusa outra conta com `campo: "conta"`, a recusa que o app **não** confirma ao Play.

### O que as rodadas acharam (resumo; o detalhe está nos commits)

- [x] AE05 [ALTA] A exclusão pulava assinatura suspensa (`ON_HOLD`) ou recém-vencida, que
  voltaria a cobrar uma conta inexistente.
- [x] AE06 [ALTA] Erro inesperado do verificador (credencial colada errada) derrubava toda rota
  autenticada de ex-assinante.
- [x] AE07 [ALTA] A restauração reescreve o status de toda compra para `restored`: a pendente
  ia ao servidor, voltava recusada, era confirmada ao Play ainda pendente e `2a` trocava "em
  análise" por erro. O adaptador lê o estado real no Billing.
- [x] AE08 [MÉDIA] Freio de 15 min segurava a resposta velha do Google na virada; conexão do
  banco presa durante o HTTP; N requisições simultâneas, N perguntas.
- [x] AE09 [MÉDIA] 404 do Google tratado como fim de compra (é configuração errada); 400 no
  cancelamento calado (apagava a conta com a cobrança de pé); assinatura já cancelada pela
  pessoa travava a exclusão até o fim do período.
- [x] AE10 [MÉDIA] Vigia sobrevivendo à troca de conta: estado de uma pessoa na tela da
  outra, compra de A validada na sessão de B, perfil de quem saiu regravado por validação no ar.
- [x] AE11 [MÉDIA] Folha que fecha sem produto (cancelada, erro, OK vazio) deixava o botão
  girando para sempre — defeito anterior à fase. "Já assina" com restauração vazia, idem.
- [x] AE12 [MÉDIA] Dois toques enquanto o perfil carregava abriam duas compras no Play.
- [x] AE13 [BAIXA] Token de compra inteiro no log (valia Pro depois da exclusão); restauração
  que lança derrubava a abertura; recusa de restauração que ninguém pediu aparecia em `2a`;
  `2a` sem perfil não tinha saída.

### Limites registrados

- App aberto na virada só mostra o Pro renovado ao reabrir (a casca lê o perfil uma vez).
- Pendente que o Google cancela sem evento só sai ao reabrir o app.
- Códigos do cancelamento, `itemAlreadyOwned` e a reentrega de compras: confirmados por leitura
  do plugin e da documentação; a prova é o teste ponta a ponta com license tester (Fase 4).
- Fora da fase: o preço exibido é o da primeira oferta do produto — acertar junto com o
  cadastro de `pro_mensal` no Console.

**O que a fase ensinou.** Em compra, a semântica que importa é a do plugin e a do Google, não a
da documentação de uma linha: duas das falhas mais graves (pendente disfarçado de restaurado,
evento sem produto) só apareceram quando o revisor leu o código-fonte do plugin. A loja falsa
dos testes passou a imitar o plugin, e não a intenção.

## AF. Décima sexta rodada — a Fase 3 do lançamento

Os médios do review de lançamento, antes de abrir para o público: a política de privacidade, a
produção que subia calada sem chaves, o rollback que rodava `alembic downgrade` sozinho e o Téo
sem teto para quem assina. Três rodadas do `caca-defeito`: 9, 4, 0.

### O que a fase entregou

- [x] AF01 **Política fiel ao app.** Voz compartilhada com o reconhecimento do Android; Gemini
  com o que recebe de fato (conversa recente, dados das anotações) e a retenção dos termos dele;
  AdMob com identificador de publicidade e IP; registros técnicos de acesso; backups por 14 dias
  depois da exclusão. Saiu a frase falsa de que quem não assina não usa o Téo (RN-144).
- [x] AF02 **Produção não sobe calada.** `JWT_SEGREDO`, `RESEND_API_KEY`, `GEMINI_API_KEY` e
  `PLAY_CONTA_DE_SERVICO` com `${VAR:?}` no compose de produção; `PROXIES_CONFIAVEIS` com o
  endereço fixo do Caddy como padrão.
- [x] AF03 **Rollback sem `downgrade`, migration como passo do deploy.** Em produção o container
  só sobe a API; o deploy roda `alembic upgrade head` antes do `up`, e o rollback só volta o
  código. Gate: toda migration posterior à 0006 só acrescenta.
- [x] AF04 **Teto do Téo para Pro (RN-153).** 100 por dia, ajustável na VM; a recusa é fala do
  Téo, não o convite de assinar.

### O que as rodadas acharam

- [x] AF05 [CRÍTICA] Rollback "só o código" com a migration na partida do container: o alembic do
  código anterior parava em "Can't locate revision" e, pelo `&&`, a API nunca subia — provado
  num Postgres descartável.
- [x] AF06 [MÉDIA] O gate de migrations não via arquivo com nome hexadecimal (o padrão do
  `alembic revision`), helper fora do `upgrade`, índice único, `CHECK`, nem FK sem `ondelete`
  nas duas formas; e quebrava a coleta com aspas simples (o template do projeto).
- [x] AF07 [MÉDIA] O JSON da conta do Play sem aspas no `.env` derrubava o cron do backup
  (`. .env` no `sh`), calado.
- [x] AF08 [MÉDIA] A política dizia que a voz ficava no aparelho e que não ficava cópia — o
  áudio vai ao Google e os backups guardam 14 dias.
- [x] AF09 [BAIXA] A faixa `/24` como proxy confiável incluía o gateway da rede, por onde chega
  qualquer processo da VM; voltou ao endereço exato.

**O que a fase ensinou.** Rollback seguro não é "voltar o banco junto": é o código anterior
conseguir subir sobre o schema novo. Isso pede duas coisas ao mesmo tempo — migrations que só
acrescentam, e a migration fora da partida do container — e faltando qualquer uma o rollback
derruba o que devia salvar.

## AG. Décima sétima rodada — a oferta do Pro, o limite por conta e o RTDN

A parte de código que sobrava do lançamento: a oferta do mês grátis (commit `e77b66f`), um
limite de login por conta e os avisos do Play em tempo real (RTDN). Rodadas do `caca-defeito`:
oferta e limite, 7 e 0; RTDN, 5, 3 e 0.

### O que entrou

- [x] AG01 **Oferta do mês grátis.** O app vende a oferta cuja primeira fase é grátis e mostra o
  preço da fase que se repete; a `LojaDoPlay` saiu da exclusão de cobertura (teto 245 → 205).
- [x] AG02 **RTDN (RN-154).** `POST /play/notificacoes`, com o token OIDC do Pub/Sub conferido
  contra a audiência e a conta de serviço configuradas. Revogação corta o Pro na hora; qualquer
  outro aviso reconfere a compra pelo mesmo caminho da reconferência por vencimento.

### O que foi retirado

- [x] AG03 [ALTA] **Limite de login por conta.** Implementado e retirado: quem soubesse o e-mail
  trancava a vítima para sempre, com um pedido a cada 45 s, e nem redefinir a senha destrancava;
  pedidos simultâneos atravessavam o teto; a chave por e-mail aceitava 256 KB escolhidos pelo
  atacante. A defesa contra ataque distribuído virou decisão do dono (`lancamento.md` §7).

### O que as rodadas acharam no RTDN

- [x] AG04 [BAIXA] Anulação de compra cortava o mês em curso — ela é por ordem, e pode ser de
  uma cobrança antiga. Agora só reconfere; o corte vem por `SUBSCRIPTION_REVOKED`.
- [x] AG05 [BAIXA] Corrida entre a revogação e uma validação em andamento ressuscitava o Pro. A
  resposta do Google é aplicada sob trava, com a assinatura e o usuário relidos; encerrada não
  volta. Testado com a revogação gravada **durante** a consulta ao Google.
- [x] AG06 [BAIXA] O `refresh` descartava a troca de produto da revalidação — o produto é o que
  o cancelamento manda ao Google na exclusão da conta.
- [x] AG07 [BAIXA] Revogação de uma compra antiga derrubava a assinatura nova; relógio da VM
  atrasado recusava token; com o Google fora, cada pedido anônimo buscava as chaves de novo.

**O que a rodada ensinou.** Trava de banco não se testa num arnês de uma conexão só — o que se
testa é o efeito da releitura, provocando a corrida no meio da chamada externa. E uma correção de
segurança que cria um ataque pior (o bloqueio por conta) tem de sair, não ser remendada.

## AH. Décima oitava rodada — senha de 8 e a tela sem o mês grátis

As duas decisões do dono que fechavam o código do lançamento. Duas rodadas do `caca-defeito`:
6 e 1, todos corrigidos.

- [x] AH01 **RN-004: senha mínima de 8** — no lugar do limite por conta retirado em AG03.
  Servidor, página de nova senha, `8b` e `9a`, desenho local e os dois goldens. Conferir a senha
  que já existe (login, `9a`, exclusão) não exige o mínimo novo.
- [x] AH02 **Quem já usou o mês grátis não o vê prometido.** `OfertaDoPro.mesGratis`, calculado
  da oferta que o Google devolve à conta; `1l`, `2a` e o convite `4f` trocam o texto, e os Termos
  dizem "para quem ainda não usou o período de teste".
- [x] AH03 [MÉDIA] O convite `4f` abria antes de o Play responder e não se corrigia — o sheet é
  outra rota. Agora ouve um notificador.
- [x] AH04 [MÉDIA] Três linhas longas deixariam o CI do backend vermelho.
- [x] AH05 [BAIXA] O app contava a senha em unidades UTF-16 e o servidor em caracteres: sete
  emojis passavam no app e voltavam recusados. As duas telas contam por ponto de código, cada
  uma com teste.
- Aceito: antes de o Play responder, ou sem loja no aparelho, as telas mostram a promessa — não
  há compra possível nesses casos.

## AI. Décima nona rodada — as jornadas em emulador e o aviso que cobria ações

As quatro jornadas de `integration_test` voltaram a passar em emulador contra a API real, e
acharam o aviso de "Desfazer" em cima de "Marcar como quitado". A correção virou
`ReservaDoAviso`. Três rodadas do `caca-defeito`: 4, 5 e 2; todos corrigidos ou aceitos abaixo.

- [x] AI01 **Jornadas em dia** — `assentar` no lugar de `pumpAndSettle` (o orbe anima sem
  fim), pump depois de cada `enterText`, campo de valor que muda de lugar com o reconhecimento
  `7a`, e os textos atuais. Botão de `7a` diz "Adicionar às dívidas de <primeiro nome>".
- [x] AI02 [ALTA] O aviso, fixo no fim da tela, cobria as ações do rodapé de `1h`. Agora fica
  acima de toda `ReservaDoAviso` da tela da frente: detalhe, Início (anúncio, abas e FAB), Resumo,
  Ajustes, `11d` e o sheet de exportar.
- [x] AI03 [MÉDIA] Medida só no build: com o teclado descendo, a reserva ficava alta (o
  `Scaffold` tira o `viewInsets` do corpo). Mede depois de todo quadro.
- [x] AI04 [MÉDIA] A reserva do detalhe valia em `11d`, por cima dele. Só a rota da frente vale.
- [x] AI05 [ALTA] Valia a última medida: o aviso passava das abas para o FAB. Vale a maior.
- [x] AI06 [MÉDIA] Com o teclado aberto, o aviso subia para o campo em foco. Fica atrás do
  teclado e volta quando ele desce.
- [x] AI07 [MÉDIA] Sobre o calendário, o aviso cobria "Cancelar" e "OK". `EsconderAvisoAoAbrir`
  o tira a cada diálogo ou sheet.
- [x] AI08 [BAIXA] O registro do observador na raiz e a regra do máximo não tinham teste que
  os visse. Agora têm, com prova de vermelho.
- Aceito: em tela pequena o aviso pode cobrir conteúdo que rola (cartão de saldo, "+ Registrar"
  de `11d`, itens de Ajustes). Ele se fecha sozinho em 6s e tem "fechar"; a regra é nunca cobrir
  ação fixa.

## AJ. Vigésima rodada — o Me Deve atrás do nginx da VM, com banco e endereço próprios

A VM de produção já tem um nginx (fora do Docker) na 80/443, servindo outra aplicação que não
pode ser tocada, e o Postgres "compartilhado" era o container dela. O dono também não tem o
domínio `medeve.app`. Decisões dele: um proxy só (o nginx), banco próprio, e
`medeve.atoslogos.com` para tudo. Duas rodadas do `caca-defeito`: 6 e 0.

- [x] AJ01 **O Caddy saiu.** Os cabeçalhos de segurança (CSP, HSTS…) moram na API
  (`CABECALHOS_DE_SEGURANCA`), testados pela resposta de verdade — inclusive o 429 e o 500. O
  nginx do Me Deve é um arquivo próprio (`api/nginx/medeve.conf`), validado por `nginx -t`.
- [x] AJ02 **A API confia no gateway `10.77.0.1`**, por onde o nginx chega. Ensaiado com nginx
  1.24 real: `X-Forwarded-For` inventado pelo cliente leva 429 na 11ª tentativa.
- [x] AJ03 **Postgres próprio** em produção, sem porta publicada, senha `BANCO_SENHA`.
- [x] AJ04 **Backup dentro do container** — o `pg_dump` da VM é mais velho que o servidor 18 e
  recusaria. Guardar e restaurar-e-conferir ensaiados de verdade.
- [x] AJ05 **`medeve.atoslogos.com`** no app, na API, nos scripts e nas docs; suporte provisório
  no Gmail do dono.
- [x] AJ06 [ALTA] O `.aab` enviado ao teste interno aponta para `api.medeve.app`. O roteiro manda
  gerar de novo, com `versionCode` maior.
- [x] AJ07 [MÉDIA] VM clonada do bundle: o deploy automático falharia no `git fetch`. O roteiro
  manda apontar o `origin` para o remoto.
- [x] AJ08 [BAIXA] O 500 saía sem cabeçalhos; `/docs` de desenvolvimento abria em branco; dois
  textos ainda descreviam o banco compartilhado.
- Aceito: `/docs` em produção devolve 404 sem CSP — corpo JSON fixo, sem efeito.

## AK. Vigésima primeira rodada — o deploy por imagem pronta no registry da OCI

O deploy construía a imagem na própria VM, a partir de um clone do código. Decisão do dono: a
imagem é construída uma vez no GitHub (arm64, a VM é `aarch64`), publicada no OCIR
(`sa-saopaulo-1.ocir.io/grz6egart44y/medeve-api:<commit>`), e a VM só a baixa. Quatro rodadas
do `caca-defeito`: 10, 5, 9 e 5 — a última sem defeito de produção, só gates que não mordiam.

- [x] AK01 **A lógica da VM saiu do YAML** para `scripts/implantar.sh` (`subir` | `voltar`),
  copiado a cada deploy e testado com um `docker` de mentira que anota cada chamada, a etiqueta
  e o compose com que ela rodou. Escrito dentro do YAML, só se testava a ordem do texto — 13 de
  14 mutações passavam.
- [x] AK02 [ALTA] **O rollback voltava duas versões** quando o SSH falhava antes de rodar e, num
  re-run, derrubava a versão que tinha passado no smoke. A marca da cópia anterior é a execução
  (`run_id-run_attempt`), gravada só depois do pull.
- [x] AK03 [ALTA] **O token da OCI ia no `envs` do ssh-action**, que vira `export` no comando
  do SSH — legível em `ps` por qualquer usuário da VM. Vai num arquivo, apagado após o login; o
  login usa uma pasta de credenciais descartável, sem tocar no da outra aplicação.
- [x] AK04 [ALTA] **O rollback não devolvia o banco**: um commit que trocasse a versão do
  Postgres e falhasse deixava a API anterior sem banco. O `voltar` sobe o banco com o compose
  anterior antes da API.
- [x] AK05 [MÉDIA] **A versão no ar morava numa linha do `.env`**, que o dono sobrescreve ao
  trocar uma chave — e aí o backup parava. É a etiqueta local `no-ar`, com o commit em
  `.versao`; o `.env` não é tocado. A migration roda com `MEDEVE_TAG` da imagem nova (gate
  renderizando o compose).
- [x] AK06 [MÉDIA] Nome do projeto compose fixo (`medeve`): o da pasta, `api`, podia ser o de
  outra aplicação na VM. `up --wait` na API, para o smoke não chegar antes do uvicorn. O
  rollback devolve também o `backup.sh`. `mv` em vez de `cp` sobre o arquivo que o cron lê.
- [x] AK07 **O `.env` vem do GitHub** (secret `ENV_PRODUCAO`), regravado a cada deploy com
  `600`; nada na VM é posto à mão — a pasta `/home/deploy/medeve` nasce no primeiro deploy. Quinta rodada: 6 achados. O
  rollback **não** devolve o `.env` (uma senha do banco já trocada ou uma chave revogada voltaria
  com a imagem); o pacote do scp (644) vai explicitamente para a casa do `deploy` (`750`), que já existe antes do destino; secret
  ausente para o job antes de tocar na VM; o passo que grava os arquivos é executado no teste,
  byte a byte, com `\n` literal, `$` e `%`. Docs e mensagens do compose deixaram de mandar editar
  o `.env` na VM.
- Aceitos: redeploy do mesmo commit com outro digest perde a anterior (base e lock fixados);
  `no-ar` fica na versão reprovada quando o `voltar` não pode rodar; uma migration que falha
  reinicia a API à toa no rollback.
- Limpeza do registry: política global de retenção da OCI (não baixada há 14 dias, exceto
  `latest`), configurada pelo dono no console.

## AL. Vigésima segunda rodada — o ponta a ponta no A25 achou a saída que não saía

O §8 do `docs/lancamento.md` no A25, contra a produção, com a versão do Play. O servidor excluiu
a conta e cancelou o Pro no Play (RN-093 provado), mas o app ficou parado em `9c`; um segundo
toque mostrou o 401 cru na tela.

- [x] AL01 [ALTA] **Sair da conta não fechava as telas empilhadas.** `_sair` em `app.dart` troca
  o `home` do `MaterialApp`, que é só a rota do fundo: `9c`, ou o detalhe de um devedor quando a
  sessão cai (RN-102), continuavam por cima da tela de entrar. Agora sair troca a chave do
  `MaterialApp` e o navegador nasce de novo, num lugar só para sair, excluir e perder a sessão.
- [x] AL02 [MÉDIA] **O 401 aparecia como JSON cru.** É o único `HTTPException` da API, e o FastAPI
  o embrulha em `detail`; `traduzirFalha` só lia o primeiro nível. Os testes roteirizavam o 401 na
  forma plana, que a API nunca manda — por isso a suíte não via.
- [x] AL03 [MÉDIA] (rodadas 1 e 2, contra a primeira versão de AL01, um `popUntil`) As rotas
  fechadas seguem montadas enquanto animam a saída: o código depois de um `await` nelas dava
  `pop` na raiz (tela preta, ao salvar a edição, apagar ou trocar a pessoa em `11d`) ou abria a
  sheet "Dívida quitada!" por cima de "Entrar". Com o navegador recriado, elas desmontam na hora
  e os `mounted` que já existiam seguram tudo.
- [x] AL04 [MÉDIA] **Voltar de `9c` com a exclusão no ar** deixava a conta excluída dentro do app,
  com o token morto no cofre: `ref` depois do `dispose` lançava, e o `mounted` engolia a saída. O
  mesmo no "sair" (`9b`) ao trocar de aba — e a repetição do `sair` depois da renovação lia `ref`
  e não chegava ao servidor. Sessão, API e `aoSairDaConta` são lidos antes da espera.
- [x] AL05 [MÉDIA] (rodada 3, contra o navegador recriado) Um 401 atrasado da sessão antiga,
  chegando com a pessoa já fora, recriava o onboarding: o que ela digitava em "Entrar" sumia, e um
  login no ar se perdia. `_sair` não faz nada quando ela já está fora. E um "sair"/"excluir"
  antigo terminando depois de ela ter entrado de novo apagava a sessão nova: a sessão conta as
  limpezas, e quem esperava para limpar confere que ninguém limpou antes.
- Aceito: um 401 atrasado que chega **depois** de um login novo ainda limpa os tokens dele — a
  renovação não sabe de que sessão era o pedido. Já existia; a janela é a de uma resposta de uma
  sessão encerrada chegar depois de um login inteiro.
- Recusado: um handler de `HTTPException` plano no servidor, para versões antigas do app. As
  únicas no campo são builds do teste interno, substituídas por esta.

## AM. Vigésima terceira rodada — o Claude como terceiro provedor do Téo

`TEO_PROVEDOR=claude`, pelo SDK `anthropic` (2.3). O raciocínio assinado do Claude tem de voltar
intacto junto da chamada de ferramenta: `Turno` e `RespostaDoModelo` ganharam `bruto`, que o loop
repassa sem abrir. Fumaça com a chave de verdade: Opus 5.5 e Haiku 5.5 pedem a ferramenta certa,
duas chamadas paralelas casam pelo id, a volta toda em ~3s. O padrão é o Haiku 5.5 (~US$ 0,0005
por mensagem, contra ~US$ 0,019 do Opus, medindo 1.962 tokens de entrada por chamada).

- [x] AM01 [MÉDIA] Um 200 fora do formato (HTML de proxy, `{}`, `input` que não é objeto)
  escapava como exceção e virava 500; os outros provedores já tratavam. Vira `ErroDoProvedor`.
- [x] AM02 [BAIXA] `.env.exemplo` com `ANTHROPIC_MODELO=` (e `OPENAI_MODELO=`, que já existia)
  vazio: o settings lê `""` e todo pedido ia com `"model": ""`. Preenchidos.
- [x] AM03 [BAIXA] Texto só de espaços no histórico, que a API recusa e voltaria em cada pedido
  da janela: pulado.
- [x] AM04 [BAIXA] `stop_reason: max_tokens` com `tool_use` cortado era executado — e há
  ferramenta que age sem confirmação. Vira falha.
- Não provado ao vivo: com esforço `low`, nenhuma resposta trouxe bloco de raciocínio; a volta
  dele está provada na forma da API, pelos testes.
- [x] AM05 A chave do Téo obrigatória na produção era a do Gemini, fixa no compose: quem usa o
  Claude tinha de manter uma chave inútil. O compose liga `TEO_EXIGIR_CHAVE`, e a API recusa subir
  sem a chave **do provedor escolhido**. E a política de privacidade, que dizia "Google (Gemini)"
  fixo, passa a nomear quem `TEO_PROVEDOR` escolhe.

## AN. Vigésima quarta rodada — o acompanhamento pelos dois lados (API e 47a/47b)

API (`b5809bc`): o aceite e o teto diário de e-mails não eram serializados (dois aceites davam
"aceito" às duas contas; quatro convites simultâneos estouravam o teto), o código de confirmação
não tinha teto diário, e "Trocar" a última dívida apagava a pessoa sem a faixa de `50g`. Corrigidos
com trava e teste de corrida, provados vermelhos.

App (`ae2c4ca` a `6667952`), quatro rodadas do `caca-defeito` e duas do `olho-no-desenho`:

- [x] AN01 [MÉDIA] Altura de linha 1,3 e borda verde por dentro do padding na linha de `47b`.
- [x] AN02 [MÉDIA] Campo nulo, ou estado que o app não conhece, derrubava o detalhe ou desenhava
  "Convidar" por cima de um vínculo. A linha some.
- [x] AN03 [ALTA] Esperar a rota nova a cada recarga deixava o saldo velho na tela depois do
  pagamento. Só a primeira abertura espera, até 600 ms.
- [x] AN04 [MÉDIA, antigo] Entre o pagamento entrar e o detalhe novo chegar, "Registrar pagamento"
  ficava ativo, e dava para pagar duas vezes. A recarga roda dentro da trava, no pagamento e em
  `_executar`.
- [x] AN05 [MÉDIA, antigo] "Desfazer" tocado enquanto outra ação está em voo some sem desfazer:
  `_comRetorno` devolve nulo com `_trabalhando` de pé, e o aviso já se escondeu
  (`fluxo_detalhe.dart` `_desfazer`, `estado/avisos.dart`). A trava mais longa de AN04 alargou a
  janela.
- [x] AN06 [MÉDIA, antigo] "Desfazer" tocado no Início, depois de sair do detalhe, chama
  `setState` num estado já descartado: o journal não é chamado e nada avisa.
  Correção dos dois: o "Desfazer" toma a sessão, a API e o `Overlay` da raiz quando o toast nasce,
  e não passa mais pela trava nem pelo `ref` da tela; recarrega o detalhe só se ele ainda estiver
  aberto.
- [ ] AN07 [BAIXA] O app não tem timeout HTTP (`http.Client()` puro): uma leitura pendurada deixa o
  rodapé travado até sair da tela.
- [ ] AN08 [BAIXA] O timer do `timeout` de 600 ms da primeira abertura sobrevive a quem sai da tela
  antes dele; em produção esbarra no `if (!mounted) return;`, mas um teste que saia nesse
  intervalo acusa timer pendente.
- [ ] AN09 [BAIXA] Sem número de geração, uma leitura antiga da linha pode chegar depois da nova.
  Hoje não faz estrago (nada nesta tela muda o estado); entra com `47e`/`47f`.
- [x] AN05b [MÉDIA] A primeira correção de AN05 tirou o desfazer da trava: com a tela aberta, o
  rodapé ficava ativo sobre o saldo velho durante o desfazer, e com uma quitação em voo as duas
  cruzavam e o último aviso dizia "quitado" com dinheiro em aberto. Agora, com a tela aberta, o
  desfazer espera a ação em voo terminar e roda dentro da trava; fechada, segue por fora.
- [x] AN05c [BAIXA] Sair da conta com um desfazer no ar avisava num `Overlay` descartado e lançava
  dentro do `unawaited`. `Avisos.mostrarNo` ignora o `Overlay` que já saiu.
- [ ] AN10 [MÉDIA, antigo] "Desfazer" tocado dentro da edição `11d` atualiza o detalhe atrás, mas
  a edição segue mostrando o pagamento desfeito: ela recebe o devedor uma vez só
  (`_registrarDeDentroDaEdicao`), e o desfazer não tem como avisá-la.
- [ ] AN11 [MÉDIA, desenho] O intersticial de RN-151 cobre o toast do pagamento, e o tempo do
  toast corre por baixo: fechado o anúncio, o "Desfazer" muitas vezes já sumiu. Mandado ao Claude
  Design como problema em 2026-11-09.
- [x] AN05d [MÉDIA] A versão com a fila (`61b462e`) perdia o desfazer quando a pessoa saía da tela
  antes de ele terminar: as guardas de `mounted` voltavam sem chamar. Agora a chamada sai sempre,
  com o que foi tomado na criação do toast; a tela só entra para travar o rodapé e reler o saldo,
  e o fim decide quem relê (a tela ou o Início).
- [ ] AN12 [BAIXA] O rodapé do detalhe estima a própria altura por dp fixos; o "Marcar…" é só
  altura mínima de 48 e cresce com a fonte linear de 2,0× (268 contra 208), e em 320×497 a área
  que rola chega a 0. Na escala não linear do Android 14 pode nem acontecer; medir no aparelho.
- [ ] AN13 [BAIXA, antigo] `LinhaDeDivida` estoura na horizontal com fonte linear de 2,0× em 360.
- [ ] AN14 [BAIXA] O botão do WhatsApp tem 54; o `47a` desenha 50 com borda de 1,5 fora da caixa
  (53 por fora). 1 dp, e o desenho é ambíguo sobre a intenção.
- [x] AN05e [MÉDIA] Decidir pela tela quem relê depois do desfazer deixava sempre um caso de fora:
  durante a animação de saída a tela ainda contava como aberta e o Início não relia; com a mesma
  pessoa reaberta, o detalhe novo ficava com o saldo de antes. Agora o desfazer levanta um sinal
  (`dadosMudaramProvider`), e quem está na tela relê pela trava.
- [ ] AN15 [BAIXA, antigo] Com uma ação em voo, o menu `4e` continua abrindo, e o item escolhido é
  descartado em silêncio pela trava (`_comRetorno` devolve nulo sem aviso).
- [ ] AN16 [MÉDIA] Um toast antigo (de um detalhe já fechado) tocado com o mesmo devedor reaberto e
  outra ação no ar: o sinal esbarra na trava da tela nova e a releitura se perde; e o desfazer não
  espera a fila dela (a fila é de cada tela), cruzando a quitação. Raiz comum de AN16 a AN20: o
  toast sobrevive à tela. Perguntado ao Claude Design se ele deve acabar com o detalhe, agora que
  o `52c` deixa o "Desfazer" na linha por 5 minutos.
- [ ] AN17 [BAIXA] O detalhe reaberto lê no `initState` sem trava; a releitura do sinal pode chegar
  antes e ser sobrescrita pela leitura velha (sem número de geração, como AN09).
- [ ] AN18 [BAIXA] O sinal relê o Início trocando a `UniqueKey`: chip, busca e rolagem voltam ao
  começo no meio do uso.
- [ ] AN19 [BAIXA] Quitados não ouve o sinal e segue mostrando quem deixou de estar quitado.
- [ ] AN20 [BAIXA] Uma leitura a mais do Início depois de um desfazer feito no próprio detalhe.

- [x] AN21 [ALTA] No `7b`, o TalkBack não alcançava o "Desfazer" da linha: o `excludeSemantics` da
  `LinhaDeDivida` cobria o cartão inteiro, pagamentos abertos junto. Agora o nó da dívida cobre só
  o cabeçalho.
- [x] AN22 [MÉDIA] A pílula só aceitava o dedo nos 32 desenhados; o alvo de 48 existia só para o
  TalkBack, e no `7b` o toque logo abaixo fechava a dívida. Agora um `GestureDetector` opaco cobre
  os 48, e a linha desconta a sobra do respiro para não crescer (59: a pílula mais 24, a regra
  da linha do `1h`). A pílula
  passou a 35 por fora (`content-box` do `52c`) e o espaço antes dela, a 10.
- [x] AN23 [MÉDIA] O "Desfazer" da linha podia não sumir nunca: a releitura do vencimento esbarrava
  na trava, falhava calada sem rede e, com o relógio do aparelho adiantado, nem era agendada. Agora
  cada pagamento tem seu timer, que tira o botão da memória sem reler; e um 410 tira na hora.
- [x] AN24 [MÉDIA] Dois toques na pílula mandavam dois POSTs; o segundo levava 410 e o aviso de erro
  tomava o lugar de "Pagamento desfeito". Agora é um desfazer no ar por journal.
- [x] AN25 [MÉDIA, desenho] Em 360 a pílula toma ~85 da coluna: com R$ 999.999,99 o valor quebra em
  2 ou 3 linhas na fonte de 1,3×, e "agora · sobrou …" em 2 já na 1,0×. Perguntar ao Claude Design.
- [x] AN26 [BAIXA, desenho] No escuro a borda da pílula (`borda` #3C4144) mede 1,57:1 contra o card;
  o `52c` não tem versão escura. Perguntar ao Claude Design.
- [x] AN27 [BAIXA, desenho] "agora" num pagamento anotado agora com data retroativa (ou editado em
  `11d` para outra data) esconde a data dele, e a linha fica no meio do histórico. Perguntar ao
  Claude Design o que a linha diz nesse caso.
- [ ] AN28 [BAIXA] O toast recomeça os 6 s inteiros na volta ao app mesmo depois de a janela de 5
  minutos fechar (o toque dá 410); e um toast que nasce com o app já escondido conta escondido.
- [ ] AN29 [BAIXA, suspeita] `FlutterInterstitialAd.show()` volta sem callback quando a activity é
  nula; o `await` do fechar não termina e somem o toast, o `_comemorar` e o `_absorver` de `11d`.
  Sem cenário de aparelho que reproduza.
- [ ] AN30 [BAIXA] `test_o_desfazer_da_linha_de_outra_conta_nao_aparece` não fica vermelho sem o
  `where usuario_id` de `journal.py`: ids de pagamento são únicos, o filtro não muda a saída.
- [x] AN31 [MÉDIA] Segurar o dedo na faixa entre o desenho da pílula e os 48 acendia o cartão da
  dívida, e quem disparava era o "Desfazer": um `GestureDetector` não avisa o `InkWell` de fora.
  Agora é um `InkWell` sem tinta, com `Material` próprio.
- [x] AN32 [MÉDIA] O quadro do TalkBack da dívida tinha encolhido para o cabeçalho (AN21). Agora o nó
  volta a ser o cartão, sem `excludeSemantics`; só o cabeçalho fica de fora.
- [x] AN33 [BAIXA, desenho] O `52c` desenha o pagamento dentro da dívida aberta numa linha própria
  (fio em cima, "+R$" verde, sem círculo nem fundo); o app usa a linha do `1h`, como o `7b` já fazia.
  Perguntar ao Claude Design qual vale.
- [x] AN34 [MÉDIA] Desfeito com a releitura falhando, o botão ficava; o segundo toque levava 410. Agora
  o botão sai no sucesso, antes de reler.
- [x] AN35 [MÉDIA] O controle de um desfazer por journal era de cada tela: o toast da tela velha e a
  pílula da reaberta mandavam dois POSTs. Agora é do app (`desfazeresProvider`); só uma falha
  devolve a vez.
- [x] AN36 [MÉDIA] O 410 vem também de um desfazer feito em outro lugar (RN-122): tirar só o botão
  escondia o saldo velho. Agora relê.
- [x] AN37 [BAIXA] O timer da janela mudava o objeto que a tela usava como "antes", e uma releitura
  logo depois reabria a dívida fechada no `7b`. Agora a tela lembra os pagamentos que já mostrou.
- [x] AN38 [MÉDIA] O toque do TalkBack na dívida não tinha teste que ficasse vermelho.
- [ ] AN39 [BAIXA, suspeita] O `Timer` não anda com o aparelho dormindo: na volta, a pílula pode durar
  até 4 minutos além da janela (o toque leva 410 e relê). Com o relógio do aparelho adiantado, ela
  sai antes do prazo do servidor — escolha de AN23.
- [ ] AN40 [BAIXA] Depois de "Marcar como quitado" com duas dívidas, as duas linhas oferecem "Desfazer o
  pagamento de R$ X" com o mesmo journal, e o toque desfaz a quitação inteira.
- [ ] AN41 [BAIXA] O `_emVoo` do Téo (`fluxo_teo.dart`) é outro controle para os mesmos journals.
- [ ] AN42 [BAIXA] O 410 de um desfazer já feito (RN-122) diz "O prazo para desfazer já passou.".
- Resolvidos pelo desenho novo do `52c` a `52f` (2026-11-09): o "Desfazer" saiu da linha do valor e
  virou a faixa "Anotado agora · Desfazer" embaixo do bloco de sempre (AN25, AN33); botão de texto
  na cor de ação, sem contorno (AN26); a segunda linha mostra sempre a data (AN27).
- [x] AN43 [MÉDIA] "Só uma falha devolve a vez" não tinha teste que ficasse vermelho.
- [x] AN44 [BAIXA] Uma faixa de journal já desfeito, trazida de volta por uma leitura velha, virava
  botão mudo. Agora o toque a tira, sem mandar de novo.
- [ ] AN45 [desenho] `52f`: falta dizer quais pagamentos ganham o realce verde-claro e a rolagem ao
  voltar do formulário, e qual é o realce no escuro. Perguntado ao Claude Design.

- [x] AN46 [ALTA] Dentro da dívida aberta (`7b`) o bloco do pagamento era branco sobre o cartão
  branco. Token novo `blocoNoCartao` (#F8F9FA / #24282B, do `52c`/`52d`). Com ele, o rótulo
  "PAGAMENTOS" (11/800) dentro do cartão e o fim só com o respiro do cartão, sem os 8 a mais.
- [x] AN47 [MÉDIA] O alvo e a tinta do "Desfazer" paravam no fim do texto; o desenho avança 6 sobre o
  respiro (`margin-right:-6px`), e ali o toque fechava a dívida do `7b`.
- [x] AN48 [MÉDIA] Disco do bloco no escuro: `#1F5A30` (`52d`), não o container verde. Token novo
  `discoVerde`.
- [x] AN49 [MÉDIA] Um segundo toque com o primeiro desfazer no ar tirava a faixa, e ela não voltava
  se o primeiro falhasse. Agora "no ar" e "feito" são separados.
- [x] AN50 [MÉDIA] O espaço inseparável do "sobrou R$ …" partia o número no meio quando nem ele
  sozinho cabia, e o valor sem quebra perdia dígitos na borda. Agora o "sobrou" só fica inteiro
  quando cabe, e o valor encolhe.
- [x] AN51 [BAIXA] O teste do `52e` media com a fonte de quadrados.
- [x] AN52 [MÉDIA] O desfazer não travava nada: com uma edição simultânea, passavam os dois ou dava
  deadlock (`8fc36c0`). E remover o pagamento não encerrava o desfazer (204 sem efeito).
- [ ] AN53 [BAIXA] O 410 de entrada encerrada pela edição (RN-200) também diz "O prazo para desfazer
  já passou." (família de AN42).
- [ ] AN54 [BAIXA, não confirmado] "Desfazer" 1px abaixo do desenho; suspeita da altura 1.3 herdada.
- [ ] AN55 [conferir] O `52d` diz que o 27a, o 27b e o 27e usam o disco `#1F5A30` no escuro; ver se o
  app usa o container verde neles.
- [ ] AN56 [desenho] Perguntado ao Claude Design: a dívida quitada sai ou fica na lista do detalhe
  (52i contra 52h); o texto do cartão para a pessoa com uma dívida só e para o 52k no singular;
  o cabeçalho do cartão de dívida do 52c contra o do 7b; a borda transparente dos blocos do 52c.
- [x] AN57 `52h`–`52j`: a quitação se desfaz inteira por um cartão no topo do detalhe (RN-201), com
  os textos do `52l`; os blocos de quitação dizem "· quitação" e não têm a faixa. O realce do `52f`
  passou a ser por dentro, e o "PAGAMENTOS" do `7b` ganhou 14 acima.
- [ ] AN58 [desenho] `52k` (Quitados) espera o Claude Design: o `27e` lista pessoas inteiramente
  quitadas, uma linha por pessoa; o `52k` fala em uma linha por dívida, incluindo a de quem ainda
  tem outras em aberto. Também perguntados: título "Sem observação" contra "Dívida de dd/mm",
  quitar a última em aberto de quem já tem quitadas, e duas quitações recentes da mesma pessoa.
- [x] AN59 [MÉDIA] Trocar a dívida de pessoa levava a quitação junto: o cartão aparecia na pessoa
  nova, e o desfazer reabria a dívida da antiga. Trocar agora encerra o desfazer (RN-200).
- [x] AN60 [MÉDIA] O cartão afirmava uma quitação que já não valia (um pagamento de antes dela foi
  desfeito e a dívida voltou a dever). Agora só sai com as dívidas ainda quitadas.
- [x] AN61 [MÉDIA] No mesmo dia, a ordem dos pagamentos era decidida pelo id aleatório; agora é pelo
  `criado_em`.
- [x] AN62 [BAIXA] Apagar a dívida ou a pessoa não encerrava o desfazer dos pagamentos dela.
- [x] AN63 [BAIXA] O pagamento de quitação editado continuava marcado "quitação".
- [x] AN64 [BAIXA] A releitura travada da entrada (dois desfazeres de vencimento) não tinha teste.
- [ ] AN65 [BAIXA] Os filtros por conta de `quitacoes_desfaziveis` e `pagamentos_de_quitacao` não
  ficam vermelhos sem o `usuario_id` (família de AN30).
- [ ] AN66 [BAIXA, latente] Só o GET do detalhe traz `quitacao` e `quitacao_recente`; as respostas de
  quitar e editar trazem os padrões. Nenhum consumidor desenha a partir delas hoje.
- [ ] AN67 [BAIXA] `pagamentos_de_quitacao` lê todas as quitações da conta a cada detalhe; cresce com
  o histórico. Um movimento de dívida (Trocar) também tira a marca "quitação" do pagamento movido.
- [x] AN68 [MÉDIA] Medidas da v9 do desenho: a faixa do pagamento colada no fio (o bloco com faixa
  mede 110, não 112); entrelinhas de 18/15 no título da quitação e de 13/11 no "PAGAMENTOS"; na
  faixa quebrada em duas linhas, o alvo avança 2 sobre o texto. Golden do `7b` no escuro.
- [x] AN69 [MÉDIA] Com dois retroativos seguidos, a rolagem do `52f` ia ao primeiro realçado, e o
  novo ficava fora da tela. Agora vai ao que acabou de chegar.
- [ ] AN70 [desenho] Perguntado ao Claude Design: a linha da dívida quitada e o cabeçalho do
  52h/52i/52j (valor quitado e "quitada em", "Quitado em 09/11 · 2 dívidas"), o 52e desenhado no
  7b, e a dívida recém-quitada abrindo sozinha.
- [x] AN71 `52k`/`52l`: os textos do cartão saem do resultado da ação (quantas quitou, se sobrou
  dívida em aberto); sem observação, a dívida é dita pelo valor e pela data. Quitados traz o
  cartão de quem a quitação acabou de pôr lá, com o desfazer, a janela e o mesmo controle de um
  desfazer por journal. A ordem do detalhe voltou a ser só pela data do empréstimo.
- [x] AN72 [MÉDIA] O texto do cartão contava as dívidas abertas de agora; a quitação passa a guardar
  quantas deixou em aberto (`abertas_depois`), e Quitados só mostra o cartão de quem ela pôs lá.
- [x] AN73 [MÉDIA] Quitados não relia depois de um desfazer feito em outra tela; agora ouve o sinal.
- [x] AN74 [BAIXA] Mexer num pagamento da quitação tirava a marca dos outros; a marca vale enquanto a
  dívida do pagamento está quitada.
- [x] AN75 [BAIXA] `has_any` com vários pagamentos e a ordem dos cartões de Quitados sem teste.
- [x] AN76 [BAIXA] Em Quitados, dois cartões tinham botões com o mesmo nome no TalkBack.
- [x] AN77 `52k` (versão nova do desenho): o cartão fica acima do "Já voltou pra mim"; o texto do
  cartão prende as duas últimas palavras (`text-wrap:pretty`).
- [x] AN78 `52k`/`52m` (versão nova do desenho): o "Desfazer quitação" vai no cartão da própria
  pessoa, com o realce dos 5 minutos; só a barra fica fixa em Quitados, e o total, os meses e o
  rodapé rolam juntos, com o degradê no fim. Sem cartões fixos no topo, a lista não some mais
  numa tela pequena.
- [x] AN79 [MÉDIA] Quitada, reaberta (11d com valor maior, pagamento de antes desfeito) e quitada de
  novo por um pagamento comum, a quitação voltava a ter cartão e marca. A quitação só vale se o
  pagamento dela é o último anotado na dívida, e a dívida segue quitada.
- [x] AN80 [MÉDIA] "1 dívida continua em aberto" de quem já não devia nada: o texto usa o menor entre
  o que a quitação deixou e o que há agora.
- [x] AN81 [BAIXA] O rótulo do botão passa a conter o texto visível ("Desfazer quitação").
- [ ] AN82 [BAIXA] O pagamento de quitação com a data editada mantém a marca "quitação" — ele segue
  sendo o que quitou. O endpoint de desfazer de uma quitação que já não vale (reaberta e quitada de
  novo) ainda aceita, se alguém o chamar por uma tela velha.
- [x] AN83 [BAIXA] Quem saía de Quitados (dívida nova) e voltava por um pagamento comum ganhava o
  "Desfazer quitação": o cartão agora exige que nenhum pagamento da pessoa seja posterior.
- [x] AN84 [MÉDIA] Quitação de duas dívidas com só uma reaberta e quitada de novo: sem teste.
- [x] AN55 O disco verde do avatar no escuro é o `discoVerde` (#1F5A30).
- [x] AN85 [desenho, respondido no 52k/52n] Perguntado ao Claude Design: o toque na faixa fora do botão (hoje abre a
  pessoa), o botão quebrado à esquerda ou à direita, o degradê sempre ou só quando há mais, e o
  disco do ✓ sobre o realce no escuro (hoje `superficie`).
- `52k`/`52n` respondidos: a faixa do cartão em Quitados é zona sem ação (só o botão desfaz);
  o botão quebrado desce à direita; o degradê só com mais embaixo; no escuro o disco continua
  `#1F5A30` (token `discoSobreRealce`, branco no claro).

- [x] AN86 [MÉDIA] A inicial do avatar "pagando" no escuro caía para 4,1:1 sobre o `discoVerde`;
  o disco #1F5A30 fica só para o ✓ (ícone), e a letra volta ao container.
- [x] AN87 [BAIXA] A zona sem ação da faixa soava clique; e o foco do teclado e o realce do cartão
  não tinham teste.
- [x] AN88 [BAIXA] Faltava o teste do cartão em Quitados com pagamento parcial antes da quitação.
- [x] AN89 App 3, "Estilo herdado": o avatar fora das listas (cabeçalho, menus, `7a`, `11d`) é disco
  cinza com letra (`superficieApoio` e `letraDoAvatar`), e só o atrasado fica vermelho.
- Ícone do "Desfazer": o Claude Design confirmou o `undo` do set do app (12e).
- **`t52` congelado em 2026-11-09** (spec do acompanhamento, `spec-acompanhamento.md`). O que
  aparecer daqui em diante sobre ele vai para o backlog, sem reabrir:
- [ ] AN90 [desenho] Letra do avatar fora das listas: a nota diz #3C4043, e o 52h/52i desenham
  #202124.
- [ ] AN91 [desenho] Peso da inicial do avatar: 800 nos artboards do App 3, 700 nos do App 2.
- [ ] AN92 [desenho] A sheet "Trocar" do 11d: avatar de lista (anel) ou de menu (disco)?
- [ ] AN93 [MÉDIA, t52 congelado] O `foraDaLista` de menus, `7a` e `11d` não tem teste (os goldens usam
  pessoa atrasada).
- [ ] AN94 [BAIXA, t52 congelado] O "pagando" do `Avatar` só existe no `CardDeDevedor`, que nenhuma tela
  usa; o teste mede um componente morto.
- [ ] AN95 [BAIXA, t52 congelado] O `enableFeedback: false` da zona sem ação não tem teste.
- [ ] AN96 [BAIXA, t52 congelado] O TalkBack lê a inicial do avatar do cabeçalho como item separado
  (falta `ExcludeSemantics`).

### Fatia 1 do acompanhamento (`47c`–`47h`), revisão única (2026-11-09)

Corrigidos no mesmo commit: o toque duplo em `47e` (uma ação por vez, com `carregando`), o
"enviar" do teclado com o envio no ar, a folha sem perfil (relê `/configuracoes`; sem rede,
avisa e não abre), o aviso de falha cobrindo "Cancelar convite" (`ReservaDoAviso`), o rótulo
16 em "Compartilhar link", a data do golden de `47e` e os ícones novos em `Icones.todos`.

- [x] AN97 [desenho, respondido no 47i: vale o 12d, `#E8EAED`] O botão desligado de `47i` é `#F1F3F4` (`superficieApoio`); a regra geral de
  `12d` que o app segue é `#E8EAED` (`divisor`). Qual vale?
- [ ] AN98 [BAIXA] `BotaoDeTexto` em 14/700; as folhas de `47e` ("Cancelar convite", altura 48) e
  `47f` ("Fechar", altura 44) desenham 16/700. Componente do app inteiro.
- [ ] AN99 [BAIXA] Espaço entre ícone e rótulo nos botões: 8 no app, 10 nas folhas de `47`.
  Componente do app inteiro.
- [ ] AN100 [BAIXA] `47f`: "Carlinhos" em negrito no desenho; `CaixaDoConvite` só aceita texto
  de um estilo.
- [ ] AN101 [BAIXA] Entrelinha normal no desenho onde o app usa 1,45/1,5: os pares de `47e`
  (cartão 103 contra 91), a última linha da prévia de `47c`, o nome no cartão de `47f`, a caixa
  de `47d` e a legenda "Outro e-mail ou link".
- [x] AN102 [desenho, respondido no 47k, 47l e 47m] `47h`: o subtítulo só aparece em "Convidar pra acompanhar"; o app repete nos
  outros dois estados. E a faixa "Isso cancela o convite pendente" de `47c` e o plural de
  "também acompanha" de `47f` não têm desenho.
- [ ] AN103 [ALTA, gate] 12 de 14 mutações sobreviveram aos testes da fatia: tirar a releitura
  depois de `47e`/`47g`, compartilhar também no reenvio por e-mail, UTC no lugar de
  `diaEmSaoPaulo` (o fixture `13:00Z` não vê fuso), ignorar `convitesPorEmailEsgotados` em `47c`
  e `47e`, botão de reenviar que nunca desliga, a legenda do esgotado, o nome no texto do link.
  O `47e` esgotado não tem teste de widget nem golden.
- [ ] AN104 [MÉDIA] Fechar a folha de `47c` com o e-mail no ar perde o `47d` e relê antes do
  commit: a linha `47a` fica em "Convidar" com um convite pendente.
- [ ] AN105 [BAIXA] O reenvio decide link ou e-mail pelo estado da tela, não pela resposta
  (`convite.por`): com o estado velho, compartilha `link: null`.
- [ ] AN106 [BAIXA] O formato de e-mail do app aceita `a@.b.c`; o servidor recusa (RN-003) e o
  erro vira aviso, não erro no campo.
- [ ] AN107 [desenho] `47f`: o disco da inicial é `#E6F4EA` sobre o cartão `#E6F4EA`, e some no
  claro e no escuro. O app segue o desenho; visto no A25 em 2026-11-10.

**Fatia 1 fechada em 2026-11-10.** Cenário no A25 (tema escuro) contra a API local: link pela
folha do Android, convidar de outro jeito (`47k`) por e-mail, `47d`, reenviar, cancelar; B
vinculado pela API, linha, menu (`47l`) e `47f`; parar de compartilhar (`47g`) e a lembrança do
fim na linha.

### Fatia 2 do acompanhamento (`49a`–`49d`, página `/convite`), revisão única (2026-11-10)

Corrigidos no mesmo commit: o link reentregue pelos Recentes (`FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY`)
reabria um convite já decidido; o voltar do sistema na `49a` deixava o convite no cofre, aberto a
outra conta no mesmo aparelho; "Esqueci minha senha" sem o verde (`8c`, `49b`); o escudo no lugar
do cadeado da página; `ASSETLINKS_SHA256` documentada em `credenciais.md`.

- [ ] AN108 [BAIXA] A página `/convite` (e as outras públicas) não carrega a Figtree: no aparelho
  sai em Roboto/SF/Segoe e as quebras de linha mudam.
- [x] AN109 [desenho, respondido na v`1794341816-5ab7`: frase em cima, botão de texto de 48 embaixo] `49d`: "Trocar de conta" é `BotaoDeTexto` (14, alvo 48, 16 px de folga
  depois do "·"); o desenho é um link de 13/700 na frase. O rodapé sobe ~30 px.
- [ ] AN110 [BAIXA] `49a`: o disco do ✕ é 48 (`BotaoVoltar`); o desenho, 40.
- [ ] AN111 [BAIXA] Página P2: `text-wrap: pretty` no título e no subtítulo; quadro do QR
  242×246 com imagem de 208; "Copiar link" com 46; ícone de 18; ícones de contorno (copiar,
  celular); QR em `#202124` em vez de preto; "Link copiado" não está no desenho.
- [ ] AN112 [MÉDIA] Um link B que chega com a `49a` de A aberta é apagado quando A é decidido
  (`esquecer` não confere qual convite); o comentário da casca promete o contrário.
- [ ] AN113 [BAIXA, gate] O teste do canal que falha não mede o `timeout` de 3 s: um canal que
  trava (e não lança) prenderia a abertura, e a suíte fica verde sem o `timeout`.
- [ ] AN114 [BAIXA] `singleTop` com `taskAffinity=""`: o link aberto pelo WhatsApp sem
  `NEW_TASK` pode criar uma segunda `MainActivity` e um segundo engine, com a sessão em
  memória própria. Conferir com `dumpsys activity activities` no A25.
- [ ] AN115 [BAIXA] `referrer_lido` é gravado antes de ler: com a Play Store desconectando logo
  depois da instalação, o convite do referrer se perde (a página orienta tocar de novo no link).
  E o link que o `onNewIntent` empurra antes da assinatura do stream cai no vazio.
- [ ] AN116 [BAIXA] O ✕ e o voltar não respeitam `_decidindo`: fechar com o aceite no ar fecha a
  tela, e o aceite completa sem aviso.
- [ ] AN117 [BAIXA, gate] `SEM_REDE` não pega `new Image().src`; `test_convite_android.py` é
  casamento de texto; as telas `49` não estão em `alvos_de_toque_test.dart` (medidas por fora,
  passaram).
- [ ] AN118 [BAIXA] `pathPrefix="/convite"` também captura `/convite.js` e `/convites…`.

**Fatia 2 fechada em 2026-11-10.** Cenário no A25 (tema escuro) contra a API local, com o link
entregue por `am start -a VIEW` (o App Link só verifica contra produção): link deslogado → `49b`
com a faixa → entrar com conta → `49a` → aceitar ("Agora você acompanha…", vínculo ativo na API);
o mesmo link de novo com o app aberto (`onNewIntent`) → `49d` → "Ir pro Início"; link por e-mail
sem conta → `49c` com a segunda linha → cadastro → `49a` direto → recusar ("Convite recusado").

Prompt único da Fatia 2 respondido na versão `1794341816-5ab7`: `49b` é a `8c` com a faixa a 24;
`49c`/`49e`/`49f` são `1c`/`8a`/`8b` com a faixa a 24 e os pontinhos em 3 passos; `49d` com a frase
em cima e "Trocar de conta" como botão de texto; os ícones da página no tamanho cheio (18 e 22).
- [ ] AN119 [desenho] `49f` diz "Pelo menos 6 caracteres"; a regra do app (decisão do dono em
  2026-10-17) é 8, e o app mantém 8.

### Fatia 3 do acompanhamento (`48a`–`48e`), revisão única (2026-11-10)

Corrigidos no mesmo commit: o sino de contorno (`Icones.notificacoes`), o ponto âmbar com 9 e a
borda de 2 por fora, "Confirmar e-mail" ligado como no desenho (com menos de 6 números o erro
aparece sem ir à API, que gastaria uma das 5 tentativas), e o campo do código visível ao TalkBack.

- [ ] AN120 [BAIXA] Rótulo dos primários de 48 ("Ver convite", "Confirmar e-mail" do `48c`) em
  17/700; o desenho pede 16/800.
- [ ] AN121 [BAIXA] `48b`: falta o gap de 12 entre as linhas de "Antes" e de "ANTES" à primeira
  linha (4 no app); o ponto do cartão a 8 do texto (12 no desenho).
- [ ] AN122 [BAIXA] O cabeçalho das Notificações e do `48d` desce 4 (alvo de 48 contra disco de
  40); `48c` 4 mais alto (entrelinha do título); cartão pendente 3 mais alto (data com 1,3);
  caixas do código com 60 (o desenho soma a borda: 63); o reenvio a 26 do botão (19).
- [ ] AN123 [MÉDIA] Voltar do `48d` com a confirmação no ar: o servidor confirma, o `48b` não
  relê, e o `48c` reabre um `48d` que não mandou código ("Esse código expirou").
- [ ] AN124 [MÉDIA] Voltar do `48d` e tocar "Confirmar e-mail" antes de 1 minuto: "Espere um
  pouco…" e o `48d` não abre, embora o código anterior valha; depois de 1 minuto, um código novo
  derruba o anterior e gasta 1 dos 5 do dia.
- [ ] AN125 [MÉDIA] Sem o perfil, `48c`/`48d` mostram o e-mail vazio ("pelo seu e-mail, ."); o
  `47c` já relê o perfil antes de abrir.
- [ ] AN126 [MÉDIA, gate] Nada mede o ponto do sino apagar na volta: trocar o `_abrir` por um
  `push` sem recriar o Início, ou o rótulo "com convite novo" sempre, fica verde.
- [ ] AN127 [MÉDIA] Em 360×640 com fonte 1,3× e o teclado aberto, o botão e o erro do `48d`
  ficam atrás do teclado.
- [ ] AN128 [BAIXA] Colar com dígitos já digitados soma ("48" + "481999" = "484819").
- [ ] AN129 [BAIXA] Corrida do ponto: o `GET /notificacoes` do Início pode chegar antes do
  `POST /notificacoes/vistas`; e o ponto não se relê quando o app volta do segundo plano.
- [ ] AN130 [BAIXA] A `49d` aberta pelo `48b`: "Ir pro Início" volta ao `48b`, e "Trocar de
  conta" não ajuda num convite do próprio e-mail. `_falhou` sem guarda de `mounted`.
- [ ] AN131 [BAIXA] Sem `autofillHints: [AutofillHints.oneTimeCode]` no campo do código.

**Fatia 3 fechada em 2026-11-10.** Cenário no A25 (tema escuro) contra a API local, com um e-mail
real do dono: A convida por e-mail; conta nova com aquele e-mail → o sino no Início vazio
(achado e corrigido no aparelho, `0f2e2ac`) → `48c` sem dizer se há convite → `48d` com o código
que chegou pelo Resend → `48b` com o convite de A → `49a` pelo id → aceitar → o cartão vira
"Você aceitou · 10/11".

### Fatia 4 do acompanhamento (`50a`–`50j`), revisão única (2026-11-10)

Corrigidos no mesmo commit:
- a faixa do fim (`50g`) que não aparecia quando o único vínculo acabava;
- a troca que sumia com "Eu devo" em erro, prendendo a pessoa longe do "Me devem";
- a linha vermelha do Resumo, que caía em "Eu devo" e perdia o filtro (`45a`);
- o `50h` com a tela aberta: o detalhe relê ao voltar ao app, e parar depois de o outro lado
  encerrar cai no `50h`;
- a metade do Início, que passava de uma conta para a outra no mesmo aparelho;
- a caixa do cadeado;
- as quitadas como linhas, e não cartões, em `50f`, `50i` e no `50b`, sem repetir o "Peguei…";
- o fundo branco do `50i`.

- [ ] AN132 [MÉDIA] Parar de acompanhar com a rede lenta: sem estado de envio, o ⋯ reabre e o
  `pop` da resposta fecha o menu, e não o `50b`.
- [ ] AN133 [BAIXA] A metade gravada não vale no primeiro quadro: "Me devem" aparece e pede
  `GET /devedores` à toa antes de "Eu devo" entrar.
- [ ] AN134 [BAIXA] Trocar de metade recria o Início: a busca, o chip e a rolagem se perdem.
- [ ] AN135 [BAIXA] Cada lado da troca tem 40 de alvo; nenhuma tela da Fatia 4 está em
  `alvos_de_toque_test.dart`.
- [ ] AN136 [BAIXA, gate] Tirar o `.reversed` do "sobrou" só o golden pega; nenhum teste prova
  que Pro fica sem anúncio em "Eu devo".
- [ ] AN137 [BAIXA] A troca sobe por baixo da linha do selo ao rolar (opacidade 0,67 dentro da
  linha); o cabeçalho "Quem anota pra mim" fica alto pelo alvo de "Quitadas · N →"; linhas com
  apoio medem 89 contra 85; o aviso do `50g` a 8 do título (18); o separador do herói estreito;
  a entrelinha do herói; o vazio do `50e` não centralizado; olhos cheios (`50e`, `50h`); o ✕
  do `50g` 7 dp à esquerda; o círculo do voltar do `50h` com 48.
- [x] AN138 [desenho] `50b` feito com os componentes do `27b`/`7b`: "Paguei (36%)"/"Peguei no
  total" no lugar de "Paguei R$ X de R$ Y (24%)", "Falta pagar" em vermelho, "em dia · sem prazo"
  em verde, pagamento sem "+" e sem a grade EMPRESTADO · PRAZO · PAGO. A lupa omitida em "Eu
  devo" (o desenho a mostra sem dizer o que ela busca). `50f` sem a contagem de pagamentos que o
  `50i` mostra. O menu ⋯ do `50b` sem artboard.
- [ ] AN139 [BAIXA] Os goldens de "Eu devo" saem sem o Téo na barra, e o `50c` não tem golden.

**Fatia 4 verificada em 2026-11-10 no emulador `medeve34`** (o A25 estava desconectado) contra a
API local: B entra, troca para "Eu devo" e vê "Marina Alves", o nome da conta, e não o apelido
"Carlos do bar"; o detalhe sem a observação, com "Peguei R$ 450,00 em 02/06" e o "sobrou"
batendo com os pagamentos; A para de compartilhar com o `50b` aberto, e voltar ao app vira `50h`;
"Eu devo" mostra a faixa do fim antes do vazio; religado, B para de acompanhar pelo ⋯ (`50c`), e
A passa a ver "Carlos Henrique Souza" no fim do vínculo. **Falta repetir no A25.**

### Resposta do Claude Design às Fatias 3 e 4 (versão `1794357892-9292`, 2026-11-10)

Aplicada: AN138 resolvido pelo desenho (`50b` no molde do `27b`/`7b`, `50d`, a lupa, a contagem
do `50f`), e os estados `48f`/`48g` do código. Uma rodada dos dois revisores; os graves foram
corrigidos (o pedido do código no ar ao sair do `48c`, o reenvio com um chute no ar, o golden do
erro, a cor do erro, o ícone cinza do `50d`, os respiros do `48b` e do `48d`). O trilho vermelho
do `50b` ficou no divisor, registrado em `decisoes.md`.

- [ ] AN140 [MÉDIA] O "ainda vale" do `48g` só existe na memória: app morto, resposta perdida ou o
  teto do dia ("Você já pediu códigos demais hoje") só avisam e não abrem o `48d`, embora o último
  código valha 15 minutos. Abrir o `48d` em modo `aindaVale` quando o pedido falha com a RN-190 de
  espera ou de teto.
- [ ] AN141 [BAIXA] Depois de "Reenviar código" a partir do código morto, o campo não ganha foco: o
  `requestFocus()` roda com o `TextField` ainda desligado.
- [ ] AN142 [BAIXA] A espera do código não é zerada ao sair da conta; só a comparação de e-mail
  segura, e nenhum teste prova a troca de conta. Quem exclui e recria a conta com o mesmo e-mail em
  menos de 60 s cai no `48g` sem código.
- [ ] AN143 [BAIXA] No código morto, o TalkBack ainda lê os números antigos do controlador.
- [ ] AN144 [BAIXA] E-mail já confirmado em outro aparelho: `confirmar_email` responde "expirou" e o
  app trava as caixas; o reenvio devolve 204 em silêncio. Só voltar ao `48b` resolve.
- [ ] AN145 [BAIXA] A busca de "Eu devo" tira acento por tabela fixa, e a de "Me devem" por NFD:
  "pena" não acha "Peña", e nome gravado em NFD não é achado.
- [ ] AN146 [BAIXA] O `50d` de quem só tem quitadas mostra "você deve R$ 0,00"; o título da folha
  de busca "Buscar quem me emprestou" não está em artboard nenhum.
- [ ] AN147 [desenho] A folha do `50d` (e do `47h`) desenhada não é a do `4e` que o app usa (sem
  divisor, ícone solto de 22, título 16/700, linha de 60); a nota diz que é a mesma.
- [ ] AN148 [BAIXA] `48f`: botão desligado em 800 (desenho 700) e a mensagem sem o recuo de 4;
  "Quitadas" do `50f`/busca com 4 a mais embaixo; sino e lupa de "Eu devo" 2 dp à esquerda dos do
  Início e uns 4 dp à esquerda do desenho nas duas; entrelinha 1,3 de `Tipos.minimo` onde o
  desenho usa a normal (`48b`, selo e cartões do `50b`).

