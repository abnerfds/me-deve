import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/exportacao.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/ajustes/sheet_escolher_pessoas.dart';
import 'package:medeve/telas/ajustes/sheet_exportar.dart';

import 'resumo_test.dart' show usarFrameDoDesign;

Widget montar(Widget filho) => MaterialApp(
  theme: construirTema(),
  home: Scaffold(body: SingleChildScrollView(child: filho)),
);

Widget folha({
  DateTime? hoje,
  RecorteDaExportacao recorte = const RecorteDaExportacao(),
  ({int dividas, int pagamentos, int pessoas, String titulo})? previa,
  bool pro = true,
  ValueChanged<RecorteDaExportacao>? aoMudar,
  VoidCallback? aoGerar,
  VoidCallback? aoEscolherPessoas,
  VoidCallback? aoEscolherDatas,
}) => montar(
  SheetDeExportar(
    hoje: hoje ?? DateTime(2026, 9, 4),
    recorte: recorte,
    previa: previa,
    pro: pro,
    aoMudar: aoMudar ?? (_) {},
    aoGerar: aoGerar ?? () {},
    aoEscolherPessoas: aoEscolherPessoas ?? () {},
    aoEscolherDatas: aoEscolherDatas ?? () {},
  ),
);

void main() {
  group('RN-061 — o chip "Este ano" não sai do relógio do aparelho', () {
    testWidgets('o ano escrito é o do `hoje` injetado', (tester) async {
      // O servidor recorta pelo dia civil de São Paulo: às 22h de 31/12, quem estivesse em
      // Lisboa lia "2027" num chip que baixa o arquivo de 2026. Um ano diferente do da máquina
      // é o que separa as duas implementações — com `DateTime.now()`, este teste fica vermelho.
      await tester.pumpWidget(folha(hoje: DateTime(2031, 6, 15)));

      expect(find.text('2031'), findsOneWidget);
    });
  });

  group('25b — a folha de exportação', () {
    testWidgets('sem prévia, a frase fala do recorte sem prometer número', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(folha());

      expect(
        find.textContaining('o histórico do recorte escolhido', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('a frase concorda no singular', (tester) async {
      // "1 dívidas e 1 pagamentos" é o tipo de erro que só aparece na conta de uma pessoa só.
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        folha(previa: (dividas: 1, pagamentos: 1, pessoas: 1, titulo: 'Tudo')),
      );

      expect(
        find.textContaining('1 planilha com 1 dívida e 1 pagamento —', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('RN-176 — "Escolher datas" sem as duas datas não gera nada', (tester) async {
      // O servidor recusaria, e um erro depois do toque seria pior do que o botão parado.
      usarFrameDoDesign(tester);
      var gerou = false;
      await tester.pumpWidget(
        folha(
          recorte: const RecorteDaExportacao(periodo: 'datas'),
          aoGerar: () => gerou = true,
        ),
      );

      await tester.tap(find.text('Gerar planilha'));
      await tester.pumpAndSettle();
      expect(gerou, isFalse);
    });

    testWidgets('com as datas escolhidas, o chip mostra o intervalo e o botão volta', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      var gerou = false;
      await tester.pumpWidget(
        folha(
          recorte: RecorteDaExportacao(
            periodo: 'datas',
            de: DateTime(2026, 8, 1),
            ate: DateTime(2026, 8, 27),
          ),
          aoGerar: () => gerou = true,
        ),
      );

      expect(find.text('01/08 a 27/08'), findsOneWidget);
      await tester.tap(find.text('Gerar planilha'));
      await tester.pumpAndSettle();
      expect(gerou, isTrue);
    });

    testWidgets('o chip de período leva o recorte inteiro, e limpa as datas', (tester) async {
      // Trocar de "Escolher datas" para "Tudo" com as datas guardadas mandaria um recorte que
      // diz uma coisa e filtra outra.
      usarFrameDoDesign(tester);
      RecorteDaExportacao? mudou;
      await tester.pumpWidget(
        folha(
          recorte: RecorteDaExportacao(
            periodo: 'datas',
            de: DateTime(2026, 8, 1),
            ate: DateTime(2026, 8, 27),
          ),
          aoMudar: (novo) => mudou = novo,
        ),
      );

      await tester.tap(find.text('Tudo'));
      await tester.pumpAndSettle();
      expect(mudou?.periodo, 'tudo');
      expect(mudou?.de, isNull);
      expect(mudou?.ate, isNull);
    });

    testWidgets('"Todo mundo" desfaz a escolha de pessoas', (tester) async {
      usarFrameDoDesign(tester);
      RecorteDaExportacao? mudou;
      await tester.pumpWidget(
        folha(
          recorte: const RecorteDaExportacao(pessoas: ['dev-1', 'dev-2']),
          aoMudar: (novo) => mudou = novo,
        ),
      );

      expect(find.text('2 pessoas'), findsOneWidget);
      await tester.tap(find.text('Todo mundo'));
      await tester.pumpAndSettle();
      expect(mudou?.pessoas, isEmpty);
    });

    testWidgets('tocar em "Escolher pessoas" e no chip de datas chama quem abre a lista', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      var pessoas = false;
      var datas = false;
      await tester.pumpWidget(
        folha(aoEscolherPessoas: () => pessoas = true, aoEscolherDatas: () => datas = true),
      );

      await tester.tap(find.text('Escolher pessoas'));
      await tester.tap(find.text('Escolher datas'));
      await tester.pumpAndSettle();
      expect(pessoas, isTrue);
      expect(datas, isTrue);
    });

    testWidgets('escolher o que já está escolhido não muda nada', (tester) async {
      // O chip do formato e o do ano continuam tocáveis quando já são a escolha: o desenho não
      // desabilita nenhum dos dois, e o recorte que sai é igual ao que entrou.
      usarFrameDoDesign(tester);
      final mudancas = <RecorteDaExportacao>[];
      await tester.pumpWidget(folha(aoMudar: mudancas.add));

      await tester.tap(find.text('CSV'));
      await tester.pumpAndSettle();
      expect(mudancas.single.formato, 'csv');

      await tester.tap(find.text('${DateTime.now().year}'));
      await tester.pumpAndSettle();
      expect(mudancas.last.periodo, 'ano');
    });

    testWidgets('RN-145 — sem Pro o botão vira "Assinar pra exportar"', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(folha(pro: false));

      expect(find.text('Assinar pra exportar'), findsOneWidget);
      expect(find.text('Gerar planilha'), findsNothing);
    });

    testWidgets('dois recortes iguais são o mesmo recorte', (tester) async {
      // É por essa igualdade que a folha sabe quando **não** precisa pedir a prévia de novo.
      const um = RecorteDaExportacao(pessoas: ['dev-1']);
      const outro = RecorteDaExportacao(pessoas: ['dev-1']);
      expect(um, outro);
      expect(um.hashCode, outro.hashCode);
      expect(um, isNot(const RecorteDaExportacao(pessoas: ['dev-2'])));
      expect(um, isNot(const RecorteDaExportacao(formato: 'pdf', pessoas: ['dev-1'])));
      expect(um, isNot(const RecorteDaExportacao(periodo: 'mes', pessoas: ['dev-1'])));
      expect(um, isNot(RecorteDaExportacao(de: DateTime(2026), pessoas: const ['dev-1'])));
      expect(um, isNot(RecorteDaExportacao(ate: DateTime(2026), pessoas: const ['dev-1'])));
    });
  });

  group('25b — a lista de pessoas', () {
    testWidgets('marca, desmarca e devolve os escolhidos', (tester) async {
      usarFrameDoDesign(tester);
      List<String>? devolvido;
      await tester.pumpWidget(
        montar(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                devolvido = await showDialog<List<String>>(
                  context: context,
                  builder: (_) => Dialog(
                    child: SheetDeEscolherPessoas(
                      pessoas: const [
                        (id: 'dev-1', nome: 'Carlos Silva'),
                        (id: 'dev-2', nome: 'Bianca Ramos'),
                      ],
                      escolhidos: const ['dev-2'],
                    ),
                  ),
                );
              },
              child: const Text('abrir'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      // O que já estava escolhido chega marcado: a folha não recomeça do zero a cada abertura.
      expect(find.text('Usar 1 escolhida'), findsOneWidget);

      await tester.tap(find.text('Carlos Silva'));
      await tester.pumpAndSettle();
      expect(find.text('Usar 2 escolhidas'), findsOneWidget);

      await tester.tap(find.text('Bianca Ramos'));
      await tester.tap(find.text('Carlos Silva'));
      await tester.pumpAndSettle();
      // Ninguém marcado é "todo mundo", e não "ninguém": um arquivo vazio não é o que a pessoa
      // quis dizer ao desmarcar o último nome.
      expect(find.text('Todo mundo'), findsOneWidget);

      await tester.tap(find.text('Todo mundo'));
      await tester.pumpAndSettle();
      expect(devolvido, isEmpty);
    });

    testWidgets('o quadradinho é desenho, e quem toca nele acerta a linha', (tester) async {
      // O `Checkbox` do Material traz um `Focus` próprio: a linha custava duas paradas de
      // teclado, e a segunda vinha sem rótulo, porque o nó de cima apaga a semântica dos
      // filhos. Agora a marca é pintada, e o alvo é a linha inteira.
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        montar(
          const SheetDeEscolherPessoas(
            pessoas: [(id: 'dev-1', nome: 'Carlos Silva')],
            escolhidos: [],
          ),
        ),
      );

      expect(find.byType(Checkbox), findsNothing);
      await tester.tapAt(tester.getCenter(find.text('Carlos Silva')).translate(120, 0));
      await tester.pumpAndSettle();
      expect(find.text('Usar 1 escolhida'), findsOneWidget);
    });

    testWidgets('sem ninguém anotado, a lista diz isso', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(montar(const SheetDeEscolherPessoas(pessoas: [], escolhidos: [])));

      expect(find.text('Você ainda não anotou nenhuma dívida.'), findsOneWidget);
    });
  });

  group('25a — a linha de Ajustes', () {
    testWidgets('o selo PRO some para quem assina', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(montar(LinhaDeExportar(pro: true, aoTocar: () {})));
      expect(find.text('PRO'), findsNothing);

      await tester.pumpWidget(montar(LinhaDeExportar(pro: false, aoTocar: () {})));
      expect(find.text('PRO'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Exportar dados. Planilha CSV ou relatório PDF. Recurso do Pro'),
        findsOneWidget,
      );
    });
  });
}
