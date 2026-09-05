import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'botoes.dart';
import 'orbe_do_teo.dart';
import 'rolagem.dart';
import 'cartoes.dart';
import 'valor.dart';
import '../../dados/dinheiro.dart';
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
    required this.totalFormatado,
    this.aoBuscar,
    this.recebidoFormatado,
    this.percentualRecebido,
    this.atrasados = 0,
    this.emDia = 0,
    this.quitados = 0,
    this.filtro = '',
    this.aoFiltrar,
    this.aoVerQuitados,
    super.key,
  });

  /// "R$ 989.309,04" — o card separa os centavos sozinho (RN-181).
  final String totalFormatado;

  /// Ausentes no estado vazio (`1f`), onde não há barra nenhuma.
  final String? recebidoFormatado;
  final int? percentualRecebido;

  /// `27a` — os três chips que resumem a lista em uma linha, e filtram.
  final int atrasados;
  final int emDia;
  final int quitados;

  /// "atrasados", "em_dia" ou vazio.
  final String filtro;
  final ValueChanged<String>? aoFiltrar;
  final VoidCallback? aoVerQuitados;

  /// Abre a busca do topo. Com 36 pessoas na lista, rolar até um nome é o gesto mais caro.
  final VoidCallback? aoBuscar;

  @override
  Widget build(BuildContext context) {
    final vazio = percentualRecebido == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // `27a` — o título vive na altura de app bar, com a busca à direita. A saudação saiu:
        // ela não dizia nada que o herói ou os chips já não digam.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Row(
            children: [
              Expanded(child: Text('Quem me deve', style: Tipos.tituloDoInicio)),
              // Sem para onde levar, a lupa não aparece: um botão anunciado que não faz nada é
              // pior do que botão nenhum para quem usa leitor de tela.
              if (aoBuscar != null) ...[
                const SizedBox(width: Medidas.espaco12),
                _BotaoRedondo(icone: Icones.buscar, aoTocar: aoBuscar!),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: context.cores.superficie,
              borderRadius: BorderRadius.circular(Medidas.raioCardGrande),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ainda tenho a receber',
                  style: Tipos.rotuloDoTotal.copyWith(color: context.cores.textoSecundario),
                ),
                // `1f` — sem nada a receber o zero sai inteiro, num tamanho só e em cinza.
                if (vazio)
                  Text(totalFormatado, style: Tipos.heroi.copyWith(color: context.cores.dica))
                else
                  ValorGrande(
                    formatado: totalFormatado,
                    // RN-181 — a escada: o herói cai de 28 conforme os dígitos crescem.
                    tamanho: escadaDoValor(_centavosDoTexto(totalFormatado), base: 28),
                    cor: context.cores.texto,
                  ),
                if (!vazio) ...[
                  const SizedBox(height: 11),
                  BarraDeProgresso(
                    percentual: percentualRecebido!,
                    status: StatusVisual.emDia,
                    rotulo: '$percentualRecebido por cento do total já recebido',
                  ),
                  const SizedBox(height: Medidas.espaco8),
                  // `27a`, regra 3 — rótulo e valor na mesma linha, mas como frase: os dois
                  // números de sete dígitos nas pontas da linha é que empurravam tudo.
                  Text.rich(
                    TextSpan(
                      style: Tipos.legendaDaBarra.copyWith(color: context.cores.textoSecundario),
                      children: [
                        const TextSpan(text: 'já recebi '),
                        TextSpan(
                          text: recebidoFormatado,
                          style: Tipos.legendaDaBarra.copyWith(
                            color: context.cores.acao,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (atrasados + emDia + quitados > 0) ...[
                  const SizedBox(height: Medidas.espaco12),
                  _ChipsDoTopo(
                    atrasados: atrasados,
                    emDia: emDia,
                    quitados: quitados,
                    filtro: filtro,
                    aoFiltrar: aoFiltrar,
                    aoVerQuitados: aoVerQuitados,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Os centavos que o texto formatado carrega — é o que a escada de RN-181 mede.
  int _centavosDoTexto(String formatado) {
    final digitos = formatado.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digitos) ?? 0;
  }
}

/// `27a` — os três chips do topo: dois filtram, o terceiro leva a `11c`.
class _ChipsDoTopo extends StatelessWidget {
  const _ChipsDoTopo({
    required this.atrasados,
    required this.emDia,
    required this.quitados,
    required this.filtro,
    required this.aoFiltrar,
    required this.aoVerQuitados,
  });

  final int atrasados;
  final int emDia;
  final int quitados;
  final String filtro;
  final ValueChanged<String>? aoFiltrar;
  final VoidCallback? aoVerQuitados;

  @override
  Widget build(BuildContext context) {
    final filtrar = aoFiltrar;
    return Wrap(
      spacing: Medidas.espaco8,
      runSpacing: Medidas.espaco8,
      children: [
        if (atrasados > 0)
          _Chip(
            rotulo: '$atrasados ${atrasados == 1 ? 'atrasado' : 'atrasados'}',
            fundo: context.cores.containerVermelho,
            tinta: context.cores.erro,
            escolhido: filtro == 'atrasados',
            // Tocar no chip que já está ligado desliga o filtro: é o caminho de volta, e sem
            // ele a pessoa ficaria presa no recorte.
            aoTocar: filtrar == null
                ? null
                : () => filtrar(filtro == 'atrasados' ? '' : 'atrasados'),
          ),
        if (emDia > 0)
          _Chip(
            rotulo: '$emDia em dia',
            fundo: context.cores.divisor,
            tinta: context.cores.texto,
            escolhido: filtro == 'em_dia',
            aoTocar: filtrar == null ? null : () => filtrar(filtro == 'em_dia' ? '' : 'em_dia'),
          ),
        if (quitados > 0)
          _Chip(
            rotulo: '$quitados ${quitados == 1 ? 'quitado' : 'quitados'} →',
            // O leitor de tela não lê a seta: ela diz "leva para outro lugar" a quem vê, e
            // anunciada vira "um quitado, seta para a direita".
            comoSeLe: '$quitados ${quitados == 1 ? 'quitado' : 'quitados'}',
            fundo: context.cores.containerVerde,
            tinta: context.cores.acao,
            escolhido: false,
            aoTocar: aoVerQuitados,
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    this.comoSeLe,
    required this.rotulo,
    required this.fundo,
    required this.tinta,
    required this.escolhido,
    required this.aoTocar,
  });

  final String rotulo;
  final Color fundo;
  final Color tinta;

  /// O que o leitor de tela anuncia, quando o rótulo tem um glifo que só faz sentido à vista.
  final String? comoSeLe;

  final bool escolhido;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: escolhido,
      label: comoSeLe ?? rotulo,
      onTap: aoTocar,
      excludeSemantics: true,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioPill,
        child: Material(
          color: Colors.transparent,
          borderRadius: Medidas.raioPillBorda,
          child: InkWell(
            onTap: aoTocar,
            excludeFromSemantics: true,
            borderRadius: Medidas.raioPillBorda,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
              child: Center(
                widthFactor: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco12, vertical: 7),
                  decoration: BoxDecoration(
                    color: fundo,
                    borderRadius: Medidas.raioPillBorda,
                    // O escolhido ganha um anel da própria tinta: sem ele, o chip ligado e o
                    // desligado eram a mesma pílula, e nada dizia qual filtro estava valendo.
                    border: escolhido ? Border.all(color: tinta, width: 1.5) : null,
                  ),
                  child: Text(rotulo, style: Tipos.chipDoTopo.copyWith(color: tinta), maxLines: 1),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O botão redondo de 44 do topo (`27a`).
class _BotaoRedondo extends StatelessWidget {
  const _BotaoRedondo({required this.icone, required this.aoTocar});

  final Icone icone;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: icone.nome,
      onTap: aoTocar,
      excludeSemantics: true,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.alvoMinimo / 2,
        child: Material(
          color: context.cores.superficie,
          shape: const CircleBorder(),
          child: InkResponse(
            onTap: aoTocar,
            excludeFromSemantics: true,
            radius: Medidas.alvoMinimo / 2,
            child: SizedBox(
              width: Medidas.alvoMinimo,
              height: Medidas.alvoMinimo,
              child: Icon(icone.desenho, size: 20, color: context.cores.texto),
            ),
          ),
        ),
      ),
    );
  }
}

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
                // `20a` — sem sombra: no escuro a elevação vem da superfície mais clara, e o
                // desenho tirou a sombra do FAB nas duas peles.
                boxShadow: context.cores.comSombra
                    ? const [
                        BoxShadow(color: Color(0x66197A34), blurRadius: 16, offset: Offset(0, 6)),
                      ]
                    : null,
              ),
              alignment: Alignment.center,
              child: Icon(Icones.novaDivida.desenho, size: 30, color: context.cores.sobreAcao),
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
            if (aoAbrirTeo != null)
              _CelulaDoTeo(
                estado: estadoDoTeo,
                apressado: teoApressado,
                aoTocar: aoAbrirTeo!,
                aoTerminarAReacao: aoTerminarAReacao,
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

/// O Téo, terceira célula da barra (`24b`).
///
/// Não é uma aba: é alguém. Por isso não tem rótulo — e a ausência do rótulo é justamente o que
/// o separa dos três lugares ao lado. O alvo é a célula inteira, de 76dp de altura.
class _CelulaDoTeo extends StatelessWidget {
  const _CelulaDoTeo({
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
    return Expanded(
      child: Semantics(
        container: true,
        button: true,
        label: apressado ? 'Falar com o Téo — tem um aviso' : 'Falar com o Téo',
        excludeSemantics: true,
        onTap: aoTocar,
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.espaco8,
          child: InkWell(
            onTap: aoTocar,
            child: Center(
              child: OrbeDoTeo(
                estado: estado,
                lado: Medidas.orbeDaBarra,
                apressado: apressado,
                aoTerminar: aoTerminarAReacao,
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
                // `24b` — o inativo é o cinza secundário: no escuro a cor de dica é um degrau
                // abaixo dela, e o ícone sumia no Verde Noite.
                Icon(
                  icone,
                  size: 18,
                  color: ativa ? context.cores.acao : context.cores.textoSecundario,
                ),
                const SizedBox(height: Medidas.espaco4),
                // Uma linha só: com o Téo no meio a aba ficou mais estreita, e na fonte grande
                // do sistema "Ajustes" quebrava em duas — o que estourava a altura da barra.
                Text(
                  rotulo,
                  style: ativa
                      ? Tipos.abaAtiva
                      : Tipos.abaInativa.copyWith(color: context.cores.textoSecundario),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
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
            Text(
              descricao,
              style: Tipos.corpoLongo.copyWith(color: context.cores.textoSecundario),
              textAlign: TextAlign.center,
            ),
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
      // Sobre o verde cheio vale o par de contraste de `16e`: branco em cima dele fica em 2:1
      // no tema escuro, abaixo dos 3:1 que um elemento gráfico precisa.
      child: Icon(glifo, size: 30, color: context.sobreOCheio(corDaForma)),
    );
  }
}
