import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Nenhum texto do app pode usar um caractere que a Figtree não desenha.
///
/// O desenho é HTML e escreve `▲ ● ○ ✓ ✕` como texto — no navegador isso funciona porque ele
/// empresta o glifo de outra fonte. O app embarca só a Figtree, e ela não tem nenhum dos cinco:
/// no aparelho eles saem como caixa vazia, ou como um glifo qualquer da fonte do sistema, que
/// muda de aparelho para aparelho. As formas equivalentes vivem em `design/componentes/marcas.dart`
/// e em `Icones`.
///
/// Este teste lê a `cmap` das cinco fontes embarcadas e reprova qualquer literal do código que
/// use um caractere fora delas — inclusive um que ninguém previu aqui.
void main() {
  late Set<int> suportados;

  setUpAll(() {
    suportados = _caracteresDaFonte(File('assets/fontes/Figtree-Regular.ttf').readAsBytesSync());
    for (final peso in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      final outros = _caracteresDaFonte(File('assets/fontes/Figtree-$peso.ttf').readAsBytesSync());
      // Só entra o que existe em **todos** os pesos: um texto em negrito não pode perder o glifo.
      suportados = suportados.intersection(outros);
    }
  });

  test('a Figtree realmente não tem os cinco glifos do desenho', () {
    for (final glifo in ['▲', '●', '○', '✓', '✕']) {
      expect(
        suportados.contains(glifo.runes.first),
        isFalse,
        reason: '$glifo passou a existir na fonte; a forma desenhada pode voltar a ser texto',
      );
    }
  });

  test('nenhum literal do app usa caractere que a fonte não desenha', () {
    final faltantes = <String>[];

    for (final arquivo in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!arquivo.path.endsWith('.dart')) continue;
      final linhas = arquivo.readAsLinesSync();
      for (var i = 0; i < linhas.length; i++) {
        final linha = linhas[i];
        // Comentário e documentação não vão para a tela: `marcas.dart` cita os cinco de propósito.
        final semComentario = linha.trimLeft().startsWith('//') ? '' : linha;
        for (final texto in _literais(semComentario)) {
          for (final ponto in texto.runes) {
            // ASCII imprimível está em toda fonte; e o que não é letra de texto (quebra de linha,
            // tabulação) não chega a virar glifo.
            if (ponto < 0x80) continue;
            if (suportados.contains(ponto)) continue;
            faltantes.add(
              '${arquivo.path}:${i + 1} usa U+${ponto.toRadixString(16).toUpperCase()} '
              '(${String.fromCharCode(ponto)})',
            );
          }
        }
      }
    }

    expect(faltantes, isEmpty);
  });
}

/// Os literais de string de uma linha de Dart. Ingênuo de propósito: pega mais do que deveria,
/// e pegar demais aqui só torna a checagem mais rígida.
Iterable<String> _literais(String linha) sync* {
  for (final aspas in ["'", '"']) {
    var i = linha.indexOf(aspas);
    while (i >= 0) {
      final fim = linha.indexOf(aspas, i + 1);
      if (fim < 0) break;
      yield linha.substring(i + 1, fim);
      i = linha.indexOf(aspas, fim + 1);
    }
  }
}

/// Os pontos de código que a fonte desenha, lidos da tabela `cmap` (formatos 4 e 12).
Set<int> _caracteresDaFonte(Uint8List dados) {
  final bytes = ByteData.sublistView(dados);
  final tabelas = bytes.getUint16(4);
  var inicioDaCmap = -1;
  for (var i = 0; i < tabelas; i++) {
    final registro = 12 + i * 16;
    final marca = String.fromCharCodes(dados.sublist(registro, registro + 4));
    if (marca == 'cmap') inicioDaCmap = bytes.getUint32(registro + 8);
  }
  expect(inicioDaCmap, greaterThan(0), reason: 'fonte sem tabela cmap');

  final caracteres = <int>{};
  final subtabelas = bytes.getUint16(inicioDaCmap + 2);
  for (var i = 0; i < subtabelas; i++) {
    final registro = inicioDaCmap + 4 + i * 8;
    final sub = inicioDaCmap + bytes.getUint32(registro + 4);
    final formato = bytes.getUint16(sub);
    if (formato == 4) {
      final segmentos = bytes.getUint16(sub + 6) ~/ 2;
      final baseDoInicio = sub + 16 + segmentos * 2;
      for (var s = 0; s < segmentos; s++) {
        final ultimo = bytes.getUint16(sub + 14 + s * 2);
        final primeiro = bytes.getUint16(baseDoInicio + s * 2);
        if (ultimo == 0xFFFF) continue;
        for (var c = primeiro; c <= ultimo; c++) {
          caracteres.add(c);
        }
      }
    } else if (formato == 12) {
      final grupos = bytes.getUint32(sub + 12);
      for (var g = 0; g < grupos; g++) {
        final base = sub + 16 + g * 12;
        final primeiro = bytes.getUint32(base);
        final ultimo = bytes.getUint32(base + 4);
        for (var c = primeiro; c <= ultimo; c++) {
          caracteres.add(c);
        }
      }
    }
  }
  return caracteres;
}
