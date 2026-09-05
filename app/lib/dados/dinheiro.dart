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

/// RN-135 — a forma da visão geral (`26a`): "R$ 1.008.800", com o centavo fora.
///
/// Diferente de [dinheiroCompacto], que só some com o `,00`: aqui o centavo cai **sempre**, e
/// para baixo. O desenho pede isso porque o valor de sete dígitos disputava a linha com o
/// rótulo e perdia — "R$ 1.008.8…". Três caracteres a menos resolvem sozinhos.
///
/// Cortar, e não arredondar: a tela nunca mostra mais dinheiro do que existe. O centavo exato
/// continua no detalhe da pessoa, que é onde ele importa.
///
/// Com uma exceção: entre um centavo e noventa e nove, o corte devolveria "R$ 0" — e aí a tela
/// passa a mostrar **menos** do que existe, que é o mesmo defeito do outro lado. Nessa faixa o
/// valor sai inteiro.
String dinheiroSemCentavos(int centavos) {
  // Abaixo de um real o centavo **é** o número: cortar aqui não esconde o troco, apaga a dívida
  // inteira. R$ 0,99 virava "R$ 0" na linha em negrito de quem está atrasado — a tela dizendo
  // que ninguém deve nada. Só nessa faixa a forma cheia volta; ela cabe, porque é curta.
  if (centavos != 0 && centavos.abs() < 100) return formatarDinheiro(centavos);
  // Para **baixo**, e não para zero: `remainder` herda o sinal do dividendo, e com ele
  // -123,45 virava "-R$ 123" — vinte e três centavos a mais do que existe, no sentido errado.
  // O `%` de Dart é euclidiano (nunca negativo para divisor positivo), então subtrair o resto
  // dá o piso nos dois sinais: -12345 vira -12400, que é "-R$ 124". E sem `double` no caminho,
  // que é a regra do alto deste arquivo — `(centavos / 100).floor()` a quebrava por um triz.
  final chao = centavos - centavos % 100;
  // O que sobra sempre termina em ",00", e o corte é fixo.
  final cheio = formatarDinheiro(chao);
  return cheio.substring(0, cheio.length - 3);
}

/// O mesmo número sem o "R\$" — é o que vai em cima de cada barra do gráfico (`26a`).
String numeroSemCentavos(int centavos) => dinheiroSemCentavos(centavos).replaceFirst(r'R$ ', '');

/// As palavras que a fala usa para dizer um número, em `3c`: "cem reais", "cinquenta e dois".
const _numerosPorExtenso = {
  'um',
  'uma',
  'dois',
  'duas',
  'três',
  'tres',
  'quatro',
  'cinco',
  'seis',
  'sete',
  'oito',
  'nove',
  'dez',
  'onze',
  'doze',
  'treze',
  'quatorze',
  'catorze',
  'quinze',
  'dezesseis',
  'dezessete',
  'dezoito',
  'dezenove',
  'vinte',
  'trinta',
  'quarenta',
  'cinquenta',
  'cinqüenta',
  'sessenta',
  'setenta',
  'oitenta',
  'noventa',
  'cem',
  'cento',
  'duzentos',
  'trezentos',
  'quatrocentos',
  'quinhentos',
  'seiscentos',
  'setecentos',
  'oitocentos',
  'novecentos',
  'mil',
  'milhão',
  'milhões',
  'meio',
  'meia',
};

/// As palavras que fecham um valor falado.
const _moedaFalada = {'real', 'reais', 'conto', 'contos', 'pila', 'pau', 'paus'};

/// Um pedaço de texto e se ele é um valor em dinheiro.
typedef PedacoDeTexto = ({String texto, bool valor});

/// Quebra a frase separando o que é dinheiro do resto.
///
/// Pega tanto o que já vem escrito ("R$ 450,00", no balão do Téo) quanto o que a pessoa falou
/// ("cem reais", na transcrição de `3c`) — as duas formas aparecem destacadas no desenho.
///
/// Palavra de número solta não conta: "um dia" não é dinheiro. Só vira valor o que termina em
/// real, reais ou um dos apelidos.
List<PedacoDeTexto> pedacosDeDinheiro(String texto) {
  final escrito = RegExp(r'R\$\s?\d{1,3}(?:\.\d{3})*(?:,\d{2})?');
  final palavras = RegExp(r'[0-9A-Za-zÀ-ÿ$.,]+|\s+');

  final pedacos = <PedacoDeTexto>[];
  var fim = 0;

  void comum(int ate) {
    if (ate > fim) pedacos.add((texto: texto.substring(fim, ate), valor: false));
  }

  final fichas = palavras.allMatches(texto).toList();
  for (var i = 0; i < fichas.length; i++) {
    final ficha = fichas[i];
    final palavra = ficha[0]!;
    if (palavra.trim().isEmpty) continue;

    final achado = escrito.matchAsPrefix(texto, ficha.start);
    if (achado != null) {
      comum(achado.start);
      pedacos.add((texto: achado[0]!, valor: true));
      fim = achado.end;
      continue;
    }

    if (!_moedaFalada.contains(palavra.toLowerCase())) continue;

    // Anda para trás enquanto as palavras ainda forem número — "cinquenta e dois reais".
    var comeco = i;
    for (var j = i - 1; j >= 0; j--) {
      final anterior = fichas[j][0]!;
      if (anterior.trim().isEmpty) continue;
      final minuscula = anterior.toLowerCase();
      final ehNumero =
          _numerosPorExtenso.contains(minuscula) || RegExp(r'^\d+$').hasMatch(minuscula);
      final ehLigacao = minuscula == 'e' && comeco != i;
      if (!ehNumero && !ehLigacao) break;
      comeco = j;
    }
    if (comeco == i) continue;

    comum(fichas[comeco].start);
    pedacos.add((texto: texto.substring(fichas[comeco].start, ficha.end), valor: true));
    fim = ficha.end;
  }

  comum(texto.length);
  return pedacos;
}

/// `t27`, regra 2 — a escada do valor grande: até 6 dígitos 40, 7 dígitos 34, 8 ou mais 28.
///
/// O tamanho cai porque a largura não cresce: "R$ 982.654,32" em 40 estoura os 372dp da tela, e
/// o que estourava caía de linha — o "2" do centavo sozinho embaixo, na foto que abriu o turno.
double escadaDoValor(int centavos, {double base = 40}) {
  final digitos = (centavos.abs() ~/ 100).toString().length;
  if (digitos >= 8) return base * 0.7;
  if (digitos == 7) return base * 0.85;
  return base;
}

/// A parte inteira e os centavos, separados — `("R$ 982.654", ",32")`.
///
/// `t27` escreve os centavos a 60% do tamanho do inteiro, na mesma linha: eles são dinheiro de
/// alguém e não podem sumir (regra 2b), mas também não disputam a leitura com o número.
(String, String) partesDoDinheiro(String formatado) {
  final virgula = formatado.lastIndexOf(',');
  if (virgula < 0) return (formatado, '');
  return (formatado.substring(0, virgula), formatado.substring(virgula));
}

/// RN-179 — o valor de **uma pessoa** sempre tem centavo; um total somado, não.
///
/// "R$ 982.654,32 arredondado vira conta errada na cobrança". Já a soma de 36 dívidas é
/// grandeza, não cobrança, e ali o centavo não significa nada — com uma exceção: abaixo de mil
/// reais ele volta, senão "Recebi em setembro R$ 2,22" viraria "R$ 2".
String dinheiroDeTotal(int centavos) =>
    centavos.abs() < 100000 ? formatarDinheiro(centavos) : dinheiroSemCentavos(centavos);
