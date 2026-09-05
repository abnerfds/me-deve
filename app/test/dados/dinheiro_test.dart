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

  group('o que é dinheiro dentro de uma frase', () {
    String marcado(String texto) =>
        pedacosDeDinheiro(texto).map((p) => p.valor ? '[${p.texto}]' : p.texto).join();

    test('o valor escrito do balão do Téo sai destacado', () {
      expect(
        marcado(r'O Carlos ainda deve R$ 450,00 — e já pagou R$ 150 dos R$ 600.'),
        r'O Carlos ainda deve [R$ 450,00] — e já pagou [R$ 150] dos [R$ 600].',
      );
    });

    test('o valor falado de `3c` também', () {
      expect(
        marcado('Anota que o Carlos me pagou cem reais hoje'),
        'Anota que o Carlos me pagou [cem reais] hoje',
      );
      expect(marcado('me deve cinquenta e dois reais'), 'me deve [cinquenta e dois reais]');
      expect(marcado('pagou 80 reais ontem'), 'pagou [80 reais] ontem');
    });

    test('palavra de número solta não é dinheiro', () {
      expect(marcado('um dia desses'), 'um dia desses');
      // "reais" sem número antes não vira valor — o destaque não inventa quantia.
      expect(marcado('quantos reais faltam?'), 'quantos reais faltam?');
    });

    test('frase sem dinheiro nenhum volta inteira, num pedaço só', () {
      final pedacos = pedacosDeDinheiro('Tudo certo por aqui');
      expect(pedacos, hasLength(1));
      expect(pedacos.single.valor, isFalse);
    });
  });

  group('RN-135 — a visão geral do Resumo sem centavo', () {
    test('o centavo cai sempre, e para baixo', () {
      // "R$ 1.008.8…" era o valor cortado na tela real; três caracteres a menos resolvem.
      expect(dinheiroSemCentavos(100880000), r'R$ 1.008.800');
      // Com centavo de verdade, ele cai — a tela nunca mostra mais dinheiro do que existe.
      expect(dinheiroSemCentavos(98930204), r'R$ 989.302');
      expect(dinheiroSemCentavos(199), r'R$ 1');
      expect(dinheiroSemCentavos(0), r'R$ 0');
      // RN-135 — para **baixo**, e não para zero. Cortando na direção de zero, -123,45 vira
      // "-R$ 123": vinte e três centavos a mais do que a pessoa tem, e para o lado errado.
      expect(dinheiroSemCentavos(-12345), r'-R$ 124');
      expect(dinheiroSemCentavos(-10000), r'-R$ 100');
      // RN-135 — abaixo de um real o corte apagaria a dívida: quem deve R$ 0,99 e está 122 dias
      // atrasado apareceria com "R$ 0" na linha em negrito do card de atrasados.
      expect(dinheiroSemCentavos(99), r'R$ 0,99');
      expect(dinheiroSemCentavos(1), r'R$ 0,01');
      expect(dinheiroSemCentavos(-99), r'-R$ 0,99');
      expect(dinheiroSemCentavos(100), r'R$ 1');
      expect(numeroSemCentavos(99), '0,99');
    });

    test('em cima da barra o número vai sem o cifrão', () {
      expect(numeroSemCentavos(1640000), '16.400');
      expect(numeroSemCentavos(222), '2');
    });
  });

  group('t27 — a régua do valor grande', () {
    test('a escada cai com o número de dígitos', () {
      // Até seis dígitos o valor cabe em 40; a partir daí a largura não cresce e o tamanho é
      // que cede — foi o "R$ 982.654,3" com o "2" na linha de baixo que abriu o turno.
      // Seis dígitos de reais — "R$ 999.999,99".
      expect(escadaDoValor(45000), 40);
      expect(escadaDoValor(99999999), 40);
      // Sete — "R$ 1.000.000,00".
      expect(escadaDoValor(100000000), 34);
      expect(escadaDoValor(999999999), 34);
      // Oito ou mais.
      expect(escadaDoValor(1000000000), 28);
      // A escada é proporcional: quem passa outra base recebe os mesmos degraus.
      expect(escadaDoValor(100000000, base: 20), 17);
    });

    test('as partes separam o centavo do inteiro', () {
      expect(partesDoDinheiro(r'R$ 982.654,32'), (r'R$ 982.654', ',32'));
      // Sem vírgula, tudo é inteiro: é o caso do valor já compactado do Resumo.
      expect(partesDoDinheiro(r'R$ 320'), (r'R$ 320', ''));
    });

    test('RN-179 — total soma sem centavo; abaixo de mil reais ele volta', () {
      expect(dinheiroDeTotal(98930204), r'R$ 989.302');
      expect(dinheiroDeTotal(100000), r'R$ 1.000');
      // "Recebi em setembro R$ 2,22" não pode virar "R$ 2".
      expect(dinheiroDeTotal(222), r'R$ 2,22');
      expect(dinheiroDeTotal(99999), r'R$ 999,99');
    });
  });
}
