import 'package:flutter/widgets.dart';

/// Escala Figtree de `1b`: 12 · 13 · 14 · 15 · 16 · 17 · 18 · 20 · 22 · 24 · 30 · 34 · 38.
///
/// Papéis: 34–38 números-herói · 30 títulos de onboarding · 20–22 títulos de tela ·
/// 24 valor digitado · 17 botões e valores de campo · 15–16 corpo · 13–14 apoio e rótulos ·
/// 12 mínimo absoluto. Pesos: 400 corpo longo · 600 corpo forte · 700 botões e rótulos ·
/// 800 títulos e números.
abstract final class Tipos {
  static const familia = 'Figtree';

  /// Números sempre tabulares — sem isso o valor "dança" quando o dígito muda.
  static const _tabular = [FontFeature.tabularFigures()];

  /// A altura de linha de cada token é a caixa que o artboard desenha, dividida pelo tamanho —
  /// `18 / 15`, `27 / 22`. O 1,3 de [_base] é o padrão de quem não declarou nada, e onde o
  /// desenho declara, ele manda: com 1,3 em toda parte, cada linha ganhava 1 ou 2dp e as telas
  /// terminavam alguns pontos mais baixas que o artboard.
  ///
  /// `letterSpacing: 0` não é redundante: sem ele, o Material empurra **0,3** por caractere por
  /// baixo de todo token daqui, e o desenho não pede espaçamento nenhum fora dos três lugares em
  /// que ele está escrito. Numa manchete de 45 caracteres isso são 13,5dp a mais — o bastante
  /// para `12b` quebrar em três linhas onde o desenho faz duas, e para deslocar tudo abaixo dela.
  static const TextStyle _base = TextStyle(fontFamily: familia, height: 1.3, letterSpacing: 0);

  /// 38/800 — o número-herói do topo do Início (`5a`).
  static final heroi = _base.copyWith(
    fontSize: 38,
    fontWeight: FontWeight.w800,
    height: 1.1,
    letterSpacing: -1,
    fontFeatures: _tabular,
  );

  /// 30/800 — títulos de onboarding (`1b`, `1c`, `8a`, `8b`).
  static final tituloOnboarding = _base.copyWith(
    fontSize: 30,
    fontWeight: FontWeight.w800,
    height: 1.2,
  );

  /// 30/800 com entrelinha 1,15 — o título de `1b`, que ocupa duas linhas.
  static final tituloBoasVindas = _base.copyWith(
    fontSize: 30,
    fontWeight: FontWeight.w800,
    height: 1.15,
  );

  /// 20/600 — o texto digitado no campo do onboarding (`1c`, `8a`, `8b`).
  static final campoDeOnboarding = _base.copyWith(fontSize: 20, fontWeight: FontWeight.w600);

