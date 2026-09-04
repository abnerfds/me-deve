import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart' as api;

import '../../dados/dinheiro.dart';
import '../../design/componentes/botoes.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/inicio.dart';
import '../../design/componentes/marcas.dart';
import '../../design/componentes/resumo.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../inicio/tela_inicio.dart';
import '../../design/icones.dart';

/// `1k` — Resumo: os números do mês, a rosca, o gráfico e quem está atrasado.
///
/// Anúncio aparece aqui e no Início, em nenhuma outra tela (RN-150).
class TelaResumo extends StatelessWidget {
  const TelaResumo({
    required this.estado,
    required this.aoCobrar,
    required this.aoTrocarAba,
    required this.aoVerEmAberto,
    required this.aoVerDevedoresAtivos,
    required this.aoVerAtrasados,
    required this.aoAbrirTeo,
    required this.aoTentarDeNovo,
    this.resumo,
    this.mostrarAnuncio = true,
    this.anuncio,
    this.semInternet = false,
    this.falhasSeguidas = 0,
    this.aoFalarComSuporte,
    super.key,
  });

  final EstadoDoInicio estado;

  /// Presente quando [estado] é [EstadoDoInicio.comDados].
  final api.Resumo? resumo;

  final ValueChanged<api.DevedorAtrasado> aoCobrar;
  final ValueChanged<Aba> aoTrocarAba;

  /// `26a`, regra 2 — os três blocos que já têm para onde ir abrem o Início.
  ///
  /// "Emprestei", "Recebi", "Recebi em {mês}" e as barras ficam sem toque: as listas que eles
  /// pediriam ("pagamentos do mês", "tudo que já voltou") ainda não existem no desenho, e
  /// inventá-las aqui seria pior que deixar o bloco parado.
  final VoidCallback aoVerEmAberto;
  final VoidCallback aoVerDevedoresAtivos;
  final VoidCallback aoVerAtrasados;

  /// `22a` — o Téo vive na barra de abas, e por isso está nas três telas que a têm.
  final VoidCallback aoAbrirTeo;
  final VoidCallback aoTentarDeNovo;

  final bool mostrarAnuncio;

  /// O criativo vindo da rede, quando já carregou.
  final Widget? anuncio;
  final bool semInternet;
  final int falhasSeguidas;
  final VoidCallback? aoFalarComSuporte;

  /// RN-150 — sem nada emprestado não há o que monetizar; o vazio fica limpo, como em `1f`.
  bool get _semDados => resumo == null || resumo!.totalEmprestadoCentavos == 0;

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

