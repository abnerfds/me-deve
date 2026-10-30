import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/abertura.dart';

import '../flutter_test_config.dart';

void main() {
  Widget abertura({required bool semMovimento}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: semMovimento),
      child: const Abertura(),
    ),
  );

  double opacidade(WidgetTester tester) => tester
      .widget<Opacity>(find.descendant(of: find.byType(Abertura), matching: find.byType(Opacity)))
      .opacity;

  double escala(WidgetTester tester) => tester
      .widget<Transform>(
        find.descendant(of: find.byType(Opacity), matching: find.byType(Transform)).first,
      )
      .transform
      .entry(0, 0);

  testWidgets('`teoAppear` — nasce invisível, passa do tamanho e pousa em 1', (tester) async {
    comMovimento(tester);
    await tester.pumpWidget(abertura(semMovimento: false));
    expect(opacidade(tester), 0);
    expect(escala(tester), closeTo(0.55, 0.001));

    // A curva do desenho vale em cada trecho: aos 30ms o grupo já quase apareceu. Numa rampa
    // linear ele estaria a 0,24.
    await tester.pump(const Duration(milliseconds: 30));
    expect(opacidade(tester), greaterThan(0.6));

    // 200ms é 22% da entrada: já visível, voltando do 1,1 para o 1.
    await tester.pump(const Duration(milliseconds: 170));
    expect(opacidade(tester), 1);
    expect(escala(tester), allOf(greaterThan(1), lessThan(1.1)));

    // Desligar o movimento no meio não recomeça a entrada nem a pula: ela termina onde estava.
    await tester.pumpWidget(abertura(semMovimento: true));
    expect(escala(tester), allOf(greaterThan(1), lessThan(1.1)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(escala(tester), 1);
  });

  testWidgets('a barra de status fica com ícones claros sobre o verde', (tester) async {
    await tester.pumpWidget(abertura(semMovimento: true));
    final regiao = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
    );
    expect(regiao.value.statusBarIconBrightness, Brightness.light);
  });

  testWidgets('com o movimento desligado, o grupo já aparece no lugar e avisa', (tester) async {
    var pousou = false;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Abertura(aoTerminarAEntrada: () => pousou = true),
        ),
      ),
    );
    expect(opacidade(tester), 1);
    await tester.pump();
    expect(pousou, isTrue);
  });
}
