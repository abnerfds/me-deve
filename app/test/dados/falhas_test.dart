import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/falhas.dart';
import 'package:medeve/dados/versao.dart';

/// O quarto ponto da instrumentação de "Depois do deploy": o que quebra no aparelho chega a
/// algum lugar, **com a versão marcada** — é ela que separa uma etapa do lançamento escalonado
/// da seguinte.
void main() {
  test('a falha de um widget chega ao relator com a versão instalada', () async {
    final relator = RelatorAnotado();
    final anterior = FlutterError.onError;
    addTearDown(() => FlutterError.onError = anterior);

    // ignore: prefer_const_constructors
    await ligarRelatorioDeFalhas(relator, VersaoFixa('4.5.6'));
    FlutterError.onError!(
      FlutterErrorDetails(exception: StateError('quebrou'), stack: StackTrace.current),
    );

    expect(relator.falhas.single.erro, isA<StateError>());
    expect(relator.falhas.single.versao, '4.5.6');
  });

  test('o erro solto de um Future também chega, e não derruba o processo', () async {
    final relator = RelatorAnotado();
    final anterior = PlatformDispatcher.instance.onError;
    addTearDown(() => PlatformDispatcher.instance.onError = anterior);

    // ignore: prefer_const_constructors
    await ligarRelatorioDeFalhas(relator, VersaoFixa('1.2.3'));
    // É a metade que some em silêncio: sem isto, a tela fica parada e ninguém sabe por quê.
    final tratado = PlatformDispatcher.instance.onError!(
      ArgumentError('sem catch'),
      StackTrace.current,
    );

    expect(tratado, isTrue);
    expect(relator.falhas.single.erro, isA<ArgumentError>());
    expect(relator.falhas.single.versao, '1.2.3');
  });

  test('o relator do aparelho escreve no log com a versão', () async {
    final linhas = <String>[];
    final anterior = debugPrint;
    addTearDown(() => debugPrint = anterior);
    debugPrint = (mensagem, {wrapWidth}) => linhas.add(mensagem ?? '');

    await const RelatorNoLog().registrar(StateError('falhou'), StackTrace.empty, versao: '9.9.9');

    expect(linhas.single, contains('[medeve v9.9.9]'));
    expect(linhas.single, contains('falhou'));
  });
}
