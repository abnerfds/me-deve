import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/teo.dart';
import 'package:medeve/design/tema.dart';

import '../flutter_test_config.dart';

Future<void> montar(
  WidgetTester tester,
  String texto, {
  bool chegando = true,
  VoidCallback? aoTerminar,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: construirTema(),
      home: Scaffold(
        body: BalaoDoTeo(texto: texto, chegando: chegando, aoTerminar: aoTerminar),
      ),
    ),
  );
}

/// O que está escrito no balão agora.
String escrito(WidgetTester tester) =>
    tester.widget<Text>(find.byType(Text).first).textSpan!.toPlainText();

void main() {
  group('`15f` — a fala aparece palavra por palavra', () {
    const longa = 'Anotei o pagamento de 100 reais do Carlos e a dívida dele ficou quitada';

    testWidgets('a resposta cresce até ficar inteira', (tester) async {
      comMovimento(tester);
      await montar(tester, longa);
      await tester.pump();

      final comeco = escrito(tester);
      expect(comeco.length, lessThan(longa.length));
      expect(longa, startsWith(comeco), reason: 'o que aparece é o começo da frase, sempre');

      await tester.pump(const Duration(milliseconds: 400));
      final meio = escrito(tester);
      expect(meio.length, greaterThan(comeco.length));
      expect(meio.length, lessThan(longa.length));

      await tester.pump(const Duration(seconds: 2));
      expect(escrito(tester), longa);
    });

    testWidgets('avisa quando chega ao fim', (tester) async {
      comMovimento(tester);
      var terminou = 0;
      await montar(tester, longa, aoTerminar: () => terminou++);

      await tester.pump(const Duration(milliseconds: 200));
      expect(terminou, 0);

      await tester.pump(const Duration(seconds: 3));
      expect(terminou, 1);
    });

    testWidgets('resposta curta nem começa — aparece inteira no primeiro quadro', (tester) async {
      comMovimento(tester);
      const curta = 'Pronto, anotei';
      await montar(tester, curta);
      await tester.pump();

      expect(escrito(tester), curta);
    });

    testWidgets('fala antiga não se reescreve', (tester) async {
      comMovimento(tester);
      await montar(tester, longa, chegando: false);
      await tester.pump();

      expect(escrito(tester), longa);
    });

    testWidgets('sem movimento, a resposta inteira e o aviso mesmo assim', (tester) async {
      var terminou = 0;
      await montar(tester, longa, aoTerminar: () => terminou++);
      await tester.pump();

      expect(escrito(tester), longa);
      expect(terminou, 1);
    });

    testWidgets('ligar o movimento no meio não recomeça a fala', (tester) async {
      await montar(tester, longa);
      await tester.pump();
      expect(escrito(tester), longa);

      // A decisão é de uma vez só: uma mudança de `MediaQuery` depois disso não faz a resposta
      // que já está na tela se reescrever.
      comMovimento(tester);
      await tester.pump();
      expect(escrito(tester), longa);
    });

    testWidgets('o leitor de tela recebe a frase inteira desde o começo', (tester) async {
      comMovimento(tester);
      final semantica = tester.ensureSemantics();
      await montar(tester, longa);
      await tester.pump();

      expect(escrito(tester), isNot(longa));
      expect(find.bySemanticsLabel(longa), findsOneWidget);
      semantica.dispose();
    });
  });
}