    return Scaffold(
      backgroundColor: context.cores.fundo,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 2),
              child: Text('Resumo', style: Tipos.tituloTela),
            ),
            Expanded(child: _miolo(context)),
            if (mostrarAnuncio && estado == EstadoDoInicio.comDados && !_semDados)
              BannerDeAnuncio(criativo: anuncio),
            BarraDeAbas(ativa: Aba.resumo, aoTrocar: aoTrocarAba, aoAbrirTeo: aoAbrirTeo),
          ],
        ),
      ),
    );
  }

  Widget _miolo(BuildContext context) {
    if (estado == EstadoDoInicio.carregando) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        children: const [
          EsqueletoDeCard(),
          SizedBox(height: Medidas.espaco12),
          EsqueletoDeCard(),
        ],
      );
    }

    if (_semDados) return _vazio(context);
    final dados = resumo!;

    // `26a` — a rosca abre a tela, e o gap entre blocos é 10.
    return ListView(
      // `26a` fecha o corpo em 0 embaixo, mas ali a coluna não rola. Aqui rola, e com 0 o
      // último card encosta na faixa de anúncio quando se chega ao fim. 10 é o mesmo respiro
      // que separa os blocos.
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
      children: [
        _rosca(context, dados),
        const SizedBox(height: 10),
        _cartoesDoTopo(context, dados),
        const SizedBox(height: 10),
        GraficoDeMeses(
          meses: [
            for (final mes in dados.grafico)
              MesDoGrafico(
                rotulo: mes.rotulo,
                valorFormatado: mes.recebidoFormatado,
                centavos: mes.recebidoCentavos,
                corrente: mes.rotulo == dados.mesCorrente,
              ),
          ],
        ),
        if (dados.atrasados.isNotEmpty) ...[const SizedBox(height: 10), _atrasados(context, dados)],
      ],
    );
  }

  Widget _vazio(BuildContext context) {
    return EstadoIlustrado(
      titulo: 'Ainda não há números',
      descricao: 'Assim que você anotar o primeiro empréstimo, o resumo do mês aparece aqui.',
      icone: Icones.resumo.desenho,
      corDoCirculo: context.cores.containerVerde,
      corDaForma: context.cores.acao,
    );
  }

  Widget _cartoesDoTopo(BuildContext context, api.Resumo dados) {
    final atrasados = dados.devedoresAtrasados;
    // Uma vez só: o texto vai para o desenho e para o leitor de tela, e escrito duas vezes ele
    // divergiria na primeira mudança.
    final rodapeDosAtivos = atrasados == 0
        ? ''
        : '$atrasados ${atrasados == 1 ? 'atrasado' : 'atrasados'}';
    // `IntrinsicHeight` para os dois cartões ficarem da mesma altura mesmo quando um deles
    // não tem rodapé. Dentro de uma lista, `stretch` sozinho pediria altura infinita.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: CartaoDeNumero(
              rotulo: 'Recebi em ${_mesPorExtenso(dados.mesCorrente)}',
              numero: dados.recebidoNoMesFormatado,
              rodape: dados.melhorMes ? 'melhor mês' : '',
              comMarcaDeAlta: dados.melhorMes,
              corDoNumero: context.cores.acao,
              corDoRodape: context.cores.acao,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BlocoDoResumo(
              aoTocar: aoVerDevedoresAtivos,
              rotuloDeAcao: 'Ver quem me deve',
              rotulo: CartaoDeNumero.etiqueta(
                rotulo: 'Devedores ativos',
                numero: '${dados.devedoresAtivos}',
                rodape: rodapeDosAtivos,
              ),
              // `26a` pede 18 nos dois cartões do topo; o bloco nasce com o 20 dos cards
              // grandes, e sem isto o da direita ficava com o canto mais aberto que o da
              // esquerda.
              raio: Medidas.raioCard,
              child: CartaoDeNumero(
                fundo: Colors.transparent,
                rotulo: 'Devedores ativos',
                numero: '${dados.devedoresAtivos}',
                rodape: rodapeDosAtivos,
                corDoNumero: context.cores.texto,
                corDoRodape: context.cores.erro,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// `26a` — a rosca e os três valores empilhados.
  ///
  /// RN-136 — quem abre a lista é **"Em aberto"**, e só ele. Embrulhar o card inteiro tornava
  /// "Emprestei" e "Recebi" tocáveis, que é o oposto do que a regra manda.
  Widget _rosca(BuildContext context, api.Resumo dados) {
    return Container(
      // 10 embaixo, e não 16: os outros 6 são a folga do alvo de "Em aberto", que fica por
      // dentro do item. O desenho vê 16 dos dois jeitos.
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: const BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
      ),
      child: Row(
        children: [
          RoscaDoResumo(percentual: dados.percentualRecebido, lado: 104),
          const SizedBox(width: Medidas.espaco16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ItemDaLegenda(
                  rotulo: 'Emprestei',
                  valor: dinheiroSemCentavos(dados.totalEmprestadoCentavos),
                ),
                const SizedBox(height: 10),
                ItemDaLegenda(
                  rotulo: 'Recebi',
                  ponto: PontoDaLegenda(cor: context.cores.acao),
                  valor: dinheiroSemCentavos(dados.totalRecebidoCentavos),
                  cor: context.cores.acao,
                ),
                // 4, e o resto vem de dentro do alvo: o item tocável tem 48 de altura mínima e
                // centra o texto, então sobram 6 acima e 6 abaixo na escala 1,0 — 4 + 6 são os
                // 10 do desenho.
                //
                // Em fonte grande a folga de cima encolhe, porque o alvo é fixo e o texto
                // cresce dentro dele. Assentar o texto no fim era pior: aí a folga ia a zero em
                // 1,3× e a 15 em 0,85×, e "Em aberto" ora colava em "Recebi", ora se soltava.
                const SizedBox(height: 4),
                ItemDaLegenda(
                  rotulo: 'Em aberto',
                  // `dica`, e não `borda`: o anel vazado a #3C4144 sobre o cartão dava 1,6:1 de
                  // contraste e sumia. O desenho pinta um cinza mais claro, e o token de `16e`
                  // na mesma luminância é este.
                  ponto: PontoDaLegenda(cor: context.cores.dica, cheio: false),
                  valor: dinheiroSemCentavos(dados.totalAbertoCentavos),
                  aoTocar: aoVerEmAberto,
                  rotuloDeAcao: 'Ver quem me deve',
                  // Os 6 de baixo saem do respiro do card, que cai de 16 para 10.
                  centralizado: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// `26a` — "Quem está atrasado", com o valor virando a linha do meio de cada pessoa.
  Widget _atrasados(BuildContext context, api.Resumo dados) {
    final quantos = dados.devedoresAtrasados;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  'Quem está atrasado',
                  style: Tipos.tituloDaLista.copyWith(color: context.cores.erro),
                  maxLines: 1,
                ),
              ),
              const SizedBox(width: Medidas.espaco8),
              // `26a` trocou "total · % do aberto" por quantas pessoas são: o total já está
              // dito no bloco de cima, e quem lê aqui quer saber de gente, não de dinheiro.
              Text(
                quantos == 1 ? '1 pessoa' : '$quantos pessoas',
                style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
                maxLines: 1,
              ),
            ],
          ),
          const SizedBox(height: Medidas.espaco12),
          for (final (indice, atrasado) in dados.atrasados.indexed)
            LinhaDeAtrasado(
              nome: atrasado.nome,
              inicial: atrasado.inicial,
              valor: dinheiroSemCentavos(atrasado.saldoCentavos),
              atraso: _textoDeAtraso(atrasado.diasDeAtraso),
              aoCobrar: () => aoCobrar(atrasado),
              aoAbrir: aoVerAtrasados,
              ultima: indice == dados.atrasados.length - 1,
            ),
        ],
      ),
    );
  }

  String _textoDeAtraso(int dias) => dias == 1 ? '1 dia de atraso' : '$dias dias de atraso';

  /// "ago" vira "agosto" no rótulo do cartão.
  String _mesPorExtenso(String curto) =>
      const {
        'jan': 'janeiro',
        'fev': 'fevereiro',
        'mar': 'março',
        'abr': 'abril',
        'mai': 'maio',
        'jun': 'junho',
        'jul': 'julho',
        'ago': 'agosto',
        'set': 'setembro',
        'out': 'outubro',
        'nov': 'novembro',
        'dez': 'dezembro',
      }[curto] ??
      curto;
}

