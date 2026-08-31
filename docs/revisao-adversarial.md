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

Média e baixa: 60 itens de token, espaçamento e peso listados pelo revisor de fidelidade —
cores de rótulo, tamanhos de título (20/800 em `11c`/`11d`), barra de progresso com três alturas
diferentes no desenho, borda `#FADAD7` no card atrasado, losango de erro rotacionado em `1m`,
mini-gráfico de `4d` com borda e barras próprias, rich text nos balões do Téo, foco em chips e
botões redondos, fade de 150ms na troca de aba. Reabrir o revisor de fidelidade para a lista
completa quando este bloco começar.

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
- [ ] **D4. Jornada "duas dívidas" não escolhe dívida** e assere um valor que já estava na tela.
- [ ] **D5. Jornada "sessão" não prova expiração** — depende de `MINUTOS_DO_TOKEN_DE_ACESSO=1`
  chegar no container, e passa igual se não chegar.
- [ ] **D6. Falta a camada de contrato dos schemas do Téo** (varredura sobre `CATALOGO`, forma do
  schema, descrição obrigatória) e a varredura de RN-174 por tool.
- [ ] **D7. Smoke test não escreve nada** — a estratégia pede criar devedor, pagar, consultar
  resumo e apagar. É ele que dispara o rollback.
- [ ] **D8. Trava de migration aceita `schema="public"`** (checa presença de `schema=`, não o
  valor) e os dois testes são laços que hoje não iteram.
- [ ] **D9. Testes tautológicos:** `callable(command.upgrade)`, `enderecoProvider == enderecoDaApi`,
  `RelogioDoSistema` comparado consigo mesmo (lê o relógio da máquina).
- [ ] **D11. Fixtures JSON do app não são validadas contra o OpenAPI versionado.**
- [ ] **D12. Goldens só do caminho feliz** — faltam carregando, erro (`1m`) e os três estados do
  card `5b`.
- [ ] **D13. Dez RNs sem teste que as cite:** RN-054, RN-090, RN-093, RN-146, RN-147, RN-148,
  RN-150, RN-162, RN-163, RN-174.
- [ ] **D14. Menores:** contraprova de isolamento aceita 3xx; `if` decorativo no noturno;
  exclusão por caminho de `cores.dart`/`medidas.dart`; `ProvedorRoteirizado` responde "Pronto!"
  quando o roteiro acaba, em vez de reprovar.

## E. Código morto

- [ ] **E1. `ParDeTokens`** (`api/app/infra/seguranca.py`) nunca construído.
- [x] **E2. `AlvoDeToque` e `BotaoDeVisibilidade`** só apareciam em teste. O segundo virou o
  olho dos campos de senha, que tinham uma cópia inline, e passou a ser construído sobre o
  primeiro. Também saiu o `acao` do `CabecalhoDeTela`, que nenhuma tela passava.
- [ ] **E3. `Tempos.sheet` e `Tempos.desfazer`** declarados e nunca usados.
- [x] **E4. Endpoints sem cliente** — resolvidos: apagar a última dívida apaga a pessoa, o selo
  de `11f` troca para CSV e o menu quita a dívida. Sobra `POST /auth/redefinir`, que depende da
  página web de redefinição.
- [x] **E5. `SheetDeCompartilhar` mora em `telas/quitados/`** e só é usado pelo detalhe.
