import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../dados/lembretes.dart';
import '../design/componentes/inicio.dart';
import '../design/medidas.dart';
import '../estado/chamada.dart';
import '../estado/provedores.dart';
import '../estado/vigia_de_compras.dart';
import 'ajustes/fluxo_ajustes.dart';
import 'dividas/fluxo_detalhe.dart';
import 'dividas/fluxo_nova_divida.dart';
import 'inicio/fluxo_inicio.dart';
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

  DateTime get _hoje => widget.hoje ?? hojeEmSaoPaulo();

  @override
  void initState() {
    super.initState();
    unawaited(_carregarPerfil());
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

  void _recarregarInicio() => setState(() => _chaveDoInicio = UniqueKey());

  Future<void> _abrir(Widget tela) async {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => tela));
    if (mounted) _recarregarInicio();
  }

  Future<void> _abrirDevedor(String devedorId) {
    return _abrir(
      FluxoDoDetalhe(devedorId: devedorId, hoje: _hoje, aoRegistrarPagamento: _contarPagamento),
    );
  }

  Future<void> _abrirPro() => _abrir(const FluxoDoPro());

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
    _recarregarInicio();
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
    // `12f` — a troca de aba é um fade de 150ms. A `ValueKey` é o que faz o `AnimatedSwitcher`
    // reconhecer a troca: sem ela, dois fluxos diferentes passariam por "o mesmo widget".
    return AnimatedSwitcher(
      duration: Tempos.trocaDeAba,
      child: KeyedSubtree(key: ValueKey(_aba), child: _abaAtual()),
    );
  }

  Widget _abaAtual() {
    return switch (_aba) {
      Aba.inicio => FluxoDoInicio(
        key: _chaveDoInicio,
        hoje: _hoje,
        aoAbrirDevedor: (devedor) => unawaited(_abrirDevedor(devedor.id)),
        aoNovaDivida: () => unawaited(_abrirNovaDivida()),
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
        aoCobrar: (atrasado) => unawaited(_abrirDevedor(atrasado.id)),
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
