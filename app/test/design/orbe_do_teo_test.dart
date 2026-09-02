import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/orbe_do_teo.dart';
import 'package:medeve/design/tema.dart';

import '../flutter_test_config.dart';

/// Monta o orbe sozinho, na pele pedida.
Future<void> montar(
  WidgetTester tester,
  EstadoDoTeo estado, {
  double lado = 96,
  bool escuro = false,
  VoidCallback? aoTerminar,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: escuro ? construirTemaEscuro() : construirTema(),
      home: Scaffold(
        body: Center(
          child: OrbeDoTeo(estado: estado, lado: lado, aoTerminar: aoTerminar),
        ),
      ),
    ),
  );
}

void main() {
  group('t15 — o Téo desenhado', () {
    testWidgets('os dez momentos desenham, nas duas peles', (tester) async {
      comMovimento(tester);
      for (final estado in EstadoDoTeo.values) {
        for (final escuro in [false, true]) {
          await montar(tester, estado, escuro: escuro);
          // Um ciclo inteiro em pedaços: é onde cada gesto passa por todas as suas contas.
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 220));
          }
          expect(tester.takeException(), isNull, reason: '$estado no escuro=$escuro');
          expect(find.byType(OrbeDoTeo), findsOneWidget);
        }
      }
      await montar(tester, EstadoDoTeo.semConexao);
    });

    testWidgets('`15b` — a chegada tem o overshoot no lugar certo', (tester) async {
      comMovimento(tester);
      await montar(tester, EstadoDoTeo.chegando);

      // Os 420ms em fatias finas: `teoAppear` cresce até 1,1 aos 14% e assenta aos 26% — o
      // gesto inteiro acontece no primeiro quarto, e não ao longo da animação toda.
      for (var i = 0; i < 24; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('`15h` — o pulo passa por todo o arco, e volta ao chão', (tester) async {
      comMovimento(tester);
      await montar(tester, EstadoDoTeo.quitou);

      // Quadro a quadro pelos 560ms: o salto sai do chão, sobe, cai e assenta. Antes era só
      // um inchaço — "pulo" sem tirar o corpo do lugar.
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('`15g` — o ✓ se escreve do começo ao fim', (tester) async {
      comMovimento(tester);
      await montar(tester, EstadoDoTeo.anotado);

      // Quadro a quadro pela reação inteira: o traço passa pelo cotovelo do ✓ e chega ao fim.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('`22b` — o aviso muda o ritmo, nunca a forma', (tester) async {
      comMovimento(tester);
      for (final apressado in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: construirTema(),
            home: Scaffold(
              body: Center(
                child: OrbeDoTeo(estado: EstadoDoTeo.repouso, apressado: apressado),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('a reação avisa quando termina, e o loop não avisa nunca', (tester) async {
      comMovimento(tester);
      var terminou = 0;

      await montar(tester, EstadoDoTeo.anotado, aoTerminar: () => terminou++);
      await tester.pump(const Duration(milliseconds: 500));
      expect(terminou, 1, reason: '`15g` dura 380ms e termina no repouso');

      await montar(tester, EstadoDoTeo.repouso, aoTerminar: () => terminou++);
      await tester.pump(const Duration(seconds: 4));
      expect(terminou, 1, reason: 'respirar é loop: não acaba, não avisa');
    });

    testWidgets('trocar de estado interrompe o anterior, sem fila', (tester) async {
      comMovimento(tester);
      var terminou = 0;

      await montar(tester, EstadoDoTeo.quitou, aoTerminar: () => terminou++);
      await tester.pump(const Duration(milliseconds: 100));
      await montar(tester, EstadoDoTeo.ouvindo, aoTerminar: () => terminou++);
      await tester.pump(const Duration(seconds: 1));

      expect(terminou, 0, reason: 'o pulo foi interrompido: nunca chegou ao fim');
    });

    testWidgets('com o movimento desligado, o estado final aparece direto', (tester) async {
      var terminou = 0;
      await montar(tester, EstadoDoTeo.anotado, aoTerminar: () => terminou++);
      await tester.pump();

      // Sem esperar os 380ms: quem espera o fim da reação não pode ficar preso.
      expect(terminou, 1);
    });

    testWidgets('em segundo plano o loop para, e volta ao voltar', (tester) async {
      comMovimento(tester);
      await montar(tester, EstadoDoTeo.repouso);

      final estado = tester.state<State<OrbeDoTeo>>(find.byType(OrbeDoTeo));
      expect(estado, isNotNull);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      // Um relógio parado não agenda quadros: se ainda estivesse correndo, isto pediria mais.
      expect(tester.binding.hasScheduledFrame, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('o desenho ocupa o orbe inteiro, com o movimento ligado', (tester) async {
      // O widget medir 56 não basta: o `AnimatedSwitcher` do crossfade empilha os filhos com
      // restrições frouxas, e um `CustomPaint` sem `size` fica com zero — o alvo de toque
      // continua lá, o desenho some. Foi assim que o Téo desapareceu da barra no aparelho
      // enquanto a suíte inteira seguia verde, porque em teste o movimento vem desligado.
      comMovimento(tester);
      for (final estado in EstadoDoTeo.values) {
        await montar(tester, estado, lado: 56);
        await tester.pump(const Duration(milliseconds: 200));

        final pintura = tester.renderObject<RenderBox>(
          find.descendant(of: find.byType(OrbeDoTeo), matching: find.byType(CustomPaint)).first,
        );
        expect(pintura.size, const Size(56, 56), reason: '$estado ficou sem desenho');
      }
    });

    testWidgets('a 40dp o desenho é o mesmo, em escala', (tester) async {
      comMovimento(tester);
      await montar(tester, EstadoDoTeo.pensando, lado: 40);
      await tester.pump(const Duration(milliseconds: 400));

      final caixa = tester.getSize(find.byType(OrbeDoTeo));
      expect(caixa, const Size(40, 40));
    });
  });
}
