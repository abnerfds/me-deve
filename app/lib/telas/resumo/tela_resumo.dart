import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart' as api;

import '../../design/componentes/erro.dart';
import '../../design/componentes/extrato.dart';
import '../../design/componentes/inicio.dart';
import '../../design/cores.dart';
import '../../design/tipografia.dart';
import '../../estado/avisos.dart';
import '../inicio/tela_inicio.dart';

/// `45a` — o Resumo numa tela só: o total, o mês, o gráfico, o mês em números e o extrato.
///
/// O extrato não para no fim do mês: depois do escolhido, segue nos anteriores, cada um com o
/// seu cabeçalho. Anúncio aparece aqui e no Início, em nenhuma outra tela (RN-150).
class TelaResumo extends StatelessWidget {
  const TelaResumo({
    required this.estado,
    required this.hoje,
    required this.aoTrocarAba,
    required this.aoAbrirTeo,
    required this.aoTentarDeNovo,
    required this.aoEscolherMes,
    required this.aoAbrirDevedor,
    required this.aoVerAtrasados,
    this.extrato,
    this.mesEscolhido,
    this.mostrarAnuncio = true,
    this.anuncio,
    this.semInternet = false,
    this.falhasSeguidas = 0,
    this.aoFalarComSuporte,
    super.key,
  });

  final EstadoDoInicio estado;

  /// Injetado — a tela não lê o relógio (RN-061). Decide se a data leva o ano.
  final DateTime hoje;

  /// Presente quando [estado] é [EstadoDoInicio.comDados].
  final api.Extrato? extrato;

  /// O mês dos chips e do gráfico. Nulo é o mais novo.
  final api.MesDoExtrato? mesEscolhido;

  final ValueChanged<Aba> aoTrocarAba;

  /// `22a` — o Téo vive na barra de abas.
  final VoidCallback aoAbrirTeo;
  final VoidCallback aoTentarDeNovo;
  final ValueChanged<api.MesDoExtrato> aoEscolherMes;

  /// Tocar numa linha do extrato abre a dívida da pessoa.
  final ValueChanged<String> aoAbrirDevedor;

  /// A linha vermelha abre o Início nos atrasados.
  final VoidCallback aoVerAtrasados;

  final bool mostrarAnuncio;

  /// O criativo vindo da rede, quando já carregou.
  final Widget? anuncio;
  final bool semInternet;
  final int falhasSeguidas;
  final VoidCallback? aoFalarComSuporte;

  List<api.MesDoExtrato> get _meses => extrato?.meses ?? const [];

  @override
  Widget build(BuildContext context) {
    // Sem internet fica a tela de `1m`, a mesma do resto do app (decisão do dono).
    if (estado == EstadoDoInicio.erro && semInternet) {
      return TelaDeErro(
        semInternet: true,
        falhasSeguidas: falhasSeguidas,
        aoTentarDeNovo: aoTentarDeNovo,
        aoFalarComSuporte: aoFalarComSuporte,
      );
    }

    // RN-150 — conta nova não vê anúncio: não há o que monetizar, e o vazio fica limpo.
    final comAnuncio = mostrarAnuncio && estado == EstadoDoInicio.comDados && _meses.isNotEmpty;

    return Scaffold(
      backgroundColor: context.cores.folha,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
                children: [
                  SizedBox(
                    height: 34,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        header: true,
                        child: Text(
                          'Resumo',
                          style: Tipos.tituloDoResumo.copyWith(color: context.cores.texto),
                        ),
                      ),
                    ),
                  ),
                  ..._miolo(context),
                ],
              ),
            ),
            // O anúncio vem **acima** da barra (`45c`): a barra e o Téo ficam colados à borda,
            // Pro ou não.
            ReservaDoAviso(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (comAnuncio) BannerDeAnuncio(criativo: anuncio),
                  BarraDeAbas(
                    ativa: Aba.resumo,
                    aoTrocar: aoTrocarAba,
                    aoAbrirTeo: aoAbrirTeo,
                    // `22b` — alguém atrasado faz o Téo respirar mais rápido, como no Início.
                    teoApressado: (extrato?.devedoresAtrasados ?? 0) > 0,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _miolo(BuildContext context) {
    final extrato = this.extrato;
    if (estado == EstadoDoInicio.carregando || extrato == null) {
      if (estado == EstadoDoInicio.erro) {
        return [
          ErroDoResumo(
            falhasSeguidas: falhasSeguidas,
            aoTentarDeNovo: aoTentarDeNovo,
            aoFalarComSuporte: aoFalarComSuporte,
          ),
        ];
      }
      return const [EsqueletoDoResumo()];
    }

    final meses = _meses;
    if (meses.isEmpty) {
      // `45k` — conta nova: só o total, sem chips, gráfico nem extrato vazio.
      return [
        const SizedBox(height: 24),
        TotalDoResumo(formatado: extrato.totalAbertoFormatado),
        const SizedBox(height: 24),
        const ResumoDaContaNova(),
      ];
    }

    final escolhido = _escolhido(meses);
    final indice = meses.indexWhere((m) => m.ano == escolhido.ano && m.mes == escolhido.mes);
    final atrasados = extrato.devedoresAtrasados;

    return [
      const SizedBox(height: 24),
      TotalDoResumo(
        formatado: extrato.totalAbertoFormatado,
        atraso: atrasados == 0
            ? null
            : '${extrato.totalAtrasadoFormatado} atrasados com $atrasados '
                  '${atrasados == 1 ? 'pessoa' : 'pessoas'}',
        aoVerAtrasados: aoVerAtrasados,
      ),
      if (atrasados == 0) const SizedBox(height: 22),
      ChipsDeMes(
        meses: meses,
        escolhido: escolhido,
        aoEscolher: aoEscolherMes,
        anoAtual: hoje.year,
      ),
      const SizedBox(height: 18),
      GraficoDoMes(
        meses: meses,
        escolhido: escolhido,
        aoEscolher: aoEscolherMes,
        anoAtual: hoje.year,
      ),
      const SizedBox(height: 22),
      NumerosDoMes(mes: escolhido, anoAtual: hoje.year),
      const SizedBox(height: 20),
      Container(height: 2, color: context.cores.contorno),
      if (escolhido.movimentos.isEmpty) MesSemNada(nome: nomeDoMesComAno(escolhido, hoje.year)),
      ..._linhas(escolhido),
      for (final anterior in meses.skip(indice + 1))
        // Mês anterior sem nada não ganha cabeçalho: só o escolhido diz "Nada aconteceu".
        if (anterior.movimentos.isNotEmpty) ...[
          CabecalhoDoMes(mes: anterior, anoAtual: hoje.year),
          ..._linhas(anterior),
        ],
    ];
  }

  api.MesDoExtrato _escolhido(List<api.MesDoExtrato> meses) {
    final pedido = mesEscolhido;
    if (pedido == null) return meses.first;
    return meses.firstWhere(
      (m) => m.ano == pedido.ano && m.mes == pedido.mes,
      // O mês pedido pode ter saído do extrato numa recarga: volta para o mais novo.
      orElse: () => meses.first,
    );
  }

  Iterable<Widget> _linhas(api.MesDoExtrato mes) => mes.movimentos.map(
    (movimento) => LinhaDoExtrato(
      movimento: movimento,
      hoje: hoje,
      aoTocar: () => aoAbrirDevedor(movimento.devedorId),
    ),
  );
}
