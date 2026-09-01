import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'botoes.dart';
import 'rolagem.dart';
import 'cartoes.dart';
import '../icones.dart';

/// Cabeçalho branco do Início (`5a`, `1f`): saudação, total a receber e o progresso do mês.
///
/// Os centavos vêm menores que os reais — 20/700 contra 38/800 —, o que deixa o número grande
/// legível de relance sem perder a precisão.
/// `11a` — o cabeçalho enquanto a lista não chegou.
///
/// Não é o topo com dados de cinza: no desenho é um bloco de barras, sem saudação e sem o
/// "R$ 0,00" que só existiria para desaparecer.
class TopoDoInicioCarregando extends StatelessWidget {
  const TopoDoInicioCarregando({super.key});

  @override
  Widget build(BuildContext context) {
    return PulsoDoEsqueleto(
      construtor: (context, forte, fraca) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        decoration: BoxDecoration(
          color: context.cores.superficie,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(Medidas.raioCabecalho)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FaixaDoEsqueleto(cor: forte, largura: 90, altura: 14),
            // Os 12 do desenho mais os 4 de folga que a linha de apoio ganha.
            const SizedBox(height: 16),
            FaixaDoEsqueleto(cor: fraca, largura: 140, altura: 11, raio: 6),
            const SizedBox(height: Medidas.espaco12),
            FaixaDoEsqueleto(cor: forte, largura: 190, altura: 34, raio: 12),
            const SizedBox(height: Medidas.espaco12),
            FaixaDoEsqueleto(cor: fraca, altura: 8),
          ],
        ),
      ),
    );
  }
}

class TopoDoInicio extends StatelessWidget {
  const TopoDoInicio({
    required this.nome,
    required this.totalFormatado,
    this.recebidoFormatado,
    this.emAbertoFormatado,
    this.percentualRecebido,
    super.key,
  });

  final String nome;

  /// "R$ 1.240,00" — o card separa os centavos sozinho.
  final String totalFormatado;

  /// Ausentes no estado vazio (`1f`), onde não há barra nenhuma.
  final String? recebidoFormatado;
  final String? emAbertoFormatado;
  final int? percentualRecebido;

