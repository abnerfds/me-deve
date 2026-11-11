import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/anuncios_do_dispositivo.dart';
import '../../dados/erros.dart';
import '../../dados/lembretes.dart';
import '../../design/componentes/inicio.dart';
import '../../design/componentes/sheet.dart';
import 'sheet_busca.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import 'tela_inicio.dart';

/// Carrega o Início e escolhe entre `5a`, `1f`, `11a` e `1m`.
///
/// Toda falha vira um dos dois textos de RN-160/RN-161 — servidor fora ou sem internet — e o
/// contador de falhas seguidas é o que faz "Falar com o suporte" aparecer na segunda (`1m`).
class FluxoDoInicio extends ConsumerStatefulWidget {
  const FluxoDoInicio({
    required this.hoje,
    required this.aoAbrirDevedor,
    required this.aoNovaDivida,
    required this.aoAbrirQuitados,
    required this.aoAbrirTeo,
    required this.aoTrocarAba,
    this.aoAbrirNotificacoes,
    this.troca,
    this.filtroInicial = '',
    super.key,
  });

  /// `48a` — o sino. A casca abre `48b` e recria o Início na volta, e o ponto se relê.
  final VoidCallback? aoAbrirNotificacoes;

  /// `50a` — a troca "Me devem · Eu devo", que a casca monta.
  final Widget? troca;

  /// Injetado pela casca — a tela não lê o relógio (RN-061).
  final DateTime hoje;

  /// O chip com que a lista abre: "atrasados" quando se chega pela linha vermelha do Resumo.
  final String filtroInicial;

  final ValueChanged<DevedorNaLista> aoAbrirDevedor;
  final VoidCallback aoNovaDivida;
  final VoidCallback aoAbrirQuitados;

  /// O microfone da barra abre a conversa já ouvindo (`3c`); tocar no texto abre `3b`.
  final VoidCallback aoAbrirTeo;
  final ValueChanged<Aba> aoTrocarAba;

  @override
  ConsumerState<FluxoDoInicio> createState() => _FluxoDoInicioState();
}

class _FluxoDoInicioState extends ConsumerState<FluxoDoInicio> {
  EstadoDoInicio _estado = EstadoDoInicio.carregando;
  PaginaDeDevedores? _pagina;
  bool _semInternet = false;
  int _falhasSeguidas = 0;
  bool _carregandoMais = false;
  bool _falhouAoCarregarMais = false;

  /// Qual recorte está valendo. Sem isto, a levada de paginação que já estava no ar chegava
  /// depois do toque num chip e reescrevia a lista **sem** o recorte, enquanto o chip seguia
  /// aceso — a tela mostrava a lista inteira dizendo que estava filtrada.
  int _pedido = 0;

  /// `48a` — convites que a pessoa ainda não viu: o ponto âmbar do sino.
  int _notificacoesNovas = 0;

  @override
  void initState() {
    super.initState();
    unawaited(carregar());
    unawaited(_lerNotificacoes());
  }

  /// À parte da lista: o sino é um detalhe, e a falha dele não pode derrubar o Início.
  Future<void> _lerNotificacoes() async {
    try {
      final lidas = await chamarApi(
        ref,
        () => ref.read(acompanhamentoApiProvider).lerNotificacoes(),
      );
      if (!mounted) return;
      setState(() => _notificacoesNovas = lidas?.novas ?? 0);
    } catch (_) {
      // Sem o ponto desta vez: a lista continua, e a próxima abertura do Início lê de novo.
    }
  }

