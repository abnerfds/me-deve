import 'package:flutter/material.dart';

import '../../estado/avisos.dart';
import '../../estado/momento_do_teo.dart';
import 'package:medeve_api/api.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/inicio.dart';
import '../../design/componentes/inicio_verde.dart';
import '../../dados/prazos.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// O que o Início está mostrando neste instante.
enum EstadoDoInicio { carregando, vazio, comDados, erro }

/// Início — `5a` com dados, `1f` vazio, `11a` carregando, `1m` com erro.
///
/// `12a` é esta mesma tela sem a faixa de anúncio: assinante Pro não vê nenhum (RN-152), e o FAB
/// e a barra do Téo descem 50dp, cabendo mais um card na dobra.
class TelaInicio extends StatefulWidget {
  const TelaInicio({
    required this.estado,
    required this.nome,
    required this.hoje,
    required this.aoAbrirDevedor,
    required this.aoNovaDivida,
    required this.aoAbrirQuitados,
    required this.aoAbrirTeo,
    required this.aoTrocarAba,
    required this.aoTentarDeNovo,
    this.pagina,
    this.mostrarAnuncio = true,
    this.anuncio,
    this.semInternet = false,
    this.falhasSeguidas = 0,
    this.aoFalarComSuporte,
    this.aoChegarNoFim,
    this.carregandoMais = false,
    this.falhouAoCarregarMais = false,
    this.teoJaChegou = true,
    this.filtro = '',
    this.aoFiltrar,
    this.aoBuscar,
    this.aoNotificacoes,
    this.notificacoesNovas = 0,
    this.troca,
    this.busca = '',
    this.aoLimparBusca,
    super.key,
  });

  /// `27a` — qual chip está ligado: "atrasados", "em_dia" ou vazio.
  final String filtro;
  final ValueChanged<String>? aoFiltrar;

  /// Abre a busca do topo.
  final VoidCallback? aoBuscar;

  /// `48a` — o sino do topo verde.
  final VoidCallback? aoNotificacoes;
  final int notificacoesNovas;

  /// `50a` — a troca "Me devem · Eu devo", no topo verde de todos os estados.
  final Widget? troca;

  /// O que está sendo procurado agora. Com busca ativa, a lista mostra o recorte e uma linha
  /// diz o que está filtrando — senão "nenhum resultado" se lê como "você não tem ninguém".
  final String busca;
  final VoidCallback? aoLimparBusca;

  final EstadoDoInicio estado;
  final String nome;

  /// Injetado — a tela não lê o relógio (RN-061). Com `DateTime.now()`, quem abrisse o app em
  /// Lisboa às 01h leria um dia a mais em "combinado 17/09" do que o servidor combinou.
  final DateTime hoje;

  /// Presente quando [estado] é [EstadoDoInicio.comDados].
  final PaginaDeDevedores? pagina;

  final ValueChanged<DevedorNaLista> aoAbrirDevedor;
  final VoidCallback aoNovaDivida;
  final VoidCallback aoAbrirQuitados;
  final VoidCallback aoAbrirTeo;
  final ValueChanged<Aba> aoTrocarAba;
  final VoidCallback aoTentarDeNovo;

  /// `12a` — sem anúncio para quem é Pro.
  final bool mostrarAnuncio;

  /// O criativo vindo da rede, quando já carregou.
  final Widget? anuncio;

  /// RN-161 — sem internet é diferente de servidor fora.
  final bool semInternet;

  /// `1m` — "Falar com o suporte" aparece a partir da 2ª falha seguida.
  final int falhasSeguidas;

  final VoidCallback? aoFalarComSuporte;

  /// RN-072 — chamado quando a rolagem alcança o rodapé (`12f`).
  ///
  /// Leva a página corrente e o cursor porque é aqui que se sabe que os dois existem: o rodapé
  /// só é construído quando há. Do outro lado isso dispensa guardas de nulo que nenhum teste
  /// alcançaria — e que, com `!`, virariam queda em produção.
  final void Function(PaginaDeDevedores atual, String cursor)? aoChegarNoFim;

