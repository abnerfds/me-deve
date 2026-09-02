import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'botoes.dart';
import 'orbe_do_teo.dart';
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
        // `20a` — o "+" deixou de ser verde cheio quando o Téo chegou à barra: o verde sólido
        // agora é só dele. Dois botões cheios na mesma altura disputariam a mesma atenção.
        color: context.cores.superficie,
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
                border: Border.all(color: context.cores.acao, width: 2),
              ),
              alignment: Alignment.center,
              child: Icon(Icones.novaDivida.desenho, size: 28, color: context.cores.acao),
            ),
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
  const BarraDeAbas({
    required this.ativa,
    required this.aoTrocar,
    this.aoAbrirTeo,
    this.estadoDoTeo = EstadoDoTeo.repouso,
    this.teoApressado = false,
    this.aoTerminarAReacao,
    super.key,
  });

  final Aba ativa;
  final ValueChanged<Aba> aoTrocar;

  /// `22a` — o Téo vive no meio da barra, entre Resumo e Ajustes. Nulo onde ele não cabe:
  /// `11a` não tem lista, e sem lista não há nada sobre o que perguntar.
  ///
  /// O toque abre a conversa, não o microfone: quem ainda não assina precisa ver o convite de
  /// `4f` antes, e o microfone tem o botão dele dentro de `3b`.
  final VoidCallback? aoAbrirTeo;

  final EstadoDoTeo estadoDoTeo;

  /// `22b` — respiração acelerada porque alguém está atrasado.
  final bool teoApressado;

  final VoidCallback? aoTerminarAReacao;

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
    // `22a` — o disco do Téo sobe 26 acima da barra, e essa faixa faz parte do componente: o
    // que fica fora da caixa do pai não recebe toque, e metade do botão seria só desenho.
    final comTeo = aoAbrirTeo != null;
    final subida = comTeo ? Medidas.subidaDoDisco : 0.0;

    Widget slot(Widget aba) => Expanded(
      child: Align(
        alignment: Alignment.bottomCenter,
        // A aba ocupa só os 64 de baixo: a faixa por onde o disco sobe é dele.
        child: SizedBox(height: Medidas.alturaBarraDeAbas, child: aba),
      ),
    );

    return FocusTraversalGroup(
      child: SizedBox(
        height: Medidas.alturaBarraDeAbas + subida + sistema,
        child: Stack(
          children: [
            // A barra desenhada continua com 64; a faixa de cima é transparente.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: Medidas.alturaBarraDeAbas + sistema,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.cores.superficie,
                  border: Border(top: BorderSide(color: context.cores.divisor)),
                ),
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: sistema,
              child: Row(
                children: [
                  slot(
                    _ItemDeAba(
                      rotulo: Icones.inicio.nome,
                      icone: (ativa == Aba.inicio ? Icones.inicioAtivo : Icones.inicio).desenho,
                      ativa: ativa == Aba.inicio,
                      aoTocar: () => aoTrocar(Aba.inicio),
                    ),
                  ),
                  slot(
                    _ItemDeAba(
                      rotulo: Icones.resumo.nome,
                      icone: (ativa == Aba.resumo ? Icones.resumoAtivo : Icones.resumo).desenho,
                      ativa: ativa == Aba.resumo,
                      aoTocar: () => aoTrocar(Aba.resumo),
                    ),
                  ),
                  if (comTeo)
                    _DiscoDoTeo(
                      estado: estadoDoTeo,
                      apressado: teoApressado,
                      aoTocar: aoAbrirTeo!,
                      aoTerminarAReacao: aoTerminarAReacao,
                    ),
                  slot(
                    _ItemDeAba(
                      rotulo: Icones.ajustes.nome,
                      icone: (ativa == Aba.ajustes ? Icones.ajustesAtivo : Icones.ajustes).desenho,
                      ativa: ativa == Aba.ajustes,
                      aoTocar: () => aoTrocar(Aba.ajustes),
                    ),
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

/// O Téo no meio da barra de abas (`22a`).
///
/// Não é uma aba: é uma ação. Por isso não tem rótulo, não fica "ativo", e sobe para fora da
/// barra — o disco do mesmo tom da superfície abre um buraco nela, e é isso que diz que o botão
/// está numa camada acima das três abas.
class _DiscoDoTeo extends StatelessWidget {
  const _DiscoDoTeo({
    required this.estado,
    required this.apressado,
    required this.aoTocar,
    this.aoTerminarAReacao,
  });

  final EstadoDoTeo estado;
  final bool apressado;
  final VoidCallback aoTocar;
  final VoidCallback? aoTerminarAReacao;

  @override
  Widget build(BuildContext context) {
    // Largura fixa, e não um quarto da barra: o disco tem o tamanho que tem, e as três abas
    // ficam com o resto. Com a fonte grande do sistema, um quarto não cabia "Ajustes" numa
    // linha só, e o rótulo quebrava em duas.
    return SizedBox(
      width: Medidas.discoDoTeo,
      child: Align(
        alignment: Alignment.topCenter,
        child: Semantics(
          container: true,
          button: true,
          label: apressado ? 'Falar com o Téo — tem um aviso' : 'Falar com o Téo',
          excludeSemantics: true,
          onTap: aoTocar,
          child: Material(
            color: context.cores.superficie,
            shape: const CircleBorder(),
            child: AnelDeFoco.aoRedorDe(
              raio: Medidas.discoDoTeo / 2,
              child: InkWell(
                onTap: aoTocar,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: Medidas.discoDoTeo,
                  height: Medidas.discoDoTeo,
                  child: Center(
                    child: OrbeDoTeo(
                      estado: estado,
                      lado: 64,
                      apressado: apressado,
                      aoTerminar: aoTerminarAReacao,
                    ),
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
    return Semantics(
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
              // Uma linha só: com o Téo no meio a aba ficou mais estreita, e na fonte grande
              // do sistema "Ajustes" quebrava em duas — o que estourava a altura da barra.
              Text(
                rotulo,
                style: ativa ? Tipos.abaAtiva : Tipos.abaInativa,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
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
