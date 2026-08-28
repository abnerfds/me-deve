import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'design/tema.dart';
import 'estado/provedores.dart';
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
              ? const _InicioProvisorio()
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

/// Marcador até o Início (`5a`) existir. Não é uma tela do design.
class _InicioProvisorio extends StatelessWidget {
  const _InicioProvisorio();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: Text('Início — em construção')),
    );
  }
}
