import 'package:flutter/material.dart';

import '../../dados/dinheiro.dart';
import '../tipografia.dart';

/// `t27`, regra 2 — o valor grande: inteiro no tamanho da escada, centavos a 60%, mesma linha.
///
/// Nunca quebra: `maxLines: 1` com `softWrap: false`. Um valor que quebra vira dois números —
/// foi assim que "R$ 982.654,3" apareceu com o "2" sozinho na linha de baixo.
///
/// O tamanho não é escolhido aqui: quem chama passa o da tela (o cartão de `27a` usa 23, o
/// herói de `27b` usa a escada de 40) — o que este componente garante é a proporção e a linha
/// única.
class ValorGrande extends StatelessWidget {
  const ValorGrande({
    required this.formatado,
    required this.tamanho,
    required this.cor,
    this.peso = FontWeight.w800,
    super.key,
  });

  /// Já formatado pela API ou por `formatarDinheiro` — "R$ 982.654,32".
  final String formatado;

  final double tamanho;
  final Color cor;
  final FontWeight peso;

  @override
  Widget build(BuildContext context) {
    final (inteiro, centavos) = partesDoDinheiro(formatado);
    return Text.rich(
      // O estilo vai no `Text.rich`, e não no `TextSpan`: no span ele vira um filho do estilo
      // padrão, e quem lê `RichText.text.style` — o gate de cor, o teste — encontra o preto do
      // tema em vez da cor do valor.
      style: Tipos.valorEscalonado.copyWith(fontSize: tamanho, fontWeight: peso, color: cor),
      TextSpan(
        children: [
          TextSpan(text: inteiro),
          if (centavos.isNotEmpty)
            TextSpan(
              text: centavos,
              style: TextStyle(fontSize: tamanho * 0.6),
            ),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.visible,
    );
  }
}
