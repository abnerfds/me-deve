import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../apoio/cor_do_texto.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/formulario.dart';
import 'package:medeve/design/componentes/menus.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/medidas.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/dividas/tela_editar_divida.dart';
import 'package:medeve_api/api.dart';

import '../apoio/erro_de_campo.dart';
import '../apoio/fontes.dart';
import 'detalhe_test.dart' show carlosComUmaDivida, hoje;

void usarFrameDoDesign(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

/// A dívida do Carlos, com o valor em centavos preenchido para a edição.
DividaLida get conserto {
  final base = carlosComUmaDivida.dividas.first;
  return DividaLida(
    id: base.id,
    valorCentavos: 60000,
    valorFormatado: base.valorFormatado,
    saldoCentavos: base.saldoCentavos,
    saldoFormatado: base.saldoFormatado,
    totalPagoCentavos: 15000,
    totalPagoFormatado: r'R$ 150,00',
    percentualPago: base.percentualPago,
    descricao: 'Conserto do carro',
    emprestadoEm: base.emprestadoEm,
    venceEm: base.venceEm,
    quitadaEm: base.quitadaEm,
    status: base.status,
    diasDeAtraso: base.diasDeAtraso,
    pagamentos: base.pagamentos,
  );
}

Widget tela({
  String? erroDoServidor,
  String? campoComErro,
  bool enviando = false,
  ValueChanged<DadosDaEdicao>? aoSalvar,
  VoidCallback? aoApagar,
  VoidCallback? aoVoltar,
  Future<DateTime?> Function(DateTime, DateTime, DateTime)? aoEscolherData,
  VoidCallback? aoTrocarPessoa,
  VoidCallback? aoRegistrarPagamento,
  ValueChanged<PagamentoLido>? aoRemoverPagamento,
}) {
  return MaterialApp(
    theme: construirTema(),
    home: TelaEditarDivida(
      devedor: carlosComUmaDivida,
      divida: conserto,
      hoje: hoje,
      erroDoServidor: erroDoServidor,
      campoComErro: campoComErro,
      enviando: enviando,
      aoSalvar: aoSalvar ?? (_) {},
      aoApagar: aoApagar ?? () {},
      aoVoltar: aoVoltar ?? () {},
      aoEscolherData: aoEscolherData ?? (_, __, ___) async => null,
      aoTrocarPessoa: aoTrocarPessoa ?? () {},
      aoRegistrarPagamento: aoRegistrarPagamento ?? () {},
      aoRemoverPagamento: aoRemoverPagamento ?? (_) {},
    ),
  );
}

void main() {
  group('`11d` — os dois campos da linha aberta', () {
    testWidgets('`1u` — os dois fecham 48, em qualquer fonte do sistema', (tester) async {
      // Eles são irmãos numa `Row`, com raio 12 e encostados: um deles em 42 (39 na fonte
      // "Pequeno" do Android) é alvo abaixo do mínimo **e** degrau visível na junção. E é a
      // caixa onde se corrige o valor de um pagamento.
      for (final escala in [0.85, 1.0, 1.3]) {
        tester.view.physicalSize = const Size(412, 880);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(escala)),
            child: tela(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Editar').first);
        await tester.pumpAndSettle();

        final dinheiro = tester.getRect(find.byType(CampoDeDinheiro).last).height;
        final data = tester.getRect(find.byType(CampoDeData).last).height;
        expect(dinheiro, greaterThanOrEqualTo(Medidas.alvoMinimo), reason: 'fonte $escala×');
        expect(data, greaterThanOrEqualTo(Medidas.alvoMinimo), reason: 'fonte $escala×');
        expect(dinheiro, closeTo(data, 0.5), reason: 'fonte $escala×');

        // E o que se lê dentro delas fica no mesmo prumo: as caixas iguais não bastam — com o
        // piso alinhado ao topo, o valor ficava 3dp acima da data na mesma linha.
        final naData = find.descendant(
          of: find.byType(CampoDeData).last,
          matching: find.byType(RichText),
        );
        final noDinheiro = find.descendant(
          of: find.byType(CampoDeDinheiro).last,
          matching: find.byWidgetPredicate(
            (w) => w is RichText && w.text.toPlainText().startsWith(r'R$'),
          ),
        );
        expect(
          tester.getRect(naData.first).center.dy,
          closeTo(tester.getRect(noDinheiro).center.dy, 1),
          reason: 'o texto das duas caixas, na fonte $escala×',
        );
      }
    });
  });

  group('11b — o erro do campo chega a quem não vê a tela', () {
    testWidgets('a mensagem entra no anúncio do campo de data', (tester) async {
      usarFrameDoDesign(tester);
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        tela(erroDoServidor: 'O prazo não pode ser antes do empréstimo', campoComErro: 'vence_em'),
      );

      // O texto vermelho é pintado **dentro** do nó do campo, que esconde a semântica dos
      // filhos: sem entrar no rótulo, ele não existe para o leitor de tela, e a pessoa toca em
      // Salvar sem saber o que está errado.
      expect(
        find.bySemanticsLabel(RegExp('^Vai pagar até: .*O prazo não pode ser antes do empréstimo')),
        findsOneWidget,
      );

      // E o "×" continua dentro do campo: com a mensagem dentro do `Stack` em que ele se
      // centra, o glifo escorregava para baixo da borda, por cima da primeira linha do erro.
      expect(
        tester.getRect(find.bySemanticsLabel('Tirar a data')).center.dy,
        closeTo(tester.getRect(find.text('15/08/2026')).center.dy, 2),
        reason: 'o "×" saiu da altura da data e desceu para cima da mensagem',
      );
      handle.dispose();
    });
  });

  group('RN-180 — o dado não é cortado num aparelho estreito', () {
    setUpAll(carregarFontes);

    testWidgets('a data com ano inteiro cabe no campo de 360dp', (tester) async {
      // O "×" que tira a data reserva a faixa dele à direita, e a reserva chegou a comer o ano:
      // "15/08/2026" saía "15/08/2…" num aparelho de 360dp com a fonte normal. Data cortada é
      // dado perdido; quem cede aqui é o corpo do texto. Em 320 — o piso que ainda se encontra
      // — é onde as duas datas gêmeas divergem se a reserva valer só para uma delas.
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(tela());
      await tester.pumpAndSettle();

      final paragrafo = tester.renderObject<RenderParagraph>(find.text('15/08/2026'));
      expect(paragrafo.didExceedMaxLines, isFalse);
      // A data não pode ir parar **debaixo do "×"**: comparar com a borda do campo é sempre
      // verdade — o texto mora dentro dele —, e sem reserva nenhuma o "2026" era pintado sob o
      // glifo sem que nada avisasse.
      final glifo = tester.getRect(find.bySemanticsLabel('Tirar a data'));
      expect(tester.getRect(find.text('15/08/2026')).right, lessThanOrEqualTo(glifo.left + 16));

      // E as duas datas gêmeas saem do mesmo tamanho **pintado**: com larguras úteis
      // diferentes, uma encolhia e a outra não, lado a lado. O `FittedBox` escala por
      // transformação e não mexe no `fontSize`, então quem denuncia isso é o retângulo na tela.
      expect(
        tester.getRect(find.text('15/08/2026')).height,
        closeTo(tester.getRect(find.text('02/06/2026')).height, 0.5),
        reason: 'as duas datas do par saíram com tamanhos diferentes',
      );
    });
  });

  group('11d — editar dívida', () {
    testWidgets('mostra os três campos com os valores atuais', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Editar dívida'), findsOneWidget);
      expect(find.text('Quanto emprestei?'), findsOneWidget);
      expect(find.text('Quando emprestei'), findsOneWidget);
      expect(find.text('Observação'), findsOneWidget);

      expect(find.textContaining(r'R$ 600', findRichText: true), findsOneWidget);
      expect(find.text('02/06/2026'), findsOneWidget);
      // A observação já vem preenchida. Comparo pelo controlador: a dica do campo usa o mesmo
      // texto e o `find.text` acharia os dois.
      expect(
        tester.widget<TextField>(find.byType(TextField).last).controller?.text,
        'Conserto do carro',
      );
      expect(find.text('Salvar alterações'), findsOneWidget);
      expect(find.text('Apagar esta dívida'), findsOneWidget);
    });

    testWidgets('RN-111 — a pessoa aparece com a saída para trocá-la', (tester) async {
      usarFrameDoDesign(tester);
      var trocou = false;
      await tester.pumpWidget(tela(aoTrocarPessoa: () => trocou = true));

      expect(find.text('Carlos Silva'), findsOneWidget);
      // O nome não se digita aqui: "Trocar" leva a dívida para outra pessoa que já existe.
      expect(find.text('Quem pegou emprestado?'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Trocar'));
      expect(trocou, isTrue);
    });

    testWidgets('`28a` — a data sai inteira, e a origem só quando é o Téo', (tester) async {
      // RN-115 protege reconhecer o que o Téo lançou. "à mão" em toda linha era o padrão
      // escrito, e empurrava a data para fora ("05/05…") — o dado que se vem conferir aqui.
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Pagamentos'), findsOneWidget);
      expect(find.textContaining('à mão'), findsNothing);
      expect(find.textContaining('/2026', findRichText: true), findsWidgets);
    });

    testWidgets('salvar manda os três valores', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaEdicao? salvos;
      await tester.pumpWidget(
        tela(
          aoSalvar: (d) => salvos = d,
          aoEscolherData: (_, __, ___) async => DateTime(2026, 6, 1),
        ),
      );

      await tester.enterText(find.byType(TextField).first, '70000');
      await tester.tap(find.bySemanticsLabel(RegExp('^Quando emprestei')).last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Conserto e revisão');
      await tester.tap(find.text('Salvar alterações'));

      expect(salvos?.valorCentavos, 70000);
      expect(salvos?.emprestadoEm, DateTime(2026, 6, 1));
      expect(salvos?.descricao, 'Conserto e revisão');
    });

    testWidgets('RN-110 — abaixo do que já foi pago é recusado', (tester) async {
      usarFrameDoDesign(tester);
      var salvou = false;
      await tester.pumpWidget(tela(aoSalvar: (_) => salvou = true));

      await tester.enterText(find.byType(TextField).first, '14999');
      await tester.tap(find.text('Salvar alterações'));
      await tester.pump();

      expect(find.text(r'Já recebeu R$ 150,00 desta dívida'), findsOneWidget);
      expect(salvou, isFalse);
    });

    testWidgets('igual ao já pago é aceito', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaEdicao? salvos;
      await tester.pumpWidget(tela(aoSalvar: (d) => salvos = d));

      await tester.enterText(find.byType(TextField).first, '15000');
      await tester.tap(find.text('Salvar alterações'));

      expect(salvos?.valorCentavos, 15000);
    });

    testWidgets('valor zero é recusado', (tester) async {
      usarFrameDoDesign(tester);
      var salvou = false;
      await tester.pumpWidget(tela(aoSalvar: (_) => salvou = true));

      await tester.enterText(find.byType(TextField).first, '0');
      await tester.tap(find.text('Salvar alterações'));
      await tester.pump();

      expect(find.text('Digite um valor maior que zero'), findsOneWidget);
      expect(salvou, isFalse);
    });

    testWidgets('observação apagada vai vazia, e é assim que ela some', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaEdicao? salvos;
      await tester.pumpWidget(tela(aoSalvar: (d) => salvos = d));

      await tester.enterText(find.byType(TextField).last, '   ');
      await tester.tap(find.text('Salvar alterações'));

      // Vazio, não nulo: o servidor entende ausente como "não mexi", e não haveria caminho no
      // app para apagar uma observação já gravada.
      expect(salvos?.descricao, '');
    });

    testWidgets('desistir do seletor mantém a data que já estava escolhida', (tester) async {
      usarFrameDoDesign(tester);
      DateTime? aDevolver = DateTime(2026, 7, 10);
      await tester.pumpWidget(tela(aoEscolherData: (_, __, ___) async => aDevolver));

      // Troca a data primeiro: senão "manteve" seria só o valor inicial, e o teste passaria
      // mesmo se desistir zerasse o campo.
      await tester.tap(find.bySemanticsLabel(RegExp('^Quando emprestei')).last);
      await tester.pumpAndSettle();
      expect(find.text('10/07/2026'), findsOneWidget);

      aDevolver = null;
      await tester.tap(find.bySemanticsLabel(RegExp('^Quando emprestei')).last);
      await tester.pumpAndSettle();
      expect(find.text('10/07/2026'), findsOneWidget);
      expect(find.text('02/06/2026'), findsNothing);
    });

    testWidgets('11d — o rótulo fica 8 acima do campo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      // `1g` cola o rótulo no campo com 6; a tela de editar respira 8. É o tipo de coisa que
      // ninguém vê sozinha e que, somada, muda o ritmo da tela inteira.
      final rotulo = tester.getRect(find.text('Quanto emprestei?'));
      final campo = tester.getRect(find.byType(MolduraDeCampo).first);
      expect(campo.top - rotulo.bottom, 8);
    });

    testWidgets('11b — o erro do servidor cai embaixo do campo que ele indicou', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        tela(erroDoServidor: 'A data não pode estar no futuro', campoComErro: 'emprestado_em'),
      );
      conferirErroSobOCampo(
        tester,
        rotulo: 'Quando emprestei',
        mensagem: 'A data não pode estar no futuro',
        outrosCampos: const ['Quanto emprestei?', 'Observação'],
      );
    });

    testWidgets('11b — o erro que não é de campo nenhum ainda aparece', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        tela(
          erroDoServidor: 'A data de pagamento não pode ser antes do empréstimo',
          campoComErro: 'vence_em',
        ),
      );

      // `11d` não desenha o vencimento, mas o servidor pode recusar por causa dele. Sem isto o
      // botão parava de girar e nada mudava na tela.
      expect(find.text('A data de pagamento não pode ser antes do empréstimo'), findsOneWidget);
    });

    testWidgets('11b — e a falta de internet também', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        tela(erroDoServidor: 'Você está sem internet. Suas anotações continuam salvas.'),
      );

      expect(find.text('Você está sem internet. Suas anotações continuam salvas.'), findsOneWidget);
    });

    testWidgets('11b — e o de observação, embaixo da observação', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        tela(
          erroDoServidor: 'A observação pode ter no máximo 120 caracteres',
          campoComErro: 'descricao',
        ),
      );
      conferirErroSobOCampo(
        tester,
        rotulo: 'Observação',
        mensagem: 'A observação pode ter no máximo 120 caracteres',
        outrosCampos: const ['Quanto emprestei?', 'Quando emprestei'],
      );
    });

    testWidgets('apagar e voltar avisam quem chamou', (tester) async {
      usarFrameDoDesign(tester);
      var apagou = false;
      var voltou = false;
      await tester.pumpWidget(tela(aoApagar: () => apagou = true, aoVoltar: () => voltou = true));

      await tester.tap(find.text('Apagar esta dívida'));
      await tester.tap(find.bySemanticsLabel('Voltar'));
      expect(apagou, isTrue);
      expect(voltou, isTrue);
    });

    testWidgets('o envio mostra spinner', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(enviando: true));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('4e — menu do "⋯"', () {
    Widget menu(List<ItemDeMenu> itens) => MaterialApp(
      theme: construirTema(),
      home: Scaffold(
        body: MenuDoDevedor(
          nome: 'Carlos Silva',
          inicial: 'C',
          resumo: r'deve R$ 450,00',
          status: StatusVisual.atrasada,
          itens: itens,
        ),
      ),
    );

    List<ItemDeMenu> itensPadrao({
      VoidCallback? aoEditar,
      VoidCallback? aoQuitar,
      VoidCallback? aoCompartilhar,
      VoidCallback? aoApagar,
    }) => [
      ItemDeMenu(
        titulo: 'Editar dívida',
        descricao: 'valor, datas e observação',
        icone: Icons.edit,
        aoTocar: aoEditar ?? () {},
      ),
      ItemDeMenu(
        titulo: 'Marcar como quitada',
        descricao: 'encerra com o que já foi pago',
        icone: Icons.check_circle,
        aoTocar: aoQuitar ?? () {},
      ),
      ItemDeMenu(
        titulo: 'Compartilhar histórico',
        descricao: 'PDF com os pagamentos (Pro)',
        icone: Icons.share,
        neutro: true,
        aoTocar: aoCompartilhar ?? () {},
      ),
      ItemDeMenu(
        titulo: 'Apagar dívida',
        descricao: 'pede confirmação · não tem volta',
        icone: Icons.delete,
        destrutivo: true,
        aoTocar: aoApagar ?? () {},
      ),
    ];

    testWidgets('traz a pessoa no topo e os quatro itens do desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(menu(itensPadrao()));

      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text(r'deve R$ 450,00'), findsOneWidget);

      expect(find.text('Editar dívida'), findsOneWidget);
      expect(find.text('valor, datas e observação'), findsOneWidget);
      expect(find.text('Marcar como quitada'), findsOneWidget);
      expect(find.text('encerra com o que já foi pago'), findsOneWidget);
      expect(find.text('Compartilhar histórico'), findsOneWidget);
      expect(find.text('PDF com os pagamentos (Pro)'), findsOneWidget);
      expect(find.text('Apagar dívida'), findsOneWidget);
      expect(find.text('pede confirmação · não tem volta'), findsOneWidget);
    });

    testWidgets('só o destrutivo fica vermelho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(menu(itensPadrao()));

      expect(tester.widget<Text>(find.text('Apagar dívida')).style?.color, paletaClara.erro);
      expect(corDoTexto(tester, find.text('Editar dívida')), paletaClara.texto);
    });

    testWidgets('cada item chama quem deve', (tester) async {
      usarFrameDoDesign(tester);
      var editou = false;
      var quitou = false;
      var compartilhou = false;
      var apagou = false;

      await tester.pumpWidget(
        menu(
          itensPadrao(
            aoEditar: () => editou = true,
            aoQuitar: () => quitou = true,
            aoCompartilhar: () => compartilhou = true,
            aoApagar: () => apagou = true,
          ),
        ),
      );

      await tester.tap(find.text('Editar dívida'));
      await tester.tap(find.text('Marcar como quitada'));
      await tester.tap(find.text('Compartilhar histórico'));
      await tester.tap(find.text('Apagar dívida'));

      expect([editou, quitou, compartilhou, apagou], everyElement(isTrue));
    });

    testWidgets('cada item é anunciado com título e descrição', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(menu(itensPadrao()));

      expect(find.bySemanticsLabel('Editar dívida. valor, datas e observação'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Apagar dívida. pede confirmação · não tem volta'),
        findsOneWidget,
      );
    });
  });

  group('4c — confirmação destrutiva', () {
    testWidgets('nomeia a perda e o botão leva o verbo', (tester) async {
      usarFrameDoDesign(tester);
      var confirmou = false;
      var cancelou = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: ConfirmacaoDestrutiva(
              titulo: 'Tem certeza?',
              mensagem:
                  'Isso apaga a dívida de R\$ 380 da Ana e o histórico dela. '
                  'Não dá pra desfazer.',
              rotuloDaAcao: 'Apagar dívida',
              aoConfirmar: () => confirmou = true,
              aoCancelar: () => cancelou = true,
            ),
          ),
        ),
      );

      expect(find.text('Tem certeza?'), findsOneWidget);
      expect(
        find.text(r'Isso apaga a dívida de R$ 380 da Ana e o histórico dela. Não dá pra desfazer.'),
        findsOneWidget,
      );
      // Nunca "OK": o botão carrega o verbo da ação.
      expect(find.text('Apagar dívida'), findsOneWidget);
      expect(find.text('Cancelar'), findsOneWidget);

      await tester.tap(find.text('Apagar dívida'));
      await tester.tap(find.text('Cancelar'));
      expect(confirmou, isTrue);
      expect(cancelou, isTrue);
    });

    testWidgets('o envio mostra spinner no botão vermelho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: ConfirmacaoDestrutiva(
              titulo: 'Tem certeza?',
              mensagem: 'Não dá pra desfazer.',
              rotuloDaAcao: 'Excluir minha conta',
              enviando: true,
              aoConfirmar: () {},
              aoCancelar: () {},
            ),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('`11d` — os pagamentos se editam na própria linha', () {
    testWidgets('a linha aberta é salva junto, pelo botão do rodapé', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaEdicao? salvo;
      await tester.pumpWidget(tela(aoSalvar: (dados) => salvo = dados));

      // Fechada, a linha conta o essencial: quanto e quando, com a data inteira (`28a`).
      expect(find.textContaining(r'R$ 100,00 · 10/07/2026'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Editar').first);
      await tester.pumpAndSettle();

      // Aberta: valor, data e "Remover" na mesma linha. `11d` não tem botão de confirmar
      // dentro dela — quem confirma é "Salvar alterações", e é um ponto só.
      expect(find.bySemanticsLabel('Remover'), findsOneWidget);
      // Uma linha por vez: a outra continua fechada.
      expect(find.bySemanticsLabel('Editar'), findsOneWidget);

      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      expect(salvo?.pagamento, isNotNull);
      expect(salvo!.pagamento!.valorCentavos, 10000);
    });

    testWidgets('sem linha aberta, salvar não manda pagamento nenhum', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaEdicao? salvo;
      await tester.pumpWidget(tela(aoSalvar: (dados) => salvo = dados));

      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      expect(salvo?.pagamento, isNull);
    });

    testWidgets('"Remover" avisa quem cuida do resto', (tester) async {
      usarFrameDoDesign(tester);
      PagamentoLido? removido;
      await tester.pumpWidget(tela(aoRemoverPagamento: (p) => removido = p));

      await tester.tap(find.bySemanticsLabel('Editar').first);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Remover'));
      await tester.pumpAndSettle();

      expect(removido?.valorFormatado, r'R$ 100,00');
    });

    testWidgets('"+ Registrar" abre o caminho de sempre', (tester) async {
      usarFrameDoDesign(tester);
      var pediu = false;
      await tester.pumpWidget(tela(aoRegistrarPagamento: () => pediu = true));

      await tester.tap(find.bySemanticsLabel('+ Registrar'));
      expect(pediu, isTrue);
    });

    testWidgets('o valor emprestado vem acompanhado do que já entrou', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      // `11d` — o campo é o emprestado; o saldo é derivado e aparece como apoio.
      expect(find.textContaining('já recebeu R\$ 150,00'), findsOneWidget);
      expect(find.textContaining('faltam'), findsOneWidget);
    });
  });

  group('`11d` — as duas datas', () {
    testWidgets('o prazo se escolhe ao lado do empréstimo', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaEdicao? salvo;
      await tester.pumpWidget(
        tela(
          aoSalvar: (dados) => salvo = dados,
          aoEscolherData: (_, __, ___) async => DateTime(2026, 9, 30),
        ),
      );

      expect(find.text('Vai pagar até'), findsOneWidget);
      await tester.tap(find.text('15/08/2026'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Salvar alterações'));
      expect(salvo?.venceEm, DateTime(2026, 9, 30));
      expect(salvo?.limparVencimento, isFalse);
    });

    testWidgets('desistir do calendário não mexe na data', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaEdicao? salvo;
      await tester.pumpWidget(
        tela(aoSalvar: (dados) => salvo = dados, aoEscolherData: (_, __, ___) async => null),
      );

      await tester.tap(find.text('15/08/2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('02/06/2026'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Salvar alterações'));
      expect(salvo?.venceEm, DateTime(2026, 8, 15));
      expect(salvo?.emprestadoEm, DateTime(2026, 6, 2));
    });

    testWidgets('a data do pagamento se escolhe dentro da linha aberta', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaEdicao? salvo;
      await tester.pumpWidget(
        tela(
          aoSalvar: (dados) => salvo = dados,
          aoEscolherData: (_, __, ___) async => DateTime(2026, 7, 20),
        ),
      );

      await tester.tap(find.bySemanticsLabel('Editar').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('10/07'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      expect(salvo?.pagamento?.pagoEm, DateTime(2026, 7, 20));
    });
  });

  group('`11d` no aparelho de verdade', () {
    /// A tela do A25 com a fonte grande do sistema — o tamanho em que o defeito apareceu.
    Future<void> montarComoNoAparelho(WidgetTester tester, {double escala = 1.0}) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: const Size(411, 891),
            viewPadding: const EdgeInsets.only(top: 32, bottom: 48),
            textScaler: TextScaler.linear(escala),
          ),
          child: tela(),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// O que a pessoa consegue tocar: dentro da tela e não coberto pelo rodapé.
    void exigirAlcancavel(WidgetTester tester, String rotulo) {
      final alvo = find.bySemanticsLabel(rotulo);
      expect(alvo, findsOneWidget, reason: '"$rotulo" não existe');

      final caixa = tester.getRect(alvo);
      final rodape = tester.getRect(find.text('Salvar alterações'));
      expect(
        caixa.bottom,
        lessThanOrEqualTo(rodape.top),
        reason: '"$rotulo" ficou atrás do rodapé — existe na árvore e ninguém alcança',
      );
    }

    for (final escala in [1.0, 1.3]) {
      testWidgets('a linha aberta cabe na tela, com fonte $escala', (tester) async {
        await montarComoNoAparelho(tester, escala: escala);

        await tester.tap(find.bySemanticsLabel('Editar').first);
        await tester.pumpAndSettle();

        // Foi exatamente isto que faltou no aparelho: a linha abriu e os dois botões dela
        // nasceram debaixo de "Salvar alterações".
        exigirAlcancavel(tester, 'Remover');
        expect(tester.takeException(), isNull);
      });
    }
  });
}
