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

  /// O que o leitor de tela ouve no lugar das três peças soltas. Público porque um bloco
  /// tocável precisa dizer o conteúdo **e** a ação no mesmo nó, e a montagem tem de ser a
  /// mesma dos dois lados.
  static String etiqueta({required String rotulo, required String numero, String rodape = ''}) =>
      '$rotulo: $numero${rodape.isEmpty ? '' : ', $rodape'}';

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: etiqueta(rotulo: rotulo, numero: numero, rodape: rodape),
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
          // `26a` — o número e o que o acompanha dividem a linha, alinhados pela **base**:
          // "36 · 19 atrasados". Eram três faixas empilhadas, e o cartão ficava 13dp mais alto
          // que o desenho.
          //
          // Um parágrafo só, e não duas caixas lado a lado. `Wrap` alinhava o fundo das caixas,
          // e o rodapé assentava 4dp abaixo da base do número; `Row` com base pedia baseline de
          // um `CustomPaint`, que não tem. Dentro de um `Text.rich` a base é a mesma por
          // construção, e a marca de alta entra como `WidgetSpan`.
          //
          // `Wrap`, e o rodapé como widget irmão — não como `WidgetSpan` dentro do parágrafo
          // do número. Duas montagens foram tentadas e as duas cortavam texto: um `WidgetSpan`
          // é medido com a largura **dividida pela escala da fonte** enquanto o que está dentro
          // dele escala junto, e em 360dp com a fonte em 1,3× "12 atrasados" virava "12" — dois
          // números nus, sem nada dizendo o que são.
          //
          // O que o `Wrap` não dá é a base comum: ele alinha o **fundo das caixas**, e o rodapé
          // assentava 4dp abaixo do número. Daí a descida calculada logo abaixo.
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
                Padding(
                  // O que separa a base do número da base do rodapé: as duas caixas terminam
                  // juntas, então a diferença é só a descida de cada fonte.
                  padding: EdgeInsets.only(
                    bottom:
                        _descidaDaLinha(context, Tipos.numeroDoResumo) -
                        _descidaDaLinha(context, Tipos.rodapeDoCartao),
                  ),
                  // A marca entra **dentro** do texto, e não como irmã dele: um `CustomPaint`
                  // solto numa linha alinhada pela base não tem base para oferecer, e derruba o
                  // `IntrinsicHeight` que iguala a altura dos dois cartões.
                  child: Text.rich(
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
                    // Sem isto o corte é mudo: `clip` é o padrão, e "12 atrasad" pareceria o
                    // texto todo.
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

/// O quanto a linha desce abaixo da base, nesta fonte e nesta escala do sistema. Duas caixas
/// alinhadas pelo fundo diferem exatamente nisso, e é o que o `Wrap` precisa devolver para as
/// bases coincidirem como o desenho as põe.
double _descidaDaLinha(BuildContext context, TextStyle estilo) {
  final medida = TextPainter(
    // Um dígito qualquer: a métrica é da fonte, não do texto.
    text: TextSpan(text: '0', style: estilo),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  return medida.height - medida.computeDistanceToActualBaseline(TextBaseline.alphabetic);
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
    this.centralizado = false,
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

  /// O item tocável tem altura mínima de [Medidas.alvoMinimo] e o conteúdo fica **no meio**
  /// dela, com a folga dividida em cima e embaixo.
  ///
  /// Foram três tentativas até aqui, e as duas primeiras mentiam para o gate:
  /// - esticar o alvo por fora, com `Positioned` negativo, deixava o retângulo de semântica em
  ///   48 e o dedo dois pontos acima do texto não acertava nada — o toque não atravessa os
  ///   limites do pai;
  /// - somar 9dp fixos fechava 48 só na escala 1,0. O conteúdo escala com a fonte do sistema, e
  ///   `withClampedTextScaling` limita apenas o teto: na fonte "Pequeno" do Android (0,85×) o
  ///   alvo voltava a 42dp, e o gate — que roda em 1,0 — continuava verde.
  ///
  /// Mínimo, e não soma: a conta se refaz sozinha em qualquer escala. E no meio, e não no fim:
  /// assentado no fim, todo o crescimento do texto saía da folga de cima, que ia de 15dp na
  /// fonte pequena a zero na grande — o item ora se soltava do vizinho, ora colava nele.
  final bool centralizado;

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
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: centralizado ? Medidas.alvoMinimo : 0),
            child: Align(alignment: Alignment.centerLeft, child: corpo),
          ),
        ),
      ),
    );
  }
}

/// A rosca de "% recebido" do Resumo (`26a`): 104dp na tela, traço proporcional, cantos
/// arredondados. O desenho a define num `viewBox` de 110 e a renderiza a 104 — daí a proporção
/// em vez de números fixos.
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
            // O desenho posiciona os dois textos pela linha de base (`y=53` e `y=69` num
            // `viewBox` de 110), o que deixa o par 3dp acima do centro geométrico. Centrada, a
            // coluna descia o "38%" — dentro de um anel, o olho compara com o vazio de cima.
            child: Padding(
              padding: const EdgeInsets.only(bottom: 6),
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

  /// "320" — o valor escrito sobre a barra, sem o "R$": `26a` o põe sobre **todas** as barras,
  /// e seis cifrões numa linha seriam ruído. O leitor de tela recebe o valor cheio pelo rótulo
  /// do nó, que é onde o "R$" importa.
  final String valorFormatado;

  /// A forma curta que vai **em cima** da barra (`26a`): "16.400", sem o "R$" e sem o centavo —
  /// com a exceção de RN-135, que devolve o valor inteiro abaixo de um real. Um mês em que
  /// entraram noventa e nove centavos escreve "0,99" ali, e é a única leitura verdadeira: "0"
  /// diria que o mês foi vazio.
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

/// `26a` — 4% dos 96dp do corpo do gráfico. É o fio que diz "este mês existe e ficou em zero";
/// abaixo disso ele some no fundo do cartão escuro.
const _minimoDaBarra = 96 * 0.04;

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
          // O espaço só existe onde há valor em cima. No compacto não há, e ele roubava 3dp da
          // barra: a mais alta saía com 42 onde `4d` desenha 47.
          if (!compacto) const SizedBox(height: 5),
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
          SizedBox(height: compacto ? 3 : 5),
          Builder(
            builder: (context) {
              // `4d` escreve o mês um ponto maior que `26a`: a coluna da conversa é o dobro da
              // largura, e o rótulo acompanha.
              final estilo = compacto ? Tipos.rotuloDoMesCompacto : Tipos.rotuloDoMes;
              return Text(
                mes.rotulo,
                style: mes.corrente
                    ? estilo.copyWith(fontWeight: FontWeight.w700, color: context.cores.acao)
                    : estilo.copyWith(color: context.cores.textoSecundario),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Uma linha da lista "Quem está atrasado" (`26a`), com o atalho "Cobrar".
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
                    // Os 48 do Material, que a linha alcança sozinha na escala 1,0 e perde na
                    // fonte "Pequeno" do Android — ali o conteúdo desce a 44. Mínimo, e não
                    // altura fixa: com a fonte grande a linha cresce e o alvo cresce junto.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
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
