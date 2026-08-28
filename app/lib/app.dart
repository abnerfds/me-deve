import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'design/tema.dart';
import 'estado/provedores.dart';
import 'design/componentes/inicio.dart';
import 'telas/inicio/fluxo_inicio.dart';
import 'telas/onboarding/fluxo.dart';

/// Raiz do app.
///
/// Enquanto o Início não existe, entrar leva ao marcador abaixo. O fluxo de conta — os quatro
/// passos, "Entrar" e "Esqueci minha senha" — já funciona ponta a ponta contra a API.
class AppMeDeve extends ConsumerStatefulWidget {
  const AppMeDeve({super.key});

  @override
  ConsumerState<AppMeDeve> createState() => _AppMeDeveState();
}

class _AppMeDeveState extends ConsumerState<AppMeDeve> {
  bool _carregandoSessao = true;
  bool _dentro = false;

  @override
  void initState() {
    super.initState();
    unawaited(_restaurarSessao());
  }

  Future<void> _restaurarSessao() async {
    final sessao = ref.read(sessaoProvider);
    await sessao.carregar();
    if (!mounted) return;
    setState(() {
      _carregandoSessao = false;
      _dentro = sessao.autenticada;
    });
  }

  @override
  Widget build(BuildContext context) {
    // RN-102 — quando nem a renovação salva, o app volta para "Entrar" (`8c`).
    ref.listen(sessaoPerdidaProvider, (_, __) => setState(() => _dentro = false));

    return MaterialApp(
      title: 'Me Deve',
      debugShowCheckedModeBanner: false,
      theme: construirTema(),
      home: _carregandoSessao
          ? const _Abertura()
          : _dentro
              ? FluxoDoInicio(
                  // As telas de destino ainda não existem; o Início já carrega da API de
                  // verdade e mostra `5a`, `1f`, `11a` ou `1m` conforme a resposta.
                  aoAbrirDevedor: (_) {},
                  aoNovaDivida: () {},
                  aoAbrirQuitados: () {},
                  aoAbrirTeo: () {},
                  aoTrocarAba: (Aba _) {},
                )
              : FluxoDaConta(aoEntrarNoApp: () => setState(() => _dentro = true)),
    );
  }
}

class _Abertura extends StatelessWidget {
  const _Abertura();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: SizedBox.shrink());
  }
}
