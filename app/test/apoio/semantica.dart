import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// Toca **pelo nó de acessibilidade**, como o duplo-toque do TalkBack faz.
///
/// É o único jeito de provar que a ação está no nó anunciado: `tester.tap` acerta o widget e
/// passa igual quando o `Semantics` não declara `onTap` — que é exatamente o defeito que
/// `excludeSemantics` sobre um `InkWell` produz.
Future<void> tocarPelaSemantica(WidgetTester tester, String rotulo) async {
  final no = _procurar(
    // ignore: deprecated_member_use
    tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!,
    rotulo,
  );
  expect(no, isNotNull, reason: 'nenhum nó de semântica com o rótulo "$rotulo"');
  // ignore: deprecated_member_use
  tester.binding.pipelineOwner.semanticsOwner!.performAction(no!.id, SemanticsAction.tap);
  await tester.pump();
}

SemanticsNode? _procurar(SemanticsNode no, String rotulo) {
  if (no.getSemanticsData().label == rotulo) return no;
  SemanticsNode? achado;
  no.visitChildren((filho) {
    achado ??= _procurar(filho, rotulo);
    return achado == null;
  });
  return achado;
}
