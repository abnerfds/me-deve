import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'botoes.dart';
import '../cores.dart';
import '../medidas.dart';
import 'marcas.dart';
import '../tipografia.dart';

/// Um dos dois cartões pequenos do topo do Resumo (`1k`).
class CartaoDeNumero extends StatelessWidget {
  const CartaoDeNumero({
    required this.rotulo,
    required this.numero,
    required this.rodape,
    required this.corDoNumero,
    required this.corDoRodape,
    this.comMarcaDeAlta = false,
    super.key,
  });

  final String rotulo;
  final String numero;

  /// "melhor mês" ou "1 atrasado". Vazio esconde a linha.
  final String rodape;

  /// O `▲` de "melhor mês" (`1k`), desenhado antes do texto. A Figtree não tem o glifo, então
  /// escrevê-lo daria uma caixa vazia — ver `marcas.dart`.
  final bool comMarcaDeAlta;

  final Color corDoNumero;
  final Color corDoRodape;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: Medidas.raioCampoBorda,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: Tipos.rotuloDoSaldo, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            numero,
            style: Tipos.numeroDoResumo.copyWith(color: corDoNumero),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (rodape.isNotEmpty)
            Row(
              children: [
                if (comMarcaDeAlta) ...[
                  MarcaDeAlta(cor: corDoRodape),
                  const SizedBox(width: Medidas.espaco4),
                ],
                Flexible(
                  child: Text(
                    rodape,
                    style: Tipos.statusDoCard.copyWith(color: corDoRodape),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A rosca de "% recebido" do Resumo (`1k`): 110dp, traço de 14, cantos arredondados.
class RoscaDoResumo extends StatelessWidget {
  const RoscaDoResumo({required this.percentual, this.lado = 110, super.key});

  final int percentual;
  final double lado;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$percentual por cento do emprestado já recebido',
      excludeSemantics: true,
      child: SizedBox(
        width: lado,
        height: lado,
        child: CustomPaint(
          painter: _PintorDaRosca(
            percentual: percentual,
            corDaTrilha: context.cores.divisor,
            corDoArco: context.cores.acao,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$percentual%', style: Tipos.percentualDaRosca),
                Text(
                  'recebido',
                  style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Quanto do círculo o arco cobre, em radianos (`1k`).
///
/// Fora do pintor porque é a única decisão dele: 0% não desenha arco nenhum, 100% fecha a volta,
/// e valor fora da faixa não estoura o desenho — a API manda inteiro, mas um dia pode mandar 140
/// por bug, e a tela não pode virar uma espiral.
double varreduraDoArco(int percentual) =>
    percentual <= 0 ? 0 : 2 * math.pi * (percentual.clamp(0, 100) / 100);

class _PintorDaRosca extends CustomPainter {
  const _PintorDaRosca({
    required this.percentual,
    required this.corDaTrilha,
    required this.corDoArco,
  });

  final int percentual;

  /// As cores vêm prontas: um `CustomPainter` não tem `context`, e a paleta depende do tema.
  final Color corDaTrilha;
  final Color corDoArco;

  @override
  void paint(Canvas canvas, Size size) {
    const traco = 14.0;
    final centro = Offset(size.width / 2, size.height / 2);
    // `1k` — a rosca é r=45 dentro dos 110, não um anel que encosta na borda.
    final raio = size.width * 45 / 110;

    final trilha = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = traco
      ..color = corDaTrilha;
    canvas.drawCircle(centro, raio, trilha);

    final varredura = varreduraDoArco(percentual);
    if (varredura == 0) return;

    final arco = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = traco
      ..strokeCap = StrokeCap.round
      ..color = corDoArco;
    canvas.drawArc(
      Rect.fromCircle(center: centro, radius: raio),
      -math.pi / 2,
      varredura,
      false,
      arco,
    );
  }

  @override
  bool shouldRepaint(_PintorDaRosca anterior) =>
      anterior.percentual != percentual ||
      anterior.corDaTrilha != corDaTrilha ||
      anterior.corDoArco != corDoArco;
}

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

  /// "R$ 320" — só o mês corrente mostra o valor acima da barra.
  final String valorFormatado;

  final int centavos;

  /// O mês corrente é o único em verde forte, com o valor acima.
  final bool corrente;
}

/// O gráfico "Recebi por mês" (`1k`): seis barras, a corrente destacada.
class GraficoDeMeses extends StatelessWidget {
  const GraficoDeMeses({required this.meses, this.compacto = false, super.key});

  final List<MesDoGrafico> meses;

  /// Dentro da conversa (`4d`) o gráfico entra sem título e mais baixo: ali ele ilustra a
  /// resposta do Téo, não é a tela do Resumo.
  final bool compacto;

  @override
  Widget build(BuildContext context) {
    final maior = meses.fold<int>(0, (maximo, m) => math.max(maximo, m.centavos));

    return Container(
      width: double.infinity,
      padding: compacto
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 14)
          : const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.circular(compacto ? Medidas.espaco16 : Medidas.raioCardGrande),
        // Na conversa o card branco fica sobre outro branco: sem a borda ele some.
        border: compacto ? Border.all(color: context.cores.divisor) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!compacto) ...[
            Text('Recebi por mês', style: Tipos.tituloDaLista),
            const SizedBox(height: Medidas.espaco12),
          ],
          SizedBox(
            height: compacto ? 64 : 90,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < meses.length; i++) ...[
                  if (i > 0) SizedBox(width: compacto ? Medidas.espaco8 : Medidas.espaco12),
                  Expanded(
                    child: _Barra(mes: meses[i], maior: maior, compacto: compacto),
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

class _Barra extends StatelessWidget {
  const _Barra({required this.mes, required this.maior, this.compacto = false});

  final MesDoGrafico mes;
  final int maior;
  final bool compacto;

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
          // Na conversa o valor já está escrito no balão logo acima do gráfico (`4d`).
          if (mes.corrente && !compacto)
            Text(
              mes.valorFormatado,
              style: Tipos.valorDoMes,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          SizedBox(height: compacto ? 3 : Medidas.espaco4),
          Flexible(
            child: FractionallySizedBox(
              heightFactor: fracao.clamp(0.02, 1.0),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: cor,
                  borderRadius: compacto
                      ? BorderRadius.circular(6)
                      : const BorderRadius.vertical(
                          top: Radius.circular(8),
                          bottom: Radius.circular(4),
                        ),
                ),
              ),
            ),
          ),
          SizedBox(height: compacto ? 3 : Medidas.espaco4),
          Text(
            mes.rotulo,
            style: mes.corrente
                ? Tipos.minimoForte.copyWith(color: context.cores.acao)
                : Tipos.minimo.copyWith(color: context.cores.textoSecundario),
          ),
        ],
      ),
    );
  }
}

/// Uma linha da lista "Quem está atrasado" (`1k`), com o atalho "Cobrar →".
class LinhaDeAtrasado extends StatelessWidget {
  const LinhaDeAtrasado({
    required this.nome,
    required this.inicial,
    required this.detalhe,
    required this.aoCobrar,
    super.key,
  });

  final String nome;
  final String inicial;

  /// "R$ 450 · 12 dias de atraso".
  final String detalhe;

  final VoidCallback aoCobrar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Cobrar $nome, $detalhe',
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoCobrar,
      excludeSemantics: true,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioCampo,
        child: InkWell(
          onTap: aoCobrar,
          borderRadius: Medidas.raioCampoBorda,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.cores.containerVermelho,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  // Avatar de 40, não o de 46 do card: a inicial acompanha e sai em 16/700.
                  child: Text(
                    inicial,
                    style: Tipos.inicialMenor.copyWith(color: context.cores.erro),
                  ),
                ),
                const SizedBox(width: Medidas.espaco12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nome,
                        style: Tipos.itemDeMenu,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        detalhe,
                        style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Medidas.espaco8),
                Text('Cobrar →', style: Tipos.linkDeCobrar),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