  @override
  Widget build(BuildContext context) {
    final vazio = percentualRecebido == null;
    final partes = totalFormatado.split(',');
    final reais = partes.first;
    final centavos = partes.length > 1 ? ',${partes[1]}' : '';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, vazio ? 20 : 18, 20, vazio ? 20 : 16),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(Medidas.raioCabecalho)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Oi, $nome', style: Tipos.saudacao),
          SizedBox(height: vazio ? 14 : 10),
          Text('Ainda tenho a receber', style: Tipos.rotuloDoTotal),
          // `1f` — sem nada a receber o zero sai inteiro, num tamanho só e em cinza; com valor,
          // os centavos ficam menores para o número grande ser lido de relance (`5a`).
          if (vazio)
            Text(totalFormatado, style: Tipos.heroi.copyWith(color: context.cores.dica))
          else
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: reais, style: Tipos.heroi),
                  TextSpan(
                    text: centavos,
                    style: Tipos.centavosDoHeroi.copyWith(color: context.cores.textoSecundario),
                  ),
                ],
              ),
            ),
          if (!vazio) ...[
            const SizedBox(height: Medidas.espaco12),
            BarraDeProgresso(
              percentual: percentualRecebido!,
              status: StatusVisual.emDia,
              rotulo: '$percentualRecebido por cento do total já recebido',
            ),
            const SizedBox(height: 6),
            // As duas legendas encolhem em vez de estourar: num total muito grande, ou numa
            // tela estreita, o texto trunca — nunca corta a linha ao meio.
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '$recebidoFormatado recebido',
                    style: Tipos.legendaDaBarra.copyWith(color: context.cores.acao),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: Medidas.espaco8),
                Flexible(
                  child: Text(
                    '$emAbertoFormatado em aberto',
                    style: Tipos.legendaDaBarra.copyWith(color: context.cores.textoSecundario),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Cabeçalho da lista: "Quem me deve" e o link "Quitados (N) →" (`5a`).
class TituloDaLista extends StatelessWidget {
  const TituloDaLista({required this.quantidadeQuitados, required this.aoAbrirQuitados, super.key});

  final int quantidadeQuitados;
  final VoidCallback aoAbrirQuitados;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: Text('Quem me deve', style: Tipos.tituloDaLista, maxLines: 1)),
        if (quantidadeQuitados > 0)
          Semantics(
            // `container: true` cria um nó próprio; sem ele a anotação se funde ao nó de cima
            // e o rótulo some da árvore de acessibilidade.
            container: true,
            button: true,
            label: 'Quitados, $quantidadeQuitados',
            excludeSemantics: true,
            // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
            // anuncia o botão e o duplo-toque não chama nada.
            onTap: aoAbrirQuitados,
            // `12d` — o anel de foco vale para todo componente que recebe foco.
            child: AnelDeFoco.aoRedorDe(
              raio: Medidas.espaco8,
              child: InkWell(
                onTap: aoAbrirQuitados,
                // `1u` — o alvo tem 48; o texto continua com o mesmo tamanho.
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    child: Center(
                      widthFactor: 1,
                      child: Text('Quitados ($quantidadeQuitados) →', style: Tipos.linkDaLista),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// O FAB de `5a`: 60×60, raio 20, com sombra verde. Não é circular — o quadrado arredondado é
/// o que o distingue do botão de microfone logo abaixo.
class BotaoNovaDivida extends StatelessWidget {
  const BotaoNovaDivida({required this.aoTocar, super.key});

  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: Icones.novaDivida.nome,
      // A ação fica no nó anunciado: sem ela o TalkBack lê o botão e o
      // duplo-toque não chama nada.
      onTap: aoTocar,
      // `excludeSemantics`: sem ele o `InkWell` publica um segundo nó tocável dentro deste, e o
      // TalkBack lê o mesmo botão duas vezes — uma delas muda.
      excludeSemantics: true,
      child: Material(
        color: context.cores.acao,
        borderRadius: BorderRadius.circular(Medidas.raioFab),
        elevation: 0,
        // `12d` — o anel de foco vale para todo componente que recebe foco, com o raio do
        // próprio componente.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.raioFab,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: BorderRadius.circular(Medidas.raioFab),
            child: Container(
              width: Medidas.ladoFab,
              height: Medidas.ladoFab,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Medidas.raioFab),
                boxShadow: const [
                  BoxShadow(color: Color(0x66197A34), blurRadius: 16, offset: Offset(0, 6)),
                ],
              ),
              alignment: Alignment.center,
              child: Icon(Icones.novaDivida.desenho, size: 30, color: context.cores.branco),
            ),
          ),
        ),
      ),
    );
  }
}

/// O que a barra do Téo pode oferecer agora (`12c`).
enum EstadoDoMicrofone {
  /// Tem permissão: o botão redondo verde com o microfone.
  disponivel,

  /// Ainda dá para pedir ao sistema: a pílula "Permitir".
  podePedir,

  /// A pessoa já recusou e o pedido não reaparece: a pílula "Abrir ajustes".
  soNosAjustes,
}

/// A pílula das duas barras sem microfone de `12c`.
///
/// "Permitir" é verde clara — é o caminho que a gente quer; "Abrir ajustes" é contornada, porque
/// leva para fora do app.
class _PilulaDoMicrofone extends StatelessWidget {
  const _PilulaDoMicrofone({required this.rotulo, required this.verde, required this.aoTocar});

