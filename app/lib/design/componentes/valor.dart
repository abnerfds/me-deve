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
    this.entressinal = -0.5,
    this.entrelinha,
    this.proporcaoDosCentavos = 0.6,
    this.corDosCentavos,
    this.pesoDosCentavos,
    this.entressinalDosCentavos,
    super.key,
  });

  /// Já formatado pela API ou por `formatarDinheiro` — "R$ 982.654,32".
  final String formatado;

  final double tamanho;
  final Color cor;
  final FontWeight peso;

  /// O aperto entre os dígitos, que o desenho escolhe por tamanho: -0,5 no cartão de `27a`,
  /// -0,8 no topo de `27e` e -1 no herói de `27b`. Quanto maior o número, mais ele quer se
  /// fechar em bloco.
  final double entressinal;

  /// A caixa do número. Nula usa a que a Figtree dá naturalmente, que é o que os artboards
  /// medem em toda parte; `27b` é o único que declara outra — 1,15 no herói do detalhe.
  final double? entrelinha;

  /// O tamanho dos centavos em relação ao inteiro: 60% em `t27`, metade no topo verde (`36b`).
  final double proporcaoDosCentavos;

  /// `36b` — centavos num tom de apoio e mais leves que o inteiro. Nulos, herdam os do número.
  final Color? corDosCentavos;
  final FontWeight? pesoDosCentavos;

  /// `45a` — o aperto próprio dos centavos: -0,5 no total de 40 e -0,4 no herói de 34. Nulo, eles
  /// herdam o do número.
  final double? entressinalDosCentavos;

  @override
  Widget build(BuildContext context) {
    final (inteiro, centavos) = partesDoDinheiro(formatado);
    // A escada escolhe o tamanho pela contagem de dígitos, e não sabe da largura que sobrou nem
    // da fonte grande do sistema: a 360dp em 1,3× "R$ 982.654,32" pede 328 numa caixa de 284.
    // Sem isto o texto era **pintado para fora** — sem quebra, sem reticências e sem erro de
    // layout —, e o centavo simplesmente sumia na borda do cartão (RN-179).
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        // O estilo vai no `Text.rich`, e não no `TextSpan`: no span ele vira um filho do estilo
        // padrão, e quem lê `RichText.text.style` — o gate de cor, o teste — encontra o preto do
        // tema em vez da cor do valor.
        style: Tipos.valorEscalonado.copyWith(
          fontSize: tamanho,
          fontWeight: peso,
          color: cor,
          letterSpacing: entressinal,
          height: entrelinha,
        ),
        TextSpan(
          children: [
            TextSpan(text: inteiro),
            if (centavos.isNotEmpty)
              TextSpan(
                text: centavos,
                style: TextStyle(
                  fontSize: tamanho * proporcaoDosCentavos,
                  color: corDosCentavos,
                  fontWeight: pesoDosCentavos,
                  // O aperto é do número: nos centavos menores ele encostaria um no outro.
                  letterSpacing: entressinalDosCentavos ?? (corDosCentavos == null ? null : 0),
                ),
              ),
          ],
        ),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
      ),
    );
  }
}
