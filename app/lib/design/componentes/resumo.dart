import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'botoes.dart';
import '../../dados/dinheiro.dart';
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
    this.fundo,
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

  /// Nulo pinta a superfície. Dentro de um bloco tocável, transparente — ver acima.
  final Color? fundo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$rotulo: $numero${rodape.isEmpty ? '' : ', $rodape'}',
      excludeSemantics: true,
      child: _corpo(context),
    );
  }

  Widget _corpo(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16, vertical: 14),
      decoration: BoxDecoration(
        // Transparente dentro de um bloco tocável: o `Material` de lá já pinta a superfície, e
        // um fundo opaco aqui cobria o respingo do toque, que é desenhado atrás do filho.
        color: fundo ?? context.cores.superficie,
        borderRadius: const BorderRadius.all(Radius.circular(Medidas.raioCard)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rotulo,
            // `26a` — 13/600, e o cinza secundário: o rótulo recua e o número manda.
            style: Tipos.rotuloDoCartao.copyWith(color: context.cores.textoSecundario),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          // `26a` — o número e o que o acompanha dividem a linha: eram três faixas empilhadas,
          // e o cartão ficava 13dp mais alto que o desenho.
          //
          // `Wrap`, e não `Row`: o desenho mostra "36 · 19 atrasados", que cabe folgado, mas
          // "R$ 320 · ▲ melhor mês" não cabe nos 149 do cartão — numa `Row` os dois saíam
          // truncados ("R$ 3…", "▲ melhor …"). Aqui o rodapé desce quando não couber, e nenhum
          // dos dois perde caractere.
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: Medidas.espaco8,
            children: [
              Text(
                numero,
                style: Tipos.numeroDoResumo.copyWith(color: corDoNumero),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (rodape.isNotEmpty)
                // A marca entra **dentro** do texto, e não como irmã dele: um `CustomPaint`
                // solto numa linha alinhada pela base não tem base para oferecer, e derruba o
                // `IntrinsicHeight` que iguala a altura dos dois cartões.
                Text.rich(
                  TextSpan(
                    children: [
                      if (comMarcaDeAlta) ...[
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: MarcaDeAlta(cor: corDoRodape),
                        ),
                        const WidgetSpan(child: SizedBox(width: Medidas.espaco4)),
                      ],
                      TextSpan(text: rodape),
                    ],
                  ),
                  style: Tipos.rodapeDoCartao.copyWith(color: corDoRodape),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Um item da legenda da rosca (`26a`): rótulo pequeno em cima, valor grande embaixo.
///
/// Empilhado, e não lado a lado como antes: rótulo e valor disputavam os 216 da coluna, e quem
/// perdia era o valor — "R$ 1.008.8…". Assim o número tem a largura toda e cabe inteiro.
class ItemDaLegenda extends StatelessWidget {
  const ItemDaLegenda({
    required this.rotulo,
    required this.valor,
    this.ponto,
    this.cor,
    this.aoTocar,
    this.rotuloDeAcao,
    this.folgaDeToque = EdgeInsets.zero,
    super.key,
  });

  final String rotulo;
  final String valor;

  /// O `●`/`○` da legenda, desenhado — a Figtree não tem nenhum dos dois (ver `marcas.dart`).
  final Widget? ponto;

  /// A cor do valor. Nulo usa a do texto principal.
  final Color? cor;

  /// RN-136 — só o item que tem lista para abrir é tocável. Nos outros isto é nulo, e o item
  /// não vira alvo nem nó de botão para o leitor de tela.
  final VoidCallback? aoTocar;
  final String? rotuloDeAcao;

  /// O que falta para o alvo chegar aos 48dp do Material — o rótulo e o valor somam 39.
  ///
  /// Entra **dentro** do fluxo, ocupando espaço de verdade. Estender o alvo por fora, com um
  /// `Positioned` negativo, deixava o retângulo de semântica em 48 enquanto o dedo dois pontos
  /// acima do texto não acertava nada: o toque não atravessa os limites do pai. E o gate de
  /// alvos lê o nó — ficava verde com o alvo real ainda em 39, que é pior do que vermelho.
  ///
  /// Quem chama tira essa folga do espaço que já havia acima do item, e o texto fica onde
  /// estava.
  final EdgeInsets folgaDeToque;

  @override
  Widget build(BuildContext context) {
    final ponto = this.ponto;
    final aoTocar = this.aoTocar;

    final corpo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (ponto != null) ...[ponto, const SizedBox(width: 6)],
            Flexible(
              child: Text(
                rotulo,
                style: Tipos.rotuloDoSaldo.copyWith(color: context.cores.textoSecundario),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        Text(
          valor,
          style: Tipos.valorDaLegenda.copyWith(color: cor ?? context.cores.texto),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    if (aoTocar == null) {
      return Semantics(
        container: true,
        label: '$rotulo: $valor',
        excludeSemantics: true,
        child: corpo,
      );
    }

    return Semantics(
      container: true,
      button: true,
      label: '$rotulo: $valor. $rotuloDeAcao',
      onTap: aoTocar,
      excludeSemantics: true,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioCampo,
        child: InkWell(
          onTap: aoTocar,
          // O nó de cima já carrega a ação; sem isto o `InkWell` abre um segundo nó, sem
          // rótulo e ativável, e o leitor de tela pousa duas vezes no mesmo item.
          excludeFromSemantics: true,
          borderRadius: Medidas.raioCampoBorda,
          child: Padding(padding: folgaDeToque, child: corpo),
        ),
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
                  // `26a` — 11 dentro do `viewBox` de 110, que a 104 dá 10,4.
                  style: Tipos.legendaDaRosca.copyWith(color: context.cores.textoSecundario),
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
    // `26a` desenha o traço em 13 num `viewBox` de 110 renderizado a 104 — 12,3 na tela.
    final traco = size.width * 13 / 110;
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
      (anterior.percentual, anterior.corDaTrilha, anterior.corDoArco) !=
      (percentual, corDaTrilha, corDoArco);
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

  /// A forma curta que vai **em cima** da barra (`26a`): "16.400", sem "R$" e sem centavo.
  String get valorSobreABarra => numeroSemCentavos(centavos);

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
          : const EdgeInsets.fromLTRB(18, 16, 18, 14),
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
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text('Recebi por mês', style: Tipos.tituloDaLista)),
                const SizedBox(width: Medidas.espaco8),
                // `26a` — quantos meses a barra cobre, dito na própria tela.
                Text(
                  'últimos ${meses.length}',
                  style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
                  maxLines: 1,
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          SizedBox(
            height: compacto ? 64 : 96,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < meses.length; i++) ...[
                  if (i > 0) const SizedBox(width: Medidas.espaco8),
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
          // `26a` — cada barra ganha o valor em cima. O mês gigante continua gigante, que é a
          // verdade, mas os outros deixam de ser traços sem sentido porque o número está
          // escrito. Na conversa (`4d`) o valor já está no balão logo acima, e aqui sobraria.
          if (!compacto)
            // `FittedBox` e não `ellipsis`: "16.400" não cabe na barra de 40dp com a fonte do
            // sistema em 1,3×, e cortado ele vira "16.4…" — que é **outro número**. Encolher
            // mantém o valor inteiro, e é a única saída que não mente.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                mes.valorSobreABarra,
                style: mes.corrente
                    ? Tipos.valorSobreABarra.copyWith(
                        fontWeight: FontWeight.w800,
                        color: context.cores.acao,
                      )
                    : Tipos.valorSobreABarra.copyWith(color: context.cores.textoSecundario),
                maxLines: 1,
              ),
            ),
          SizedBox(height: compacto ? 3 : 5),
          Flexible(
            child: FractionallySizedBox(
              heightFactor: fracao.clamp(0.02, 1.0),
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
          SizedBox(height: compacto ? 3 : 5),
          Text(
            mes.rotulo,
            style: mes.corrente
                ? Tipos.rotuloDoMes.copyWith(fontWeight: FontWeight.w700, color: context.cores.acao)
                : Tipos.rotuloDoMes.copyWith(color: context.cores.textoSecundario),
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
    required this.valor,
    required this.atraso,
    required this.aoCobrar,
    this.aoAbrir,
    this.ultima = false,
    super.key,
  });

  final String nome;
  final String inicial;

  /// "R$ 982.654" — em `26a` o valor saiu da linha do nome e virou a linha do meio, em negrito.
  /// É o dado que a pessoa procura aqui.
  final String valor;

  /// "122 dias de atraso".
  final String atraso;

  final VoidCallback aoCobrar;

  /// `26a` — a linha inteira abre o Início; o "Cobrar" continua indo direto para a cobrança.
  final VoidCallback? aoAbrir;

  /// A última da lista não leva divisória: embaixo dela não há o que separar.
  final bool ultima;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              // Dois nós irmãos, e não um dentro do outro: `excludeSemantics` apaga a subárvore
              // **inteira**, e com o "Cobrar" lá dentro ele sumia do leitor de tela — quem usa
              // TalkBack perdia a cobrança e ficava só com o pulo para o Início. E, sem nó, o
              // gate dos 48dp deixava de olhar aquele alvo, porque ele varre a semântica.
              child: Semantics(
                container: true,
                button: true,
                label: '$nome, $valor, $atraso',
                onTap: aoAbrir ?? aoCobrar,
                excludeSemantics: true,
                child: AnelDeFoco.aoRedorDe(
                  raio: Medidas.raioCampo,
                  child: InkWell(
                    onTap: aoAbrir ?? aoCobrar,
                    excludeFromSemantics: true,
                    borderRadius: Medidas.raioCampoBorda,
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: context.cores.containerVermelho,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            inicial,
                            style: Tipos.inicialMenor.copyWith(
                              fontWeight: FontWeight.w800,
                              color: context.cores.erro,
                            ),
                          ),
                        ),
                        const SizedBox(width: Medidas.espaco12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nome,
                                style: Tipos.itemDeMenu.copyWith(fontWeight: FontWeight.w700),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                valor,
                                style: Tipos.valorDoAtrasado,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                atraso,
                                style: Tipos.atrasoDoDevedor.copyWith(color: context.cores.erro),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: Medidas.espaco12),
            Semantics(
              container: true,
              button: true,
              label: 'Cobrar $nome',
              onTap: aoCobrar,
              excludeSemantics: true,
              child: AnelDeFoco.aoRedorDe(
                raio: Medidas.raioCampo,
                child: InkWell(
                  onTap: aoCobrar,
                  excludeFromSemantics: true,
                  borderRadius: Medidas.raioCampoBorda,
                  // O texto encosta na margem do card, como `26a` desenha, e o alvo de 48
                  // cresce por fora dele.
                  child: SizedBox(
                    height: 48,
                    child: Center(
                      child: Text(
                        'Cobrar',
                        style: Tipos.linkDeCobrar.copyWith(
                          fontWeight: FontWeight.w800,
                          color: context.cores.acao,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (!ultima) ...[
          const SizedBox(height: Medidas.espaco12),
          Divider(height: 1, thickness: 1, color: context.cores.divisor),
          const SizedBox(height: Medidas.espaco12),
        ],
      ],
    );
  }
}
