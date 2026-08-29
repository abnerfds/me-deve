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
- [ ] **B3. Lista não pagina (RN-072, `12f`).** `listar()` sem cursor e sem detecção de fim de
  rolagem: acima de 30 devedores a lista para.
- [ ] **B4. "Falar com o suporte" morto em 5 telas (RN-162).** `aoFalarComSuporte` nulo em
  Início, Quitados, Resumo, Téo e Detalhe → `TextButton` desabilitado.
- [ ] **B5. Falha de rede na renovação apaga a sessão (RN-102).** `_renovarAgora` devolve `false`
  tanto para 401 quanto para timeout; o app limpa o token de 60 dias e exige login.
- [ ] **B6. Lembrete agendado em UTC.** `tz.setLocalLocation` só roda em `preparar()`, que só é
  chamado quando o toggle já está ligado; nos outros caminhos `tz.local` é UTC → 6h em vez de 9h.
- [ ] **B7. Formatação de dinheiro divergente.** `_compacto` do Resumo descarta centavos
  (R$ 500,50 vira "R$ 500") e o toast do detalhe não põe separador de milhar.
- [ ] **B8. `StreamSubscription` da loja vaza** quando `buyNonConsumable` lança.
- [x] **B9. Detalhe usa spinner de tela cheia** onde RN-163 pede esqueleto.
- [x] **B10. `11f` é fachada:** "Mandar no WhatsApp" manda o texto de cobrança, "Salvar no
  celular" só fecha o sheet, e o estado `gerando` nunca acontece.
- [x] **B11. Apagar a última dívida deixa devedor fantasma.** Usar `DELETE /devedores/{id}`.
- [ ] **B12. `9a`/`9c` sem o olho de mostrar senha** (o `BotaoDeVisibilidade` existe e nunca é
  usado) e "Esqueci minha senha" abre o suporte em vez do fluxo `11e`.
- [ ] **B13. `12f`: falta o link web de exclusão de conta** em Ajustes (exigência do Play).

## C. Fidelidade visual

Alta:
- [ ] **C1. FAB cobre a barra de abas** (`5a`, `1f`, `12a`, `11a`) — desenho põe acima da barra
  do Téo (`bottom:196/158/146`), código usa o `endFloat` padrão.
- [ ] **C2. Glifos que a Figtree não tem** (`▲ ● ○ ✓ ✕`) renderizam como caixa: `1k`, `12b`,
  `11c`, `3b`, `4c`, `3c` e o avatar quitado que vem da API.
- [ ] **C3. Nenhum sheet usa o véu `#202124` a 55% nem os 240ms** — `abrirSheet` existe e não
  tem call site; as 9 aberturas usam `showModalBottomSheet` cru.
- [ ] **C4. Anel de foco invertido** — desenho é branco colado + verde por fora.
- [ ] **C5. Chips de atalho de `1i` empilham** em largura total (Container com `alignment`).
- [ ] **C6. `1i`: "Pagou tudo" perde a ênfase verde permanente.**
- [ ] **C7. `1t`: celebração diz "quitou os R$ 600" (total emprestado) em vez do saldo quitado.**
- [ ] **C8. `1t`: falta a faixa ATRASADO no modal de pagamento.**
- [ ] **C9. Sheets não recuam com o teclado** (`MediaQuery.viewInsets` não aparece no app).
- [ ] **C10. `9a`: cabeçalho de onboarding (título 30/800 empilhado)** onde o desenho pede seta e
  título 22/800 na mesma linha; rótulos "Senha atual"/"Nova senha" viraram placeholder.
- [ ] **C11. `9c`: falta o container vermelho de "Isso apaga tudo, pra sempre"**, o cabeçalho é
  empilhado e a confirmação entra como sheet no meio da página.
- [ ] **C12. `9b`: "Cancelar" é botão de texto** onde o desenho pede contornado de 56dp.
- [ ] **C13. `12c`: a barra do Início não tem os dois estados de microfone** ("Permitir" e
  "Abrir ajustes"); `microfoneDisponivel` nem é passado.
- [ ] **C14. `4b`/`4d`: o card verde ignora `rotuloDaAcao`** — "Ver na lista" e "Compartilhar"
  nunca aparecem.
- [ ] **C15. `11a`: cabeçalho não é esqueleto** (mostra "Oi, Marina" e "R$ 0,00"), barra do Téo
  aparece, 4 cards em vez de 3, faixas invertidas e barra a mais.

Média e baixa: 60 itens de token, espaçamento e peso listados pelo revisor de fidelidade —
cores de rótulo, tamanhos de título (20/800 em `11c`/`11d`), barra de progresso com três alturas
diferentes no desenho, borda `#FADAD7` no card atrasado, losango de erro rotacionado em `1m`,
mini-gráfico de `4d` com borda e barras próprias, rich text nos balões do Téo, foco em chips e
botões redondos, fade de 150ms na troca de aba. Reabrir o revisor de fidelidade para a lista
completa quando este bloco começar.

## D. Testes e infraestrutura

- [ ] **D1. O gate do app não mede branch.** `scripts/cobertura_app.py` lê só `DA:`; o CI gera
  `--branch-coverage` e o script joga fora. 57 branches sem cobertura, incluindo o `catch (_)` de
  sair da conta com a API fora.
- [ ] **D2. Falta o teste que segura as exclusões de cobertura.** `tests/qualidade/` está vazio;
  os 7 blocos `coverage:ignore` do Dart não têm formato de justificativa e ninguém confere.
- [ ] **D3. Exclusões escondendo lógica real:** RN-146 inteira em `lembretes.dart`, o filtro do
  `purchaseStream` em `loja.dart` e a montagem da URL do WhatsApp em `links.dart` — que a
  estratégia manda verificar explicitamente. Os três têm seam de injeção e nenhum teste.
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
- [ ] **D10. O duplo da API do app descarta a query string** (nenhuma asserção distingue
  paginado de não paginado) e não exige que a fila de respostas seja consumida.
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
- [ ] **E2. `AlvoDeToque` e `BotaoDeVisibilidade`** só aparecem em teste — o segundo é
  justamente o olho que falta em `9a`/`9c`.
- [ ] **E3. `Tempos.sheet` e `Tempos.desfazer`** declarados e nunca usados.
- [x] **E4. Endpoints sem cliente** — resolvidos: apagar a última dívida apaga a pessoa, o selo
  de `11f` troca para CSV e o menu quita a dívida. Sobra `POST /auth/redefinir`, que depende da
  página web de redefinição.
- [x] **E5. `SheetDeCompartilhar` mora em `telas/quitados/`** e só é usado pelo detalhe.
