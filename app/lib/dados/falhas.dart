import 'dart:async';

import 'package:flutter/foundation.dart';

import 'versao.dart';

/// Para onde vai o que quebrou no aparelho (estratégia de testes, seção 09).
///
/// A suíte cobre até o deploy; do outro lado, o que sobra é conseguir enxergar. O crash precisa
/// chegar **com a versão marcada** — o lançamento é escalonado (5%, 20%, todos), e comparar as
/// etapas é o que diz se a falha veio da versão nova.
abstract class RelatorDeFalhas {
  Future<void> registrar(Object erro, StackTrace pilha, {required String versao});
}

/// O que roda enquanto não existe projeto de crash reporting.
///
/// O Firebase (e com ele o Crashlytics) depende de uma conta que só o dono cria — está em
/// `docs/plano.md`, nas pendências de infra. Até lá a falha vai para o log do aparelho, que o
/// `adb logcat` e o Play Console mostram; trocar por Crashlytics é implementar esta interface e
/// mudar o provedor, sem tocar em mais nada.
class RelatorNoLog implements RelatorDeFalhas {
  const RelatorNoLog();

  @override
  Future<void> registrar(Object erro, StackTrace pilha, {required String versao}) async {
    debugPrint('[medeve v$versao] falha não tratada: $erro\n$pilha');
  }
}

/// Guarda o que recebeu — é o que os testes usam para provar que a falha chegou.
class RelatorAnotado implements RelatorDeFalhas {
  final List<({Object erro, String versao})> falhas = [];

  @override
  Future<void> registrar(Object erro, StackTrace pilha, {required String versao}) async {
    falhas.add((erro: erro, versao: versao));
  }
}

/// Liga as duas pontas por onde uma falha escapa no Flutter e manda as duas para o relator.
///
/// `FlutterError.onError` pega o que quebra dentro de um widget; `PlatformDispatcher.onError`,
/// o que escapa de um `Future` sem `catch` — a metade que some em silêncio e deixa a tela
/// parada sem ninguém saber por quê.
Future<void> ligarRelatorioDeFalhas(RelatorDeFalhas relator, VersaoDoApp versao) async {
  final numero = await versao.numero();

  final anterior = FlutterError.onError;
  FlutterError.onError = (detalhes) {
    unawaited(
      relator.registrar(detalhes.exception, detalhes.stack ?? StackTrace.current, versao: numero),
    );
    anterior?.call(detalhes);
  };

  PlatformDispatcher.instance.onError = (erro, pilha) {
    unawaited(relator.registrar(erro, pilha, versao: numero));
    // `true` não engole nada: diz ao Flutter que o erro já foi tratado por nós, e é o que
    // impede o processo de ser derrubado por um `Future` solto.
    return true;
  };
}
