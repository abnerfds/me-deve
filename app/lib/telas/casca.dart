import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../dados/convite.dart';
import '../dados/lembretes.dart';
import '../design/componentes/inicio.dart';
import '../design/componentes/inicio_verde.dart' show TrocaDasMetades;
import '../design/medidas.dart';
import '../estado/chamada.dart';
import '../estado/convite.dart';
import '../estado/metade.dart';
import '../estado/provedores.dart';
import '../estado/vigia_de_compras.dart';
import 'acompanhamento/tela_do_convite.dart';
import 'ajustes/fluxo_ajustes.dart';
import 'dividas/fluxo_detalhe.dart';
import 'eu_devo/fluxo_eu_devo.dart';
import 'dividas/fluxo_nova_divida.dart';
import 'inicio/fluxo_inicio.dart';
import 'notificacoes/fluxo_notificacoes.dart';
import 'pro/fluxo_pro.dart';
import 'quitados/fluxo_quitados.dart';
import 'resumo/fluxo_resumo.dart';
import 'teo/fluxo_teo.dart';

/// A casca do app depois de entrar: as três abas de `1a` e a navegação entre as telas.
///
/// A navegação é achatada de propósito — tudo a no máximo dois toques do Início.
class CascaDoApp extends ConsumerStatefulWidget {
  const CascaDoApp({required this.aoSairDaConta, this.hoje, super.key});

  final VoidCallback aoSairDaConta;

  /// Injetado nos testes; em produção é o dia de hoje (RN-061 vale para o servidor, e o app
  /// só precisa da data para desenhar calendário e rótulos).
  final DateTime? hoje;

  @override
  ConsumerState<CascaDoApp> createState() => _CascaDoAppState();
}

class _CascaDoAppState extends ConsumerState<CascaDoApp> {
  Aba _aba = Aba.inicio;

  /// Trocado a cada retorno de uma tela que escreve, para o Início recarregar.
  Key _chaveDoInicio = UniqueKey();

  /// O mesmo para o Resumo (`45a`): sem isto, quem quitava o único atrasado a partir do extrato
  /// voltava para a linha vermelha velha, e ela abria o Início filtrado numa lista vazia.
  Key _chaveDoResumo = UniqueKey();

  /// O chip com que o Início abre da próxima vez. O filtro não fica salvo (`39c`): ele vale só
  /// para a ida pela linha vermelha do Resumo, e qualquer outra troca de aba volta a "Todos".
  String _filtroAoAbrirOInicio = '';

  DateTime get _hoje => widget.hoje ?? hojeEmSaoPaulo();

