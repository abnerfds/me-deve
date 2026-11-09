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

  /// `52k` — um timer por cartão: some quando a janela de 5 minutos fecha.
  final _janelas = <Timer>[];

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
      _vigiarAsJanelas();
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

  void _vigiarAsJanelas() {
    for (final janela in _janelas) {
      janela.cancel();
    }
    _janelas
      ..clear()
      ..addAll([
        for (final quitacao in _lista?.quitacoesRecentes ?? const <QuitacaoNosQuitados>[])
          Timer(quitacao.expiraEm.difference(DateTime.now()), () => _tirar(quitacao.journalId)),
      ]);
  }

  void _tirar(String journalId) {
    if (!mounted) return;
    // Lista nova, e não `removeWhere`: sem o campo (servidor antigo), o padrão é `const []`.
    // Só há cartão com a lista lida.
    final lista = _lista!;
    setState(
      () => lista.quitacoesRecentes = [
        for (final q in lista.quitacoesRecentes)
          if (q.journalId != journalId) q,
      ],
    );
  }

  @override
  void dispose() {
    for (final janela in _janelas) {
      janela.cancel();
    }
    super.dispose();
  }

  /// `52k` — "Desfazer quitação": a pessoa sai daqui e volta à lista principal.
  ///
  /// O mesmo controle do detalhe (`desfazeresProvider`): o toast da quitação e este cartão
  /// são do mesmo journal, e o segundo toque levaria 410.
  Future<void> _desfazer(String journalId) async {
    final saidos = ref.read(desfazeresProvider);
    if (saidos.feitos.contains(journalId)) {
      _tirar(journalId);
      return;
    }
    if (!saidos.noAr.add(journalId)) return;
    final avisos = ref.read(avisosProvider);
    final raiz = Overlay.of(context, rootOverlay: true);
    final mudou = ref.read(dadosMudaramProvider.notifier);
    try {
      await chamarApi(ref, () => ref.read(devedoresApiProvider).desfazer(journalId));
      saidos.feitos.add(journalId);
      avisos.mostrarNo(raiz, 'Desfeito');
      _tirar(journalId);
      // O sinal relê esta lista (e as abas): ver `build`.
      mudou.state++;
    } catch (bruto) {
      avisos.mostrarNo(raiz, FalhaNaTela.de(bruto).mensagem);
      _tirar(journalId);
      if (!mounted) return;
      await _carregar();
    } finally {
      saidos.noAr.remove(journalId);
    }
  }

  @override
  Widget build(BuildContext context) {
    // RN-120 — um desfazer feito em outra tela (o detalhe aberto daqui, o toast da quitação):
    // sem reler, a pessoa seguia listada como quitada, com o cartão de uma quitação desfeita.
    ref.listen<int>(dadosMudaramProvider, (_, _) => unawaited(_carregar()));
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
      quitacoes: lista?.quitacoesRecentes ?? const [],
      aoDesfazerQuitacao: (journalId) => unawaited(_desfazer(journalId)),
    );
  }
}