  final bool carregandoMais;

  /// A levada anterior não veio: o rodapé oferece tentar de novo em vez de insistir sozinho.
  final bool falhouAoCarregarMais;

  /// `15b` — a entrada com overshoot é uma vez por sessão. Volta de aba não é chegada.
  final bool teoJaChegou;

  @override
  State<TelaInicio> createState() => _TelaInicioState();
}

class _TelaInicioState extends State<TelaInicio> {
  late final MomentoDoTeo _momento = MomentoDoTeo(jaChegou: widget.teoJaChegou)
    ..escutar(() {
      if (mounted) setState(() {});
    });

  @override
  void dispose() {
    _momento.dispose();
    super.dispose();
  }

  /// `15k` — enquanto a lista rola, o Téo para. Movimento na periferia atrapalha quem está
  /// lendo valores, e é exatamente o que a pessoa faz ao rolar a lista de quem deve.
  bool _aoRolar(ScrollNotification aviso) {
    if (aviso is ScrollStartNotification) _momento.ficarQuieto(quieto: true);
    if (aviso is ScrollEndNotification) _momento.ficarQuieto(quieto: false);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.estado == EstadoDoInicio.erro) {
      return TelaDeErro(
        semInternet: widget.semInternet,
        falhasSeguidas: widget.falhasSeguidas,
        aoTentarDeNovo: widget.aoTentarDeNovo,
        aoFalarComSuporte: widget.aoFalarComSuporte,
      );
    }

    // `38a` — a conta nova não tem lista, nem FAB, nem anúncio: o botão grande já anota.
    final contaNova = widget.estado == EstadoDoInicio.vazio && widget.busca.isEmpty;
    final comAnuncio = widget.mostrarAnuncio && widget.estado == EstadoDoInicio.comDados;
    final comFab = widget.estado != EstadoDoInicio.carregando && !contaNova;

