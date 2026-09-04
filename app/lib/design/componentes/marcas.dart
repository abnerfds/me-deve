/// As marcas que a Figtree não desenha.
///
/// O desenho escreve `▲ ● ○ ✓ ✕` como texto, e no navegador isso funciona porque ele empresta o
/// glifo de outra fonte. A Figtree que vai no APK não tem nenhum dos cinco — conferido na cmap
/// dos cinco pesos —, então no aparelho eles saem como caixa vazia ou como glifo de uma fonte
/// qualquer do sistema, que muda de aparelho para aparelho. Aqui viram forma desenhada, no mesmo
/// tamanho e na mesma cor do desenho.
///
/// `✓` e `✕` não moram aqui: já existem em [Icones.confirmado] e [Icones.fechar].
library;

import 'package:flutter/material.dart';

import '../cores.dart';
import '../icones.dart';

/// O `▲` de "melhor mês" (`1k`): triângulo cheio, 12px, verde.
class MarcaDeAlta extends StatelessWidget {
  const MarcaDeAlta({this.lado = 9, this.cor, super.key});

  final double lado;

  /// Nulo herda o verde do tema — valor padrão de construtor precisa ser constante.
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(lado, lado * 0.86),
      painter: _Triangulo(cor ?? context.cores.acao),
    );
  }
}

class _Triangulo extends CustomPainter {
  const _Triangulo(this.cor);

  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final caminho = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(caminho, Paint()..color = cor);
  }

  @override
  bool shouldRepaint(_Triangulo anterior) => anterior.cor != cor;
}

/// O `●` e o `○` da legenda da rosca (`1k`): cheio para "Recebi", vazado para "Em aberto".
class PontoDaLegenda extends StatelessWidget {
  const PontoDaLegenda({required this.cor, this.cheio = true, super.key});

  final Color cor;
  final bool cheio;

  /// O tamanho vem do desenho: o ponto acompanha um texto de 13px.
  // `26a` — 8dp, e a borda do vazado em 2.
  static const _lado = 8.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _lado,
      height: _lado,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: cheio ? cor : null,
        border: cheio ? null : Border.all(color: cor, width: 2),
      ),
    );
  }
}
