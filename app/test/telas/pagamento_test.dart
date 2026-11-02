import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/sheet.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/pagamento/sheet_pagamento.dart';
import 'package:medeve_api/api.dart';

import 'detalhe_test.dart' show carlosComDuasDividas, carlosComUmaDivida, divida, hoje;

void usarFrameDoDesign(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Widget sheet(
  DetalheDoDevedor devedor, {
  String? dividaPreSelecionada,
  String? erroDoServidor,
  bool enviando = false,
  ValueChanged<DadosDoPagamento>? aoConfirmar,
  Future<DateTime?> Function(DateTime, DateTime, DateTime)? aoEscolherData,
}) {
  return MaterialApp(
    theme: construirTema(),
    home: Scaffold(
      body: SheetDePagamento(
        devedor: devedor,
        hoje: hoje,
        dividaPreSelecionada: dividaPreSelecionada,
        erroDoServidor: erroDoServidor,
        enviando: enviando,
        aoConfirmar: aoConfirmar ?? (_) {},
        aoEscolherData: aoEscolherData ?? (_, __, ___) async => null,
      ),
    ),
  );
}

void main() {
  group('1i — pagamento com uma dívida', () {
    testWidgets('o título usa o primeiro nome', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(sheet(carlosComUmaDivida));

      expect(find.text('Carlos pagou quanto?'), findsOneWidget);
      expect(find.text('Confirmar pagamento'), findsOneWidget);
      expect(find.byType(AlcaDoSheet), findsOneWidget);
    });

    testWidgets('os atalhos são os dois casos reais', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(sheet(carlosComUmaDivida));

      expect(find.text(r'Pagou tudo · R$ 450'), findsOneWidget);
      expect(find.text(r'Metade · R$ 225'), findsOneWidget);
      // Com uma dívida, a linha "Abater de" não aparece.
      expect(find.text('Abater de:'), findsNothing);
    });

    testWidgets('"Pagou tudo" preenche o saldo inteiro', (tester) async {
      usarFrameDoDesign(tester);
      DadosDoPagamento? confirmado;
      await tester.pumpWidget(sheet(carlosComUmaDivida, aoConfirmar: (d) => confirmado = d));

      await tester.tap(find.text(r'Pagou tudo · R$ 450'));
      await tester.pump();
      expect(find.textContaining(r'R$ 450', findRichText: true), findsWidgets);

      await tester.tap(find.text('Confirmar pagamento'));
      expect(confirmado?.valorCentavos, 45000);
      expect(confirmado?.pagoEm, hoje);
      expect(confirmado?.dividaId, isNull);
    });

    testWidgets('"Metade" preenche a metade do saldo', (tester) async {
      usarFrameDoDesign(tester);
      DadosDoPagamento? confirmado;
      await tester.pumpWidget(sheet(carlosComUmaDivida, aoConfirmar: (d) => confirmado = d));

      await tester.tap(find.text(r'Metade · R$ 225'));
      await tester.tap(find.text('Confirmar pagamento'));
      expect(confirmado?.valorCentavos, 22500);
    });

    testWidgets('a data começa em hoje e o seletor troca', (tester) async {
      usarFrameDoDesign(tester);
      DadosDoPagamento? confirmado;
      await tester.pumpWidget(
        sheet(
          carlosComUmaDivida,
          aoConfirmar: (d) => confirmado = d,
          aoEscolherData: (_, __, ___) async => DateTime(2026, 7, 10),
        ),
      );

      expect(find.text('Hoje, 27/08'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel(RegExp('^Quando')));
      await tester.pumpAndSettle();
      expect(find.text('10/07/2026'), findsOneWidget);

      await tester.tap(find.text(r'Pagou tudo · R$ 450'));
      await tester.tap(find.text('Confirmar pagamento'));
      expect(confirmado?.pagoEm, DateTime(2026, 7, 10));
    });

    testWidgets('desistir do seletor mantém a data que já estava escolhida', (tester) async {
      usarFrameDoDesign(tester);
      DateTime? aDevolver = DateTime(2026, 8, 20);
      await tester.pumpWidget(
        sheet(carlosComUmaDivida, aoEscolherData: (_, __, ___) async => aDevolver),
      );

      // Escolhe outra data antes: sem isso, "manteve" é só o "Hoje" do estado inicial.
      await tester.tap(find.bySemanticsLabel(RegExp('^Quando')));
      await tester.pumpAndSettle();
      expect(find.text('20/08/2026'), findsOneWidget);

      aDevolver = null;
      await tester.tap(find.bySemanticsLabel(RegExp('^Quando')));
      await tester.pumpAndSettle();
      expect(find.text('20/08/2026'), findsOneWidget);
      expect(find.text('Hoje, 27/08'), findsNothing);
    });

    testWidgets('valor digitado aparece formatado', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(sheet(carlosComUmaDivida));

      await tester.enterText(find.byType(TextField), '10000');
      await tester.pump();

      expect(find.textContaining(r'R$ 100', findRichText: true), findsWidgets);
    });
  });

  group('12d — erro de valor', () {
    testWidgets('pagamento maior que o aberto traz a mensagem do desenho', (tester) async {
      usarFrameDoDesign(tester);
      var confirmou = false;
      await tester.pumpWidget(sheet(carlosComUmaDivida, aoConfirmar: (_) => confirmou = true));

      await tester.enterText(find.byType(TextField), '50000');
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pump();

      // Forma curta, como os chips do mesmo sheet (`12d`).
      expect(find.text(r'Maior que os R$ 450 em aberto — confere o valor?'), findsOneWidget);
      expect(confirmou, isFalse);
    });

    testWidgets('o erro some assim que o valor volta a caber', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(sheet(carlosComUmaDivida));

      await tester.enterText(find.byType(TextField), '50000');
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pump();
      expect(find.textContaining('Maior que os'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '10000');
      await tester.pump();
      expect(find.textContaining('Maior que os'), findsNothing);
    });

    testWidgets('valor zero é recusado', (tester) async {
      usarFrameDoDesign(tester);
      var confirmou = false;
      await tester.pumpWidget(sheet(carlosComUmaDivida, aoConfirmar: (_) => confirmou = true));

      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pump();

      expect(find.text('Digite um valor maior que zero'), findsOneWidget);
      expect(confirmou, isFalse);
    });

    testWidgets('erro do servidor aparece embaixo do valor', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        sheet(
          carlosComUmaDivida,
          erroDoServidor: 'O pagamento não pode ser anterior ao empréstimo',
        ),
      );

      expect(find.text('O pagamento não pode ser anterior ao empréstimo'), findsOneWidget);
    });

    testWidgets('o envio mostra spinner no botão', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(sheet(carlosComUmaDivida, enviando: true));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('7c — de qual dívida abater', () {
    testWidgets('a linha aparece com duas dívidas, e o padrão vem escolhido', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(sheet(carlosComDuasDividas));

      expect(find.text('Abater de:'), findsOneWidget);
      expect(find.text('Mais antiga primeiro'), findsOneWidget);
      expect(find.text(r'Conserto do carro · R$ 450'), findsOneWidget);
      expect(find.text(r'Lanche · R$ 30'), findsOneWidget);
      // Com duas dívidas, os atalhos de valor dão lugar à escolha.
      expect(find.textContaining('Pagou tudo'), findsNothing);
    });

    testWidgets('dívidas que começam igual têm chips diferentes', (tester) async {
      // Prints de 29/10: "Kit Moto" virava "Kit", e duas dívidas sem observação viravam duas
      // "Dívida" iguais — não dava para saber de qual se estava abatendo.
      usarFrameDoDesign(tester);
      final tom = carlosComDuasDividas
        ..dividas = [
          divida(
            id: 'k1',
            descricao: 'Kit Moto',
            centavos: 34562,
            emprestadoEm: DateTime(2026, 8, 20),
          ),
          divida(
            id: 'k2',
            descricao: 'Kit Bike',
            centavos: 34562,
            emprestadoEm: DateTime(2026, 8, 21),
          ),
          divida(id: 's1', descricao: '', centavos: 5000, emprestadoEm: DateTime(2026, 8, 22)),
          divida(id: 's2', descricao: '', centavos: 5000, emprestadoEm: DateTime(2026, 8, 23)),
        ];
      await tester.pumpWidget(sheet(tom));

      expect(find.text(r'Kit Moto · R$ 345,62'), findsOneWidget);
      expect(find.text(r'Kit Bike · R$ 345,62'), findsOneWidget);
      expect(find.text(r'Dívida de 22/08 · R$ 50'), findsOneWidget);
      expect(find.text(r'Dívida de 23/08 · R$ 50'), findsOneWidget);
    });

    testWidgets('o padrão manda dividaId nulo — rateio mais antiga primeiro', (tester) async {
      usarFrameDoDesign(tester);
      DadosDoPagamento? confirmado;
      await tester.pumpWidget(sheet(carlosComDuasDividas, aoConfirmar: (d) => confirmado = d));

      await tester.enterText(find.byType(TextField), '10000');
      await tester.tap(find.text('Confirmar pagamento'));

      expect(confirmado?.dividaId, isNull);
      expect(confirmado?.valorCentavos, 10000);
    });

    testWidgets('escolher uma dívida manda o id dela', (tester) async {
      usarFrameDoDesign(tester);
      DadosDoPagamento? confirmado;
      await tester.pumpWidget(sheet(carlosComDuasDividas, aoConfirmar: (d) => confirmado = d));

      await tester.tap(find.text(r'Lanche · R$ 30'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), '3000');
      await tester.tap(find.text('Confirmar pagamento'));

      expect(confirmado?.dividaId, 'd2');
      expect(confirmado?.valorCentavos, 3000);
    });

    testWidgets('com dívida escolhida, o teto é o saldo dela', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(sheet(carlosComDuasDividas));

      await tester.tap(find.text(r'Lanche · R$ 30'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), '3100');
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pump();

      // RN-030 — contra o saldo daquela dívida, não do devedor.
      expect(find.text(r'Maior que os R$ 30 em aberto — confere o valor?'), findsOneWidget);
    });

    testWidgets('voltar para o padrão devolve o teto do devedor', (tester) async {
      usarFrameDoDesign(tester);
      DadosDoPagamento? confirmado;
      await tester.pumpWidget(sheet(carlosComDuasDividas, aoConfirmar: (d) => confirmado = d));

      await tester.tap(find.text(r'Lanche · R$ 30'));
      await tester.pump();
      await tester.tap(find.text('Mais antiga primeiro'));
      await tester.pump();

      await tester.enterText(find.byType(TextField), '46000');
      await tester.tap(find.text('Confirmar pagamento'));
      expect(confirmado?.valorCentavos, 46000);
    });

    testWidgets('dívida pré-selecionada que já foi quitada não estoura', (tester) async {
      usarFrameDoDesign(tester);
      DadosDoPagamento? confirmado;
      await tester.pumpWidget(
        sheet(
          carlosComDuasDividas,
          // O Téo escolheu uma dívida que foi quitada nesse meio-tempo.
          dividaPreSelecionada: 'nao-existe-mais',
          aoConfirmar: (d) => confirmado = d,
        ),
      );

      await tester.enterText(find.byType(TextField), '46000');
      await tester.tap(find.text('Confirmar pagamento'));

      // O teto volta a ser o total do devedor.
      expect(confirmado?.valorCentavos, 46000);
    });

    testWidgets('pelo Téo a dívida já chega escolhida', (tester) async {
      usarFrameDoDesign(tester);
      DadosDoPagamento? confirmado;
      await tester.pumpWidget(
        sheet(carlosComDuasDividas, dividaPreSelecionada: 'd1', aoConfirmar: (d) => confirmado = d),
      );

      await tester.enterText(find.byType(TextField), '10000');
      await tester.tap(find.text('Confirmar pagamento'));
      expect(confirmado?.dividaId, 'd1');
    });
  });

  group('1t — estado ATRASADO', () {
    testWidgets('a faixa diz há quanto tempo e quanto falta', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(sheet(carlosComUmaDivida));

      expect(find.text(r'12 dias de atraso · faltam R$ 450'), findsOneWidget);

      // Container vermelho do desenho, não um texto solto.
      final faixa =
          tester
                  .widget<Container>(
                    find
                        .ancestor(
                          of: find.text(r'12 dias de atraso · faltam R$ 450'),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(faixa.color, paletaClara.containerVermelho);
    });

    testWidgets('um dia de atraso fala no singular', (tester) async {
      usarFrameDoDesign(tester);
      final carlos = carlosComUmaDivida..diasDeAtraso = 1;
      await tester.pumpWidget(sheet(carlos));

      expect(find.text(r'1 dia de atraso · faltam R$ 450'), findsOneWidget);
    });

    testWidgets('quem está em dia não vê faixa nenhuma', (tester) async {
      usarFrameDoDesign(tester);
      final carlos = carlosComUmaDivida
        ..status = 'em_dia'
        ..diasDeAtraso = 0;
      await tester.pumpWidget(sheet(carlos));

      expect(find.textContaining('de atraso'), findsNothing);
    });
  });

  group('1t — dívida quitada', () {
    testWidgets('a celebração traz os dois valores e o convite', (tester) async {
      usarFrameDoDesign(tester);
      var agradeceu = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: SheetDeQuitacao(
              nome: 'Carlos Silva',
              valorQuitadoFormatado: r'R$ 450',
              totalRecebidoFormatado: r'R$ 600',
              aoAgradecer: () => agradeceu = true,
            ),
          ),
        ),
      );

      expect(find.text('Dívida quitada!'), findsOneWidget);
      expect(
        find.text(
          r'Carlos quitou os R$ 450 que faltavam — R$ 600 recebidos no total. '
          'Que tal avisar que está tudo certo?',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Agradecer no WhatsApp'));
      expect(agradeceu, isTrue);
    });
  });

  group('sheet — moldura', () {
    testWidgets('abre com fundo transparente e o véu do desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => abrirSheet<void>(
                    context,
                    (_) => const SheetMeDeve(children: [Text('conteúdo')]),
                  ),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      expect(find.text('conteúdo'), findsOneWidget);
      expect(find.byType(AlcaDoSheet), findsOneWidget);

      // A alça não é anunciada — é decoração de arraste.
      expect(
        find.descendant(of: find.byType(AlcaDoSheet), matching: find.byType(ExcludeSemantics)),
        findsOneWidget,
      );
    });
  });
}
