import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart';

import '../../estado/avisos.dart';
import '../../design/componentes/botoes.dart';
import '../../design/componentes/ajustes.dart';
import '../../design/componentes/exportacao.dart';
import '../../design/componentes/campos.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/inicio.dart';
import '../../design/componentes/teo.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../inicio/tela_inicio.dart';

/// `1l` — Ajustes: lembretes, conta e Me Deve Pro.
///
/// Não há anúncio aqui: a faixa só aparece em Início e Resumo (RN-150).
class TelaAjustes extends StatelessWidget {
  const TelaAjustes({
    required this.estado,
    required this.aparencia,
    required this.aoEscolherAparencia,
    required this.aoMudarLembreteDeAtraso,
    required this.aoMudarLembreteDiario,
    required this.aoAlterarSenha,
    required this.aoExportar,
    required this.aoSair,
    required this.aoExcluirConta,
    required this.aoAbrirPro,
    required this.aoAbrirTermos,
    required this.aoAbrirPrivacidade,
    required this.aoAbrirExclusaoNaWeb,
    required this.aoTrocarAba,
    required this.aoAbrirTeo,
    required this.aoTentarDeNovo,
    this.perfil,
    required this.versao,
    this.precoDoPro,
    this.mesGratis = true,
    this.avisoDeFalha,
    this.notificacoesBloqueadas = false,
    this.semInternet = false,
    this.falhasSeguidas = 0,
    this.aoFalarComSuporte,
    super.key,
  });

  final EstadoDoInicio estado;

  /// `1l` — o interruptor que não gravou. Voltar sozinho e em silêncio parecia defeito do toque.
  ///
  /// Mensagem e fechamento andam juntos num campo só: quem mostra o aviso é quem sabe limpá-lo,
  /// e separá-los criava um estado impossível — aviso sem quem o desmonte.
  final ({String mensagem, VoidCallback aoFechar})? avisoDeFalha;

  /// O celular não deixa o app notificar. Os interruptores aparecem desligados mesmo com a conta
  /// pedindo lembrete: ligado e sem nada chegando, a tela mentia.
  final bool notificacoesBloqueadas;
  final Perfil? perfil;

  /// Levam o perfil junto: quem chama precisa dele e a tela já o tem em mãos aqui — sem isso o
  /// fluxo carregaria uma guarda de nulo que nenhum teste alcança, porque o interruptor só existe
  /// depois que o perfil chegou.
  /// `16d` — qual pele o app veste, e como trocá-la.
  final ThemeMode aparencia;

  /// `25a` — abre a folha de exportação (`25b`). Sem Pro ela abre igual: o que a assinatura
  /// compra é o botão de gerar, e esconder a folha esconderia o que se está vendendo.
  final VoidCallback aoExportar;
  final ValueChanged<ThemeMode> aoEscolherAparencia;

  final void Function(Perfil perfil, bool valor) aoMudarLembreteDeAtraso;
  final void Function(Perfil perfil, bool valor) aoMudarLembreteDiario;
  final void Function(Perfil perfil) aoAlterarSenha;
  final VoidCallback aoSair;
  final VoidCallback aoExcluirConta;
  final VoidCallback aoAbrirPro;
  final VoidCallback aoAbrirTermos;
  final VoidCallback aoAbrirPrivacidade;

  /// A página de exclusão fora do app (`12f`), que o Play exige linkada em Ajustes.
  final VoidCallback aoAbrirExclusaoNaWeb;
  final ValueChanged<Aba> aoTrocarAba;

  /// `22a` — o Téo vive na barra de abas, e por isso está nas três telas que a têm.
  final VoidCallback aoAbrirTeo;
  final VoidCallback aoTentarDeNovo;

  /// A versão instalada, vinda do próprio pacote — `1l` mostra a que a pessoa tem no aparelho.
  final String versao;

  /// O preço do Pro dito pela loja, quando ela já respondeu.
  final String? precoDoPro;

  /// Se o Google oferece o mês grátis a esta conta (`OfertaDoPro.mesGratis`).
  final bool mesGratis;
  final bool semInternet;
  final int falhasSeguidas;
  final VoidCallback? aoFalarComSuporte;

