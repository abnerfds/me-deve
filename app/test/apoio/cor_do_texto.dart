import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A cor com que um texto é **pintado**, e não a que está escrita no estilo dele.
///
/// Desde que a paleta virou tema (`16e`), os estilos de `Tipos` não carregam cor: ela vem do
/// `textTheme` e é herdada pelo `DefaultTextStyle`. Um teste que lê `style.color` passa a ver
/// `null` — que não quer dizer "sem cor", quer dizer "a cor do tema". Aqui a herança é resolvida
/// do mesmo jeito que o Flutter a resolve ao pintar, então a asserção continua valendo nas duas
/// peles.
Color? corDoTexto(WidgetTester tester, Finder texto) {
  final widget = tester.widget<Text>(texto);
  final herdado = DefaultTextStyle.of(tester.element(texto)).style;
  return herdado.merge(widget.style).color;
}
