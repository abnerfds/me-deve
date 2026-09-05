import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../inicio/tela_inicio.dart';
import 'tela_quitados.dart';

/// Liga `27e` à API.
class FluxoDeQuitados extends ConsumerStatefulWidget {
  const FluxoDeQuitados({required this.aoAbrirDevedor, required this.hoje, super.key});

  final ValueChanged<DevedorNaLista> aoAbrirDevedor;

  /// Injetado pela casca — a tela não lê o relógio (RN-061).
  final DateTime hoje;

  @override
  ConsumerState<FluxoDeQuitados> createState() => _FluxoDeQuitadosState();
}

class _FluxoDeQuitadosState extends ConsumerState<FluxoDeQuitados> {
  EstadoDoInicio _estado = EstadoDoInicio.carregando;
  ListaDeQuitados? _lista;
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
        _lista = lista;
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
    final lista = _lista;
    return TelaQuitados(
      estado: _estado,
      hoje: widget.hoje,
      quitados: lista?.devedores ?? const [],
      totalPagoFormatado: lista?.totalPagoFormatado ?? r'R$ 0,00',
      totalPagoCentavos: lista?.totalPagoCentavos ?? 0,
      quantidadeDeDividas: lista?.quantidadeDeDividas ?? 0,
      desde: lista?.desde,
      semInternet: _semInternet,
      falhasSeguidas: _falhasSeguidas,
      aoAbrirDevedor: widget.aoAbrirDevedor,
      aoVoltar: () => Navigator.of(context).maybePop(),
      aoTentarDeNovo: () => unawaited(_carregar()),
      aoFalarComSuporte: () => abrirSuporte(ref),
    );
  }
}
