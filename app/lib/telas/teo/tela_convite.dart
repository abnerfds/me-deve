import 'package:flutter/material.dart';

import '../../design/componentes/orbe_do_teo.dart';
import '../../design/componentes/botoes.dart';
import '../../design/componentes/sheet.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `4f` — o Téo para quem não é Pro: convite, não bloqueio (RN-144).
///
/// Os três comandos grátis deixam a pessoa sentir o valor antes de pagar. Enquanto sobrar
/// comando, "Usar comando grátis" continua ali.
class ConviteDoTeo extends StatelessWidget {
  const ConviteDoTeo({
    required this.usados,
    required this.aoAssinar,
    required this.aoUsarComandoGratis,
    this.mesGratis = true,
    this.total = 3,
    super.key,
  });

  /// Quantos dos comandos grátis de hoje já foram gastos.
  final int usados;
  final int total;

  final VoidCallback aoAssinar;
  final VoidCallback aoUsarComandoGratis;

  /// Falso para quem já usou o mês grátis: o botão não o promete.
  final bool mesGratis;

  bool get _acabaram => usados >= total;

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      children: [
        const Center(child: OrbeDoTeo(estado: EstadoDoTeo.repouso, lado: 72)),
        const SizedBox(height: Medidas.espaco16),
        Text(
          'Esse é o Téo. Diga: "Anota que o Carlos pagou 100"',
          style: Tipos.tituloDoConvite,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: Medidas.espaco16),
        Text(
          'O Téo registra pagamentos, cria dívidas, responde perguntas e cobra por você. '
          'Experimente $total comandos grátis — depois, faz parte do Pro.',
          style: Tipos.corpoDoConvite,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: Medidas.espaco16),
        _Pontos(usados: usados, total: total),
        const SizedBox(height: Medidas.espaco8),
        Center(
          child: Text(
            _acabaram
                ? 'Seus comandos grátis de hoje acabaram'
                : '$usados de $total comandos grátis usados',
            style: Tipos.minimo,
          ),
        ),
        const SizedBox(height: Medidas.espaco16),
        BotaoMeDeve.primario(
          rotulo: mesGratis ? 'Assinar Pro · 1 mês grátis' : 'Assinar Pro',
          rotuloMenor: true,
          aoTocar: aoAssinar,
        ),
        const SizedBox(height: Medidas.espaco16),
        Center(
          child: BotaoDeTexto(
            rotulo: 'Usar comando grátis',
            cor: context.cores.textoSecundario,
            aoTocar: _acabaram ? null : aoUsarComandoGratis,
          ),
        ),
      ],
    );
  }
}

/// Os pontinhos que mostram quantos comandos sobraram (`4f`).
class _Pontos extends StatelessWidget {
  const _Pontos({required this.usados, required this.total});

  final int usados;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$usados de $total comandos grátis usados',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: Medidas.espaco8),
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: i < usados ? context.cores.acao : context.cores.divisor,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