  Future<void> carregar() async {
    // Recarregar invalida o que já estava no ar: a paginação anterior não pode voltar e
    // reescrever a lista com o recorte velho. Aqui não há guarda de volta porque duas cargas
    // não convivem — a primeira apaga a lista e os chips da tela.
    _pedido++;
    setState(() => _estado = EstadoDoInicio.carregando);
    try {
      final api = ref.read(devedoresApiProvider);
      final sessao = ref.read(sessaoProvider);
      final conta = ref.read(contaApiProvider);

      // RN-102 — um 401 no meio do uso renova sozinho, sem jogar o usuário para fora.
      final pagina = await sessao.comRenovacao(
        // Vazio vira nulo: o client escreve `?busca=&filtro=` na URL para string vazia, e a
        // lista sem recorte deixaria de ser a mesma chamada de sempre.
        () => api.listar(busca: _recorte(_busca), filtro: _recorte(_filtro)),
        conta,
      );
      if (!mounted) return;

      setState(() {
        _pagina = pagina;
        _falhasSeguidas = 0;
        _carregandoMais = false;
        _falhouAoCarregarMais = false;
        _estado = (pagina == null || pagina.devedores.isEmpty)
            ? EstadoDoInicio.vazio
            : EstadoDoInicio.comDados;
      });
      await _reagendarLembretes(pagina);
    } catch (bruto) {
      if (!mounted) return;
      final erro = traduzirFalha(bruto);
      setState(() {
        _falhasSeguidas++;
        _semInternet = erro is ErroDeRede && erro.semInternet;
        _estado = EstadoDoInicio.erro;
      });
    }
  }

  /// `27a` — o recorte da lista: o chip ligado e o que a busca procura.
  late String _filtro = widget.filtroInicial;
  String _busca = '';

  String? _recorte(String valor) => valor.isEmpty ? null : valor;

  /// A busca do topo, num sheet: com 36 pessoas, rolar até um nome é o gesto mais caro da tela.
  Future<void> _abrirBusca() async {
    final procurado = await abrirSheet<String>(context, (_) => SheetDeBusca(inicial: _busca));
    if (procurado == null || !mounted) return;
    setState(() => _busca = procurado);
    await carregar();
  }

  /// RN-072 — a lista vem de 30 em 30, e a próxima levada é buscada ao chegar no fim (`12f`).
  ///
  /// Uma levada que falha não derruba o que já está na tela: o rodapé vira "Tentar de novo" e o
  /// que já foi carregado continua ali.
  Future<void> carregarMais(PaginaDeDevedores atual, String cursor) async {
    // Reentrada: o rodapé é reconstruído a cada `setState` e pede de novo enquanto estiver na
    // tela. Uma levada por vez.
    if (_carregandoMais) return;

    final meu = ++_pedido;
    setState(() {
      _carregandoMais = true;
      _falhouAoCarregarMais = false;
    });
    try {
      final api = ref.read(devedoresApiProvider);
      final sessao = ref.read(sessaoProvider);
      final conta = ref.read(contaApiProvider);
      final proxima = await sessao.comRenovacao(
        // O recorte vai junto na paginação: sem ele a segunda levada trazia a lista inteira e
        // o filtro se desfazia sozinho ao rolar.
        () => api.listar(cursor: cursor, busca: _recorte(_busca), filtro: _recorte(_filtro)),
        conta,
      );
      // A levada que já não é a mais recente não escreve nada: entre pedi-la e recebê-la, um
      // toque num chip pode ter trocado o recorte inteiro.
      if (!mounted || meu != _pedido) return;

      setState(() {
        _carregandoMais = false;
        if (proxima == null) {
          _falhouAoCarregarMais = true;
          return;
        }
        // Os totais vêm da levada mais recente — são do conjunto todo, não da página.
        _pagina = PaginaDeDevedores(
          devedores: [...atual.devedores, ...proxima.devedores],
          proximoCursor: proxima.proximoCursor,
          quantidadeQuitados: proxima.quantidadeQuitados,
          totalAbertoCentavos: proxima.totalAbertoCentavos,
          totalAbertoFormatado: proxima.totalAbertoFormatado,
          totalRecebidoCentavos: proxima.totalRecebidoCentavos,
          totalRecebidoFormatado: proxima.totalRecebidoFormatado,
          percentualRecebido: proxima.percentualRecebido,
          // As contagens dos chips vêm junto (RN-182): esquecidas aqui, elas caíam no default
          // zero do cliente gerado e os dois chips do topo **sumiam** ao rolar até o fim — com
          // o filtro ligado, some junto o único caminho de volta para a lista inteira.
          quantidadeAtrasados: proxima.quantidadeAtrasados,
          quantidadeEmDia: proxima.quantidadeEmDia,
        );
      });
    } catch (_) {
      if (!mounted || meu != _pedido) return;
      setState(() {
        _carregandoMais = false;
        _falhouAoCarregarMais = true;
      });
    }
  }