  @override
  Widget build(BuildContext context) {
    if (estado == EstadoDoInicio.erro) {
      return TelaDeErro(
        semInternet: semInternet,
        falhasSeguidas: falhasSeguidas,
        aoTentarDeNovo: aoTentarDeNovo,
        aoFalarComSuporte: aoFalarComSuporte,
      );
    }

    final aviso = avisoDeFalha;
    return Scaffold(
      backgroundColor: context.cores.fundo,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
                  child: Text('Ajustes', style: Tipos.tituloTela),
                ),
                // O conteúdo é um bloco de travessia, a barra é outro. Sem separar, a ordem de
                // leitura intercalava as abas com os links do rodapé — que ficam na mesma faixa
                // vertical — e o teclado voltava a uma aba já visitada em vez de seguir para o
                // link seguinte.
                Expanded(child: FocusTraversalGroup(child: _miolo(context))),
                ReservaDoAviso(
                  child: BarraDeAbas(
                    ativa: Aba.ajustes,
                    aoTrocar: aoTrocarAba,
                    aoAbrirTeo: aoAbrirTeo,
                  ),
                ),
              ],
            ),
            if (aviso != null)
              Positioned(
                left: Medidas.espaco16,
                right: Medidas.espaco16,
                // A barra de abas soma a área da navegação do sistema à própria altura; o
                // toast, que fica logo acima dela, precisa somar a mesma coisa — senão cobre
                // as abas num aparelho com botões na base.
                bottom:
                    Medidas.alturaBarraDeAbas +
                    Medidas.espaco12 +
                    MediaQuery.viewPaddingOf(context).bottom,
                child: ToastDoTeo(mensagem: aviso.mensagem, aoFechar: aviso.aoFechar),
              ),
          ],
        ),
      ),
    );
  }

  Widget _miolo(BuildContext context) {
    final dados = perfil;
    if (estado == EstadoDoInicio.carregando || dados == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        children: const [
          EsqueletoDeCard(),
          SizedBox(height: Medidas.espaco12),
          EsqueletoDeCard(),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      children: [
        // `16d` põe a aparência no topo, antes dos lembretes.
        EscolhaDeAparencia(escolhido: aparencia, aoEscolher: aoEscolherAparencia),
        const SizedBox(height: Medidas.espaco12),
        GrupoDeAjustes(
          linhas: [
            LinhaComToggle(
              titulo: 'Lembretes de cobrança',
              descricao: 'Avisar quando alguém atrasar',
              ligado: dados.lembreteAtraso && !notificacoesBloqueadas,
              aoMudar: (valor) => aoMudarLembreteDeAtraso(dados, valor),
            ),
            LinhaComToggle(
              titulo: 'Lembrar todo dia',
              descricao: 'Às 9h, só se houver atraso',
              ligado: dados.lembreteDiario && !notificacoesBloqueadas,
              aoMudar: (valor) => aoMudarLembreteDiario(dados, valor),
            ),
          ],
        ),
        const SizedBox(height: Medidas.espaco12),
        // `25a` — um bloco próprio, entre os lembretes e a conta: separa "o que o app faz" de
        // "o que é meu". É onde a pessoa procura os próprios dados.
        GrupoDeAjustes(
          rotulo: 'SEUS DADOS',
          linhas: [LinhaDeExportar(pro: dados.pro, aoTocar: aoExportar)],
        ),
        const SizedBox(height: Medidas.espaco12),
        GrupoDeAjustes(
          linhas: [
            LinhaDoPerfil(nome: dados.nome, email: dados.email),
            LinhaComSeta(titulo: 'Alterar senha', aoTocar: () => aoAlterarSenha(dados)),
            LinhaComSeta(titulo: 'Sair da conta', aoTocar: aoSair),
            LinhaComSeta(titulo: 'Excluir conta', destrutiva: true, aoTocar: aoExcluirConta),
          ],
        ),
        const SizedBox(height: Medidas.espaco12),
        // Com assinatura ativa, o convite dá lugar ao card de `12b` (RN-141) — que é por onde o
        // assinante chega até a tela de gerenciar.
        if (dados.pro)
          CardDeAssinaturaAtiva(aoAbrir: aoAbrirPro, emCarencia: dados.emCarencia)
        else
          CardDoPro(aoAssinar: aoAbrirPro, preco: precoDoPro, mesGratis: mesGratis),
        const SizedBox(height: Medidas.espaco12),
        _rodape(context),
      ],
    );
  }

  Widget _rodape(BuildContext context) {
    return Column(
      children: [
        _LinksDoRodape(
          links: [
            ('Termos de Uso', aoAbrirTermos),
            ('Política de Privacidade', aoAbrirPrivacidade),
            // Exigência do Play, e o desenho pede o link aqui além de `9c` (`12f`).
            ('Excluir conta pelo site', aoAbrirExclusaoNaWeb),
          ],
        ),
        const SizedBox(height: Medidas.espaco12),
        Text(
          'Me Deve v$versao · dados criptografados na nuvem',
          style: Tipos.minimo,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// Termos e Privacidade abrem no navegador — exigência do Play, junto com a exclusão de conta
/// pela web (`1l`, `12f`).
/// Os links do rodapé, separados por "·" — e o ponto só entre dois links da mesma linha.
///
/// Com um `Wrap` o ponto era uma peça solta: a linha quebrava logo depois dele, e sobrava
/// "Política de Privacidade ·" com o próximo link embaixo (prints de 29/10). Aqui a quebra é
/// decidida por link: o que não cabe desce inteiro, e a linha termina sem ponto.
class _LinksDoRodape extends StatelessWidget {
  const _LinksDoRodape({required this.links});

  final List<(String, VoidCallback)> links;

  /// O `Padding` horizontal de 2 de cada lado em [_LinkDoRodape].
  static const _respiro = 4.0;

  @override
  Widget build(BuildContext context) {
    final estilo = Tipos.minimo.copyWith(
      color: context.cores.textoSecundario,
      fontWeight: FontWeight.w600,
    );
    final escala = MediaQuery.textScalerOf(context);
    double largura(String texto) {
      final pintor = TextPainter(
        text: TextSpan(text: texto, style: estilo),
        textDirection: TextDirection.ltr,
        textScaler: escala,
      )..layout();
      final medida = pintor.width;
      pintor.dispose();
      return medida;
    }

    return LayoutBuilder(
      builder: (context, limites) {
        final ponto = largura(' · ');
        final linhas = <List<(String, VoidCallback)>>[[]];
        var ocupado = 0.0;
        for (final link in links) {
          final medida = largura(link.$1) + _respiro;
          final atual = linhas.last;
          if (atual.isNotEmpty && ocupado + ponto + medida > limites.maxWidth) {
            linhas.add([link]);
            ocupado = medida;
          } else {
            ocupado += (atual.isEmpty ? 0 : ponto) + medida;
            atual.add(link);
          }
        }
        return Column(
          children: [
            for (final linha in linhas)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < linha.length; i++) ...[
                    if (i > 0) Text(' · ', style: estilo),
                    // Já cabem pela conta acima. `Flexible` só para o link que sozinho não
                    // cabe numa linha: entre vários, ele dividiria o espaço em partes iguais e
                    // quebraria o link mais longo mesmo com folga.
                    if (linha.length == 1)
                      Flexible(
                        child: _LinkDoRodape(rotulo: linha[i].$1, aoTocar: linha[i].$2),
                      )
                    else
                      _LinkDoRodape(rotulo: linha[i].$1, aoTocar: linha[i].$2),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }
}

class _LinkDoRodape extends StatelessWidget {
  const _LinkDoRodape({required this.rotulo, required this.aoTocar});

  final String rotulo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      link: true,
      label: rotulo,
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco8,
        child: InkWell(
          onTap: aoTocar,
          // `1u` — 48 de alvo mesmo num texto de 12: é o rodapé que o Play exige tocável. A
          // largura continua sendo a do texto (`widthFactor: 1`), senão cada link cobriria os
          // vizinhos dentro do `Wrap`.
          child: SizedBox(
            height: Medidas.alvoMinimo,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Align(
                widthFactor: 1,
                child: Text(
                  rotulo,
                  // `1l` — o rodapé é 12/600, um degrau abaixo dos rótulos fortes.
                  style: Tipos.minimo.copyWith(
                    color: context.cores.textoSecundario,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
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
