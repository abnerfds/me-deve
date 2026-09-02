import 'package:flutter/material.dart';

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
    super.key,
  });

  final EstadoDoInicio estado;
  final String nome;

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
              // `11a` não tem FAB: não há o que anotar enquanto a lista não chegou.
              if (widget.estado != EstadoDoInicio.carregando)
                Positioned(
                  right: 20,
                  bottom:
                      _alturaDasBarras(comAnuncio) +
                      Medidas.folgaDoFab +
                      MediaQuery.viewPaddingOf(context).bottom,
                  child: BotaoNovaDivida(aoTocar: widget.aoNovaDivida),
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
      (comAnuncio ? Medidas.alturaBanner : 0) + Medidas.alturaBarraDeAbas + Medidas.subidaDoDisco;

  /// `22b` — alguém atrasado faz o Téo respirar mais rápido. O aviso continua no card; isto é
  /// só o que chama a atenção para a barra, e some assim que ninguém mais estiver atrasado.
  bool get _temAtrasado =>
      widget.pagina?.devedores.any((devedor) => devedor.diasDeAtraso > 0) ?? false;

  Widget _topo() {
    if (widget.estado == EstadoDoInicio.carregando) return const TopoDoInicioCarregando();
    final dados = widget.pagina;
    if (widget.estado != EstadoDoInicio.comDados || dados == null) {
      return TopoDoInicio(nome: widget.nome, totalFormatado: 'R\$ 0,00');
    }
    return TopoDoInicio(
      nome: widget.nome,
      totalFormatado: dados.totalAbertoFormatado,
      recebidoFormatado: _compacto(dados.totalRecebidoFormatado),
      emAbertoFormatado: _compacto(dados.totalAbertoFormatado),
      // O percentual vem calculado da API: o arredondamento é RN-042, e uma segunda conta aqui
      // seria uma segunda versão da regra.
      percentualRecebido: dados.percentualRecebido,
    );
  }

  /// As legendas da barra usam a forma curta: "R$ 760 recebido", não "R$ 760,00 recebido".
  String _compacto(String formatado) => compactarDinheiro(formatado);

  /// O erro não passa por aqui: `build` devolve `_erro()` antes de montar a moldura, porque
  /// `1m` toma a tela inteira — sem abas, sem barra do Téo.
  Widget _miolo(BuildContext context) {
    if (widget.estado == EstadoDoInicio.carregando) return const _Carregando();
    if (widget.estado == EstadoDoInicio.vazio) return _vazio(context);
    return _lista();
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
      // `20a` — 30 embaixo, para o último card não terminar atrás do disco do Téo, que sobe
      // para fora da barra de abas.
      padding: const EdgeInsets.only(bottom: Medidas.folgaDoDisco),
      itemCount: dados.devedores.length + 2 + (proximo == null ? 0 : 1),
      separatorBuilder: (_, __) => const SizedBox(height: Medidas.espaco12),
      itemBuilder: (context, indice) {
        if (proximo != null && indice == dados.devedores.length + 2) {
          return Padding(padding: nasMargens, child: _rodapeDaPaginacao(context, dados, proximo));
        }
        if (indice == 0) return _topo();
        if (indice == 1) {
          return Padding(
            // Os 16 que a lista tinha no topo passam para o primeiro item depois do saldo.
            padding: nasMargens.add(const EdgeInsets.only(top: Medidas.espaco4)),
            child: TituloDaLista(
              quantidadeQuitados: dados.quantidadeQuitados,
              aoAbrirQuitados: widget.aoAbrirQuitados,
            ),
          );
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

  /// "Conserto do carro · 02/06" — ou "quitado em 20/08" para quem já acertou (`5b`).
  String _contexto(DevedorNaLista devedor) {
    final dia = _diaEMes(devedor.dataDeReferencia);
    final quitado = statusDoTexto(devedor.status) == StatusVisual.quitada;
    final quando = quitado ? 'quitado em $dia' : dia;
    final descricao = devedor.descricao;
    return descricao == null || descricao.isEmpty ? quando : '$descricao · $quando';
  }

  String _status(DevedorNaLista devedor) => switch (statusDoTexto(devedor.status)) {
    StatusVisual.atrasada =>
      devedor.diasDeAtraso == 1 ? '1 dia de atraso' : '${devedor.diasDeAtraso} dias de atraso',
    StatusVisual.quitada => 'quitado',
    StatusVisual.emDia => 'em dia',
  };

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
