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

/// Liga `1k` à API.
class FluxoDoResumo extends ConsumerStatefulWidget {
  const FluxoDoResumo({
    required this.aoCobrar,
    required this.aoTrocarAba,
    required this.aoAbrirTeo,
    super.key,
  });

  /// "Cobrar →" na linha de quem está atrasado.
  final ValueChanged<DevedorAtrasado> aoCobrar;
  final ValueChanged<Aba> aoTrocarAba;

  /// `22a` — o Téo na barra de abas.
  final VoidCallback aoAbrirTeo;

  @override
  ConsumerState<FluxoDoResumo> createState() => _FluxoDoResumoState();
}

class _FluxoDoResumoState extends ConsumerState<FluxoDoResumo> {
  EstadoDoInicio _estado = EstadoDoInicio.carregando;
  Resumo? _resumo;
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
      final resumo = await chamarApi(ref, () => ref.read(devedoresApiProvider).resumo());
      if (!mounted) return;
      setState(() {
        _resumo = resumo;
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
    final perfil = ref.watch(perfilProvider);
    return TelaResumo(
      estado: _estado,
      resumo: _resumo,
      // RN-152 — assinante não vê anúncio nenhum.
      mostrarAnuncio: !(perfil?.pro ?? false),
      anuncio: (perfil?.pro ?? false)
          ? null
          : ref.watch(anunciosProvider).faixa(LugarDaFaixa.resumo),
      semInternet: _semInternet,
      falhasSeguidas: _falhasSeguidas,
      aoCobrar: widget.aoCobrar,
      aoTrocarAba: widget.aoTrocarAba,
      // `26a`, regra 2 — os três blocos que têm destino abrem a lista. É o Início: RN-071 já
      // ordena atrasados primeiro, então quem chega por "Quem está atrasado" cai em cima deles.
      aoVerEmAberto: () => widget.aoTrocarAba(Aba.inicio),
      aoVerDevedoresAtivos: () => widget.aoTrocarAba(Aba.inicio),
      aoVerAtrasados: () => widget.aoTrocarAba(Aba.inicio),
      aoAbrirTeo: widget.aoAbrirTeo,
      aoTentarDeNovo: () => unawaited(_carregar()),
      aoFalarComSuporte: () => abrirSuporte(ref),
    );
  }
}
