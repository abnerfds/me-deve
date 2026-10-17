import 'package:flutter/material.dart';

import '../../estado/avisos.dart';
import '../../estado/momento_do_teo.dart';
import 'package:medeve_api/api.dart';
import '../../dados/dinheiro.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/inicio.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/icones.dart';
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
    this.busca = '',
    this.aoLimparBusca,
    super.key,
  });

  /// `27a` — qual chip está ligado: "atrasados", "em_dia" ou vazio.
  final String filtro;
  final ValueChanged<String>? aoFiltrar;

  /// Abre a busca do topo.
  final VoidCallback? aoBuscar;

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

    final comAnuncio = widget.mostrarAnuncio && widget.estado == EstadoDoInicio.comDados;

    return Scaffold(
      backgroundColor: context.cores.fundo,
      // O FAB entra na pilha, não em `floatingActionButton`: o `endFloat` padrão o encosta no
      // fim do corpo, ou seja, **em cima** da barra de abas. O desenho o põe acima das barras.
      body: SafeArea(
        bottom: false,
        child: NotificationListener<ScrollNotification>(
          onNotification: _aoRolar,
          child: Stack(
            children: [
              Column(
                children: [
                  // Com dados, o topo é o primeiro item da lista e rola junto com ela.
                  if (widget.estado != EstadoDoInicio.comDados) _topo(),
                  Expanded(child: _miolo(context)),
                  // Anúncios só em Início e Resumo — e nunca no estado vazio, onde não há o que
                  // monetizar e o primeiro uso precisa ser limpo (RN-150).
                  // O aviso de "Desfazer" fica acima do anúncio e das abas, nunca por cima deles.
                  ReservaDoAviso(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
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
              // `11a` não tem FAB: não há o que anotar enquanto a lista não chegou.
              if (widget.estado != EstadoDoInicio.carregando)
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
        ),
      ),
    );
  }

  /// O que fica embaixo do FAB: a faixa de anúncio quando há, e as abas.
  ///
  /// A área da navegação do sistema entra por fora, em quem chama: ela é do aparelho, não do
  /// desenho.
  double _alturaDasBarras(bool comAnuncio) =>
      (comAnuncio ? Medidas.alturaBanner : 0) + Medidas.alturaBarraDeAbas;

  /// `22b` — alguém atrasado faz o Téo respirar mais rápido. O aviso continua no card; isto é
  /// só o que chama a atenção para a barra, e some assim que ninguém mais estiver atrasado.
  bool get _temAtrasado =>
      widget.pagina?.devedores.any((devedor) => devedor.diasDeAtraso > 0) ?? false;

  Widget _topo() {
    if (widget.estado == EstadoDoInicio.carregando) return const TopoDoInicioCarregando();
    final dados = widget.pagina;
    if (widget.estado != EstadoDoInicio.comDados || dados == null) {
      return TopoDoInicio(totalFormatado: 'R\$ 0,00', aoBuscar: widget.aoBuscar);
    }
    return TopoDoInicio(
      totalFormatado: dados.totalAbertoFormatado,
      recebidoFormatado: dados.totalRecebidoFormatado,
      // O percentual vem calculado da API: o arredondamento é RN-042, e uma segunda conta aqui
      // seria uma segunda versão da regra.
      percentualRecebido: dados.percentualRecebido,
      // `27a` — os três chips: dois filtram a lista, o terceiro leva a `11c`.
      atrasados: dados.quantidadeAtrasados,
      emDia: dados.quantidadeEmDia,
      quitados: dados.quantidadeQuitados,
      filtro: widget.filtro,
      aoFiltrar: widget.aoFiltrar,
      aoVerQuitados: widget.aoAbrirQuitados,
      aoBuscar: widget.aoBuscar,
    );
  }

  Widget _vazio(BuildContext context) {
    return EstadoIlustrado(
      titulo: 'Ninguém te deve por aqui',
      descricao:
          'Quando você emprestar dinheiro, toque no botão verde para anotar. '
          'A gente lembra por você.',
      icone: Icones.novaDivida.desenho,
      corDoCirculo: context.cores.containerVerde,
      corDaForma: context.cores.acao,
    );
  }

  Widget _lista() {
    final dados = widget.pagina!;
    final proximo = dados.proximoCursor;

    // O topo rola junto com a lista: é o primeiro item dela, e o único sem margem lateral —
    // o bloco do saldo vai de borda a borda.
    const nasMargens = EdgeInsets.symmetric(horizontal: 20);

    return ListView.separated(
      // `20a` — a folga embaixo é do FAB: sem ela o último card termina debaixo do "+".
      padding: const EdgeInsets.only(bottom: Medidas.folgaDoFabNaLista),
      itemCount: dados.devedores.length + 2 + (proximo == null ? 0 : 1),
      separatorBuilder: (_, __) => const SizedBox(height: Medidas.espaco12),
      itemBuilder: (context, indice) {
        if (proximo != null && indice == dados.devedores.length + 2) {
          return Padding(padding: nasMargens, child: _rodapeDaPaginacao(context, dados, proximo));
        }
        if (indice == 0) return _topo();
        if (indice == 1 && widget.busca.isNotEmpty) {
          return Padding(
            padding: nasMargens.add(const EdgeInsets.only(top: Medidas.espaco12)),
            child: _LinhaDaBusca(termo: widget.busca, aoLimpar: widget.aoLimparBusca),
          );
        }
        if (indice == 1) {
          // `27a` — o cabeçalho da lista saiu: o título vive no topo e "Quitados (N) →" virou o
          // terceiro chip. Sobra o respiro que a lista tinha antes dele.
          return const SizedBox(height: Medidas.espaco4);
        }
        final devedor = dados.devedores[indice - 2];
        return Padding(
          padding: nasMargens,
          child: CardDeDevedor(
            nome: devedor.nome,
            inicial: devedor.inicial,
            linhaDeContexto: _contexto(devedor),
            valorFormatado: devedor.saldoFormatado,
            textoDeStatus: _status(devedor),
            pagoFormatado: devedor.totalPagoFormatado,
            percentual: devedor.percentualPago,
            status: statusDoTexto(devedor.status),
            // `27a` — quarto estado: já pagou parte e não está atrasada.
            pagando:
                devedor.totalPagoCentavos > 0 &&
                statusDoTexto(devedor.status) == StatusVisual.emDia,
            aoTocar: () => widget.aoAbrirDevedor(devedor),
          ),
        );
      },
    );
  }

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
    return const EsqueletoDeCard();
  }

  /// O erro não passa por aqui: `build` devolve `_erro()` antes de montar a moldura, porque
  /// `1m` toma a tela inteira — sem abas, sem barra do Téo.
  Widget _miolo(BuildContext context) {
    if (widget.estado == EstadoDoInicio.carregando) return const _Carregando();
    // Buscando, a lista vazia é resultado de recorte — não é a conta vazia de `1f`.
    if (widget.estado == EstadoDoInicio.vazio) {
      return widget.busca.isEmpty ? _vazio(context) : _semResultado(context);
    }
    return _lista();
  }

  /// `27a` — a lista vazia depois de uma busca. Sem esta linha, "ninguém aqui" se lê como
  /// "você não tem ninguém", e a pessoa não sabe que o recorte é dela.
  Widget _semResultado(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Ninguém com "${widget.busca}"', style: Tipos.tituloDaLista),
          const SizedBox(height: Medidas.espaco8),
          BotaoDeTexto(rotulo: 'Mostrar todo mundo', aoTocar: widget.aoLimparBusca),
        ],
      ),
    );
  }

  /// `27a` — a linha de baixo do cartão: o que já voltou, ou o que ainda não veio.
  ///
  /// A observação saiu daqui. Cortada no meio da palavra ("reforma inteira da…") ela não
  /// informava nada e custava uma linha; vive no detalhe, onde há largura.
  String _contexto(DevedorNaLista devedor) {
    if (statusDoTexto(devedor.status) == StatusVisual.quitada) {
      return 'quitado em ${_diaEMes(devedor.dataDeReferencia)}';
    }
    if (devedor.totalPagoCentavos > 0) {
      // O texto do total emprestado é campo novo (`t27`) e opcional no cliente: de um servidor
      // anterior ele chega vazio, e a frase acabava na preposição — "pagou R$ 150,00 de ". Os
      // centavos são obrigatórios desde sempre, então a forma escrita sai deles.
      final emprestado = devedor.totalEmprestadoFormatado.isEmpty
          ? formatarDinheiro(devedor.totalEmprestadoCentavos)
          : devedor.totalEmprestadoFormatado;
      return 'pagou ${devedor.totalPagoFormatado} de $emprestado';
    }
    final dias = devedor.diasParaVencer;
    if (dias == null) return 'ainda não pagou nada · sem data combinada';
    return 'ainda não pagou nada · combinado ${_diaEMes(_prazo(devedor))}';
  }

  /// A data que o prazo aponta, reconstruída dos dias que faltam — é o que a lista traz.
  DateTime _prazo(DevedorNaLista devedor) => DateTime(
    widget.hoje.year,
    widget.hoje.month,
    // Somando no **calendário**, e não com `Duration`, que são 24h exatas: num aparelho cujo
    // fuso observa horário de verão, dez dias somados assim caem uma hora antes do dia certo, e
    // o cartão escreve a véspera do que o servidor combinou.
    widget.hoje.day + (devedor.diasParaVencer ?? 0),
  );

  /// `27a` — os quatro estados do cartão, no canto direito da linha do valor.
  ///
  /// A cor é o que eles significam: vermelho é atraso e verde é dinheiro que voltou. Um valor
  /// alto não é vermelho por ser alto.
  String _status(DevedorNaLista devedor) {
    final visual = statusDoTexto(devedor.status);
    if (visual == StatusVisual.atrasada) {
      return devedor.diasDeAtraso == 1
          ? '1 dia de atraso'
          : '${devedor.diasDeAtraso} dias de atraso';
    }
    if (visual == StatusVisual.quitada) return 'quitado';
    // Pagando: pelo menos um pagamento e nada atrasado.
    if (devedor.totalPagoCentavos > 0) return '${devedor.percentualPago}% pago';

    final dias = devedor.diasParaVencer;
    // Sem data combinada não existe prazo — e nunca fica vermelho.
    if (dias == null) return 'sem prazo';
    if (dias <= 0) return 'vence hoje';
    if (dias == 1) return 'vence amanhã';
    return 'vence em $dias dias';
  }

  String _diaEMes(DateTime data) =>
      '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}';
}

/// `11a` — o skeleton do Início. Toda tela com dado da nuvem tem este widget.estado.
class _Carregando extends StatelessWidget {
  const _Carregando();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      children: [
        // A barra no lugar de "Quem me deve". O `Align` é o que deixa ela ter 110: dentro de
        // uma lista, o filho recebe a largura inteira como restrição apertada.
        PulsoDoEsqueleto(
          construtor: (context, forte, fraca) => Align(
            alignment: Alignment.centerLeft,
            child: FaixaDoEsqueleto(cor: forte, largura: 110, altura: 13, raio: 7),
          ),
        ),
        const SizedBox(height: Medidas.espaco12),
        const EsqueletoDeCard(),
        const SizedBox(height: Medidas.espaco12),
        const EsqueletoDeCard(),
        const SizedBox(height: Medidas.espaco12),
        const EsqueletoDeCard(),
      ],
    );
  }
}

/// `27a` — o que a busca está filtrando, com a saída para desfazer.
class _LinhaDaBusca extends StatelessWidget {
  const _LinhaDaBusca({required this.termo, required this.aoLimpar});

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