    return Scaffold(
      // `36b` — o verde é da marca, igual nos dois temas, e chega até a borda de cima.
      backgroundColor: CoresDaMarca.verde,
      // O FAB entra na pilha, não em `floatingActionButton`: o `endFloat` padrão o encosta no
      // fim do corpo, ou seja, **em cima** da barra de abas. O desenho o põe acima das barras.
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: SafeArea(
                  bottom: false,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _aoRolar,
                    child: _miolo(context, contaNova: contaNova),
                  ),
                ),
              ),
              // O aviso de "Desfazer" fica acima das abas e do anúncio, nunca por cima deles.
              ReservaDoAviso(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // O anúncio vem **acima** da barra, como no Resumo: a barra fica colada na
                    // borda para todos, Pro ou não. Nunca na conta nova nem no primeiro uso
                    // (RN-150).
                    if (comAnuncio) BannerDeAnuncio(criativo: widget.anuncio),
                    BarraDeAbas(
                      ativa: Aba.inicio,
                      aoTrocar: widget.aoTrocarAba,
                      // `11a` não tem o Téo: sem lista não há nada sobre o que perguntar.
                      aoAbrirTeo: widget.estado == EstadoDoInicio.carregando
                          ? null
                          : widget.aoAbrirTeo,
                      estadoDoTeo: _momento.estado,
                      teoApressado: _temAtrasado,
                      aoTerminarAReacao: _momento.terminouAReacao,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (comFab)
            Positioned(
              right: 20,
              bottom:
                  _alturaDasBarras(comAnuncio) +
                  Medidas.folgaDoFab +
                  MediaQuery.viewPaddingOf(context).bottom,
              child: ReservaDoAviso(child: BotaoNovaDivida(aoTocar: widget.aoNovaDivida)),
            ),
        ],
      ),
    );
  }

  /// O que fica embaixo do FAB: as abas e a faixa de anúncio quando há.
  ///
  /// A área da navegação do sistema entra por fora, em quem chama: ela é do aparelho, não do
  /// desenho.
  double _alturaDasBarras(bool comAnuncio) =>
      (comAnuncio ? Medidas.alturaBanner : 0) + Medidas.alturaBarraDeAbas;

  /// `22b` — alguém atrasado faz o Téo respirar mais rápido; sem atraso ele volta ao repouso
  /// (`38c`). Conta a lista inteira, e não a página: o atrasado pode estar na segunda levada.
  bool get _temAtrasado => (widget.pagina?.quantidadeAtrasados ?? 0) > 0;

  Widget _miolo(BuildContext context, {required bool contaNova}) {
    if (widget.estado == EstadoDoInicio.carregando) {
      return Column(
        children: [
          TopoVerdeParado(totalFormatado: '', carregando: true, troca: widget.troca),
          Expanded(child: _Carregando()),
        ],
      );
    }
    if (contaNova) {
      return Column(
        children: [
          TopoVerdeParado(
            totalFormatado: 'R\$ 0,00',
            frase: 'Quando alguém te dever, o total aparece aqui.',
            aoNotificacoes: widget.aoNotificacoes,
            notificacoesNovas: widget.notificacoesNovas,
            troca: widget.troca,
          ),
          Expanded(
            child: FolhaVazia(aoAnotar: widget.aoNovaDivida, aoContarProTeo: widget.aoAbrirTeo),
          ),
        ],
      );
    }
    return _lista(context);
  }

  /// `36b`, `38c`, `39a` a `39f` — o topo que encolhe, a folha que sobe e a lista dentro dela.
  Widget _lista(BuildContext context) {
    final dados = widget.pagina;
    final escala = MediaQuery.textScalerOf(context);
    final par = dados == null ? const <CelulaDoTopo>[] : _par(dados);
    final atrasados = dados?.quantidadeAtrasados ?? 0;
    final emDia = dados?.quantidadeEmDia ?? 0;
    final devedores = dados?.devedores ?? const <DevedorNaLista>[];
    final proximo = dados?.proximoCursor;

    return CustomScrollView(
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: TopoVerdeDoInicio(
            medidas: MedidasDoTopoVerde(
              escala,
              comPar: par.isNotEmpty,
              comTroca: widget.troca != null,
            ),
            totalFormatado: dados?.totalAbertoFormatado ?? 'R\$ 0,00',
            par: par,
            aoBuscar: widget.aoBuscar,
            aoNotificacoes: widget.aoNotificacoes,
            notificacoesNovas: widget.notificacoesNovas,
            troca: widget.troca,
          ),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: CabecalhoDaFolha(
            escala: escala,
            quitados: dados?.quantidadeQuitados ?? 0,
            aoVerQuitados: widget.aoAbrirQuitados,
            chips: _chips(context, atrasados: atrasados, emDia: emDia),
          ),
        ),
        if (widget.busca.isNotEmpty)
          SliverToBoxAdapter(
            child: _NaFolha(
              child: LinhaDaBusca(termo: widget.busca, aoLimpar: widget.aoLimparBusca),
            ),
          ),
        if (dados != null && widget.filtro.isNotEmpty)
          SliverToBoxAdapter(child: _somaDoFiltro(context, dados)),
        if (devedores.isEmpty && widget.busca.isNotEmpty)
          SliverToBoxAdapter(child: _semResultado(context)),
        SliverList.builder(
          itemCount: devedores.length,
          itemBuilder: (context, indice) {
            final devedor = devedores[indice];
            return LinhaDeDevedor(
              nome: devedor.nome,
              inicial: devedor.inicial,
              valorFormatado: devedor.saldoFormatado,
              prazo: prazoDaLinha(
                diasDeAtraso: devedor.diasDeAtraso,
                diasParaVencer: devedor.diasParaVencer,
                pagouAlgo: devedor.totalPagoCentavos > 0,
                percentualPago: devedor.percentualPago,
                hoje: widget.hoje,
              ),
              aoTocar: () => widget.aoAbrirDevedor(devedor),
            );
          },
        ),
        if (dados != null && proximo != null)
          SliverToBoxAdapter(child: _NaFolha(child: _rodapeDaPaginacao(context, dados, proximo)))
        else if (widget.filtro.isNotEmpty && widget.aoFiltrar != null)
          SliverToBoxAdapter(
            child: RodapeDoFiltro(
              texto: '${devedores.length} de ${_pessoas(atrasados + emDia)}',
              aoVerTodas: () => widget.aoFiltrar!(''),
            ),
          ),
        // A folha vai até o fim da tela, e a última pessoa não fica debaixo do "+".
        SliverFillRemaining(
          hasScrollBody: false,
          child: ColoredBox(
            color: context.cores.folha,
            child: const SizedBox(height: Medidas.ladoFab + Medidas.folgaDoFab),
          ),
        ),
      ],
    );
  }

  /// `36b` — "Recebi" (`t45`: o valor recebido chama-se sempre assim) e, ao lado, o que pede atenção: o atraso, ou o que vence primeiro
  /// quando ninguém atrasou (`38c`), ou quem está sem prazo quando nada tem data.
  List<CelulaDoTopo> _par(PaginaDeDevedores dados) {
    final recebido = CelulaDoTopo('Recebi', dados.totalRecebidoFormatado);
    final dias = dados.proximoVencimentoDias;
    final CelulaDoTopo outra;
    if (dados.quantidadeAtrasados > 0) {
      outra = CelulaDoTopo(
        'Atrasado · ${_pessoas(dados.quantidadeAtrasados)}',
        dados.totalAtrasadoFormatado,
      );
    } else if (dias != null) {
      outra = CelulaDoTopo(
        'Vence primeiro · ${quandoVence(dias, widget.hoje)}',
        dados.proximoVencimentoFormatado ?? '',
      );
    } else {
      outra = CelulaDoTopo(
        'Sem prazo · ${_pessoas(dados.quantidadeEmDia)}',
        dados.totalEmDiaFormatado,
      );
    }
    return [recebido, outra];
  }

  /// `39a` — os chips só aparecem quando há o que separar: com todo mundo atrasado, ou todo
  /// mundo em dia, os três diriam a mesma coisa. Com um filtro ligado eles ficam, porque são o
  /// caminho de volta.
  List<ChipDaFolha> _chips(BuildContext context, {required int atrasados, required int emDia}) {
    final filtrar = widget.aoFiltrar;
    final filtro = widget.filtro;
    if (filtrar == null || ((atrasados == 0 || emDia == 0) && filtro.isEmpty)) return const [];
    return [
      ChipDaFolha(
        rotulo: 'Todos · ${atrasados + emDia}',
        escolhido: filtro.isEmpty,
        aoTocar: () => filtrar(''),
      ),
      ChipDaFolha(
        rotulo: 'Atrasados · $atrasados',
        ponto: context.cores.erro,
        escolhido: filtro == 'atrasados',
        // Tocar no chip ligado desliga o filtro: é o caminho de volta sem procurar o "Todos".
        aoTocar: () => filtrar(filtro == 'atrasados' ? '' : 'atrasados'),
      ),
      ChipDaFolha(
        rotulo: 'Em dia · $emDia',
        ponto: context.cores.textoSecundario,
        escolhido: filtro == 'em_dia',
        aoTocar: () => filtrar(filtro == 'em_dia' ? '' : 'em_dia'),
      ),
    ];
  }

  /// `39c` — o que o filtro está mostrando, somado. O total do topo não muda: ele é sempre o
  /// total geral, e quem resume o recorte é esta linha.
  Widget _somaDoFiltro(BuildContext context, PaginaDeDevedores dados) {
    final atrasados = widget.filtro == 'atrasados';
    return SomaDoFiltro(
      pessoas: _pessoas(atrasados ? dados.quantidadeAtrasados : dados.quantidadeEmDia),
      valor: atrasados
          ? '${dados.totalAtrasadoFormatado} em atraso'
          : '${dados.totalEmDiaFormatado} em dia',
      corDoValor: atrasados ? context.cores.erro : context.cores.textoSecundario,
    );
  }

  String _pessoas(int quantas) => quantas == 1 ? '1 pessoa' : '$quantas pessoas';

  /// O fim da lista quando ainda há mais para vir (RN-072).
  ///
  /// Ele só é construído quando a rolagem chega até aqui, e é isso que dispara a próxima levada —
  /// sem controlador de rolagem e sem limiar em pixels, que dependeriam da altura da tela.
  Widget _rodapeDaPaginacao(BuildContext context, PaginaDeDevedores atual, String cursor) {
    final pedir = widget.aoChegarNoFim;
    if (widget.falhouAoCarregarMais) {
      return Center(
        child: BotaoDeTexto(
          rotulo: 'Tentar de novo',
          cor: context.cores.textoSecundario,
          aoTocar: pedir == null ? null : () => pedir(atual, cursor),
        ),
      );
    }
    // Pede sempre que o rodapé for construído; quem decide se já há uma levada a caminho é o
    // fluxo. Duplicar esse controle aqui daria duas autoridades sobre a mesma decisão.
    if (pedir != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => pedir(atual, cursor));
    }
    return const _LinhasDoEsqueleto(quantas: 1);
  }

  /// `27a` — a lista vazia depois de uma busca. Sem esta linha, "ninguém aqui" se lê como
  /// "você não tem ninguém", e a pessoa não sabe que o recorte é dela.
  Widget _semResultado(BuildContext context) {
    return _NaFolha(
      child: Padding(
        padding: const EdgeInsets.only(top: Medidas.espaco16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ninguém com "${widget.busca}"', style: Tipos.tituloDaLista),
            const SizedBox(height: Medidas.espaco8),
            BotaoDeTexto(rotulo: 'Mostrar todo mundo', aoTocar: widget.aoLimparBusca),
          ],
        ),
      ),
    );
  }
}

