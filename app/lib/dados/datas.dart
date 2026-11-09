/// Nomes de mês em português, num lugar só.
///
/// `26a` escreve o mês curto do gráfico ("ago") e `27e` agrupa a lista por mês inteiro
/// ("AGOSTO"). Eram duas listas para os mesmos doze nomes, e duas chances de divergirem.
library;

/// Os doze nomes, em minúsculas: quem precisa de caixa alta pede.
const mesesPorExtenso = <String>[
  'janeiro',
  'fevereiro',
  'março',
  'abril',
  'maio',
  'junho',
  'julho',
  'agosto',
  'setembro',
  'outubro',
  'novembro',
  'dezembro',
];

/// Os mesmos nomes na forma curta que a API manda no gráfico do Resumo.
const mesesCurtos = <String>[
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];

/// "agosto" do número do mês (1 a 12).
String nomeDoMes(int mes) => mesesPorExtenso[mes - 1];

/// `t45` — toda data absoluta do app: "28/10", e "28/10/25" quando o ano não é o de [hoje].
String dataCurta(DateTime data, DateTime hoje) {
  String dois(int n) => n.toString().padLeft(2, '0');
  final diaEMes = '${dois(data.day)}/${dois(data.month)}';
  return data.year == hoje.year ? diaEMes : '$diaEMes/${dois(data.year % 100)}';
}

/// O relógio de São Paulo para um instante que a API manda em UTC.
///
/// `toLocal()` dependeria do fuso do aparelho — e do fuso de quem roda o teste. O Brasil não tem
/// horário de verão desde 2019, então o fuso é fixo em -3.
// ponytail: fuso fixo em -3; se o horário de verão voltar, trocar por `package:timezone`.
DateTime emSaoPaulo(DateTime instante) => instante.toUtc().subtract(const Duration(hours: 3));
