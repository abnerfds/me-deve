import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'design/componentes/abertura.dart';
import 'design/tema.dart';
import 'estado/avisos.dart';
import 'estado/convite.dart';
import 'estado/metade.dart';
import 'estado/tema.dart';
import 'estado/provedores.dart';
import 'estado/vigia_de_compras.dart';
import 'telas/casca.dart';
import 'telas/onboarding/fluxo.dart';

/// Raiz do app.
///
/// Duas metades: a conta (`1b` a `8c`), enquanto não há sessão, e a casca com as três abas
/// depois de entrar. A sessão que cai leva de volta para "Entrar" (RN-102).
class AppMeDeve extends ConsumerStatefulWidget {
  const AppMeDeve({super.key});

  @override
  ConsumerState<AppMeDeve> createState() => _AppMeDeveState();
}

class _AppMeDeveState extends ConsumerState<AppMeDeve> {
  bool _carregandoSessao = true;

  /// `29c` — a abertura fica até a entrada do Téo pousar, mesmo com a sessão já pronta.
  bool _entradaPousou = false;
  bool _dentro = false;

  /// Trocar o `home` troca só a rota do fundo: o que estava empilhado por cima (`9c`, o detalhe
  /// de um devedor) continuaria na frente da tela de entrar. Sair troca esta chave, e o
  /// navegador nasce de novo. Fechar as rotas com `popUntil` não bastava: elas seguem montadas
  /// enquanto animam a saída, e o código depois de um `await` nelas dava `pop` na raiz (tela
  /// preta) ou abria uma sheet por cima de "Entrar". Desmontadas, os `mounted` as seguram.
  int _geracao = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_restaurarSessao());
  }

  Future<void> _restaurarSessao() async {
    final sessao = ref.read(sessaoProvider);
    await Future.wait([sessao.carregar(), _carregarConvite()]);
    if (!mounted) return;
    setState(() {
      _carregandoSessao = false;
      _dentro = sessao.autenticada;
    });
  }

  /// `49a` — o link que abriu o app, ou o `referrer` da instalação. Antes de decidir entre "Entrar"
  /// e a casca: sem login, o convite leva a `49b`.
  Future<void> _carregarConvite() async {
    try {
      // Com prazo: a abertura espera isto, e um canal que não responde prenderia o app nela.
      await ref.read(conviteProvider.notifier).carregar().timeout(const Duration(seconds: 3));
    } catch (_) {
      // O canal do Android falhou ou demorou: o app abre do mesmo jeito, e o link continua valendo.
    }
  }

  /// Onde o onboarding abre quando o app sai da parte de dentro.
  ///
  /// Nulo só na primeira abertura, sem sessão guardada: aí a pessoa começa em `1b`. Quem já
  /// esteve dentro tem conta, então volta para "Entrar" (`8c`) — seja porque saiu por `9b`,
  /// seja porque a sessão caiu de vez (RN-102).
  PassoDaConta? _voltarPara;

  void _sair() {
    // Um 401 atrasado de um pedido da sessão antiga chega com a pessoa já fora: recriar o
    // navegador aí apagava o que ela digitava em "Entrar" — e o login no ar com ela.
    if (!_dentro) return;
    ref.read(perfilProvider.notifier).state = null;
    // A compra em análise, o erro da última validação: são da conta que saiu.
    ref.invalidate(vigiaDeComprasProvider);
    // RN-149 — a pele é da conta. Sem isto, a de quem saiu ficava na tela de entrar e nos
    // primeiros quadros de quem entrasse depois.
    unawaited(ref.read(temaEscolhidoProvider.notifier).esquecer());
    unawaited(ref.read(metadeProvider.notifier).esquecer());
    setState(() {
      _geracao++;
      _dentro = false;
      _voltarPara = PassoDaConta.entrar;
    });
  }

  @override
  Widget build(BuildContext context) {
    // RN-102 — quando nem a renovação salva, o app volta para "Entrar" (`8c`).
    ref.listen(sessaoPerdidaProvider, (_, __) => _sair());

    // RN-149 — a aparência vem da conta. Fica aqui, e não em cada tela que carrega o perfil,
    // porque são quatro caminhos até ele (abrir, entrar, cadastrar e salvar ajustes) e três
    // deles esqueceriam.
    ref.listen(perfilProvider, (_, perfil) {
      if (perfil != null) {
        unawaited(ref.read(temaEscolhidoProvider.notifier).sincronizar(perfil.tema));
      }
    });

    return MaterialApp(
      key: ValueKey(_geracao),
      title: 'Me Deve',
      debugShowCheckedModeBanner: false,
      theme: construirTema(),
      darkTheme: construirTemaEscuro(),
      // `16d` — segue o sistema por padrão. A escolha manual em Ajustes sobrescreve isto.
      themeMode: ref.watch(temaEscolhidoProvider),
      navigatorObservers: [EsconderAvisoAoAbrir()],
      // O app é só em pt-BR: sem isto, o seletor de data sai em inglês — e com `locale`
      // pt_BR sem os delegates ele nem abre.
      // A escala de fonte do sistema vale até 1,3× — o maior passo que os ajustes do Android
      // oferecem, e o limite até onde as telas foram medidas sem estouro. Acima disso o texto
      // continua crescendo, mas o layout deixaria botão para fora da tela, e o gate de
      // `alvos_de_toque_test.dart` varre exatamente 1,3. Registrado em `docs/decisoes.md`.
      builder: (context, filho) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: filho ?? const SizedBox.shrink(),
      ),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: _carregandoSessao || !_entradaPousou
          ? Abertura(aoTerminarAEntrada: () => setState(() => _entradaPousou = true))
          : _dentro
          ? CascaDoApp(aoSairDaConta: _sair)
          : FluxoDaConta(
              passoInicial: _voltarPara,
              aoEntrarNoApp: () => setState(() => _dentro = true),
            ),
    );
  }
}
