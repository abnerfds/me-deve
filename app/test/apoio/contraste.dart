import 'dart:math' as math;
import 'dart:ui';

double _luminancia(Color cor) {
  double canal(double bruto) =>
      bruto <= 0.03928 ? bruto / 12.92 : math.pow((bruto + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * canal(cor.r) + 0.7152 * canal(cor.g) + 0.0722 * canal(cor.b);
}

double contraste(Color a, Color b) {
  final la = _luminancia(a);
  final lb = _luminancia(b);
  final claro = la > lb ? la : lb;
  final escuro = la > lb ? lb : la;
  return (claro + 0.05) / (escuro + 0.05);
}
