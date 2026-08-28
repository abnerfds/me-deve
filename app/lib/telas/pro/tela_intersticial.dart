import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../../design/icones.dart';

/// `1j` — o intersticial. Sempre **depois** da ação, nunca antes (RN-151).
///
/// O "✕" está lá desde o primeiro segundo: a pessoa fecha quando quiser. O contador só diz
/// quando o anúncio se fecha sozinho.
class TelaIntersticial extends StatefulWidget {
  const TelaIntersticial({
    required this.aoFechar,
    this.segundos = 5,
    this.criativo,
    super.key,
  });

  final VoidCallback aoFechar;

  /// Quanto tempo até fechar sozinho.
  final int segundos;

  /// O criativo da rede. Sem ele fica o retângulo listrado do desenho.
  final Widget? criativo;

  @override
  State<TelaIntersticial> createState() => _TelaIntersticialState();
}

class _TelaIntersticialState extends State<TelaIntersticial> {
  late int _restante = widget.segundos;
  Timer? _relogio;

  @override
  void initState() {
    super.initState();
    _relogio = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_restante <= 1) {
        _relogio?.cancel();
        widget.aoFechar();
        return;
      }
      setState(() => _restante -= 1);
    });
  }

  @override
  void dispose() {
    _relogio?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Cores.texto,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 70, 20, 20),
                child: widget.criativo ?? const _CriativoDeExemplo(),
              ),
            ),
            Positioned(
              top: 22,
              left: 20,
              child: ExcludeSemantics(
                child: Text('Anúncio · fecha em ${_restante}s', style: Tipos.rotuloDeAnuncio),
              ),
            ),
            Positioned(
              top: 14,
              right: 14,
              child: Semantics(
                container: true,
                button: true,
                label: 'Fechar anúncio',
                excludeSemantics: true,
                child: InkResponse(
                  onTap: widget.aoFechar,
                  radius: Medidas.alvoMinimo / 2,
                  child: Container(
                    width: Medidas.alvoMinimo,
                    height: Medidas.alvoMinimo,
                    decoration: const BoxDecoration(
                      color: Color(0x26FFFFFF),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(Icones.fechar.desenho, size: 20, color: Cores.branco),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// O espaço do criativo enquanto a rede não entrega o anúncio.
class _CriativoDeExemplo extends StatelessWidget {
  const _CriativoDeExemplo();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF3A3B3E),
          borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
        ),
        alignment: Alignment.center,
        child: Text('anúncio', style: Tipos.rotuloDeAnuncio),
      ),
    );
  }
}
