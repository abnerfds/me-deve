import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/prazos.dart';

/// `t39` — a tabela de prazos do Início, linha a linha.
void main() {
  // Quarta-feira, 28/10/2026.
  final hoje = DateTime(2026, 10, 28);

  TextoDoPrazo prazo({int atraso = 0, int? vence, bool pagou = false, int percentual = 0}) =>
      prazoDaLinha(
        diasDeAtraso: atraso,
        diasParaVencer: vence,
        pagouAlgo: pagou,
        percentualPago: percentual,
        hoje: hoje,
      );

  test('atraso é "há N dias", e um dia só é "ontem"', () {
    expect(prazo(atraso: 122), (texto: 'há 122 dias', tom: TomDoPrazo.atraso));
    expect(prazo(atraso: 1), (texto: 'ontem', tom: TomDoPrazo.atraso));
  });

  test('vence hoje é âmbar, e não vermelho: ainda não é atraso', () {
    expect(prazo(vence: 0), (texto: 'vence hoje', tom: TomDoPrazo.hoje));
  });

  test('amanhã, o dia da semana, o número de dias e a data', () {
    expect(prazo(vence: 1).texto, 'amanhã');
    expect(prazo(vence: 2).texto, 'sexta');
    expect(prazo(vence: 6).texto, 'terça');
    expect(prazo(vence: 7).texto, 'em 7 dias');
    expect(prazo(vence: 30).texto, 'em 30 dias');
    // Trinta e um dias depois de 28/10 é 28/11 — a soma é de calendário.
    expect(prazo(vence: 31).texto, '28/11');
    expect(prazo().texto, 'sem data');
  });

  test('o que já foi pago aparece, mas atraso e vencimento próximo vêm antes', () {
    expect(prazo(pagou: true, percentual: 52), (texto: '52% pago', tom: TomDoPrazo.pago));
    expect(prazo(pagou: true, percentual: 52, vence: 12).texto, '52% pago');
    expect(prazo(pagou: true, percentual: 52, atraso: 3).texto, 'há 3 dias');
    expect(prazo(pagou: true, percentual: 52, vence: 0).texto, 'vence hoje');
    expect(prazo(pagou: true, percentual: 52, vence: 1).texto, 'amanhã');
  });

  test('"Vence primeiro" usa a mesma fala', () {
    expect(quandoVence(0, hoje), 'hoje');
    expect(quandoVence(1, hoje), 'amanhã');
    expect(quandoVence(2, hoje), 'sexta');
    expect(quandoVence(45, hoje), '12/12');
  });
}
