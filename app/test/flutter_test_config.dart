import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// Roda uma vez por suíte, antes de qualquer teste.
///
/// Desliga o movimento em toda a suíte. Não é conveniência: o Téo respira em loop (`15a`), e um
/// loop sem fim faz `pumpAndSettle` esperar para sempre. Desligado, cada teste vê o estado final
/// — que é o que ele afirma — e os goldens ficam determinísticos. Quem testa o movimento em si
/// liga de volta com [comMovimento].
Future<void> testExecutable(FutureOr<void> Function() rodarOsTestes) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  binding.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
    disableAnimations: true,
  );
  await rodarOsTestes();
}

/// Liga o movimento dentro de um teste, e devolve o desligamento no fim.
void comMovimento(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures();
  addTearDown(() => semMovimento(tester));
}

/// Desliga o movimento de novo no meio do teste, para voltar a poder usar `pumpAndSettle`.
void semMovimento(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
    disableAnimations: true,
  );
}
