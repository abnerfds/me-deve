import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/anuncios_do_dispositivo.dart';
import '../../design/componentes/inicio.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../inicio/tela_inicio.dart';
import 'tela_resumo.dart';

/// Liga `45a` à API.
class FluxoDoResumo extends ConsumerStatefulWidget {
  const FluxoDoResumo({
    required this.hoje,
    required this.aoAbrirDevedor,
    required this.aoVerAtrasados,
    required this.aoTrocarAba,
    required this.aoAbrirTeo,
    super.key,
  });

  /// Injetado pela casca — a tela não lê o relógio (RN-061).
  final DateTime hoje;

  /// Uma linha do extrato abre a dívida da pessoa.
  final ValueChanged<String> aoAbrirDevedor;

  /// A linha vermelha abre o Início nos atrasados.
  final VoidCallback aoVerAtrasados;
  final ValueChanged<Aba> aoTrocarAba;

  /// `22a` — o Téo na barra de abas.
  final VoidCallback aoAbrirTeo;

  @override
  ConsumerState<FluxoDoResumo> createState() => _FluxoDoResumoState();
}

class _FluxoDoResumoState extends ConsumerState<FluxoDoResumo> {
  EstadoDoInicio _estado = EstadoDoInicio.carregando;
  Extrato? _extrato;
  MesDoExtrato? _mesEscolhido;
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
      final extrato = await chamarApi(ref, () => ref.read(devedoresApiProvider).extrato());
      if (!mounted) return;
      setState(() {
        _extrato = extrato;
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
    final pro = ref.watch(perfilProvider)?.pro ?? false;
    return TelaResumo(
      estado: _estado,
      hoje: widget.hoje,
      extrato: _extrato,
      mesEscolhido: _mesEscolhido,
      // RN-152 — assinante não vê anúncio nenhum.
      mostrarAnuncio: !pro,
      anuncio: pro ? null : ref.watch(anunciosProvider).faixa(LugarDaFaixa.resumo),
      semInternet: _semInternet,
      falhasSeguidas: _falhasSeguidas,
      aoEscolherMes: (mes) => setState(() => _mesEscolhido = mes),
      aoAbrirDevedor: widget.aoAbrirDevedor,
      aoVerAtrasados: widget.aoVerAtrasados,
      aoTrocarAba: widget.aoTrocarAba,
      aoAbrirTeo: widget.aoAbrirTeo,
      aoTentarDeNovo: () => unawaited(_carregar()),
      aoFalarComSuporte: () => abrirSuporte(ref),
    );
  }
}
