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

/// "agosto" de "ago" — a forma que a API manda no gráfico de `26a`.
///
/// Devolve o que recebeu quando não reconhece: um rótulo estranho na tela é melhor do que a tela
/// inteira estourando por causa de um mês que o servidor renomeou.
String mesPorExtenso(String curto) {
  final indice = mesesCurtos.indexOf(curto);
  return indice < 0 ? curto : mesesPorExtenso[indice];
}
