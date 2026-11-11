import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/acompanhamento/sheets_do_convite.dart';

void main() {
  // `47m` — até três nomes por extenso; do quarto em diante, "e mais N".
  for (final (outras, frase) in [
    (['Carlinhos'], 'Essa conta também acompanha "Carlinhos", outra pessoa da sua lista.'),
    (
      ['Carlinhos', 'Carlão'],
      'Essa conta também acompanha "Carlinhos" e "Carlão", outras pessoas da sua lista.',
    ),
    (
      ['Carlinhos', 'Carlão', 'C. Souza'],
      'Essa conta também acompanha mais 3 pessoas da sua lista: "Carlinhos", "Carlão" e '
          '"C. Souza".',
    ),
    (
      ['Carlinhos', 'Carlão', 'C. Souza', 'Cacá', 'Carlito'],
      'Essa conta também acompanha mais 5 pessoas da sua lista: "Carlinhos", "Carlão", '
          '"C. Souza" e mais 2.',
    ),
  ]) {
    testWidgets('`47m` — também acompanha ${outras.length}', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: SheetQuemAcompanha(
              nomeDaConta: 'Carlos Henrique Souza',
              desde: '09/11',
              nomeDaPessoa: 'Carlos Silva',
              tambemAcompanha: outras,
              aoParar: () {},
              aoFechar: () {},
            ),
          ),
        ),
      );
      expect(find.text(frase), findsOneWidget);
    });
  }
}