  @override
  void initState() {
    super.initState();
    unawaited(_carregarPerfil());
    // `48a`/`50a` — a metade que a pessoa usou por último.
    unawaited(ref.read(metadeProvider.notifier).carregar());
    // `49a` — o convite que chegou antes do login (ou com o app fechado) abre logo na entrada.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ref.read(conviteProvider) case final convite?) unawaited(_abrirConvite(convite));
    });
  }

  /// Uma tela de convite por vez: o link que chega com ela aberta espera a decisão desta.
  bool _conviteNaTela = false;

  Future<void> _abrirConvite(ConviteAberto convite) async {
    if (_conviteNaTela || !mounted) return;
    _conviteNaTela = true;
    await _abrir(
      FluxoDoConvite(
        convite: convite,
        hoje: _hoje,
        aoTrocarDeConta: () => unawaited(sairDaConta(ref, widget.aoSairDaConta)),
        aoAceito: _aoAceitar,
      ),
    );
    _conviteNaTela = false;
  }

  /// O perfil manda em duas coisas visíveis: anúncio (RN-152) e o card do Pro em `1l`.
  Future<void> _carregarPerfil() async {
    try {
      final perfil = await chamarApi(ref, () => ref.read(contaApiProvider).lerConfiguracoes());
      if (!mounted) return;
      ref.read(perfilProvider.notifier).state = perfil;
      // RN-140 — depois do perfil: o vigia precisa saber se a pessoa já é Pro para não
      // reconferir no servidor, a cada abertura, a assinatura que já está em dia.
      unawaited(ref.read(vigiaDeComprasProvider).iniciar());
      // A permissão de notificação é pedida uma vez, com o app já aberto e a lista à vista —
      // não na primeira tela, quando ninguém ainda sabe o que o app faz.
      if (perfil?.lembreteAtraso ?? false) await ref.read(lembretesProvider).preparar();
      await _prepararAnuncios(pro: perfil?.pro ?? false);
    } catch (_) {
      // O Início mostra o erro; a casca não precisa insistir.
    }
  }

  /// RN-152 — assinante não carrega anúncio nenhum: não é só esconder a faixa, é não pedir.
  ///
  /// Só depois de saber quem é a pessoa: pedir antes gastaria requisição de anúncio para quem
  /// nunca vai ver nenhum.
  Future<void> _prepararAnuncios({required bool pro}) async {
    final anuncios = ref.read(anunciosProvider);
    if (pro) {
      await anuncios.descartar();
      return;
    }
    await anuncios.preparar();
    await anuncios.prepararIntersticial();
  }

  void _recarregarAbas() => setState(() {
    _chaveDoInicio = UniqueKey();
    _chaveDoResumo = UniqueKey();
  });

  Future<void> _abrir(Widget tela) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => tela));
    if (mounted) _recarregarAbas();
  }

  Future<void> _abrirDevedor(String devedorId) {
    return _abrir(
      FluxoDoDetalhe(devedorId: devedorId, hoje: _hoje, aoRegistrarPagamento: _contarPagamento),
    );
  }

  Future<void> _abrirPro() => _abrir(const FluxoDoPro());

  /// `50b` — o detalhe de quem emprestou, só para ver.
  Future<void> _abrirAcompanhado(String quemEmprestouId) =>
      _abrir(FluxoDoAcompanhado(quemEmprestouId: quemEmprestouId, hoje: _hoje));

  /// `49a` → `50b`: depois de aceitar, o Início passa a abrir em "Eu devo".
  void _aoAceitar(String quemEmprestouId) {
    unawaited(ref.read(metadeProvider.notifier).escolher(euDevo: true));
    unawaited(_abrirAcompanhado(quemEmprestouId));
  }

  Future<void> _abrirNotificacoes() => _abrir(
    FluxoDasNotificacoes(
      hoje: _hoje,
      aoTrocarDeConta: () => unawaited(sairDaConta(ref, widget.aoSairDaConta)),
      aoAceito: _aoAceitar,
    ),
  );

  Future<void> _abrirTeo() {
    return _abrir(
      FluxoDoTeo(
        aoAbrirPro: () => unawaited(_abrirPro()),
        aoAbrirDevedor: (devedor) => unawaited(_abrirDevedor(devedor.id)),
        aoVerResumo: () {
          Navigator.of(context).pop();
          setState(() => _aba = Aba.resumo);
        },
      ),
    );
  }

  Future<void> _abrirNovaDivida() async {
    final criado = await Navigator.of(
      context,
    ).push<DetalheDoDevedor>(MaterialPageRoute(builder: (_) => FluxoDeNovaDivida(hoje: _hoje)));
    if (!mounted) return;
    _recarregarAbas();
    if (criado != null) await _abrirDevedor(criado.id);
  }

  /// RN-151 — o intersticial aparece depois do 3º pagamento, nunca antes da ação.
  ///
  /// A tela do anúncio é da rede (`1j`); o que é do app é a frequência. Sem anúncio carregado,
  /// nada aparece.
  Future<void> _contarPagamento({required bool quitou}) async {
    final pro = ref.read(perfilProvider)?.pro ?? false;
    final deveMostrar = await ref.read(politicaDeIntersticialProvider).registrouPagamento(pro: pro);
    if (!deveMostrar || !mounted) return;

    await ref.read(anunciosProvider).mostrarIntersticial();
  }

  @override
  Widget build(BuildContext context) {
    // `49a` — o link que chega com o app aberto e a pessoa dentro.
    ref.listen(conviteProvider, (_, convite) {
      if (convite != null) unawaited(_abrirConvite(convite));
    });
    // RN-120 — um desfazer tocado depois de sair do detalhe: as abas leem de novo.
    ref.listen<int>(dadosMudaramProvider, (_, _) => _recarregarAbas());
    // `12f` — a troca de aba é um fade de 150ms. A `ValueKey` é o que faz o `AnimatedSwitcher`
    // reconhecer a troca: sem ela, dois fluxos diferentes passariam por "o mesmo widget".
    return AnimatedSwitcher(
      duration: Tempos.trocaDeAba,
      child: KeyedSubtree(key: ValueKey(_aba), child: _abaAtual()),
    );
  }

  Widget _abaAtual() {
    // Entregue uma vez só: o Início guarda o chip no próprio estado, e uma recarga depois de
    // abrir um devedor não pode trazer "Atrasados" de volta por cima da escolha da pessoa.
    final filtroDoInicio = _filtroAoAbrirOInicio;
    _filtroAoAbrirOInicio = '';
    final euDevo = ref.watch(metadeProvider);
    final troca = TrocaDasMetades(
      euDevo: euDevo,
      aoTrocar: (eu) => unawaited(ref.read(metadeProvider.notifier).escolher(euDevo: eu)),
    );
    return switch (_aba) {
      Aba.inicio when euDevo => FluxoDoEuDevo(
        key: _chaveDoInicio,
        hoje: _hoje,
        troca: troca,
        aoAbrirQuemEmprestou: (id) => unawaited(_abrirAcompanhado(id)),
        aoAbrirQuitadas: (quem) => unawaited(
          _abrir(
            Builder(
              builder: (contexto) => TelaQuitadasDoEuDevo(
                quemEmprestou: quem,
                hoje: _hoje,
                aoAbrirQuemEmprestou: (id) => unawaited(_abrirAcompanhado(id)),
                aoVoltar: () => Navigator.of(contexto).pop(),
              ),
            ),
          ),
        ),
        aoAbrirNotificacoes: () => unawaited(_abrirNotificacoes()),
        aoTrocarAba: (aba) => setState(() => _aba = aba),
        aoAbrirTeo: () => unawaited(_abrirTeo()),
      ),
      Aba.inicio => FluxoDoInicio(
        key: _chaveDoInicio,
        hoje: _hoje,
        filtroInicial: filtroDoInicio,
        aoAbrirDevedor: (devedor) => unawaited(_abrirDevedor(devedor.id)),
        aoNovaDivida: () => unawaited(_abrirNovaDivida()),
        aoAbrirNotificacoes: () => unawaited(_abrirNotificacoes()),
        troca: troca,
        aoAbrirQuitados: () => unawaited(
          _abrir(
            FluxoDeQuitados(
              hoje: _hoje,
              aoAbrirDevedor: (devedor) => unawaited(_abrirDevedor(devedor.id)),
            ),
          ),
        ),
        aoAbrirTeo: () => unawaited(_abrirTeo()),
        aoTrocarAba: (aba) => setState(() => _aba = aba),
      ),
      Aba.resumo => FluxoDoResumo(
        key: _chaveDoResumo,
        hoje: _hoje,
        aoAbrirDevedor: (id) => unawaited(_abrirDevedor(id)),
        // `45a` — a linha vermelha abre o Início já nos atrasados — e na metade "Me devem": os
        // atrasados do Resumo são de quem deve a esta conta.
        aoVerAtrasados: () {
          unawaited(ref.read(metadeProvider.notifier).escolher(euDevo: false));
          setState(() {
            _filtroAoAbrirOInicio = 'atrasados';
            _aba = Aba.inicio;
          });
        },
        aoTrocarAba: (aba) => setState(() => _aba = aba),
        aoAbrirTeo: () => unawaited(_abrirTeo()),
      ),
      Aba.ajustes => FluxoDeAjustes(
        hoje: _hoje,
        aoTrocarAba: (aba) => setState(() => _aba = aba),
        aoAbrirTeo: () => unawaited(_abrirTeo()),
        aoAbrirPro: () => unawaited(_abrirPro()),
        aoSairDaConta: widget.aoSairDaConta,
      ),
    };
  }
}
