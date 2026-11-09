import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'botoes.dart';
import '../../dados/dinheiro.dart';
import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'cartoes.dart';
import '../icones.dart';
import 'valor.dart';

/// Cabeçalho do detalhe (`27b`): a barra com seta e "⋯", e o nome numa linha só dele.
///
/// O nome saiu de dentro da barra: lá ele dividia a largura com dois botões redondos e
/// "Construtora Horizonte" virava "Construtora Ho…". Abaixo dela ele tem a linha inteira e pode
/// ir a duas se precisar (RN-180).
class CabecalhoDoDevedor extends StatelessWidget {
  const CabecalhoDoDevedor({
    required this.nome,
    required this.inicial,
    required this.resumo,
    required this.status,
    required this.aoVoltar,
    required this.aoAbrirMenu,
    this.resumoNeutro = false,
    super.key,
  });

  final String nome;
  final String inicial;

  /// "Atrasado · era pra 15/08" ou "2 dívidas · 1 atrasada".
  final String resumo;

  /// A contagem de `7b` é cinza; a linha de status de `1h` é colorida.
  final bool resumoNeutro;

  final StatusVisual status;
  final VoidCallback aoVoltar;
  final VoidCallback aoAbrirMenu;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Os 4 que sobram entre o disco de 40 e a área de toque de 48 saem para fora do padding
        // da tela, de cada lado — é o que põe os dois círculos na margem que o desenho mede. Na
        // vertical quem cede é o padding da tela, senão a linha mede 48 e empurra o resto.
        Row(
          children: [
            Transform.translate(
              offset: const Offset(-4, 0),
              child: _Redondo(
                rotulo: Icones.voltar.nome,
                icone: Icones.voltar.desenho,
                aoTocar: aoVoltar,
              ),
            ),
            const Spacer(),
            Transform.translate(
              offset: const Offset(4, 0),
              child: _Redondo(
                rotulo: Icones.maisOpcoes.nome,
                icone: Icones.maisOpcoes.desenho,
                aoTocar: aoAbrirMenu,
              ),
            ),
          ],
        ),
        // 8, e não 12: a linha acima mede 48 por causa do alvo de toque, e os 4 que sobram
        // abaixo do disco já são parte do respiro que o desenho mede daqui.
        const SizedBox(height: Medidas.espaco8),
        Row(
          children: [
            Avatar(inicial: inicial, status: status, lado: 44),
            const SizedBox(width: Medidas.espaco12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Duas linhas antes de truncar: nome cortado é dado perdido, e aqui quem cede
                  // é a altura da tela, que rola (RN-180).
                  Text(
                    nome,
                    style: Tipos.nomeDoDevedor,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    resumo,
                    // `7b` — a contagem de dívidas é informação neutra, cinza; só a linha de
                    // status de `1h` ("Atrasado · era pra 15/08") se pinta pelo estado.
                    style: resumoNeutro
                        ? Tipos.resumoDoDevedor.copyWith(color: context.cores.textoSecundario)
                        : Tipos.resumoDoDevedor.copyWith(color: corDoStatus(context, status)),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Redondo extends StatelessWidget {
  const _Redondo({required this.rotulo, required this.icone, required this.aoTocar});

  final String rotulo;
  final IconData icone;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: rotulo,
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco8,
        child: InkResponse(
          onTap: aoTocar,
          radius: Medidas.alvoMinimo / 2,
          // O disco tem os 40 do desenho; a **área** continua com os 48 de `1u`. O alvo de
          // toque não é o desenho: encolher o círculo não pode encolher o dedo.
          child: SizedBox(
            width: Medidas.alvoMinimo,
            height: Medidas.alvoMinimo,
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: context.cores.superficie, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Icon(icone, size: 20, color: context.cores.texto),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uma linha do par rótulo→valor do cartão de saldo (`27b`).
typedef LinhaDoSaldo = ({String rotulo, String valor, bool destaque});

/// O cartão de saldo do detalhe (`27b` com uma dívida, `7b` com duas ou mais).
///
/// Com uma dívida vem a pílula de atraso e a régua de datas; com duas ou mais, só o total —
/// as datas vivem dentro de cada dívida.
class CartaoDeSaldo extends StatelessWidget {
  const CartaoDeSaldo({
    required this.rotulo,
    required this.valorFormatado,
    required this.centavos,
    required this.percentual,
    required this.status,
    required this.linhas,
    required this.rotuloDaBarra,
    this.pilulaDeAtraso,
    this.datas,
    this.respiroDaBarra = 14,
    super.key,
  });

  /// `1h` abre 14 entre a barra e o que vem acima dela; `7b`, que tem uma dívida a mais para
  /// caber, abre 12.
  final double respiroDaBarra;

  /// "Falta receber" ou "Falta receber no total".
  final String rotulo;

  final String valorFormatado;

  /// Os mesmos centavos do valor — é deles que sai a escada de tamanho (RN-181).
  final int centavos;

  final int percentual;
  final StatusVisual status;

  /// "Já pagou (25%)" → "R$ 150,00" e "Emprestei" → "R$ 600,00".
  final List<LinhaDoSaldo> linhas;

  /// O que o leitor de tela anuncia na barra, já que os pares ao lado são dois nós.
  final String rotuloDaBarra;

  /// "12 dias de atraso" — só quando há atraso.
  final String? pilulaDeAtraso;

  /// A régua EMPRESTADO · COMBINADO · ÚLTIMO PGTO. de `1h`.
  final List<DataDoDetalhe>? datas;

  @override
  Widget build(BuildContext context) {
    final cor = status == StatusVisual.emDia ? context.cores.texto : corDoStatus(context, status);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: Tipos.rotuloDoHeroi.copyWith(color: context.cores.textoSecundario)),
          // RN-181 — a escada: o herói cai de 40 conforme os dígitos crescem, com os centavos a
          // 60% na mesma linha. É o que impede o centavo de cair sozinho na linha de baixo.
          ValorGrande(
            formatado: valorFormatado,
            tamanho: escadaDoValor(centavos),
            cor: cor,
            entressinal: -1,
            // `27b` é o único artboard que declara a entrelinha do número.
            entrelinha: 1.15,
          ),
          if (pilulaDeAtraso != null) ...[
            const SizedBox(height: Medidas.espaco8),
            // `27b` — a pílula desceu para **baixo** do valor: ao lado dele, tomava 160dp da
            // largura do número, e o número é quem não pode encolher.
            _Pilula(texto: pilulaDeAtraso!),
          ],
          SizedBox(height: respiroDaBarra),
          BarraDeProgresso(
            percentual: percentual,
            status: status,
            altura: 8,
            rotulo: rotuloDaBarra,
          ),
          const SizedBox(height: 10),
          for (final (indice, linha) in linhas.indexed) ...[
            if (indice > 0) const SizedBox(height: 2),
            _ParDoSaldo(linha: linha),
          ],
          if (datas != null && datas!.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.only(top: 14),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: context.cores.divisor)),
              ),
              child: _Regua(datas: datas!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Um par rótulo→valor do cartão de saldo (`27b`).
///
/// Os dois valores estavam nas pontas de linhas opostas — "pagou X" à esquerda, "de Y" à
/// direita — e com sete dígitos cada um eles se encontravam no meio. Como par, quem cede a
/// largura é sempre o rótulo, e o dinheiro nunca é cortado (RN-180).
class _ParDoSaldo extends StatelessWidget {
  const _ParDoSaldo({required this.linha});

  final LinhaDoSaldo linha;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '${linha.rotulo}, ${linha.valor}',
      excludeSemantics: true,
      child: Row(
        children: [
          Expanded(
            child: Text(
              linha.rotulo,
              style: Tipos.rotuloDoPar.copyWith(color: context.cores.textoSecundario),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            linha.valor,
            style: Tipos.valorDoPar.copyWith(
              color: linha.destaque ? context.cores.acao : context.cores.texto,
            ),
            maxLines: 1,
            softWrap: false,
          ),
        ],
      ),
    );
  }
}

/// A régua EMPRESTADO · COMBINADO · ÚLTIMO PGTO. de `27b`.
///
/// O corpo do rótulo é **um só** para as três colunas. Com um `FittedBox` por coluna cada
/// palavra escolhia o seu fator, e a régua saía com três tamanhos de texto diferentes — 12,9 /
/// 13,7 / 12,4 a 360dp na fonte grande do sistema. Aqui o menor fator vale para as três.
class _Regua extends StatelessWidget {
  const _Regua({required this.datas});

  final List<DataDoDetalhe> datas;

  @override
  Widget build(BuildContext context) {
    final escala = MediaQuery.textScalerOf(context);
    final base = Tipos.rotuloDaRegua;
    final baseDoValor = Tipos.valorDaRegua;
    return LayoutBuilder(
      builder: (context, restricoes) {
        final coluna = (restricoes.maxWidth - 10 * (datas.length - 1)) / datas.length;

        /// O menor fator que faz **todos** os textos caberem na coluna.
        ///
        /// Um ponto de folga: a coluna que o `Expanded` entrega é arredondada para baixo, e um
        /// fator calculado no fio do limite deixava o último texto pedindo 1,4dp a mais.
        double caberEmTodas(TextStyle estilo, String Function(DataDoDetalhe) texto) {
          var fator = 1.0;
          for (final data in datas) {
            final pintor = TextPainter(
              text: TextSpan(text: texto(data), style: estilo),
              textDirection: TextDirection.ltr,
              textScaler: escala,
              maxLines: 1,
            )..layout();
            if (pintor.width > coluna - 1) fator = math.min(fator, (coluna - 1) / pintor.width);
            // Cada `TextPainter` com `layout()` segura um parágrafo nativo até o coletor passar,
            // e este cálculo refaz seis deles a cada layout — inclusive a cada quadro de
            // rolagem, porque a régua vive dentro da lista do detalhe.
            pintor.dispose();
          }
          return fator;
        }

        final fator = caberEmTodas(base, (d) => d.rotulo);
        // A linha de baixo tem o seu próprio fator, e também um só: com um `FittedBox` por
        // coluna, "29/07/2025" encolhia e o travessão da coluna vizinha não — duas alturas de
        // texto na mesma linha, desalinhadas pela base.
        final fatorDoValor = caberEmTodas(baseDoValor, (d) => d.valor);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (indice, data) in datas.indexed) ...[
              if (indice > 0) const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // "EMPRESTADO" não tem onde quebrar: a 360dp com a fonte grande do sistema
                    // ele pedia 103 numa coluna de 94 e saía "EMPRESTAD". Encolher é o que
                    // RN-180 manda quando falta largura; encolher os três juntos é o que mantém
                    // a régua sendo uma régua.
                    Text(
                      data.rotulo,
                      style: base.copyWith(
                        fontSize: base.fontSize! * fator,
                        // O espaçamento entre letras encolhe junto: ele é absoluto, e deixado
                        // no valor cheio comia sozinho a folga que o fator tinha aberto.
                        letterSpacing: base.letterSpacing! * fator,
                        color: context.cores.textoSecundario,
                      ),
                      maxLines: 1,
                      softWrap: false,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      data.valor,
                      style: baseDoValor.copyWith(
                        fontSize: baseDoValor.fontSize! * fatorDoValor,
                        color: data.emAtraso ? context.cores.erro : context.cores.texto,
                      ),
                      maxLines: 1,
                      softWrap: false,
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Uma coluna da régua de datas de `1h`.
class DataDoDetalhe {
  const DataDoDetalhe({required this.rotulo, required this.valor, this.emAtraso = false});

  /// "EMPRESTADO", "COMBINADO", "ÚLTIMO PGTO."
  final String rotulo;
  final String valor;
  final bool emAtraso;
}

class _Pilula extends StatelessWidget {
  const _Pilula({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco12, vertical: 6),
      decoration: BoxDecoration(
        color: context.cores.containerVermelho,
        borderRadius: Medidas.raioPillBorda,
      ),
      child: Text(texto, style: Tipos.statusDoCard.copyWith(color: context.cores.erro)),
    );
  }
}

/// Uma linha do histórico de pagamentos (`1h`).
class LinhaDePagamento extends StatelessWidget {
  const LinhaDePagamento({
    required this.valorFormatado,
    required this.detalhe,
    this.aoDesfazer,
    this.realce = false,
    this.noCartao = false,
    super.key,
  });

  /// `52c` — dentro do cartão da dívida aberta (`7b`), o bloco ganha a cor de [Paleta.blocoNoCartao]:
  /// na cor do cartão ele sumia.
  final bool noCartao;

  /// `52f` — o pagamento recém-anotado que não ficou em primeiro na lista (a data dele o pôs no
  /// meio do histórico): fundo verde-claro e contorno de 1,5 na cor de ação, pelos mesmos 5
  /// minutos da faixa, para ser achado. Só o fundo não se veria (1,14:1 sobre o branco).
  final bool realce;

  /// `52c` — o pagamento recém-anotado ganha, por 5 minutos, a faixa "Anotado agora · Desfazer"
  /// embaixo do bloco: quem perdeu o toast (anúncio, tela bloqueada, distração) ainda o acha aqui.
  final VoidCallback? aoDesfazer;

  /// "R$ 100,00".
  final String valorFormatado;

  /// "05/05 · sobrou R$ 982.654,32" — sempre a data do pagamento, nunca "agora" (`52f`).
  final String detalhe;

  /// `padding:12px 14px` do bloco.
  static const _respiro = 14.0;

  @override
  Widget build(BuildContext context) {
    final aoDesfazer = this.aoDesfazer;
    final cores = context.cores;
    return Container(
      // O respiro lateral fica com cada filho: o "Desfazer" avança 6 sobre o da direita.
      padding: EdgeInsets.only(
        top: 12,
        bottom: aoDesfazer == null ? 12 : 12 - FaixaDoDesfazer.sobraDoAlvo,
      ),
      decoration: BoxDecoration(
        color: realce ? cores.containerVerde : (noCartao ? cores.blocoNoCartao : cores.superficie),
        borderRadius: Medidas.raioBlocoBorda,
      ),
      // `52f` — o contorno do realce é desenhado por dentro: o bloco realçado tem o tamanho dos
      // outros, e nada se mexe quando ele some.
      foregroundDecoration: realce
          ? BoxDecoration(
              border: Border.all(color: cores.acao, width: Medidas.bordaCampoRepouso),
              borderRadius: Medidas.raioBlocoBorda,
            )
          : null,
      child: Semantics(
        container: true,
        label: [
          'Pagamento de $valorFormatado, $detalhe',
          if (aoDesfazer != null) 'anotado agora',
        ].join(', '),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: _respiro),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(color: cores.discoVerde, shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Icon(Icones.abatido.desenho, size: 18, color: context.cores.acao),
                    ),
                    const SizedBox(width: Medidas.espaco12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Sem o "+" de `1h`: a seta verde do círculo ao lado já diz que é
                          // dinheiro entrando, e o sinal roubava largura de um valor que não pode
                          // ser cortado (`52e`: o valor nunca se parte).
                          // Sem lugar, encolhe: cortado, sumia o último dígito sem aviso.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(valorFormatado, style: Tipos.valorDoPagamento, maxLines: 1),
                          ),
                          _DataESaldo(detalhe),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (aoDesfazer != null)
              FaixaDoDesfazer(
                rotulo: 'Anotado agora',
                rotuloDoBotao: 'Desfazer',
                rotuloSemantico: 'Desfazer o pagamento de $valorFormatado',
                aoTocar: aoDesfazer,
                respiroLateral: _respiro,
              ),
          ],
        ),
      ),
    );
  }
}

/// "09/11 · sobrou R$ 250,00" — o "sobrou R$ …" não se parte (`52e`): quando ele cabe numa linha,
/// desce inteiro; quando nem sozinho cabe, quebra nos espaços, que é melhor que no meio do número.
class _DataESaldo extends StatelessWidget {
  const _DataESaldo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final estilo = Tipos.apoioDoCartao.copyWith(color: context.cores.textoSecundario);
    return LayoutBuilder(
      builder: (context, limites) {
        final corte = texto.lastIndexOf(' · ');
        final saldo = corte < 0 ? texto : texto.substring(corte + 3);
        final inteiro = saldo.replaceAll(' ', '\u00A0');
        final medida = TextPainter(
          text: TextSpan(text: inteiro, style: estilo),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final cabe = medida.width <= limites.maxWidth;
        medida.dispose();
        final mostrado = cabe
            ? texto.replaceRange(texto.length - saldo.length, null, inteiro)
            : texto;
        return Text(mostrado, style: estilo);
      },
    );
  }
}

/// `52c`/`52h` — "Anotado agora" (ou "Quitado agora") à esquerda e o "Desfazer" à direita, numa
/// linha própria embaixo do bloco ou do cartão: assim a ação não disputa largura com o valor.
///
/// Desenhada com 44 de altura, colada no fio; o alvo de 48 avança 2 para cima, por cima do fio,
/// e 2 para baixo, sobre o respiro de baixo de quem a usa, que desconta 2 do dele.
class FaixaDoDesfazer extends StatelessWidget {
  const FaixaDoDesfazer({
    required this.rotulo,
    required this.rotuloDoBotao,
    required this.rotuloSemantico,
    required this.aoTocar,
    required this.respiroLateral,
    super.key,
  });

  final String rotulo;
  final String rotuloDoBotao;
  final String rotuloSemantico;
  final VoidCallback aoTocar;
  final double respiroLateral;

  /// Os 2 que o alvo de 48 passa dos 44 desenhados, de cada lado.
  static const sobraDoAlvo = (Medidas.alvoMinimo - 44) / 2;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final texto = ExcludeSemantics(
      child: Text(rotulo, style: Tipos.anotadoAgora.copyWith(color: cores.textoSecundario)),
    );
    final botao = DesfazerDaFaixa(
      rotulo: rotuloDoBotao,
      rotuloSemantico: rotuloSemantico,
      aoTocar: aoTocar,
    );
    // O fio vai de respiro a respiro; a linha, não: o botão tem `margin-right:-6px` e avança
    // sobre o respiro da direita — alvo e tinta inclusive.
    final fio = Container(height: 1, color: cores.divisor);
    final direita = respiroLateral - DesfazerDaFaixa._depois;
    return LayoutBuilder(
      builder: (context, limites) {
        final cabe = _larguraDosDois(context) <= limites.maxWidth - respiroLateral - direita;
        if (!cabe) {
          // `52e` — sem lugar para os dois, o botão desce para uma linha própria, à direita;
          // o texto fica onde está.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: Medidas.espaco8),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: respiroLateral),
                child: fio,
              ),
              Padding(
                // Os 2 de baixo vão para o alvo do botão, que avança sobre esta linha.
                padding: EdgeInsets.fromLTRB(respiroLateral, 12, respiroLateral, 12 - sobraDoAlvo),
                child: Align(alignment: Alignment.centerLeft, child: texto),
              ),
              Padding(
                padding: EdgeInsets.only(right: direita),
                child: Align(alignment: Alignment.centerRight, child: botao),
              ),
            ],
          );
        }
        const acimaDoFio = Medidas.espaco8;
        final topoDoAlvo = acimaDoFio + 1 - sobraDoAlvo;
        return SizedBox(
          height: topoDoAlvo + Medidas.alvoMinimo,
          child: Stack(
            children: [
              Positioned(top: acimaDoFio, left: respiroLateral, right: respiroLateral, child: fio),
              Positioned(
                top: topoDoAlvo,
                height: Medidas.alvoMinimo,
                left: respiroLateral,
                right: direita,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [texto, botao],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  double _larguraDosDois(BuildContext context) {
    final escala = MediaQuery.textScalerOf(context);
    double largura(String texto, TextStyle estilo) {
      final medida = TextPainter(
        text: TextSpan(text: texto, style: estilo),
        textDirection: TextDirection.ltr,
        textScaler: escala,
      )..layout();
      final resultado = medida.width;
      medida.dispose();
      return resultado;
    }

    return largura(rotulo, Tipos.anotadoAgora) +
        12 +
        DesfazerDaFaixa.larguraSemTexto +
        largura(rotuloDoBotao, Tipos.desfazerDaFaixa);
  }
}

/// `52l` — como o cartão nomeia uma dívida: a observação entre aspas ou, sem ela, o valor
/// emprestado e a data — nunca "Sem observação".
String dividaNoCartao({
  required String? descricao,
  required String valorFormatado,
  required DateTime emprestadoEm,
}) {
  if (descricao != null && descricao.isNotEmpty) return "'$descricao'";
  final dia = emprestadoEm.day.toString().padLeft(2, '0');
  final mes = emprestadoEm.month.toString().padLeft(2, '0');
  return 'a dívida de $valorFormatado, de $dia/$mes';
}

/// `52h`/`52i` — a quitação que ainda pode ser desfeita, inteira, no topo do detalhe: diz o que
/// foi feito e oferece "Desfazer quitação" pelos mesmos 5 minutos (RN-201).
class CartaoDaQuitacao extends StatelessWidget {
  const CartaoDaQuitacao({
    required this.titulo,
    required this.texto,
    required this.aoDesfazer,
    this.rotuloDoBotao = 'Desfazer a quitação',
    super.key,
  });

  /// O que o TalkBack lê no botão. Em Quitados vai o nome da pessoa: com dois cartões, os dois
  /// botões diziam o mesmo.
  final String rotuloDoBotao;

  /// "Você marcou as 2 dívidas como quitadas".
  final String titulo;

  /// "Os R$ 430,00 que faltavam viraram um pagamento de quitação em cada dívida."
  final String texto;
  final VoidCallback aoDesfazer;

  static const _respiro = 16.0;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      // `padding:14px 16px 2px`, com os 2 de baixo dados ao alvo da faixa.
      padding: const EdgeInsets.only(top: 14, bottom: 2 - FaixaDoDesfazer.sobraDoAlvo),
      decoration: BoxDecoration(
        color: cores.containerVerde,
        // Como o `border` do CSS: a borda soma ao tamanho.
        border: Border.all(color: cores.acao, width: Medidas.bordaCampoRepouso),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Semantics(
        container: true,
        label: '$titulo. $texto. Quitado agora',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: _respiro),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo, style: Tipos.tituloDaQuitacao.copyWith(color: cores.texto)),
                    const SizedBox(height: Medidas.espaco4),
                    // `text-wrap:pretty` — as duas últimas palavras presas: sem isso, "nada." ou
                    // "aqui." ficavam sozinhas na última linha.
                    Text(
                      texto.replaceFirst(RegExp(r' (?=\S+$)'), '\u00A0'),
                      style: Tipos.textoDaQuitacao.copyWith(color: cores.textoSecundario),
                    ),
                  ],
                ),
              ),
            ),
            // `gap:4px` mais o `margin-top:8px` da faixa.
            const SizedBox(height: Medidas.espaco4),
            FaixaDoDesfazer(
              rotulo: 'Quitado agora',
              rotuloDoBotao: 'Desfazer quitação',
              rotuloSemantico: rotuloDoBotao,
              aoTocar: aoDesfazer,
              respiroLateral: _respiro,
            ),
          ],
        ),
      ),
    );
  }
}

/// `52c` — o botão de texto "Desfazer" da faixa: ícone e texto na cor de ação, sem contorno.
///
/// 44 desenhados e 48 de alvo (`12d`). O `Material` próprio faz a tinta do toque aparecer sobre
/// o bloco, e não por baixo dele; e, sendo um `InkWell`, avisa o `InkWell` do cartão de `7b` de
/// que o toque é dele — senão a dívida inteira acendia.
class DesfazerDaFaixa extends StatelessWidget {
  const DesfazerDaFaixa({
    required this.rotuloSemantico,
    required this.aoTocar,
    this.rotulo = 'Desfazer',
    super.key,
  });

  /// "Desfazer", ou "Desfazer quitação" no cartão da quitação (`52h`).
  final String rotulo;
  final String rotuloSemantico;
  final VoidCallback aoTocar;

  /// `padding:0 6px` com `margin-right:-6px`: 6 antes do ícone e 6 depois do texto, que avançam
  /// sobre o respiro do bloco — o texto fica no alinhamento do resto.
  static const _antes = 6.0;
  static const _depois = 6.0;
  static const _icone = 18.0;
  static const _entre = 6.0;
  static const larguraSemTexto = _antes + _icone + _entre + _depois;

  @override
  Widget build(BuildContext context) {
    final cor = context.cores.acao;
    return Semantics(
      container: true,
      button: true,
      label: rotuloSemantico,
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho.
      onTap: aoTocar,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco8,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: BorderRadius.circular(Medidas.espaco8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
              child: Padding(
                padding: const EdgeInsets.only(left: _antes, right: _depois),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icones.desfazer.desenho, size: _icone, color: cor),
                    const SizedBox(width: _entre),
                    Text(rotulo, style: Tipos.desfazerDaFaixa.copyWith(color: cor)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Um item da lista "Dívidas (2)" de `7b`.
/// Um pagamento dentro da dívida aberta (`7b`).
typedef PagamentoDaDivida = ({
  String valor,
  String detalhe,
  VoidCallback? aoDesfazer,
  bool realce,
  Key? chave,
});

class LinhaDeDivida extends StatelessWidget {
  const LinhaDeDivida({
    required this.titulo,
    required this.valorFormatado,
    required this.datas,
    required this.textoDeStatus,
    required this.percentual,
    required this.status,
    required this.aoTocar,
    this.aberta = false,
    this.pagamentos = const [],
    super.key,
  });

  /// `7b` — "Toque numa dívida para ver os pagamentos dela": abertos, eles aparecem aqui.
  final bool aberta;
  final List<PagamentoDaDivida> pagamentos;

  /// A observação, ou "Sem observação" quando a dívida não tem uma.
  final String titulo;

  final String valorFormatado;

  /// "02/06 · era pra 15/08" ou "hoje, 27/08".
  final String datas;

  final String textoDeStatus;
  final int percentual;
  final StatusVisual status;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    // O nó da dívida é o cartão inteiro — o quadro do TalkBack e o "explorar por toque" acham a
    // dívida nas margens dela —, mas sem `excludeSemantics`: sobre o cartão, ele apagava também
    // os pagamentos abertos, e o "Desfazer" de `52c` sumia. O que sai é só o cabeçalho, que o
    // rótulo já lê.
    return Semantics(
      container: true,
      button: true,
      label: '$titulo, $valorFormatado, $textoDeStatus',
      // O toque vive no nó: o `InkWell` não publica o dele, e sem esta ação o TalkBack anuncia o
      // botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      child: Material(
        color: context.cores.superficie,
        borderRadius: Medidas.raioCampoBorda,
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.raioCampo,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioCampoBorda,
            excludeFromSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: Text(
                                titulo,
                                style: Tipos.tituloDaDivida,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: Medidas.espaco8),
                            Text(
                              valorFormatado,
                              style: Tipos.valorDaDivida.copyWith(
                                color: status == StatusVisual.emDia
                                    ? context.cores.texto
                                    : corDoStatus(context, status),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                datas,
                                style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: Medidas.espaco8),
                            Text(
                              textoDeStatus,
                              style: Tipos.statusDoCard.copyWith(
                                color: corDoStatus(context, status),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        BarraDeProgresso(
                          percentual: percentual,
                          status: status,
                          altura: 7,
                          rotulo: '$titulo: pago $percentual por cento',
                        ),
                      ],
                    ),
                  ),
                  if (aberta) ..._pagamentosDaDivida(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Os pagamentos da dívida aberta, logo abaixo da barra.
  List<Widget> _pagamentosDaDivida(BuildContext context) {
    if (pagamentos.isEmpty) {
      return [
        const SizedBox(height: Medidas.espaco12),
        Text('Nenhum pagamento nesta dívida.', style: Tipos.minimo),
      ];
    }
    // `52c` — "esta é a versão que vale" para o `7b`: o rótulo dentro do cartão, 8 entre os
    // blocos e, depois do último, só o respiro do cartão.
    return [
      // `52c` — 14 acima do rótulo e 8 abaixo.
      const SizedBox(height: 14),
      Text(
        'PAGAMENTOS',
        style: Tipos.rotuloNoCartao.copyWith(color: context.cores.textoSecundario),
      ),
      for (final pagamento in pagamentos) ...[
        const SizedBox(height: Medidas.espaco8),
        LinhaDePagamento(
          key: pagamento.chave,
          valorFormatado: pagamento.valor,
          detalhe: pagamento.detalhe,
          aoDesfazer: pagamento.aoDesfazer,
          realce: pagamento.realce,
          noCartao: true,
        ),
      ],
    ];
  }
}

/// `27b` — o rótulo de uma seção do detalhe: "OBSERVAÇÃO", "PAGAMENTOS".
class RotuloDeBloco extends StatelessWidget {
  const RotuloDeBloco({required this.texto, this.aoLado, super.key});

  final String texto;

  /// "2 · R$ 17.345,67", na ponta direita da mesma linha.
  final String? aoLado;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            texto,
            style: Tipos.rotuloDoGrupo.copyWith(color: context.cores.textoSecundario),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (aoLado != null) ...[
          const SizedBox(width: Medidas.espaco8),
          Text(
            aoLado!,
            style: Tipos.apoioDoCartao.copyWith(color: context.cores.textoSecundario),
            maxLines: 1,
            softWrap: false,
          ),
        ],
      ],
    );
  }
}

/// A observação da dívida (`27b`): rótulo próprio e bloco abaixo dele.
///
/// Era um campo de uma linha, cortado no meio da palavra — "reforma inteira da…" não informa
/// nada. Aqui o texto tem a largura do cartão e quantas linhas precisar.
class CaixaDeObservacao extends StatelessWidget {
  const CaixaDeObservacao({required this.texto, super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const RotuloDeBloco(texto: 'OBSERVAÇÃO'),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: context.cores.superficie,
            borderRadius: Medidas.raioBlocoBorda,
          ),
          child: Text(
            texto,
            style: Tipos.textoDaObservacao.copyWith(color: context.cores.textoSecundario),
          ),
        ),
      ],
    );
  }
}
