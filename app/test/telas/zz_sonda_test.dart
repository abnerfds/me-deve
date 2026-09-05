import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../apoio/fontes.dart';
import 'editar_divida_test.dart' show tela, usarFrameDoDesign;

void main() {
  setUpAll(carregarFontes);

  testWidgets('sonda semantica da linha de pagamento', (tester) async {
    usarFrameDoDesign(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(tela());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar').first);
    await tester.pumpAndSettle();

    void andar(SemanticsNode no) {
      if (no.label.isNotEmpty) print('  LABEL: "${no.label}"');
      no.visitChildren((f) { andar(f); return true; });
    }
    andar(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
    handle.dispose();
  });
}
