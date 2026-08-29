import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../inicio/tela_inicio.dart';
import 'tela_quitados.dart';

/// Liga `11c` à API.
class FluxoDeQuitados extends ConsumerStatefulWidget {
  const FluxoDeQuitados({required this.aoAbrirDevedor, super.key});

  final ValueChanged<DevedorNaLista> aoAbrirDevedor;

  @override
  ConsumerState<FluxoDeQuitados> createState() => _FluxoDeQuitadosState();
}

class _FluxoDeQuitadosState extends ConsumerState<FluxoDeQuitados> {
  EstadoDoInicio _estado = EstadoDoInicio.carregando;
  List<DevedorNaLista> _quitados = const [];
  bool _semInternet = false;
  int _falhasSeguidas = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
  }

  Future<void> _carregar() async {
    setState(() => _estado = EstadoDoInicio.carregando);
    try {
      final lista = await chamarApi(ref, () => ref.read(devedoresApiProvider).listarQuitados());
      if (!mounted) return;
      setState(() {
        _quitados = lista ?? const [];
        _falhasSeguidas = 0;
        _estado = EstadoDoInicio.comDados;
      });
    } catch (bruto) {
      if (!mounted) return;
      final falha = FalhaNaTela.de(bruto);
      setState(() {
        _semInternet = falha.semInternet;
        _falhasSeguidas++;
        _estado = EstadoDoInicio.erro;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return TelaQuitados(
      estado: _estado,
      quitados: _quitados,
      semInternet: _semInternet,
      falhasSeguidas: _falhasSeguidas,
      aoAbrirDevedor: widget.aoAbrirDevedor,
      aoVoltar: () => Navigator.of(context).maybePop(),
      aoTentarDeNovo: () => unawaited(_carregar()),
      aoFalarComSuporte: () => abrirSuporte(ref),
    );
  }
}
