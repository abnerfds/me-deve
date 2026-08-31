import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/menus.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/dividas/tela_editar_divida.dart';
import 'package:medeve_api/api.dart';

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
    ),
  );
}

void main() {
  group('11d — editar dívida', () {
    testWidgets('mostra os três campos com os valores atuais', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Editar dívida'), findsOneWidget);
      expect(find.text('Quanto?'), findsOneWidget);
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

    testWidgets('RN-111 — a pessoa aparece fixa, com o aviso', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text('a pessoa não muda'), findsOneWidget);
      // Não há campo de nome para editar.
      expect(find.text('Quem pegou emprestado?'), findsNothing);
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

    /// `11b` — a mensagem tem de estar **embaixo do campo que o servidor apontou**, e não
    /// solta na tela: é o rótulo logo acima dela que diz qual campo é.
    void conferirCampoDoErro(WidgetTester tester, String rotulo, String mensagem) {
      final erro = find.text(mensagem);
      expect(erro, findsOneWidget);

      final alturaDoErro = tester.getTopLeft(erro).dy;
      final alturaDoRotulo = tester.getTopLeft(find.text(rotulo)).dy;
      expect(
        alturaDoErro,
        greaterThan(alturaDoRotulo),
        reason: 'a mensagem tem de vir abaixo do rótulo "$rotulo"',
      );

      // E nenhum outro campo pode começar no meio do caminho: se começasse, a mensagem estaria
      // embaixo do campo errado.
      for (final outro in ['Quanto?', 'Quando emprestei', 'Observação']) {
        if (outro == rotulo) continue;
        final dele = tester.getTopLeft(find.text(outro)).dy;
        expect(
          dele > alturaDoRotulo && dele < alturaDoErro,
          isFalse,
          reason: 'o campo "$outro" está entre o rótulo e a mensagem',
        );
      }
    }

    testWidgets('11b — o erro do servidor cai embaixo do campo que ele indicou', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        tela(erroDoServidor: 'A data não pode estar no futuro', campoComErro: 'emprestado_em'),
      );
      conferirCampoDoErro(tester, 'Quando emprestei', 'A data não pode estar no futuro');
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
      conferirCampoDoErro(tester, 'Observação', 'A observação pode ter no máximo 120 caracteres');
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

      expect(tester.widget<Text>(find.text('Apagar dívida')).style?.color, Cores.erro);
      expect(tester.widget<Text>(find.text('Editar dívida')).style?.color, Cores.texto);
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
}
