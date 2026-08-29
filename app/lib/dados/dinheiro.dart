/// Dinheiro em texto, num lugar só.
///
/// Valor é sempre inteiro de centavos (RN-020) — `double` não entra em caminho de dinheiro. Havia
/// três formatações espalhadas pelas telas e elas divergiam: uma jogava os centavos fora ("R$
/// 500,50" virava "R$ 500") e outra esquecia o separador de milhar. As regras ficam aqui.
library;

/// "R$ 1.240,00" — a forma cheia, a mesma que a API manda no `…Formatado`.
String formatarDinheiro(int centavos) {
  final negativo = centavos < 0;
  final absoluto = centavos.abs();
  final inteiros = (absoluto ~/ 100).toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]}.',
  );
  final resto = (absoluto % 100).toString().padLeft(2, '0');
  return '${negativo ? '-' : ''}R\$ $inteiros,$resto';
}

/// A forma curta dos textos corridos (`5a`, `1k`, `7b`): "R$ 760" em vez de "R$ 760,00".
///
/// Só os centavos zerados somem — "R$ 500,50" continua inteiro, porque metade de real é dinheiro
/// da pessoa e não arredondamento de tela.
String compactarDinheiro(String formatado) =>
    formatado.endsWith(',00') ? formatado.substring(0, formatado.length - 3) : formatado;

/// A mesma forma curta a partir dos centavos.
String dinheiroCompacto(int centavos) => compactarDinheiro(formatarDinheiro(centavos));
