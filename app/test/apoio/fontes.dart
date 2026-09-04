import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// As fontes do app dentro do teste.
///
/// Sem elas cada glifo é um quadrado de um `em`, e qualquer medida de largura de texto vira
/// ficção: "melhor mês" pede 169dp onde a Figtree pede 99. Vale para o golden, que sem fonte é
/// uma parede de caixas, e para todo teste que afirme que algo **cabe**.
///
/// A lista sai do `FontManifest.json`, que é o que o próprio app usa em produção: assim ninguém
/// precisa lembrar de acrescentar a fonte nova aqui.
Future<void> carregarFontes() async {
  final manifesto = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;

  for (final familia in manifesto.cast<Map<String, dynamic>>()) {
    final carregador = FontLoader(familia['family'] as String);
    for (final fonte in (familia['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      carregador.addFont(rootBundle.load(fonte['asset'] as String));
    }
    await carregador.load();
  }
}
