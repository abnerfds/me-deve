import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/erros.dart';
import '../../design/componentes/inicio.dart';
import '../../estado/provedores.dart';
import 'tela_inicio.dart';

/// Carrega o Início e escolhe entre `5a`, `1f`, `11a` e `1m`.
///
/// Toda falha vira um dos dois textos de RN-160/RN-161 — servidor fora ou sem internet — e o
/// contador de falhas seguidas é o que faz "Falar com o suporte" aparecer na segunda (`1m`).
class FluxoDoInicio extends ConsumerStatefulWidget {
  const FluxoDoInicio({
    required this.aoAbrirDevedor,
    required this.aoNovaDivida,
    required this.aoAbrirQuitados,
    required this.aoAbrirTeo,
    required this.aoTrocarAba,
    super.key,
  });

  final ValueChanged<DevedorNaLista> aoAbrirDevedor;
  final VoidCallback aoNovaDivida;
  final VoidCallback aoAbrirQuitados;
  final VoidCallback aoAbrirTeo;
  final ValueChanged<Aba> aoTrocarAba;

  @override
  ConsumerState<FluxoDoInicio> createState() => _FluxoDoInicioState();
}

class _FluxoDoInicioState extends ConsumerState<FluxoDoInicio> {
  EstadoDoInicio _estado = EstadoDoInicio.carregando;
  PaginaDeDevedores? _pagina;
  bool _semInternet = false;
  int _falhasSeguidas = 0;

  @override
  void initState() {
    super.initState();
    unawaited(carregar());
  }

  Future<void> carregar() async {
    setState(() => _estado = EstadoDoInicio.carregando);
    try {
      final api = ref.read(devedoresApiProvider);
      final sessao = ref.read(sessaoProvider);
      final conta = ref.read(contaApiProvider);

      // RN-102 — um 401 no meio do uso renova sozinho, sem jogar o usuário para fora.
      final pagina = await sessao.comRenovacao(() => api.listar(), conta);
      if (!mounted) return;

      setState(() {
        _pagina = pagina;
        _falhasSeguidas = 0;
        _estado = (pagina == null || pagina.devedores.isEmpty)
            ? EstadoDoInicio.vazio
            : EstadoDoInicio.comDados;
      });
    } catch (bruto) {
      if (!mounted) return;
      final erro = traduzirFalha(bruto);
      setState(() {
        _falhasSeguidas++;
        _semInternet = erro is ErroDeRede && erro.semInternet;
        _estado = EstadoDoInicio.erro;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(perfilProvider);
    return TelaInicio(
      estado: _estado,
      nome: perfil?.nome ?? '',
      pagina: _pagina,
      // RN-152 — assinante Pro não vê nenhum anúncio; é o delta de `12a` para `5a`.
      mostrarAnuncio: !(perfil?.pro ?? false),
      anuncio: (perfil?.pro ?? false) ? null : ref.watch(anunciosProvider).faixa(),
      semInternet: _semInternet,
      falhasSeguidas: _falhasSeguidas,
      aoAbrirDevedor: widget.aoAbrirDevedor,
      aoNovaDivida: widget.aoNovaDivida,
      aoAbrirQuitados: widget.aoAbrirQuitados,
      aoAbrirTeo: widget.aoAbrirTeo,
      aoFalarComTeo: widget.aoAbrirTeo,
      aoTrocarAba: widget.aoTrocarAba,
      aoTentarDeNovo: () => unawaited(carregar()),
    );
  }
}
