import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../cores.dart';
import '../tipografia.dart';
import 'orbe_do_teo.dart';

/// `29c` — a abertura: o verde da marca na tela toda, com o Téo e o nome lado a lado.
///
/// O Android 12+ desenha a própria abertura antes do Flutter, e ela só tem lugar para uma cor e
/// um ícone. Por isso a do sistema é só o verde, sem ícone, e esta continua dela: o Téo e o
/// nome entram aqui, sem salto de cor.
class Abertura extends StatefulWidget {
  const Abertura({this.aoTerminarAEntrada, super.key});

  /// `teoAppear` — 0,9s.
  static const duracao = Duration(milliseconds: 900);

  /// Avisa quando a entrada pousou. O app segura a abertura até aqui, para a entrada não ser
  /// cortada no meio quando a sessão carrega rápido.
  final VoidCallback? aoTerminarAEntrada;

  @override
  State<Abertura> createState() => _AberturaState();
}

class _AberturaState extends State<Abertura> with SingleTickerProviderStateMixin {
  late final AnimationController _entrada = AnimationController(
    vsync: this,
    duration: Abertura.duracao,
  )..addStatusListener(_aoMudarDeStatus);

  void _aoMudarDeStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    // Com o movimento desligado, o fim chega dentro de `didChangeDependencies` — no meio do
    // build, onde o `setState` de quem escuta é proibido. O aviso sai logo depois.
    scheduleMicrotask(() {
      if (mounted) widget.aoTerminarAEntrada?.call();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_entrada.isDismissed) return;
    // Movimento desligado: o grupo já aparece no lugar — e o fim da entrada é agora.
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrada.value = 1;
    } else {
      _entrada.forward();
    }
  }

  @override
  void dispose() {
    _entrada.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      // `Material`, e não só a cor: sem ele o texto não tem estilo padrão e sai sublinhado.
      child: Material(
        color: CoresDaMarca.verde,
        child: Center(
          child: AnimatedBuilder(
            animation: _entrada,
            builder: (context, grupo) {
              final t = _entrada.value;
              // `teoAppear` vale para o grupo todo: 0,55 → 1,1 → 1, aparecendo nos primeiros 14%.
              final subida = _trecho(t, 0, 0.14);
              return Opacity(
                opacity: subida,
                child: Transform.scale(
                  scale: t < 0.14 ? 0.55 + 0.55 * subida : 1.1 - 0.1 * _trecho(t, 0.14, 0.26),
                  child: grupo,
                ),
              );
            },
            child: Semantics(
              label: 'Me Deve',
              excludeSemantics: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const OrbeDoTeo(estado: EstadoDoTeo.repouso, lado: 72, sobreVerde: true),
                  const SizedBox(width: 18),
                  Text(
                    'Me Deve',
                    style: Tipos.nomeDaAbertura.copyWith(color: CoresDaMarca.sobreVerde),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// `cubic-bezier(.2,.8,.2,1)` — no CSS a curva vale em cada trecho entre duas paradas, e não
  /// na animação inteira: o grupo salta e assenta em cada um.
  static const _curva = Cubic(0.2, 0.8, 0.2, 1);

  /// Quanto do trecho `[de, ate]` já andou, com a curva.
  static double _trecho(double t, double de, double ate) =>
      _curva.transform(((t - de) / (ate - de)).clamp(0.0, 1.0));
}
