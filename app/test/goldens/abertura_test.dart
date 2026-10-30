@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/abertura.dart';

import '../apoio/fontes.dart';
import 'telas_test.dart' show retratar;

/// `29c` — a abertura. Igual nos dois temas: o verde é da marca.
void main() {
  setUpAll(carregarFontes);

  // O Téo respira sem parar: o retrato é tirado aos 300ms, com a entrada do grupo já pousada.
  testWidgets('29c — abertura verde', (tester) async {
    await retratar(tester, const Abertura(), '29c-abertura', animado: true);
  });
}
