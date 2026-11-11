import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../dados/dinheiro.dart';
import '../../dados/prazos.dart';
import '../cores.dart';
import '../icones.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'botoes.dart';
import 'cartoes.dart';
import 'valor.dart';

/// O Início verde (`36b` escuro, `37b` claro): o topo da marca, igual nos dois temas, e a lista
/// numa folha que sobe por cima dele.

/// `36b` — o selo "md" branco do `t31`, o ícone da loja em miniatura.
class SeloDaMarca extends StatelessWidget {
  const SeloDaMarca({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: CoresDaMarca.sobreVerde,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Stack(
          children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Text('md', style: Tipos.seloDaMarca.copyWith(color: CoresDaMarca.verde)),
              ),
            ),
            Positioned(
              right: 6,
              bottom: 9,
              child: Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: CoresDaMarca.pontoDoSelo,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A lupa do topo verde. Desenho de 44, alvo de 48.
class BuscaNoVerde extends StatelessWidget {
  const BuscaNoVerde({required this.aoTocar, super.key});

  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return AlvoDeToque(
      aoTocar: aoTocar,
      rotuloSemantico: Icones.buscar.nome,
      child: Icon(Icones.buscar.desenho, size: 22, color: CoresDaMarca.apoioSobreVerde),
    );
  }
}

/// `48a` — o sino, com o ponto âmbar quando há convite que a pessoa ainda não viu.
class SinoNoVerde extends StatelessWidget {
  const SinoNoVerde({required this.aoTocar, required this.novas, super.key});

  final VoidCallback aoTocar;
  final int novas;

  @override
  Widget build(BuildContext context) {
    return AlvoDeToque(
      aoTocar: aoTocar,
      rotuloSemantico: novas > 0 ? 'Notificações, com convite novo' : 'Notificações',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(Icones.notificacoes.desenho, size: 22, color: CoresDaMarca.apoioSobreVerde),
          if (novas > 0)
            // 9 de âmbar com a borda de 2 por fora, como no desenho: 13 ao todo. O âmbar de ponto
            // do app (o "vence hoje" de `39b`), com anel branco: sozinho sobre o verde dá 2,8:1.
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: context.cores.pontoDeVenceHoje,
                  shape: BoxShape.circle,
                  border: Border.all(color: CoresDaMarca.sobreVerde, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// `48a`/`50a` — a troca "Me devem · Eu devo" no topo verde. Muda o que o herói conta: "Me
/// devem" é o Início de sempre; "Eu devo", o que outras pessoas anotaram para esta conta.
class TrocaDasMetades extends StatelessWidget {
  const TrocaDasMetades({required this.euDevo, required this.aoTrocar, super.key});

  final bool euDevo;
  final ValueChanged<bool> aoTrocar;

  /// A pílula inteira: 40 de cada lado e 4 de respiro.
  static const altura = 48.0;

  @override
  Widget build(BuildContext context) {
    Widget lado(String rotulo, {required bool ativo, required bool paraEuDevo}) => Expanded(
      child: Semantics(
        button: true,
        selected: ativo,
        label: rotulo,
        excludeSemantics: true,
        onTap: ativo ? null : () => aoTrocar(paraEuDevo),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: ativo ? null : () => aoTrocar(paraEuDevo),
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: ativo ? CoresDaMarca.sobreVerde : null,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              rotulo,
              style: Tipos.acaoTexto.copyWith(
                color: ativo ? CoresDaMarca.verdeEscuro : CoresDaMarca.apoioSobreVerde,
                fontWeight: ativo ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
    return Container(
      height: altura,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: CoresDaMarca.sobreVerde.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          lado('Me devem', ativo: !euDevo, paraEuDevo: false),
          const SizedBox(width: 4),
          lado('Eu devo', ativo: euDevo, paraEuDevo: true),
        ],
      ),
    );
  }
}

/// Uma célula do par embaixo do total: "Recebi", "Atrasado · 3 pessoas", "Vence primeiro".
class CelulaDoTopo {
  const CelulaDoTopo(this.rotulo, this.valor);

  final String rotulo;
  final String valor;
}

/// As medidas do topo verde, que o `SliverPersistentHeader` precisa saber antes de desenhar.
///
/// Escalam com a fonte do sistema: em 1,3× o total de 40 ocupa 52, e um topo de altura fixa
/// cortaria o par de baixo.
class MedidasDoTopoVerde {
  MedidasDoTopoVerde(TextScaler escala, {required bool comPar, bool comTroca = false})
    : aberto =
          (comTroca ? _comTroca : 0) +
          22 +
          _linhaDaMarca +
          30 +
          escala.scale(13) * 1.3 +
          6 +
          escala.scale(40) * 1.05 +
          (comPar ? 20 + escala.scale(12) * 1.3 + 3 + escala.scale(15) * 1.3 : 0) +
          _respiroAteAFolha,
      fechado = 10 + _linhaDaMarca + 12;

  static const _linhaDaMarca = 44.0;

  /// `50a` — a troca entra 18 abaixo da linha do selo, e o rótulo do herói 22 abaixo dela, no
  /// lugar dos 30 de sempre.
  static const _comTroca = 18 + TrocaDasMetades.altura + 22 - 30;

  /// O verde que aparece entre o par e a folha, e que some quando a folha sobe.
  static const _respiroAteAFolha = 28.0;

  final double aberto;
  final double fechado;
}

/// `36b` aberto e `39e` encolhido: o topo verde que a folha cobre ao rolar.
///
/// Aberto: selo, "Me Deve", a lupa, o total de 40 e o par. Encolhido: o total de 18 entra na
/// linha do selo, no lugar do nome, e a lupa fica — o número e a busca nunca saem da tela.
// ponytail: a passagem do total de 40 para 18 é um cruzamento de opacidade que acompanha o
// dedo, e não o número voando para o lugar; trocar por interpolação de posição se o desenho
// pedir.
class TopoVerdeDoInicio extends SliverPersistentHeaderDelegate {
  TopoVerdeDoInicio({
    required this.medidas,
    required this.totalFormatado,
    this.par = const [],
    this.aoBuscar,
    this.aoNotificacoes,
    this.notificacoesNovas = 0,
    this.troca,
  });

  /// `50a` — a troca "Me devem · Eu devo", que sobe e some com o total.
  final Widget? troca;

  final MedidasDoTopoVerde medidas;
  final String totalFormatado;
  final List<CelulaDoTopo> par;
  final VoidCallback? aoBuscar;

  /// `48a` — o sino, ao lado da lupa. Com convite novo, ganha o ponto âmbar.
  final VoidCallback? aoNotificacoes;
  final int notificacoesNovas;

  @override
  double get maxExtent => medidas.aberto;

  @override
  double get minExtent => medidas.fechado;

  @override
  bool shouldRebuild(TopoVerdeDoInicio antes) => true;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final curso = maxExtent - minExtent;
    final t = curso <= 0 ? 0.0 : (shrinkOffset / curso).clamp(0.0, 1.0);
    final topo = lerpDouble(22, 10, t)!;
    final fechado = t >= 0.5;

    return ColoredBox(
      color: CoresDaMarca.verde,
      child: ClipRect(
        child: Stack(
          children: [
            if (troca case final troca?)
              Positioned(
                left: 24,
                right: 24,
                top: 22 + MedidasDoTopoVerde._linhaDaMarca + 18 - shrinkOffset,
                child: ExcludeSemantics(
                  excluding: fechado,
                  child: Opacity(opacity: (1 - t * 2).clamp(0.0, 1.0), child: troca),
                ),
              ),
            // O total grande e o par sobem com a rolagem e somem antes de chegar à linha do selo.
            Positioned(
              left: 24,
              right: 24,
              top:
                  22 +
                  MedidasDoTopoVerde._linhaDaMarca +
                  30 +
                  (troca == null ? 0 : MedidasDoTopoVerde._comTroca) -
                  shrinkOffset,
              child: ExcludeSemantics(
                excluding: fechado,
                child: Opacity(
                  opacity: (1 - t * 1.6).clamp(0.0, 1.0),
                  child: _TotalAberto(totalFormatado: totalFormatado, par: par),
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 10,
              top: topo,
              height: MedidasDoTopoVerde._linhaDaMarca,
              child: Row(
                children: [
                  const SeloDaMarca(),
                  SizedBox(width: lerpDouble(10, 12, t)),
                  Expanded(
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        // O que some da tela some também do leitor de tela.
                        ExcludeSemantics(
                          excluding: fechado,
                          child: Opacity(
                            opacity: (1 - t * 2).clamp(0.0, 1.0),
                            child: Text(
                              'Me Deve',
                              style: Tipos.nomeDaMarca.copyWith(color: CoresDaMarca.sobreVerde),
                            ),
                          ),
                        ),
                        ExcludeSemantics(
                          excluding: !fechado,
                          child: Opacity(
                            opacity: ((t - 0.5) * 2).clamp(0.0, 1.0),
                            child: _TotalFechado(totalFormatado: totalFormatado),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (aoNotificacoes != null)
                    SinoNoVerde(aoTocar: aoNotificacoes!, novas: notificacoesNovas),
                  if (aoBuscar != null) BuscaNoVerde(aoTocar: aoBuscar!),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TotalAberto extends StatelessWidget {
  const _TotalAberto({required this.totalFormatado, required this.par});

  final String totalFormatado;
  final List<CelulaDoTopo> par;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ainda tenho a receber',
          style: Tipos.rotuloSobreVerde.copyWith(color: CoresDaMarca.apoioSobreVerde),
        ),
        const SizedBox(height: 6),
        ValorDoTopo(formatado: totalFormatado),
        if (par.isNotEmpty) ...[
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (indice, celula) in par.indexed) ...[
                if (indice > 0) const SizedBox(width: 16),
                Expanded(child: _Celula(celula: celula)),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// O total de 40 com os centavos de 20, num tom abaixo (`36b`). RN-181: a escada encolhe o
/// número quando os dígitos crescem.
class ValorDoTopo extends StatelessWidget {
  const ValorDoTopo({required this.formatado, super.key});

  final String formatado;

  @override
  Widget build(BuildContext context) {
    return ValorGrande(
      formatado: formatado,
      tamanho: escadaDoValor(_centavos(formatado), base: 40),
      cor: CoresDaMarca.sobreVerde,
      entressinal: -1.4,
      entrelinha: 1.05,
      // `t45` — centavos a 0,67, na cor e no peso do número, com o aperto próprio deles.
      proporcaoDosCentavos: 0.67,
      entressinalDosCentavos: -0.5,
    );
  }
}

class _TotalFechado extends StatelessWidget {
  const _TotalFechado({required this.totalFormatado});

  final String totalFormatado;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ainda tenho a receber',
          style: Tipos.rotuloMiudoSobreVerde.copyWith(color: CoresDaMarca.apoioSobreVerde),
        ),
        ValorGrande(
          formatado: totalFormatado,
          tamanho: 18,
          cor: CoresDaMarca.sobreVerde,
          entressinal: -0.4,
          entrelinha: 1.2,
          proporcaoDosCentavos: 0.67,
          entressinalDosCentavos: 0,
        ),
      ],
    );
  }
}

class _Celula extends StatelessWidget {
  const _Celula({required this.celula});

  final CelulaDoTopo celula;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          celula.rotulo,
          style: Tipos.rotuloMiudoSobreVerde.copyWith(color: CoresDaMarca.apoioSobreVerde),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 3),
        Text(
          celula.valor,
          style: Tipos.valorSobreVerde.copyWith(color: CoresDaMarca.sobreVerde),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

/// O topo verde parado, para os estados sem rolagem: a conta nova (`38a`) e o carregando.
class TopoVerdeParado extends StatelessWidget {
  const TopoVerdeParado({
    required this.totalFormatado,
    this.frase,
    this.carregando = false,
    this.aoNotificacoes,
    this.notificacoesNovas = 0,
    this.troca,
    super.key,
  });

  /// `50a` — a troca "Me devem · Eu devo".
  final Widget? troca;

  final String totalFormatado;

  /// `38a` — "Quando alguém te dever, o total aparece aqui."
  final String? frase;

  /// `48a` — o sino também na conta nova: quem só deve, sem nada anotado, é quem mais recebe
  /// convite, e sem ele não chegaria às Notificações.
  final VoidCallback? aoNotificacoes;
  final int notificacoesNovas;

  /// Enquanto a lista não chegou, o total é uma faixa clara no lugar do número.
  final bool carregando;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 44,
            child: Row(
              children: [
                const SeloDaMarca(),
                const SizedBox(width: 10),
                Text('Me Deve', style: Tipos.nomeDaMarca.copyWith(color: CoresDaMarca.sobreVerde)),
                if (aoNotificacoes case final aoTocar?) ...[
                  const Spacer(),
                  // O alvo de 48 passa da margem, como a lupa do topo que rola.
                  Transform.translate(
                    offset: const Offset(12, 0),
                    child: SinoNoVerde(aoTocar: aoTocar, novas: notificacoesNovas),
                  ),
                ],
              ],
            ),
          ),
          if (troca case final troca?) ...[
            const SizedBox(height: 18),
            troca,
            const SizedBox(height: 22),
          ] else
            const SizedBox(height: 30),
          Text(
            'Ainda tenho a receber',
            style: Tipos.rotuloSobreVerde.copyWith(color: CoresDaMarca.apoioSobreVerde),
          ),
          const SizedBox(height: 6),
          if (carregando)
            Container(
              width: 190,
              height: 42,
              decoration: BoxDecoration(
                color: CoresDaMarca.apoioSobreVerde.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(12),
              ),
            )
          else
            ValorDoTopo(formatado: totalFormatado),
          if (frase != null) ...[
            const SizedBox(height: 14),
            Text(
              frase!,
              style: Tipos.fraseSobreVerde.copyWith(color: CoresDaMarca.apoioSobreVerde),
            ),
          ],
        ],
      ),
    );
  }
}

/// Um chip da folha (`39a`): "Todos · 8", "Atrasados · 3", "Em dia · 5".
class ChipDaFolha {
  const ChipDaFolha({
    required this.rotulo,
    required this.escolhido,
    required this.aoTocar,
    this.ponto,
    this.rotuloFalado,
  });

  final String rotulo;

  /// O que o leitor de tela diz, quando o rótulo é curto demais para ser dito: "out" vira
  /// "outubro" nos chips de mês do Resumo (`45a`). Nulo, ele lê o rótulo.
  final String? rotuloFalado;
  final bool escolhido;
  final VoidCallback aoTocar;

  /// O ponto antes do rótulo: vermelho nos atrasados, cinza nos em dia. "Todos" não tem.
  final Color? ponto;
}

/// `36b` e `39e` — o alto da folha: a alça, "Quem me deve · Quitados →" e os chips. Fica preso
/// logo abaixo do topo encolhido, com um fio embaixo quando há lista passando por trás.
class CabecalhoDaFolha extends SliverPersistentHeaderDelegate {
  CabecalhoDaFolha({
    required this.escala,
    required this.quitados,
    required this.aoVerQuitados,
    this.chips = const [],
  });

  final TextScaler escala;
  final int quitados;
  final VoidCallback aoVerQuitados;
  final List<ChipDaFolha> chips;

  /// Onde o texto do título começa: a alça (10 + 5) e o respiro de 16.
  static const _topoDoTitulo = 31.0;

  double get _fimDoTitulo => _topoDoTitulo + escala.scale(14) * 1.3;

  @override
  double get maxExtent => _fimDoTitulo + (chips.isEmpty ? 0 : 4 + Medidas.alvoMinimo) + 4 + 1;

  @override
  double get minExtent => maxExtent;

  @override
  bool shouldRebuild(CabecalhoDaFolha antes) => true;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final cores = context.cores;
    return Container(
      decoration: BoxDecoration(color: cores.folha, borderRadius: Medidas.raioSheetBorda),
      child: Stack(
        children: [
          Positioned(
            top: 10,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(
                  color: cores.contorno,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
          // A linha do título tem 48 de altura para o "Quitados →" ser um alvo inteiro. Ela cresce
          // para **cima**, por cima da alça, e termina onde o texto termina: crescendo para baixo
          // ela entraria no alvo dos chips, e os dois se roubariam o toque.
          Positioned(
            // Na fonte pequena (0,85×) o texto acaba antes dos 48: aí o alvo começa no topo da folha
            // e o texto desce 1,5 — nunca o alvo sai da folha, onde perderia o pedaço de cima.
            top: math.max(0, _fimDoTitulo - Medidas.alvoMinimo),
            left: 24,
            right: 24,
            height: Medidas.alvoMinimo,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    'Quem me deve',
                    style: Tipos.tituloDaFolha.copyWith(color: cores.texto),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (quitados > 0)
                  Semantics(
                    container: true,
                    button: true,
                    // O leitor de tela não lê a seta: ela diz "leva para outro lugar" a quem vê.
                    label: 'Quitados, $quitados',
                    onTap: aoVerQuitados,
                    excludeSemantics: true,
                    child: AnelDeFoco.aoRedorDe(
                      raio: Medidas.espaco8,
                      child: InkWell(
                        onTap: aoVerQuitados,
                        excludeFromSemantics: true,
                        child: SizedBox(
                          height: Medidas.alvoMinimo,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            widthFactor: 1,
                            child: Text(
                              'Quitados · $quitados →',
                              style: Tipos.linkDaFolha.copyWith(color: cores.textoSecundario),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (chips.isNotEmpty)
            Positioned(
              top: _fimDoTitulo + 4,
              left: 24,
              right: 0,
              height: Medidas.alvoMinimo,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 24),
                child: Row(
                  children: [
                    for (final (indice, chip) in chips.indexed) ...[
                      if (indice > 0) const SizedBox(width: Medidas.espaco8),
                      BotaoDoChip(chip: chip),
                    ],
                  ],
                ),
              ),
            ),
          // O fio só aparece com lista passando por trás; sem sombra, também no claro.
          Positioned(
            left: 24,
            right: 24,
            bottom: 0,
            height: 1,
            child: ColoredBox(color: overlapsContent ? cores.divisor : Colors.transparent),
          ),
        ],
      ),
    );
  }
}

/// O chip do Início (`39a`), também usado nos meses do Resumo (`45a`): 36 de visual em 48 de
/// toque.
class BotaoDoChip extends StatelessWidget {
  const BotaoDoChip({required this.chip, super.key});

  final ChipDaFolha chip;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final escolhido = chip.escolhido;
    return Semantics(
      container: true,
      button: true,
      selected: escolhido,
      label: chip.rotuloFalado ?? chip.rotulo.replaceAll(' · ', ', '),
      onTap: chip.aoTocar,
      excludeSemantics: true,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioPill,
        child: InkWell(
          onTap: chip.aoTocar,
          excludeFromSemantics: true,
          borderRadius: Medidas.raioPillBorda,
          child: SizedBox(
            height: Medidas.alvoMinimo,
            child: Center(
              widthFactor: 1,
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  // O ligado usa o verde container, não o verde cheio: o cheio é de ação.
                  color: escolhido ? cores.containerVerde : null,
                  borderRadius: Medidas.raioPillBorda,
                  border: Border.all(color: escolhido ? cores.containerVerde : cores.contorno),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (chip.ponto != null) ...[_Ponto(cor: chip.ponto!), const SizedBox(width: 7)],
                    Text(
                      chip.rotulo,
                      style: Tipos.chipDaFolha.copyWith(
                        color: escolhido ? cores.acaoEscura : cores.textoDeApoio,
                      ),
                    ),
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

class _Ponto extends StatelessWidget {
  const _Ponto({required this.cor});

  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
    );
  }
}

/// `36b` — uma pessoa na folha: a inicial no círculo, o nome, o valor e o prazo.
///
/// O círculo ganha o aro vermelho de quem está atrasado; o resto da linha não muda de cor —
/// quem diz o atraso é o prazo, no canto.
class LinhaDeDevedor extends StatelessWidget {
  const LinhaDeDevedor({
    required this.nome,
    required this.inicial,
    required this.valorFormatado,
    required this.prazo,
    required this.aoTocar,
    this.apoio,
    super.key,
  });

  final String nome;
  final String inicial;
  final String valorFormatado;
  final TextoDoPrazo prazo;
  final VoidCallback aoTocar;

  /// `50a` — "2 dívidas · falta pagar", embaixo do valor.
  final String? apoio;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final atrasado = prazo.tom == TomDoPrazo.atraso;
    final (corDoPrazo, corDoPonto) = switch (prazo.tom) {
      TomDoPrazo.atraso => (cores.erro, cores.erro),
      TomDoPrazo.hoje => (cores.venceHoje, cores.pontoDeVenceHoje),
      TomDoPrazo.pago => (cores.acao, cores.acao),
      TomDoPrazo.neutro => (cores.textoSecundario, cores.textoSecundario),
    };

    return Semantics(
      container: true,
      button: true,
      label: [nome, valorFormatado, prazo.texto, ?apoio].join(', '),
      onTap: aoTocar,
      excludeSemantics: true,
      child: Material(
        color: cores.folha,
        child: AnelDeFoco.aoRedorDe(
          raio: 0,
          child: InkWell(
            onTap: aoTocar,
            excludeFromSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: cores.divisorDaLista)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: atrasado ? cores.erro : cores.contorno,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        inicial,
                        style: Tipos.inicialDaLinha.copyWith(color: cores.textoDeApoio),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nome,
                            style: Tipos.nomeDaLinha.copyWith(color: cores.texto),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: ValorGrande(
                                    formatado: valorFormatado,
                                    tamanho: 18,
                                    peso: FontWeight.w600,
                                    cor: cores.texto,
                                    entressinal: -0.4,
                                    // `t45` — centavos na cor do valor.
                                    proporcaoDosCentavos: 0.67,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              _Ponto(cor: corDoPonto),
                              const SizedBox(width: 6),
                              Text(
                                prazo.texto,
                                style: Tipos.prazoDaLinha.copyWith(
                                  color: corDoPrazo,
                                  fontWeight: prazo.tom == TomDoPrazo.hoje ? FontWeight.w700 : null,
                                ),
                              ),
                            ],
                          ),
                          if (apoio case final apoio?) ...[
                            const SizedBox(height: 2),
                            Text(
                              apoio,
                              style: Tipos.apoioDaFolha.copyWith(color: cores.textoSecundario),
                            ),
                          ],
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
    );
  }
}

/// `39c` — com um filtro ligado, a soma do recorte: "3 pessoas · R$ 985.931,25 em atraso".
class SomaDoFiltro extends StatelessWidget {
  const SomaDoFiltro({
    required this.pessoas,
    required this.valor,
    required this.corDoValor,
    super.key,
  });

  final String pessoas;
  final String valor;
  final Color corDoValor;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return ColoredBox(
      color: cores.folha,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 2),
        child: Row(
          children: [
            // O valor nunca se corta: é dinheiro. Quem cede espaço é a contagem de pessoas.
            Expanded(
              child: Text(
                pessoas,
                style: Tipos.prazoDaLinha.copyWith(color: cores.textoSecundario),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              valor,
              style: Tipos.prazoDaLinha.copyWith(color: corDoValor, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// `39c` — no fim da lista filtrada, "3 de 8 pessoas · Ver todas" para voltar.
class RodapeDoFiltro extends StatelessWidget {
  const RodapeDoFiltro({required this.texto, required this.aoVerTodas, super.key});

  final String texto;
  final VoidCallback aoVerTodas;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return ColoredBox(
      color: cores.folha,
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Semantics(
          container: true,
          button: true,
          label: '$texto, ver todas',
          onTap: aoVerTodas,
          excludeSemantics: true,
          child: AnelDeFoco.aoRedorDe(
            raio: Medidas.espaco8,
            child: InkWell(
              onTap: aoVerTodas,
              excludeFromSemantics: true,
              child: SizedBox(
                height: Medidas.alvoMinimo,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        '$texto ·',
                        style: Tipos.rodapeDoFiltro.copyWith(color: cores.textoSecundario),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Ver todas',
                      style: Tipos.rodapeDoFiltro.copyWith(
                        color: cores.acao,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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

/// `38a` — a folha da conta nova: três lugares tracejados onde as pessoas vão entrar, e a ação
/// embaixo, ao alcance do polegar.
class FolhaVazia extends StatelessWidget {
  const FolhaVazia({required this.aoAnotar, required this.aoContarProTeo, super.key});

  final VoidCallback aoAnotar;
  final VoidCallback aoContarProTeo;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      decoration: BoxDecoration(color: cores.folha, borderRadius: Medidas.raioSheetBorda),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: LayoutBuilder(
        builder: (context, restricoes) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: restricoes.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (nome, valor) in const [(0.62, 0.34), (0.48, 0.26), (0.70, 0.39)])
                    _LugarVazio(nome: nome, valor: valor),
                  const Expanded(child: SizedBox(height: Medidas.espaco16)),
                  Text(
                    'Ninguém te deve nada — ainda.',
                    style: Tipos.tituloDaFolhaVazia.copyWith(color: cores.texto),
                  ),
                  const SizedBox(height: Medidas.espaco8),
                  Text(
                    'Anote o primeiro empréstimo: quem, quanto e até quando. Leva uns 15 segundos.',
                    style: Tipos.corpoDaFolhaVazia.copyWith(color: cores.textoSecundario),
                  ),
                  const SizedBox(height: 22),
                  BotaoMeDeve.primario(
                    rotulo: 'Anotar empréstimo',
                    icone: Icones.novaDivida.desenho,
                    rotuloForte: true,
                    aoTocar: aoAnotar,
                  ),
                  const SizedBox(height: Medidas.espaco4),
                  Semantics(
                    container: true,
                    button: true,
                    label: 'ou conte pro Téo, por voz',
                    onTap: aoContarProTeo,
                    excludeSemantics: true,
                    child: AnelDeFoco.aoRedorDe(
                      raio: Medidas.raioPill,
                      child: InkWell(
                        onTap: aoContarProTeo,
                        excludeFromSemantics: true,
                        borderRadius: Medidas.raioPillBorda,
                        child: SizedBox(
                          height: Medidas.alvoMinimo,
                          child: Center(
                            child: Text(
                              'ou conte pro Téo, por voz',
                              style: Tipos.linkDaFolhaVazia.copyWith(color: cores.acao),
                            ),
                          ),
                        ),
                      ),
                    ),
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

/// Um lugar tracejado da conta nova: o círculo da inicial e duas faixas.
class _LugarVazio extends StatelessWidget {
  const _LugarVazio({required this.nome, required this.valor});

  /// A largura de cada faixa, em fração da linha — como o desenho, cada lugar tem um tamanho.
  final double nome;
  final double valor;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: cores.divisorDaLista)),
        ),
        child: Row(
          children: [
            CustomPaint(size: const Size.square(36), painter: _CirculoTracejado(cores.contorno)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(
                    widthFactor: nome,
                    child: FaixaDoEsqueleto(cor: cores.superficieApoio, altura: 10, raio: 5),
                  ),
                  const SizedBox(height: Medidas.espaco8),
                  FractionallySizedBox(
                    widthFactor: valor,
                    child: FaixaDoEsqueleto(cor: cores.superficieApoio, altura: 10, raio: 5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CirculoTracejado extends CustomPainter {
  const _CirculoTracejado(this.cor);

  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    const traco = 0.22;
    final caneta = Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final caixa = Offset.zero & size;
    final raio = caixa.deflate(0.75);
    for (var angulo = 0.0; angulo < 6.283; angulo += traco * 2) {
      canvas.drawArc(raio, angulo, traco, false, caneta);
    }
  }

  @override
  bool shouldRepaint(_CirculoTracejado antes) => antes.cor != cor;
}

/// Os centavos que o texto formatado carrega — é o que a escada de RN-181 mede.
int _centavos(String formatado) => int.tryParse(formatado.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
