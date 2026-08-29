import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/dinheiro.dart';

/// RN-020 — dinheiro é inteiro de centavos, e a forma escrita sai daqui, de um lugar só. Havia
/// três formatações espalhadas pelas telas: uma jogava os centavos fora e outra esquecia o ponto
/// de milhar, então "R$ 1.240,50" aparecia como "R$ 1240,50" num canto e "R$ 1.240" no outro.
void main() {
  group('forma cheia', () {
    test('separa o milhar e sempre mostra dois dígitos de centavo', () {
      expect(formatarDinheiro(124000), r'R$ 1.240,00');
      expect(formatarDinheiro(50050), r'R$ 500,50');
      expect(formatarDinheiro(5), r'R$ 0,05');
      expect(formatarDinheiro(0), r'R$ 0,00');
    });

    test('milhões levam os dois pontos', () {
      expect(formatarDinheiro(123456789), r'R$ 1.234.567,89');
    });

    test('valor negativo mantém o sinal antes do símbolo', () {
      expect(formatarDinheiro(-124000), r'-R$ 1.240,00');
    });
  });

  group('forma curta', () {
    test('centavos zerados somem', () {
      expect(dinheiroCompacto(76000), r'R$ 760');
      expect(compactarDinheiro(r'R$ 760,00'), r'R$ 760');
    });

    test('centavos de verdade continuam ali', () {
      // Cinquenta centavos são dinheiro da pessoa, não arredondamento de tela.
      expect(dinheiroCompacto(50050), r'R$ 500,50');
      expect(compactarDinheiro(r'R$ 500,50'), r'R$ 500,50');
    });
  });
}