  final String rotulo;
  final bool verde;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: rotulo,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      excludeSemantics: true,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioPill,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: Medidas.raioPillBorda,
          // `1u` — "o desenho pode ser menor; a área de toque não". O 48 é do `SizedBox` de
          // fora; o `Container` pintado mantém o tamanho desenhado (padding 12/16 sobre 13px,
          // uns 40dp). Com o `minHeight` no mesmo `Container` que pinta, a pílula crescia para
          // 53 e encostava na borda da barra de 56.
          child: SizedBox(
            height: Medidas.alvoMinimo,
            child: Center(
              widthFactor: 1,
              child: Container(
                // Sem `alignment` aqui: um `Container` alinhado cresce até as constraints, e
                // voltaria a ocupar os 48 do alvo. Quem centraliza é o `Center` de fora.
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: verde ? context.cores.containerVerde : Colors.transparent,
                  borderRadius: Medidas.raioPillBorda,
                  border: verde
                      ? null
                      : Border.all(color: context.cores.borda, width: Medidas.bordaCampoRepouso),
                ),
                child: Text(
                  rotulo,
                  style: Tipos.pilulaDoMicrofone.copyWith(
                    color: verde ? context.cores.acaoEscura : context.cores.texto,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A barra do Téo na base do Início (`5a`, `1f`).
///
/// Dá para falar **ou** digitar. Sem permissão o botão de microfone dá lugar à pílula que
/// resolve a permissão, e o texto explica o porquê (`12c`) — o Téo continua 100% funcional por
/// texto.
class BarraDoTeo extends StatelessWidget {
  const BarraDoTeo({
    required this.dica,
    required this.aoTocar,
    required this.aoFalar,
    this.microfone = EstadoDoMicrofone.disponivel,
    this.aoPedirMicrofone,
    this.rotuloDaAcao,
    super.key,
  });

  /// 'Pergunte pro Téo: "Carlos pagou 100"' no Início com dados; outra frase no vazio.
  final String dica;

  final VoidCallback aoTocar;
  final VoidCallback aoFalar;

  /// `12c` — o que a barra oferece agora.
  final EstadoDoMicrofone microfone;

  /// O toque na pílula de `12c`: pedir a permissão ou abrir os Ajustes.
  final VoidCallback? aoPedirMicrofone;

  final String? rotuloDaAcao;

  /// `12c` — sem microfone a barra explica o porquê no lugar da dica de fala.
  String get _dicaDoEstado => switch (microfone) {
    EstadoDoMicrofone.disponivel => dica,
    EstadoDoMicrofone.podePedir => 'Digite pro Téo — o mic está sem permissão',
    EstadoDoMicrofone.soNosAjustes => 'Ative o microfone nos Ajustes do Android',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      color: context.cores.fundo,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Material(
        color: context.cores.superficie,
        borderRadius: Medidas.raioPillBorda,
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.raioPill,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioPillBorda,
            child: Container(
              height: Medidas.alturaBarraDoTeo,
              padding: const EdgeInsets.only(left: 14, right: 8),
              decoration: BoxDecoration(
                borderRadius: Medidas.raioPillBorda,
                border: Border.all(color: context.cores.borda, width: Medidas.bordaCampoRepouso),
                boxShadow: const [
                  BoxShadow(color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 4)),
                ],
              ),
              child: Row(
                children: [
                  // Sem permissão a barra vira um convite de texto: o losango sai para o aviso
                  // caber numa linha só, como no desenho de `12c`.
                  if (microfone == EstadoDoMicrofone.disponivel) ...[
                    const _LosangoDoTeo(),
                    const SizedBox(width: Medidas.espaco12),
                  ],
                  Expanded(
                    child: Text(
                      _dicaDoEstado,
                      // Sem microfone o texto explica uma pendência, e vem um degrau mais escuro
                      // que a dica normal de `5a` (`12c`).
                      style: microfone == EstadoDoMicrofone.disponivel
                          ? Tipos.dicaDoTeo
                          : Tipos.dicaDoTeo.copyWith(color: context.cores.textoSecundario),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: Medidas.espaco12),
                  if (microfone == EstadoDoMicrofone.disponivel)
                    Semantics(
                      container: true,
                      button: true,
                      label: rotuloDaAcao ?? Icones.microfone.nome,
                      // A ação fica no nó anunciado: sem ela o TalkBack lê o botão e o
                      // duplo-toque não chama nada.
                      onTap: aoFalar,
                      // `excludeSemantics`: sem ele o `InkResponse` publica um segundo nó tocável
                      // dentro deste, e o TalkBack lê o mesmo botão duas vezes — um deles mudo.
                      excludeSemantics: true,
                      // `12d` — o anel de foco vale para todo componente que recebe foco, com o
                      // raio do próprio componente: o mic é redondo.
                      child: AnelDeFoco.aoRedorDe(
                        raio: Medidas.ladoMic / 2,
                        child: InkResponse(
                          onTap: aoFalar,
                          radius: Medidas.ladoMic / 2,
                          child: Container(
                            width: Medidas.ladoMic,
                            height: Medidas.ladoMic,
                            decoration: BoxDecoration(
                              color: context.cores.acao,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icones.microfone.desenho,
                              size: 22,
                              color: context.cores.branco,
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    _PilulaDoMicrofone(
                      rotulo: microfone == EstadoDoMicrofone.podePedir
                          ? 'Permitir'
                          : 'Abrir ajustes',
                      verde: microfone == EstadoDoMicrofone.podePedir,
                      aoTocar: aoPedirMicrofone,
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

/// O losango verde é a marca do Téo (`12e`).
class _LosangoDoTeo extends StatelessWidget {
  const _LosangoDoTeo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(color: context.cores.containerVerde, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Transform.rotate(
        angle: 0.7853981633974483, // 45°
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: context.cores.acao,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }
}

/// Faixa do banner (`5a`, `1k`): largura da tela × 50dp, adaptativo — não o formato fixo
/// 320×50 (`12f`). Assinante Pro não vê nenhum anúncio (RN-152).
class BannerDeAnuncio extends StatelessWidget {
  const BannerDeAnuncio({this.criativo, super.key});

  /// O anúncio da rede. Enquanto ele não carrega, fica a faixa cinza do desenho — o espaço não
  /// pode pular de tamanho quando o anúncio chega.
  final Widget? criativo;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      // A faixa tem a altura do desenho (`12f`: "largura da tela × 50dp") e **clipa** o que
      // vier maior: o tamanho adaptativo do AdMob varia de aparelho para aparelho, e um
      // criativo mais alto empurraria a barra do Téo e o FAB, que são posicionados a partir
      // desta altura.
      child: Container(
        height: Medidas.alturaBanner,
        width: double.infinity,
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          color: context.cores.superficieApoio,
          border: Border(top: BorderSide(color: context.cores.divisor)),
        ),
        alignment: Alignment.center,
        child: criativo ?? Text('Anúncio', style: Tipos.minimo),
      ),
    );
  }
}

/// As três abas fixas da base (`1a`, `5a`): Início · Resumo · Ajustes.
enum Aba { inicio, resumo, ajustes }

class BarraDeAbas extends StatelessWidget {
  const BarraDeAbas({required this.ativa, required this.aoTrocar, super.key});

  final Aba ativa;
  final ValueChanged<Aba> aoTrocar;

  @override
  Widget build(BuildContext context) {
    // Grupo de travessia próprio: a barra é percorrida como um bloco, na posição dela. Sem isso
    // a política de ordem de leitura intercalava as três abas com o rodapé do conteúdo, que cai
    // na mesma faixa vertical — em `1l`, o TAB parava três vezes em "Início" e deixava "Resumo"
    // e "Ajustes" para trás.
    // A barra de navegação do sistema (os três botões, ou a faixa de gestos) fica **por cima**
    // do que o app desenha na base. As telas usam `SafeArea(bottom: false)` para o fundo chegar
    // até a borda, e sem este padding a barra de abas ia parar debaixo dela: no aparelho, os
    // rótulos "Início", "Resumo" e "Ajustes" apareciam cortados pelos botões do Android. Os
    // goldens rodam numa janela sem áreas do sistema, então nada disso aparecia em teste.
    final sistema = MediaQuery.viewPaddingOf(context).bottom;
    return FocusTraversalGroup(
      child: Container(
        height: Medidas.alturaBarraDeAbas + sistema,
        padding: EdgeInsets.only(bottom: sistema),
        decoration: BoxDecoration(
          color: context.cores.superficie,
          border: Border(top: BorderSide(color: context.cores.divisor)),
        ),
        child: Row(
          children: [
            _ItemDeAba(
              rotulo: Icones.inicio.nome,
              icone: (ativa == Aba.inicio ? Icones.inicioAtivo : Icones.inicio).desenho,
              ativa: ativa == Aba.inicio,
              aoTocar: () => aoTrocar(Aba.inicio),
            ),
            _ItemDeAba(
              rotulo: Icones.resumo.nome,
              icone: (ativa == Aba.resumo ? Icones.resumoAtivo : Icones.resumo).desenho,
              ativa: ativa == Aba.resumo,
              aoTocar: () => aoTrocar(Aba.resumo),
            ),
            _ItemDeAba(
              rotulo: Icones.ajustes.nome,
              icone: (ativa == Aba.ajustes ? Icones.ajustesAtivo : Icones.ajustes).desenho,
              ativa: ativa == Aba.ajustes,
              aoTocar: () => aoTrocar(Aba.ajustes),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemDeAba extends StatelessWidget {
  const _ItemDeAba({
    required this.rotulo,
    required this.icone,
    required this.ativa,
    required this.aoTocar,
  });

  final String rotulo;
  final IconData icone;
  final bool ativa;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        container: true,
        button: true,
        selected: ativa,
        label: rotulo,
        excludeSemantics: true,
        // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
        // anuncia o botão e o duplo-toque não chama nada.
        onTap: aoTocar,
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.espaco8,
          child: InkWell(
            onTap: aoTocar,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icone, size: 22, color: ativa ? context.cores.acao : context.cores.dica),
                const SizedBox(height: Medidas.espaco4),
                Text(rotulo, style: ativa ? Tipos.abaAtiva : Tipos.abaInativa),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Estado ilustrado de tela cheia — `1f` (vazio) e `1m` (erro).
///
/// Círculo de 120dp com a forma dentro, título 22/800 e corpo 15, tudo centralizado com 40dp
/// de margem lateral.
class EstadoIlustrado extends StatelessWidget {
  const EstadoIlustrado({
    required this.titulo,
    required this.descricao,
    required this.corDoCirculo,
    required this.corDaForma,
    this.icone,
    this.acoes = const [],
    super.key,
  });

  final String titulo;
  final String descricao;

  /// Nulo em `1m`, onde a forma é o losango vazio — sem nada escrito dentro.
  final IconData? icone;
  final Color corDoCirculo;
  final Color corDaForma;
  final List<Widget> acoes;

  @override
  Widget build(BuildContext context) {
    // Rola quando não cabe: a ilustração de 120, o título e a descrição de RN-150 somam mais que
    // a tela num aparelho pequeno, ou num de 393 com a fonte grande do sistema — e `1f` é a
    // primeira tela de quem instala o app. Enquanto couber, segue centralizado como no desenho.
    return MioloQueRola(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(color: corDoCirculo, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: _forma(context),
            ),
            const SizedBox(height: Medidas.espaco16),
            Text(titulo, style: Tipos.tituloDeEstado, textAlign: TextAlign.center),
            const SizedBox(height: Medidas.espaco16),
            Text(descricao, style: Tipos.corpoLongo, textAlign: TextAlign.center),
            for (final acao in acoes) ...[const SizedBox(height: Medidas.espaco16), acao],
          ],
        ),
      ),
    );
  }

  /// `1f` e os vazios: quadrado de 56, raio 18, com o ícone dentro. `1m`: o losango de 52, raio
  /// 16, girado — sem ícone, porque a forma sozinha já é o aviso.
  Widget _forma(BuildContext context) {
    final glifo = icone;
    if (glifo == null) {
      return Transform.rotate(
        angle: math.pi / 4,
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: corDaForma,
            borderRadius: BorderRadius.circular(Medidas.espaco16),
          ),
        ),
      );
    }
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: corDaForma,
        borderRadius: BorderRadius.circular(Medidas.raioCard),
      ),
      alignment: Alignment.center,
      child: Icon(glifo, size: 30, color: context.cores.branco),
    );
  }
}
