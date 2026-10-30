import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'botoes.dart';
import 'orbe_do_teo.dart';
import 'rolagem.dart';
import '../icones.dart';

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
  const BannerDeAnuncio({this.criativo, this.cobreOSistema = false, super.key});

  /// O anúncio da rede. Enquanto ele não carrega, fica a faixa cinza do desenho — o espaço não
  /// pode pular de tamanho quando o anúncio chega.
  final Widget? criativo;

  /// `38e` — embaixo da barra de abas, a faixa é quem encosta na borda: a navegação do sistema
  /// fica por cima dela, e não por cima do criativo.
  final bool cobreOSistema;

  @override
  Widget build(BuildContext context) {
    final sistema = cobreOSistema ? MediaQuery.viewPaddingOf(context).bottom : 0.0;
    return ExcludeSemantics(
      // A faixa tem a altura do desenho (`12f`: "largura da tela × 50dp") e **clipa** o que
      // vier maior: o tamanho adaptativo do AdMob varia de aparelho para aparelho, e um
      // criativo mais alto empurraria a barra do Téo e o FAB, que são posicionados a partir
      // desta altura.
      child: Container(
        height: Medidas.alturaBanner + sistema,
        width: double.infinity,
        clipBehavior: Clip.hardEdge,
        padding: EdgeInsets.only(bottom: sistema),
        decoration: BoxDecoration(
          color: context.cores.fundoDoAnuncio,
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
    this.cobreOSistema = true,
    super.key,
  });

  final Aba ativa;

  /// Se a barra cobre a navegação do sistema. Falso quando o anúncio vem **abaixo** dela
  /// (`38e`): aí é a faixa do anúncio que encosta na borda e cobre o sistema.
  final bool cobreOSistema;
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
    final sistema = cobreOSistema ? MediaQuery.viewPaddingOf(context).bottom : 0.0;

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