/// `26a` — um bloco do Resumo. Tocável leva ao Início; sem [aoTocar] é só o card.
///
/// A regra 2 do desenho manda todo bloco abrir uma lista filtrada. Só três têm para onde ir
/// hoje: "Em aberto", "Devedores ativos" e cada linha de "Quem está atrasado". Os outros ficam
/// sem toque até a tela existir — bloco que parece tocável e não faz nada é pior que bloco
/// parado.
class BlocoDoResumo extends StatelessWidget {
  const BlocoDoResumo({
    required this.child,
    required this.aoTocar,
    required this.rotuloDeAcao,
    required this.rotulo,
    this.raio = Medidas.raioCardGrande,
    super.key,
  });

  final Widget child;
  final VoidCallback aoTocar;
  final String rotuloDeAcao;

  /// O que o bloco diz — o conteúdo, não a ação. Vai junto no mesmo nó: sem ele o TalkBack
  /// anunciava "Ver quem me deve, botão" e o número só aparecia na parada seguinte, que não é
  /// acionável. Os outros dois destinos de RN-136 já diziam as duas coisas de uma vez.
  final String rotulo;
  final double raio;

  @override
  Widget build(BuildContext context) {
    final corpo = Material(
      color: context.cores.superficie,
      borderRadius: BorderRadius.all(Radius.circular(raio)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoTocar,
        // O nó de cima já carrega a ação: sem isto o `InkWell` abre um segundo nó, ativável e
        // sem rótulo nenhum, e o leitor de tela pousa duas vezes no mesmo bloco.
        excludeFromSemantics: true,
        child: child,
      ),
    );

    return Semantics(
      container: true,
      button: true,
      label: '$rotulo. $rotuloDeAcao',
      onTap: aoTocar,
      // Um nó só, com conteúdo e ação: os filhos publicariam o mesmo texto de novo, e a pessoa
      // ouviria o número numa parada que não faz nada.
      excludeSemantics: true,
      child: AnelDeFoco.aoRedorDe(raio: raio, child: corpo),
    );
  }
}