/// Um pedaço da lista com o fundo e as margens da folha.
class _NaFolha extends StatelessWidget {
  const _NaFolha({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.cores.folha,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: child),
    );
  }
}

/// `11a` — enquanto a lista não chegou: a folha com as linhas pulsando no lugar das pessoas.
class _Carregando extends StatelessWidget {
  const _Carregando();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 24),
      decoration: BoxDecoration(color: context.cores.folha, borderRadius: Medidas.raioSheetBorda),
      child: const SingleChildScrollView(
        physics: NeverScrollableScrollPhysics(),
        child: _LinhasDoEsqueleto(quantas: 4),
      ),
    );
  }
}

/// Linhas de esqueleto com o desenho da linha da folha: o círculo de 36 e duas faixas.
class _LinhasDoEsqueleto extends StatelessWidget {
  const _LinhasDoEsqueleto({required this.quantas});

  final int quantas;

  @override
  Widget build(BuildContext context) {
    return PulsoDoEsqueleto(
      construtor: (context, forte, fraca) => Column(
        children: [
          for (var i = 0; i < quantas; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: fraca, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FaixaDoEsqueleto(cor: forte, largura: 150, altura: 12, raio: 6),
                        const SizedBox(height: Medidas.espaco8),
                        FaixaDoEsqueleto(cor: fraca, largura: 90, altura: 12, raio: 6),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// `27a` — o que a busca está filtrando, com a saída para desfazer.
class LinhaDaBusca extends StatelessWidget {
  const LinhaDaBusca({required this.termo, required this.aoLimpar, super.key});

  final String termo;
  final VoidCallback? aoLimpar;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            'Mostrando "$termo"',
            style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: Medidas.espaco8),
        // Sem para onde voltar, "Limpar" não aparece: a linha vira só o aviso do recorte.
        if (aoLimpar != null) AcaoDeLinha(rotulo: 'Limpar', aoTocar: aoLimpar!),
      ],
    );
  }
}
