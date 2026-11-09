import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/teo.dart';
import 'package:medeve/estado/avisos.dart';

/// Uma tela de 800dp com 100dp de ações no rodapé.
class _ComRodape extends StatelessWidget {
  const _ComRodape();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Column(
      children: [
        Expanded(child: TextField()),
        ReservaDoAviso(child: SizedBox(height: 100)),
      ],
    ),
  );
}

void main() {
  setUp(() {
    // 400x800 lógicos, sem barra do sistema.
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(400, 800);
    view.devicePixelRatio = 1;
    addTearDown(view.reset);
  });

  testWidgets('o teclado que sobe e desce leva a reserva junto', (tester) async {
    // Medida com o teclado descendo e nunca refeita, a reserva ficava em 400: o aviso subia
    // até o meio da tela vazia.
    await tester.pumpWidget(const MaterialApp(home: _ComRodape()));
    await tester.pump();
    expect(Avisos.reserva.value, 100);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    await tester.pump();
    expect(Avisos.reserva.value, 400);

    tester.view.resetViewInsets();
    await tester.pump();
    await tester.pump();
    expect(Avisos.reserva.value, 100);
  });

  testWidgets('com duas reservas, vale a mais alta — mesmo medida antes da outra', (tester) async {
    // No Início, as abas e o FAB acima delas: valendo só a última medida, a ordem dos filhos
    // decidia se o aviso cobria o FAB.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Spacer(),
              ReservaDoAviso(child: SizedBox(height: 100)),
              ReservaDoAviso(child: SizedBox(height: 50)),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(Avisos.reserva.value, 150);
  });

  testWidgets('com o teclado aberto, o aviso fica atrás dele, e não no campo em foco', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: _ComRodape()));
    await tester.pump();
    const Avisos().mostrar(tester.element(find.byType(TextField)), 'Pagamento anotado');
    await tester.pump();
    expect(tester.getRect(find.byType(ToastDoTeo)).bottom, 800 - 100 - 8);

    // Acima da reserva, ele ficaria a 408dp do fim: em cima do campo que o teclado empurrou.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    await tester.pump();
    expect(tester.getRect(find.byType(ToastDoTeo)).bottom, 800 - 16);

    tester.view.resetViewInsets();
    await tester.pump();
    await tester.pump();
    expect(tester.getRect(find.byType(ToastDoTeo)).bottom, 800 - 100 - 8);
    const Avisos().esconder();
  });

  testWidgets('um diálogo que sobe leva o aviso embora', (tester) async {
    // O aviso fica acima de qualquer rota: sobre o calendário, cobria o "Cancelar" e o "OK".
    await tester.pumpWidget(
      MaterialApp(navigatorObservers: [EsconderAvisoAoAbrir()], home: const _ComRodape()),
    );
    final contexto = tester.element(find.byType(TextField));
    const Avisos().mostrar(contexto, 'Pagamento anotado');
    await tester.pump();
    expect(find.byType(ToastDoTeo), findsOneWidget);

    unawaited(showDialog<void>(context: contexto, builder: (_) => const Text('calendário')));
    await tester.pumpAndSettle();
    expect(find.byType(ToastDoTeo), findsNothing);
  });

  testWidgets('a tela coberta devolve o espaço, e o recupera quando volta à frente', (
    tester,
  ) async {
    final navegador = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: navegador, home: const _ComRodape()));
    await tester.pump();
    expect(Avisos.reserva.value, 100);

    // Uma tela sem ações no rodapé por cima: o aviso desce até o fim dela.
    unawaited(
      navegador.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold())),
    );
    await tester.pumpAndSettle();
    expect(Avisos.reserva.value, 0);

    navegador.currentState!.pop();
    await tester.pumpAndSettle();
    expect(Avisos.reserva.value, 100);
  });

  testWidgets('aviso para um Overlay que já saiu da tela não lança', (tester) async {
    // Sair da conta refaz o `MaterialApp`: o "Desfazer" que estava no ar avisava num `Overlay`
    // descartado, e a exceção subia de dentro de um `unawaited`.
    await tester.pumpWidget(const MaterialApp(home: _ComRodape()));
    final overlay = tester.state<OverlayState>(find.byType(Overlay).first);
    await tester.pumpWidget(const SizedBox());

    const Avisos().mostrarNo(overlay, 'Desfeito');
    await tester.pump();
    expect(tester.takeException(), isNull);

    // E com o `Overlay` vivo, o aviso aparece.
    await tester.pumpWidget(const MaterialApp(home: _ComRodape()));
    const Avisos().mostrarNo(tester.state<OverlayState>(find.byType(Overlay).first), 'Desfeito');
    await tester.pump();
    expect(find.text('Desfeito'), findsOneWidget);
    const Avisos().esconder();
  });

  testWidgets('`52b` — o tempo do toast para com o app coberto e recomeça cheio na volta', (
    tester,
  ) async {
    var fechou = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ToastDoTeo(
            mensagem: 'Pagamento de R\$ 100,00 anotado',
            rotuloDaAcao: 'Desfazer',
            aoTocarNaAcao: () {},
            aoFechar: () => fechou++,
          ),
        ),
      ),
    );

    // Um anúncio cobre o app por 20 segundos: o toast não conta esse tempo.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump(const Duration(seconds: 20));
    expect(fechou, 0);

    // De volta, os 6 segundos recomeçam inteiros.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 5));
    expect(fechou, 0);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(fechou, 1);
  });
}