  /// 17/600 — o campo de `8c`, menor que o dos passos do onboarding.
  static final campoDeLogin = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w600);

  /// 15/400 — subtítulo dos passos do onboarding, colado no título.
  static final subtituloOnboarding = _base.copyWith(fontSize: 15, height: 1.5);

  /// 17/400 — o corpo maior de `1b`, a única tela sem campo.
  static final corpoOnboarding = _base.copyWith(fontSize: 17, height: 1.5);

  /// 24/800 — o valor digitado no modal de pagamento (`1i`).
  static final valorDigitado = _base.copyWith(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
  );

  /// 22/800 — título de tela.
  static final tituloTela = _base.copyWith(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    height: 27 / 22,
  );

  /// 20/800 — título de seção, de sheet e de tela (`27d`, `27e`, `28a`), na caixa de 23.
  static final tituloSecao = _base.copyWith(
    fontSize: 20,
    fontWeight: FontWeight.w800,
    height: 24 / 20,
  );

  /// 17/700 — nome no card (`5a`).
  static final nomeDoCard = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w700);

  /// 12/400 na caixa de 14 — "pagou R$ 150,00 de R$ 600,00" abaixo da barra do cartão (`27a`).
  ///
  /// Era 13 em `5a`, quando a linha trazia a observação da dívida; `27a` trocou o conteúdo e o
  /// corpo, e o app tinha trocado só o conteúdo.
  static final contextoDoCard = _base.copyWith(fontSize: 12, height: 14 / 12);

  /// 12/700 — "12 dias de atraso" abaixo do valor (`5a`), e a pílula de atraso de `27b`.
  ///
  /// A caixa é a que o artboard mede — 14 para o corpo de 12 —, e não o 1,3 da casa: com ela a
  /// pílula fecha nos 26 do desenho em vez de 28.
  static final statusDoCard = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 14 / 12,
  );

  /// 18/700 — a inicial dentro do avatar (`5a`).
  static final inicialDoAvatar = _base.copyWith(fontSize: 18, fontWeight: FontWeight.w700);

  /// 13/600 — "Ainda tenho a receber" (`27a`), o mesmo rótulo de herói que `27b` e `27e`
  /// escrevem acima do número, na mesma caixa de 15.
  static final rotuloDoTotal = _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 15 / 13,
  );

  /// 13/400 — "já recebi R$ 760" embaixo da barra do topo (`27a`), na caixa de 15. O valor,
  /// dentro dela, é 700 e verde — quem pede isso é o ponto de uso.
  static final legendaDaBarra = _base.copyWith(fontSize: 13, height: 15 / 13);

  /// 14/700 — "Quem me deve" (`5a`).
  static final tituloDaLista = _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 17 / 14,
  );

  /// 14/400 — a dica dentro da barra do Téo (`5a`).
  static final dicaDoTeo = _base.copyWith(fontSize: 14);

  /// 21/800 — nome do devedor no detalhe (`27b`), agora **abaixo** da barra de topo.
  ///
  /// Cresceu de 20 para 21 e ganhou a linha inteira: dentro da barra ele dividia 412dp com dois
  /// botões redondos e "Construtora Horizonte" saía "Construtora Ho…" (RN-180).
  static final nomeDoDevedor = _base.copyWith(
    fontSize: 21,
    fontWeight: FontWeight.w800,
    height: 1.2,
  );

  /// 13/700 — "Atrasado · era pra 05/05" abaixo do nome (`27b`).
  static final resumoDoDevedor = _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 15 / 13,
  );

  /// 13/600 — "Falta receber", o rótulo acima do valor herói do detalhe (`27b`).
  static final rotuloDoHeroi = _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 15 / 13,
  );

  /// 13/400 — "Já pagou (2%)", "Emprestei": o rótulo de cada par do cartão de saldo (`27b`).
  static final rotuloDoPar = _base.copyWith(fontSize: 13, height: 15 / 13);

  /// 13/700 — o valor à direita do par, tabular para os dois alinharem pela vírgula (`27b`).
  static final valorDoPar = _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 15 / 13,
    fontFeatures: _tabular,
  );

  /// 14/1,5 — o texto da observação, agora em bloco próprio sob o rótulo (`27b`).
  static final textoDaObservacao = _base.copyWith(fontSize: 14, height: 1.5);

  /// 12/600 — "Falta receber" acima do número (`1h`).
  // A altura de linha vem do desenho, e não do 1,3 da casa: `26a` desenha a caixa deste rótulo
  // com 14, e a do valor abaixo com 22. Com 1,3 cada item da legenda ganhava 3dp e o cartão da
  // rosca terminava 9dp mais alto que o artboard.
  static final rotuloDoSaldo = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 14 / 12,
  );

  /// 12/700 com 0,3 de espaçamento — "EMPRESTADO", "COMBINADO", "ÚLTIMO PGTO." (`27b`).
  static final rotuloDaRegua = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.3,
    height: 14 / 12,
  );

  /// 14/700 — as datas da régua (`27b`), na caixa de 17 do artboard — a mesma que o rótulo de
  /// campo de `27d` usa para o mesmo corpo de 14.
  static final valorDaRegua = _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 17 / 14,
  );

  /// 16/800 — "R$ 5.000,00" no histórico de pagamentos (`27b`), na caixa de 18 do artboard.
  ///
  /// A entrelinha aqui não é enfeite: é ela, somada à da linha de apoio abaixo, que faz a coluna
  /// de texto ter a altura do disco de 32 ao lado — e a linha inteira fechar nos 56 do desenho.
  static final valorDoPagamento = _base.copyWith(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    height: 19 / 16,
    fontFeatures: _tabular,
  );

  /// 15/800 — "Convidar pra acompanhar", a linha de `47a` quando ninguém está vinculado.
  static final tituloDeConvidar = _base.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    height: 18 / 15,
  );

  /// 14/700 — "Convite pendente · vale até 16/11" e "Acompanhado por …" (`47b`).
  static final tituloDoAcompanhamento = _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 17 / 14,
  );

  /// 12/400 — a linha de baixo de `47b`: "Por e-mail · ninguém aceitou ainda".
  static final apoioDoAcompanhamento = _base.copyWith(fontSize: 12, height: 14 / 12);

  /// 11/800 — "PAGAMENTOS" dentro do cartão da dívida aberta (`52c`, a versão do `7b`).
  static final rotuloNoCartao = _base.copyWith(
    fontSize: 11,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.4,
    height: 13 / 11,
  );

  /// 12,5/1,45 — a prévia do convite (`47c`): "Vê" / "Não vê" e o que vem embaixo de cada um.
  static final listaDaPrevia = _base.copyWith(fontSize: 12.5, height: 1.45);

  /// 12/1,45 — as legendas pequenas das folhas do convite (`47c`, `47e`).
  static final legendaDoConvite = _base.copyWith(fontSize: 12, height: 1.45);

  /// 14/600/1,45 — o aviso com ícone das folhas do convite (`47i`, `47f`, `47d`).
  static final avisoDoConvite = _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.45,
  );

  /// 17/800 — o nome da conta que aceitou (`47f`).
  static final nomeDaConta = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w800);

  /// 26/800/1,2 — "Marina Alves te convidou pra acompanhar o que você deve" (`49a`).
  static final tituloDoConviteAberto = _base.copyWith(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    height: 1.2,
  );

  /// 12/600 — "2 dívidas · falta pagar", embaixo do valor na linha de `50a`.
  static final apoioDaFolha = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w600);

  /// 40/800 — "3 dívidas", o herói de "Eu devo" (`50a`): conta dívidas, não soma dinheiro.
  static final contagemDoEuDevo = _base.copyWith(
    fontSize: 40,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.4,
    height: 1.05,
  );

  /// 26/800/1,2 — "Tudo pago", "Nada pra acompanhar" (`50f`, `50e`).
  static final fraseDoEuDevo = _base.copyWith(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    height: 1.2,
  );

  /// 14/700 — "1 atrasada · 2 em dia" no verde (`50a`).
  static final contaSobreVerde = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w700);

  /// 15/1,4 — "Marina Alves te convidou pra acompanhar o que você deve." (`48b`).
  static final textoDaNotificacao = _base.copyWith(fontSize: 15, height: 1.4);

  /// 16/800 — "Confirme seu e-mail pra receber convites aqui" (`48c`).
  static final tituloDoAvisoDeEmail = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w800);

  /// 26/800 — cada número do código, nas seis caixas (`48d`).
  static final digitoDoCodigo = _base.copyWith(fontSize: 26, fontWeight: FontWeight.w800);

  /// 26/800 — a inicial de quem convidou, no disco de 64 (`49a`).
  static final inicialDoConvite = _base.copyWith(fontSize: 26, fontWeight: FontWeight.w800);

  /// 15/800 — "Você marcou as 2 dívidas como quitadas" (`52h`).
  static final tituloDaQuitacao = _base.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    height: 18 / 15,
  );

  /// 13/400, entrelinha 1,45 — "Os R$ 430,00 que faltavam viraram…" (`52h`).
  static final textoDaQuitacao = _base.copyWith(fontSize: 13, height: 1.45);

  /// 12/600 — "Anotado agora", na faixa do pagamento recém-anotado (`52c`).
  static final anotadoAgora = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w600);

  /// 14/800 — o botão de texto "Desfazer" da mesma faixa (`52c`).
  static final desfazerDaFaixa = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w800);

  /// 15/700 — "Conserto do carro" na lista de dívidas (`7b`).
  static final tituloDaDivida = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700);

  /// 16/800 — o valor de cada dívida (`7b`).
  static final valorDaDivida = _base.copyWith(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
  );

  /// 14/700 — rótulo acima do campo no formulário (`27d`). Em `11d` ele encolhe para 13.
  ///
  /// A caixa é a que o artboard mede — 17 para o corpo de 14 —, e não o 1,3 da casa: com ela,
  /// cada um dos quatro rótulos de `27d` ganhava 1,2dp e o formulário terminava 4 abaixo.
  static final rotuloDeCampo = _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 17 / 14,
  );

  /// 17/700 — o texto digitado nos campos de `27d`, na caixa de 20 do artboard. A dica em cima
  /// dele sai em 400, porque texto que ainda não existe não compete com o que já foi escrito.
  static final valorDeCampo = _base.copyWith(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    height: 20 / 17,
  );

  /// 17/600 — o texto lido dentro dos campos de `11d`, onde eles têm o mesmo peso.
  ///
  /// Tabular pelo mesmo motivo de [dataDeCampo]: os campos de `11d` guardam datas.
  static final valorDeCampoEditar = _base.copyWith(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    fontFeatures: _tabular,
  );

  /// 26/800 com -0,5 — o dinheiro digitado em `27d`, o único campo grande da tela.
  ///
  /// É o dado que a tela existe para receber, e o desenho o escreve dois pontos acima do valor
  /// de `28a`: ali a pessoa confere um número que já existe, aqui ela o cria.
  static final dinheiroDeNovaDivida = _base.copyWith(
    fontSize: 26,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    // A caixa que a Figtree dá naturalmente a 26, e que é o que o artboard mede: com ela os
    // 64 de conteúdo do campo saem de `16 + 32 + 16`, sem número mágico.
    height: 32 / 26,
    fontFeatures: _tabular,
  );

  /// 24/800 com -0,5 de espaçamento — só o **dinheiro** dentro do campo de `28a`.
  ///
  /// É o número que a pessoa veio conferir, e a tela gira em torno dele. Em 17, como os campos
  /// de data ao lado, ele se lia como mais um dado. Token separado porque o 24 nos outros campos
  /// cortava "15/08/2026" e a observação no meio da palavra — que é justamente o que `28a` veio
  /// resolver.
  static final dinheiroDeCampoEditar = _base.copyWith(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    fontFeatures: _tabular,
  );

  /// 16/700 — os campos de data, um pouco menores por virem lado a lado (`27d`). Vazio, o
  /// campo cai para 600: "Sem prazo" é estado, não dado.
  ///
  /// Tabular como todo número do app: sem isso "02/06/2026" e "15/08/2026" têm larguras
  /// diferentes, e as duas datas gêmeas de `27d` encolhem em fatores diferentes quando a linha
  /// aperta — dois tamanhos de texto lado a lado.
  static final dataDeCampo = _base.copyWith(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 19 / 16,
    fontFeatures: _tabular,
  );

  /// 15/1,5 — a observação aberta do formulário (`27d`), que nasce com três linhas.
  static final observacaoDeCampo = _base.copyWith(fontSize: 15, height: 1.5);

  /// 13/400 — o texto do aviso âmbar (`7a`).
  static final avisoAmbar = _base.copyWith(fontSize: 13, height: 1.45);

  /// 13/700 — "Trocar", "Editar", "Remover", "+ Registrar" (`11d`).
  static final acaoDeLinha = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w700);

  /// 13/700 — "Pagamentos registrados" (`11d`).
  static final rotuloDeSecao = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w700);

  /// 16/700 — o valor na linha fechada de pagamento (`11d`): é o que se lê primeiro.
  static final valorDaLinha = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w700);

  /// 13/400 — a data e a origem, ao lado do valor (`11d`).
  static final apoioDaLinha = _base.copyWith(fontSize: 13);

  /// 16/800 — o valor dentro da linha aberta (`11d`), menor que o do formulário.
  static final valorNaLinha = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w800);

  /// 14/600 — a data dentro da linha aberta (`11d`).
  static final dataNaLinha = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w600);

  /// 30/800 — o valor digitado no sheet de pagamento (`1i`).
  static final valorDoSheet = _base.copyWith(
    fontSize: 30,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
  );

  /// 20/800 — o percentual dentro da rosca (`1k`).
  // 20,8, e não 20: `26a` escreve o `%` em 22 dentro de um `viewBox` de 110 desenhado a 104 —
  // a mesma conta que já tinha encolhido a legenda de 11 para 10,4.
  static final percentualDaRosca = _base.copyWith(
    fontSize: 20.8,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
  );

  /// 18/800 — os três valores da legenda da rosca (`26a`), embaixo do rótulo.
  static final valorDaLegenda = _base.copyWith(
    fontSize: 18,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
    // O desenho aperta -0,3 aqui: é o que faz "R$ 1.008.800" caber na coluna de 216.
    letterSpacing: -0.3,
    height: 22 / 18,
  );

  /// 10,4/400 — "recebido", dentro da rosca (`26a`: 11 no `viewBox` de 110, a 104 na tela).
  static final legendaDaRosca = _base.copyWith(fontSize: 10.4);

  /// 17/800 — o valor do atrasado, que em `26a` virou a linha do meio.
  static final valorDoAtrasado = _base.copyWith(
    fontSize: 17,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
    height: 20 / 17,
  );

  /// 12/600 — "122 dias de atraso", embaixo do valor (`26a`).
  static final atrasoDoDevedor = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 14 / 12,
  );

  /// 12 — o mesmo rótulo no gráfico da conversa (`4d`), onde a coluna é mais larga e o desenho
  /// escreve o mês um ponto maior.
  static final rotuloDoMesCompacto = _base.copyWith(fontSize: 12, height: 14 / 12);

  /// 16/700 — o nome no cartão de quem quitou (`27e`), onde ele divide a linha só com o valor.
  static final nomeDoQuitado = _base.copyWith(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 19 / 16,
  );

  /// 15/1,5 — a frase de "VAI FICAR ASSIM", o resumo do que vai ser salvo (`27d`).
  static final fraseDaPrevia = _base.copyWith(fontSize: 15, height: 1.5);

  /// 12/800 com 0,4 de espaçamento — "SEUS DADOS" (`25a`), "OBSERVAÇÃO" e "PAGAMENTOS" (`27b`),
  /// "SETEMBRO" (`27e`). Caixa de 14, a do artboard.
  static final rotuloDoGrupo = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.4,
    height: 14 / 12,
  );

  /// 13/700 — "Formato", "Período", "Quem": o rótulo de cada seção da folha (`25b`).
  static final rotuloDaSecao = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w700);

  /// 15/800 — "CSV" e "PDF" no cartão de formato (`25b`).
  static final nomeDoFormato = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w800);

  /// 12/1,4 — a linha que explica o formato (`25b`).
  static final descricaoDoFormato = _base.copyWith(fontSize: 12, height: 1.4);

  /// 14 — o chip de período e de "quem" (`25b`). O peso muda com a escolha.
  static final chipDoRecorte = _base.copyWith(fontSize: 14);

  /// 13/1,5 — a frase que traduz o recorte antes de gerar (`25b`).
  static final fraseDoRecorte = _base.copyWith(fontSize: 13, height: 1.5);

  /// A base do valor grande de `t27`: o tamanho vem da escada, o -0,5 de espaçamento é o que o
  /// desenho aperta em todo número herói.
  static final valorEscalonado = _base.copyWith(
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    // A caixa que a Figtree dá naturalmente ao número — 22 para 18, 28 para 23, 34 para 28. É
    // o que os artboards medem em toda parte; `27b` é o único que declara outra coisa (1,15),
    // e quem a pede é o herói daquela tela, no ponto de uso.
    height: 1.22,
    fontFeatures: _tabular,
  );

  /// 21/800 — "Quem me deve" no topo do Início (`27a`), na altura de app bar.
  static final tituloDoInicio = _base.copyWith(
    fontSize: 21,
    fontWeight: FontWeight.w800,
    height: 1.2,
  );

  /// 12/700 — os três chips do topo (`27a`), na caixa de 14: com o 1,3 da casa o chip fechava
  /// 30 onde o artboard mede 28.
  static final chipDoTopo = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 14 / 12,
  );

  /// 15/700 — o nome no cartão fixo de `11d`.
  static final nomeFixo = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700);

  /// 16/800 — o nome no cabeçalho do menu "⋯" (`4e`).
  static final nomeNoMenu = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w800);

  /// 15/600 — o título de cada item do menu (`4e`).
  static final itemDeMenu = _base.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 18 / 15,
  );

  /// 13/400 — o texto da celebração de quitação (`1t`).
  static final avisoDeQuitacao = _base.copyWith(fontSize: 13, height: 1.45);

  /// 15/600 — o rótulo "Quando?" (`1i`).
  static final rotuloDeQuando = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w600);

  /// 16/700 — a data escolhida em "Quando?" (`1i`).
  static final dataDeQuando = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w700);

  /// 13/700 — "Abater de:" (`7c`).
  static final rotuloDeAbater = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w700);

  /// 15/800 no vermelho destrutivo — "Isso apaga tudo, pra sempre" (`9c`).
  static final avisoDaExclusao = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w800);

  /// 13/1,55 no mesmo vermelho — cada perda listada dentro do bloco (`9c`).
  static final itemDaExclusao = _base.copyWith(fontSize: 13, height: 1.55);

  /// 13/600 cinza — o rótulo acima do campo nas telas de conta (`9a`, `9c`).
  static final rotuloDeCampoDeConta = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w600);

  /// 16/600 — as linhas de Ajustes (`1l`).
  static final linhaDeAjuste = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w600);

  /// 16/800 — a inicial no avatar do perfil (`1l`).
  static final inicialDoPerfil = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w800);

  /// 17/800 — "Me Deve Pro" (`1l`).
  static final tituloDoPro = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w800);

  /// 12/800 — o selo "1º MÊS GRÁTIS" (`1l`, `2a`).
  static final selo = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w800);

  /// 13/400 — a lista de benefícios do card do Pro (`1l`).
  static final descricaoDoPro = _base.copyWith(fontSize: 13, height: 1.5);

  /// 16/700 — o botão do card do Pro (`1l`).
  static final botaoDoPro = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w700);

  /// 18/800 — título do sheet de compartilhar (`11f`).
  static final tituloDoSheet = _base.copyWith(fontSize: 18, fontWeight: FontWeight.w800);

  /// 22/800 — título dos estados ilustrados (`1f`, `1m`).
  static final tituloDeEstado = _base.copyWith(fontSize: 22, fontWeight: FontWeight.w800);

  /// 12/700 — rótulo da aba ativa; 12/600 na inativa (`5a`).
  static final abaAtiva = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w700);

  static final abaInativa = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w600);

  /// 18/800 — valor à direita do card (`5b`).
  static final valorCard = _base.copyWith(
    fontSize: 18,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
  );

  /// 15/800 — valor do card quando passa de R$ 99.999 (`12f`).
  static final valorCardLongo = _base.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
  );

  /// 17/700 — rótulo de botão primário e valor de campo.
  static final botao = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w700);

  /// 16/700 — "Cobrar pelo WhatsApp" (`1h`), no verde próprio dele.
  static final botaoWhatsApp = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w700);

  /// 16/400 — corpo.
  static final corpo = _base.copyWith(fontSize: 16, height: 1.45);

  /// 15/700 — rótulo de botão secundário.
  static final botaoSecundario = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700);

  /// 14/600 — o chip em repouso (`1i`, `7c`, `1u`).
  static final chip = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w600);

  /// 14/700 verde escuro — o chip em ênfase ou escolhido (`1u`).
  static final chipEmDestaque = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w700);

  /// 15/400 — corpo em texto longo.
  static final corpoLongo = _base.copyWith(fontSize: 15, height: 1.5);

  /// 14/700 — botão de texto e ação de toast.
  static final acaoTexto = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w700);

  /// 14/400 — apoio e descrição do card.
  static final apoio = _base.copyWith(fontSize: 14);

  /// 13/700 — mensagem de erro embaixo do campo (`11b`).
  static final erroDeCampo = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w700);

  /// 13/700 — rótulo de campo.
  static final rotulo = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w700);

  /// 15/800 — o "Aa" do botão que troca a voz pelo teclado (`3c`).
  static final rotuloDoAa = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w800);

  /// 13/400 — status abaixo do valor no card.
  static final status = _base.copyWith(fontSize: 13);

  /// 12 — mínimo absoluto: rótulo de aba, legenda de gráfico, nota de rodapé.
  static final minimo = _base.copyWith(fontSize: 12);

  /// 12/400 na caixa de 14 — as linhas de apoio de 12 do `t27`: dentro do cartão ("05/05 ·
  /// sobrou R\$ 982.654,32" em `27b`, "Ingresso do show · 1 pagamento" em `27e`), ao lado do
  /// rótulo de bloco ("2 · R\$ 17.345,67") e no rodapé de `27e`.
  ///
  /// Com o 1,3 da casa cada uma dessas linhas ganhava 2dp, e o cartão inteiro junto.
  static final apoioDoCartao = _base.copyWith(fontSize: 12, height: 14 / 12);

  static final minimoForte = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w700);

  /// 30/800 — a manchete do plano (`2a`), maior título fora do herói de dinheiro.
  static final manchete = _base.copyWith(fontSize: 30, fontWeight: FontWeight.w800, height: 1.15);

  /// 15/700 — título do card de benefício (`2a`).
  static final tituloDeBeneficio = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700);

  /// 12/400 — descrição do card de benefício (`2a`).
  static final descricaoDeBeneficio = _base.copyWith(fontSize: 12, height: 1.4);

  /// 24/800 — o preço (`2a`).
  static final precoDoPro = _base.copyWith(fontSize: 24, fontWeight: FontWeight.w800);

  /// 14/600 — o "/mês" ao lado do preço (`2a`).
  static final periodoDoPreco = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w600);

  /// 15/400 — o texto dentro do balão da conversa (`3b`).
  static final balao = _base.copyWith(fontSize: 15, height: 1.45);

  /// 15/400 branco — o balão da pessoa (`3b`).
  static final balaoDaPessoa = _base.copyWith(fontSize: 15, height: 1.4);

  /// 17/800 — "Téo" no cabeçalho da conversa (`3b`).
  static final nomeDoTeo = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w800);

  /// 12/700 verde — "incluído no Pro" e o contador de `12c`.
  static final situacaoDoTeo = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w700);

  /// 14/700 — o nome no card do devedor dentro da conversa (`3b`).
  static final nomeNaConversa = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w700);

  /// 15/700 — a inicial no avatar de 36 do card da conversa (`3b`).
  static final inicialNaConversa = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700);

  /// 14/800 — o valor no card do devedor dentro da conversa (`3b`).
  static final valorNaConversa = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w800);

  /// 14/700 — os chips de ação da conversa: "Cobrar no WhatsApp", "Criar dívida" (`3b`, `4b`).
  static final chipDaConversa = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w700);

  /// 14/700 — o título do card verde de ação feita (`4c`).
  static final tituloDoFeito = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w700);

  /// 12/400 — a segunda linha do card de ação feita (`4c`).
  static final detalheDoFeito = _base.copyWith(fontSize: 12);

  /// 14/800 sublinhado — "Desfazer" dentro do card verde (`3b`, `4c`).
  static final acaoDoFeito = _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w800,
    decoration: TextDecoration.underline,
  );

  /// 15/700 — o nome no topo do card de proposta (`4b`).
  static final nomeDaProposta = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700);

  /// 13/400 — o rótulo de um campo da proposta (`4b`).
  static final rotuloDaProposta = _base.copyWith(fontSize: 13);

  /// 13/700 — o valor de um campo da proposta (`4b`).
  static final valorDaProposta = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w700);

  /// 14/800 vermelho — "Tem certeza?" dentro da conversa (`4c`).
  static final tituloDaConfirmacao = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w800);

  /// 13/400 — o aviso da confirmação na conversa (`4c`).
  static final avisoDaConfirmacao = _base.copyWith(fontSize: 13, height: 1.45);

  /// 13/700 verde com espaçamento — "TÉO ESTÁ OUVINDO…" (`3c`).
  static final estadoDeEscuta = _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.5,
  );

  /// 22/700 — a transcrição ao vivo (`3c`).
  static final transcricao = _base.copyWith(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    height: 1.35,
  );

  /// 22/800 — o título do convite do Téo (`4f`).
  static final tituloDoConvite = _base.copyWith(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    height: 1.25,
  );

  /// 14/400 — a explicação do convite (`4f`).
  static final corpoDoConvite = _base.copyWith(fontSize: 14, height: 1.5);

  // `36b` a `39f` — o Início verde.

  /// 17/800 — o "md" do selo do topo.
  static final seloDaMarca = _base.copyWith(
    fontSize: 17,
    fontWeight: FontWeight.w800,
    letterSpacing: -1,
    height: 1,
  );

  /// 44/800 — "Me Deve" na abertura (`29c`), ao lado do Téo.
  static final nomeDaAbertura = _base.copyWith(
    fontSize: 44,
    fontWeight: FontWeight.w800,
    letterSpacing: -1,
    height: 1,
  );

  /// 19/800 — "Me Deve" ao lado do selo.
  static final nomeDaMarca = _base.copyWith(
    fontSize: 19,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    height: 1,
  );

  /// 13/600 — "Ainda tenho a receber" no topo aberto.
  static final rotuloSobreVerde = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w600);

  /// 12/600 — os rótulos do par e o do topo encolhido.
  static final rotuloMiudoSobreVerde = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w600);

  /// 15/700 — os valores do par Recebi / Atrasado.
  static final valorSobreVerde = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700);

  /// 14/500 — a frase do topo da conta nova (`38a`).
  static final fraseSobreVerde = _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.5,
  );

  /// 14/700 — "Quem me deve" no alto da folha.
  static final tituloDaFolha = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w700);

  /// 13/600 — "Quitados · 12 →".
  static final linkDaFolha = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w600);

  /// 13/700 — os chips da folha (`39a`).
  static final chipDaFolha = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w700);

  /// 14/700 — a inicial no círculo de 36.
  static final inicialDaLinha = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w700);

  /// 16/600 — o nome na linha.
  static final nomeDaLinha = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w600);

  /// 12/600 — o prazo no canto da linha, e a linha de soma do filtro (`39c`).
  static final prazoDaLinha = _base.copyWith(fontSize: 12, fontWeight: FontWeight.w600);

  /// 14/600 — "3 de 8 pessoas · Ver todas" (`39c`).
  static final rodapeDoFiltro = _base.copyWith(fontSize: 14, fontWeight: FontWeight.w600);

  /// 22/800 — "Ninguém te deve nada — ainda." (`38a`).
  static final tituloDaFolhaVazia = _base.copyWith(
    fontSize: 22,
    fontWeight: FontWeight.w800,
    height: 1.25,
  );

  /// 15/400 — a explicação da conta nova.
  static final corpoDaFolhaVazia = _base.copyWith(fontSize: 15, height: 1.5);

  /// 15/700 — "ou conte pro Téo, por voz".
  static final linkDaFolhaVazia = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700);

  // `45a` a `45n` — o Resumo novo.

  /// 19/800 — "Resumo", no alto da tela.
  static final tituloDoResumo = _base.copyWith(
    fontSize: 19,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
  );

  /// 13/600 — "Ainda tenho a receber", "Recebi em outubro", "Emprestei em outubro".
  static final rotuloDoResumo = _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 15 / 13,
  );

  /// 13/600 na caixa de 1,4 — a linha vermelha do atraso.
  static final linhaDeAtraso = _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.4,
    fontFeatures: _tabular,
  );

  /// 14/700 — "Recebi por mês" e o cabeçalho de mês do extrato ("Setembro").
  static final tituloDoBloco = _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 17 / 14,
  );

  /// 12/600 — o eixo do gráfico.
  static final eixoDoGrafico = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 14 / 12,
  );

  /// 12/800 — o valor em cima da barra escolhida.
  static final valorDaBarra = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w800,
    height: 14 / 12,
    fontFeatures: _tabular,
  );

  /// 12/600 na caixa de 1,4 — "1 pagamento · 4 dívidas novas", o tipo da linha do extrato e o
  /// subtítulo do cabeçalho de mês.
  static final apoioDoExtrato = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.4,
    fontFeatures: _tabular,
  );

  /// 12/700 — a data na esquerda da linha do extrato.
  static final dataDoExtrato = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 14 / 12,
    fontFeatures: _tabular,
  );

  /// 15/600 — "Nada aconteceu em julho" (`45m`).
  static final mesSemNada = _base.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 18 / 15,
  );

  /// 20/800 na caixa de 1,25 — "Não conseguimos carregar o resumo" (`45g`).
  static final tituloDoErroDoResumo = _base.copyWith(
    fontSize: 20,
    fontWeight: FontWeight.w800,
    height: 1.25,
  );

  /// 14/500 na caixa de 1,5 — a frase do erro (`45g`) e a da conta nova (`45k`, a 1,55).
  static final fraseDoResumo = _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.5,
  );
}
