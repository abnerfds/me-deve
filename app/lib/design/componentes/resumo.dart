import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';

/// Uma barra do gráfico "Recebi por mês" (`1k`).
class MesDoGrafico {
  const MesDoGrafico({
    required this.rotulo,
    required this.valorFormatado,
    required this.centavos,
    this.corrente = false,
  });

  /// "abr", "mai"…
  final String rotulo;

  /// "320" — o valor escrito sobre a barra, sem o "R$": `26a` o põe sobre **todas** as barras,
  /// e seis cifrões numa linha seriam ruído. O leitor de tela recebe o valor cheio pelo rótulo
  /// do nó, que é onde o "R$" importa.
  final String valorFormatado;

  final int centavos;

  /// O mês corrente é o único em verde forte, com o valor acima.
  final bool corrente;
}

/// O gráfico "Recebi por mês" dentro da conversa (`4d`): seis barras, a corrente destacada, sem
/// título e baixo — ali ele ilustra a resposta do Téo. O Resumo tem o dele (`45a`).
class GraficoDeMeses extends StatelessWidget {
  const GraficoDeMeses({required this.meses, super.key});

  final List<MesDoGrafico> meses;

  @override
  Widget build(BuildContext context) {
    final maior = meses.fold<int>(0, (maximo, m) => math.max(maximo, m.centavos));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.circular(Medidas.espaco16),
        // Na conversa o card branco fica sobre outro branco: sem a borda ele some.
        border: Border.all(color: context.cores.divisor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 64,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < meses.length; i++) ...[
                  if (i > 0) const SizedBox(width: Medidas.espaco8),
                  Expanded(
                    child: _Barra(mes: meses[i], maior: maior),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `26a` — 4% dos 96dp do corpo do gráfico. É o fio que diz "este mês existe e ficou em zero";
/// abaixo disso ele some no fundo do cartão escuro.
const _minimoDaBarra = 96 * 0.04;

class _Barra extends StatelessWidget {
  const _Barra({required this.mes, required this.maior});

  final MesDoGrafico mes;
  final int maior;

  @override
  Widget build(BuildContext context) {
    // Mês sem recebimento ainda aparece no eixo, com um traço mínimo (RN-134).
    final fracao = maior == 0 ? 0.0 : mes.centavos / maior;
    final cor = mes.corrente ? context.cores.acao : context.cores.barraGrafico;

    return Semantics(
      container: true,
      label: '${mes.rotulo}: ${mes.valorFormatado}',
      excludeSemantics: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Flexible(
            // O mínimo do desenho é 4% **do corpo do gráfico** (96dp), e não da sobra depois do
            // valor e do rótulo: medido na sobra, o mês zerado saía com 2,4dp em vez de 3,8.
            // Daí a conta em dp.
            child: LayoutBuilder(
              builder: (context, limites) => Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  height: math.max(limites.maxHeight * fracao, _minimoDaBarra),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: cor,
                      // `26a` — 6 nos quatro cantos, e não o topo mais redondo que a base.
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            mes.rotulo,
            style: mes.corrente
                ? Tipos.rotuloDoMesCompacto.copyWith(
                    fontWeight: FontWeight.w700,
                    color: context.cores.acao,
                  )
                : Tipos.rotuloDoMesCompacto.copyWith(color: context.cores.textoSecundario),
          ),
        ],
      ),
    );
  }
}
