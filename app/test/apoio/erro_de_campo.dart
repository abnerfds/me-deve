import 'package:flutter_test/flutter_test.dart';

/// `11b` — a mensagem tem de estar **embaixo do campo que o servidor apontou**, e não solta na
/// tela: é o rótulo logo acima dela que diz de qual campo ela fala.
///
/// Só procurar o texto passa mesmo quando a mensagem sai no campo errado — e aí a pessoa corrige
/// o que não estava errado. [outrosCampos] são os rótulos dos demais campos da mesma tela:
/// nenhum deles pode começar entre o rótulo apontado e a mensagem.
void conferirErroSobOCampo(
  WidgetTester tester, {
  required String rotulo,
  required String mensagem,
  required List<String> outrosCampos,
}) {
  final erro = find.text(mensagem);
  expect(erro, findsOneWidget);

  final alturaDoErro = tester.getTopLeft(erro).dy;
  final alturaDoRotulo = tester.getTopLeft(find.text(rotulo)).dy;
  expect(
    alturaDoErro,
    greaterThan(alturaDoRotulo),
    reason: 'a mensagem tem de vir abaixo do rótulo "$rotulo"',
  );

  for (final outro in outrosCampos) {
    if (outro == rotulo) continue;
    // Rótulo que não está na tela não protege ninguém: a lista tem de falar dos campos que
    // realmente estão desenhados ali.
    expect(find.text(outro), findsOneWidget, reason: 'o campo "$outro" não está nesta tela');
    final dele = tester.getTopLeft(find.text(outro)).dy;
    expect(
      dele > alturaDoRotulo && dele < alturaDoErro,
      isFalse,
      reason: 'o campo "$outro" está entre o rótulo e a mensagem',
    );
  }
}
