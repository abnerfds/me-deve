/// `t39` — o texto do prazo de cada linha do Início, numa tabela só.
///
/// "há 8 dias", "ontem", "vence hoje", "amanhã", "sexta", "em 12 dias", "26/12", "sem data".
/// A cor é o que o texto significa: atraso é vermelho, "vence hoje" é âmbar — ainda não é
/// atraso —, e o resto é cinza.
library;

/// O tom do texto do prazo, que a tela traduz em cor.
enum TomDoPrazo { atraso, hoje, neutro, pago }

/// O que a linha escreve no canto direito, e em que tom.
typedef TextoDoPrazo = ({String texto, TomDoPrazo tom});

/// Os nomes dos dias na ordem de `DateTime.weekday` (1 é segunda).
const _diasDaSemana = <String>[
  'segunda',
  'terça',
  'quarta',
  'quinta',
  'sexta',
  'sábado',
  'domingo',
];

/// Quando vence, dito como na fala: "hoje", "amanhã", "sexta", "em 12 dias" ou "26/12".
///
/// Até seis dias o nome do dia diz mais do que o número; de sete a trinta, o número; além
/// disso, a data — "em 45 dias" obriga a pessoa a fazer a conta.
String quandoVence(int dias, DateTime hoje) {
  if (dias <= 0) return 'hoje';
  if (dias == 1) return 'amanhã';
  // Somando no **calendário**, e não com `Duration`: num fuso com horário de verão, dias de 24h
  // exatas caem uma hora antes, e a véspera vira o dia.
  final data = DateTime(hoje.year, hoje.month, hoje.day + dias);
  if (dias <= 6) return _diasDaSemana[data.weekday - 1];
  if (dias <= 30) return 'em $dias dias';
  return '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}';
}

/// O texto do prazo de uma pessoa na lista.
///
/// Atraso e vencimento de hoje ou amanhã vêm antes do que já foi pago: são o que pede ação.
// ponytail: "N% pago" no lugar do prazo de quem já pagou parte segue as telas (36b, 38c, 39e),
// mas a tabela do t39 não o lista — decisão do desenho pendente.
TextoDoPrazo prazoDaLinha({
  required int diasDeAtraso,
  required int? diasParaVencer,
  required bool pagouAlgo,
  required int percentualPago,
  required DateTime hoje,
}) {
  if (diasDeAtraso >= 2) return (texto: 'há $diasDeAtraso dias', tom: TomDoPrazo.atraso);
  if (diasDeAtraso == 1) return (texto: 'ontem', tom: TomDoPrazo.atraso);
  final dias = diasParaVencer;
  if (dias != null && dias <= 0) return (texto: 'vence hoje', tom: TomDoPrazo.hoje);
  if (dias == 1) return (texto: 'amanhã', tom: TomDoPrazo.neutro);
  if (pagouAlgo) return (texto: '$percentualPago% pago', tom: TomDoPrazo.pago);
  if (dias == null) return (texto: 'sem data', tom: TomDoPrazo.neutro);
  return (texto: quandoVence(dias, hoje), tom: TomDoPrazo.neutro);
}