  /// `1l` — os lembretes saem do que a lista trouxe, e são reagendados a cada carga.
  ///
  /// É a aproximação local enquanto não há FCM: o servidor é quem sabe, a qualquer hora, quem
  /// atrasou. Com o projeto do Firebase, o lembrete passa a vir de lá.
  Future<void> _reagendarLembretes(PaginaDeDevedores? pagina) async {
    // A contagem vem da lista **inteira**, e não da página: com o chip "Em dia" ligado ou uma
    // busca no ar, a página não tem atrasado nenhum, e o lembrete era cancelado por engano.
    final atrasados = pagina?.quantidadeAtrasados ?? 0;
    final primeiro = (pagina?.devedores ?? const <DevedorNaLista>[])
        .where((d) => d.status == 'atrasada')
        .firstOrNull;
    ref.read(lembreteDeHojeProvider.notifier).state = LembreteDeHoje(
      atrasados: atrasados,
      // O nome só serve com um atrasado só — e então, se ele está na página, é ele.
      primeiroNome: atrasados == 1 ? primeiro?.nome.trim().split(' ').first : null,
    );
    await reagendarLembretes(ref);
  }

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(perfilProvider);
    // Lido antes de marcar: quem chegou agora ainda vê a entrada; a próxima volta de aba não.
    // Só conta como chegada o quadro em que a barra existe: `11a` não tem barra do Téo, e marcar
    // durante o carregamento gastaria a entrada sem ninguém ter visto o Téo chegar.
    final jaChegou = ref.read(teoJaChegouProvider);
    if (!jaChegou && _estado != EstadoDoInicio.carregando) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(teoJaChegouProvider.notifier).state = true;
      });
    }

    return TelaInicio(
      hoje: widget.hoje,
      estado: _estado,
      teoJaChegou: jaChegou,
      nome: perfil?.nome ?? '',
      pagina: _pagina,
      // RN-152 — assinante Pro não vê nenhum anúncio; é o delta de `12a` para `5a`.
      mostrarAnuncio: !(perfil?.pro ?? false),
      anuncio: (perfil?.pro ?? false)
          ? null
          : ref.watch(anunciosProvider).faixa(LugarDaFaixa.inicio),
      semInternet: _semInternet,
      falhasSeguidas: _falhasSeguidas,
      aoAbrirDevedor: widget.aoAbrirDevedor,
      aoNovaDivida: widget.aoNovaDivida,
      aoAbrirQuitados: widget.aoAbrirQuitados,
      aoAbrirTeo: widget.aoAbrirTeo,
      aoTrocarAba: widget.aoTrocarAba,
      aoTentarDeNovo: () => unawaited(carregar()),
      aoFalarComSuporte: () => abrirSuporte(ref),
      carregandoMais: _carregandoMais,
      falhouAoCarregarMais: _falhouAoCarregarMais,
      aoChegarNoFim: (atual, cursor) => unawaited(carregarMais(atual, cursor)),
      // `27a` — os chips filtram e a lupa abre a busca. Os dois recarregam do servidor: filtrar
      // no aparelho só alcançaria as trinta pessoas já baixadas.
      filtro: _filtro,
      aoFiltrar: (novo) {
        setState(() => _filtro = novo);
        unawaited(carregar());
      },
      aoBuscar: () => unawaited(_abrirBusca()),
      aoNotificacoes: widget.aoAbrirNotificacoes,
      notificacoesNovas: _notificacoesNovas,
      troca: widget.troca,
      busca: _busca,
      aoLimparBusca: () {
        setState(() => _busca = '');
        unawaited(carregar());
      },
    );
  }
}
