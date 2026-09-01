import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/erros.dart';
import '../../dados/lembretes.dart';
import '../../design/componentes/inicio.dart';
import '../../estado/provedores.dart';
import 'tela_inicio.dart';

/// Carrega o Início e escolhe entre `5a`, `1f`, `11a` e `1m`.
///
/// Toda falha vira um dos dois textos de RN-160/RN-161 — servidor fora ou sem internet — e o
/// contador de falhas seguidas é o que faz "Falar com o suporte" aparecer na segunda (`1m`).
class FluxoDoInicio extends ConsumerStatefulWidget {
  const FluxoDoInicio({
    required this.aoAbrirDevedor,
    required this.aoNovaDivida,
    required this.aoAbrirQuitados,
    required this.aoAbrirTeo,
    required this.aoFalarComTeo,
    required this.aoTrocarAba,
    super.key,
  });

  final ValueChanged<DevedorNaLista> aoAbrirDevedor;
  final VoidCallback aoNovaDivida;
  final VoidCallback aoAbrirQuitados;
  final VoidCallback aoAbrirTeo;

  /// O microfone da barra abre a conversa já ouvindo (`3c`); tocar no texto abre `3b`.
  final VoidCallback aoFalarComTeo;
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

  /// `12c` — começa em "pode pedir" e só vira "disponível" depois de conferir com o aparelho.
  EstadoDoMicrofone _microfone = EstadoDoMicrofone.podePedir;

  @override
  void initState() {
    super.initState();
    unawaited(carregar());
    unawaited(_conferirMicrofone());
  }

  Future<void> _conferirMicrofone() async {
    final tem = await ref.read(escutaProvider).disponivel();
    if (!mounted) return;
    setState(() {
      if (tem) _microfone = EstadoDoMicrofone.disponivel;
    });
  }

  /// `12c` — o toque na pílula. Enquanto o sistema ainda mostra o pedido, "Permitir" resolve;
  /// depois de uma recusa ele não reaparece, e o único caminho é os Ajustes do Android.
  Future<void> _pedirMicrofone() async {
    final escuta = ref.read(escutaProvider);
    if (_microfone == EstadoDoMicrofone.soNosAjustes) {
      await escuta.abrirAjustes();
      return;
    }
    final concedeu = await escuta.preparar();
    if (!mounted) return;
    setState(() {
      _microfone = concedeu ? EstadoDoMicrofone.disponivel : EstadoDoMicrofone.soNosAjustes;
    });
  }

  Future<void> carregar() async {
    setState(() => _estado = EstadoDoInicio.carregando);
    try {
      final api = ref.read(devedoresApiProvider);
      final sessao = ref.read(sessaoProvider);
      final conta = ref.read(contaApiProvider);

      // RN-102 — um 401 no meio do uso renova sozinho, sem jogar o usuário para fora.
      final pagina = await sessao.comRenovacao(() => api.listar(), conta);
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

  /// RN-072 — a lista vem de 30 em 30, e a próxima levada é buscada ao chegar no fim (`12f`).
  ///
  /// Uma levada que falha não derruba o que já está na tela: o rodapé vira "Tentar de novo" e o
  /// que já foi carregado continua ali.
  Future<void> carregarMais(PaginaDeDevedores atual, String cursor) async {
    // Reentrada: o rodapé é reconstruído a cada `setState` e pede de novo enquanto estiver na
    // tela. Uma levada por vez.
    if (_carregandoMais) return;

    setState(() {
      _carregandoMais = true;
      _falhouAoCarregarMais = false;
    });
    try {
      final api = ref.read(devedoresApiProvider);
      final sessao = ref.read(sessaoProvider);
      final conta = ref.read(contaApiProvider);
      final proxima = await sessao.comRenovacao(() => api.listar(cursor: cursor), conta);
      if (!mounted) return;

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
        );
      });
    } catch (_) {
      if (!mounted) return;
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
    final perfil = ref.read(perfilProvider);
    if (perfil == null) return;

    final atrasados = (pagina?.devedores ?? const <DevedorNaLista>[])
        .where((d) => d.status == 'atrasada')
        .toList();

    await ref
        .read(lembretesProvider)
        .sincronizar(
          avisarAtraso: perfil.lembreteAtraso,
          todoDia: perfil.lembreteDiario,
          hoje: LembreteDeHoje(
            atrasados: atrasados.length,
            primeiroNome: atrasados.isEmpty ? null : atrasados.first.nome.trim().split(' ').first,
          ),
        );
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
      estado: _estado,
      teoJaChegou: jaChegou,
      nome: perfil?.nome ?? '',
      pagina: _pagina,
      // RN-152 — assinante Pro não vê nenhum anúncio; é o delta de `12a` para `5a`.
      mostrarAnuncio: !(perfil?.pro ?? false),
      anuncio: (perfil?.pro ?? false) ? null : ref.watch(anunciosProvider).faixa(),
      semInternet: _semInternet,
      falhasSeguidas: _falhasSeguidas,
      aoAbrirDevedor: widget.aoAbrirDevedor,
      aoNovaDivida: widget.aoNovaDivida,
      aoAbrirQuitados: widget.aoAbrirQuitados,
      aoAbrirTeo: widget.aoAbrirTeo,
      aoFalarComTeo: widget.aoFalarComTeo,
      aoTrocarAba: widget.aoTrocarAba,
      aoTentarDeNovo: () => unawaited(carregar()),
      aoFalarComSuporte: () => abrirSuporte(ref),
      carregandoMais: _carregandoMais,
      falhouAoCarregarMais: _falhouAoCarregarMais,
      aoChegarNoFim: (atual, cursor) => unawaited(carregarMais(atual, cursor)),
      microfone: _microfone,
      aoPedirMicrofone: () => unawaited(_pedirMicrofone()),
    );
  }
}
