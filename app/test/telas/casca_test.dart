import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:medeve/dados/convite.dart';
import 'package:medeve/estado/convite.dart';
import 'package:medeve/dados/agenda.dart';
import 'package:medeve/dados/anuncios_do_dispositivo.dart';
import 'package:medeve/dados/escuta.dart';
import 'package:medeve/dados/lembretes.dart';
import 'package:medeve/dados/links.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:medeve/dados/loja.dart';
import 'package:medeve/design/componentes/acompanhamento.dart';
import 'package:medeve/design/componentes/botoes.dart' show BotaoMeDeve;
import 'package:medeve/design/componentes/inicio.dart';
import 'package:medeve/design/componentes/teo.dart';
import 'package:medeve/dados/sessao.dart';
import 'package:medeve/dados/versao.dart';
import 'package:medeve/design/componentes/ajustes.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/detalhe.dart';
import 'package:medeve/design/componentes/menus.dart';
import 'package:medeve/design/componentes/orbe_do_teo.dart';
import 'package:medeve/telas/pagamento/sheet_pagamento.dart';
import 'package:medeve/telas/pro/fluxo_pro.dart';
import 'package:medeve/telas/teo/sheet_de_escuta.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/estado/avisos.dart';
import 'package:medeve/estado/provedores.dart';
import 'package:medeve/estado/vigia_de_compras.dart';
import 'package:medeve/estado/tema.dart';
import 'package:medeve/telas/casca.dart';

import '../apoio/fixtures.dart';
import '../apoio/semantica.dart';
import '../flutter_test_config.dart';
import 'package:medeve/design/componentes/campos.dart';
import 'package:medeve_api/api.dart' show Perfil;

/// Rola a lista até o alvo aparecer.
///
/// `ensureVisible` não serve numa `ListView`: ela não constrói o que está fora da viewport, e o
/// finder não acha o que não existe. Foi o que quebrou quando `25a` acrescentou um bloco a
/// Ajustes e empurrou o card do Pro para fora da primeira dobra.
Future<void> rolarAteVer(WidgetTester tester, Finder alvo) async {
  if (alvo.evaluate().isEmpty) {
    await tester.scrollUntilVisible(alvo, 200, scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(alvo);
  await tester.pumpAndSettle();
}

/// Uma API roteirizada por método e caminho, que também guarda os corpos enviados.
class ApiDeTeste {
  final List<String> chamadas = [];

  /// As URLs inteiras, com a query. `chamadas` guarda só método e caminho, e é por ela que o
  /// roteiro casa; um recorte de exportação vive todo na query, e sem isto nenhum teste podia
  /// afirmar que o filtro chegou ao servidor.
  final List<Uri> urls = [];
  final List<Map<String, dynamic>> corpos = [];
  final Map<String, List<http.Response>> _respostas = {};

  http.Client get cliente => MockClient((pedido) async {
    final chave = '${pedido.method} ${alvo(pedido.url)}';
    chamadas.add(chave);
    urls.add(pedido.url);
    final segurado = _segurados[chave];
    if (segurado != null) await segurado.future;
    if (pedido.body.isNotEmpty) {
      corpos.add(jsonDecode(pedido.body) as Map<String, dynamic>);
    }
    final fila = _respostas[chave];
    if (fila == null || fila.isEmpty) {
      return http.Response('{"mensagem":"rota não roteirizada: $chave"}', 500);
    }
    return fila.length == 1 ? fila.first : fila.removeAt(0);
  });

  /// Cada chamada a `responder` enfileira mais uma resposta para o mesmo caminho.
  void responder(String chave, int status, Object corpo) {
    _respostas
        .putIfAbsent(chave, () => [])
        .add(
          http.Response(
            jsonEncode(corpo),
            status,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        );
  }

  void responderVazio(String chave, int status) {
    _respostas.putIfAbsent(chave, () => []).add(http.Response('', status));
  }

  /// Segura a resposta até o teste soltar. É o que deixa observar a tela **durante** a chamada.
  final Map<String, Completer<void>> _segurados = {};

  Completer<void> segurar(String chave) => _segurados[chave] = Completer<void>();

  void soltar(String chave) => _segurados.remove(chave)!.complete();

  /// Reprova o roteiro que sobrou. Uma resposta enfileirada e nunca pedida quer dizer que a tela
  /// não faz a chamada que o teste supunha — e o teste passaria assim mesmo.
  void semRoteiroSobrando() {
    final sobrando = <String>[];
    _respostas.forEach((chave, fila) {
      if (!chamadas.contains(chave)) {
        sobrando.add(chave);
      } else if (fila.length > 1) {
        // A última resposta da fila se repete de propósito, para recargas; as anteriores, não.
        sobrando.add('$chave (${fila.length - 1} sem uso)');
      }
    });
    sobrando.sort();
    expect(sobrando, isEmpty, reason: 'respostas enfileiradas e nunca pedidas');
  }
}

/// Caminho mais query, para o roteiro distinguir `GET /devedores` de `GET /devedores?cursor=…`
/// (RN-072). Sem isso a paginação passaria sem ninguém pedir a segunda levada.
String alvo(Uri url) {
  if (url.queryParameters.isEmpty) return url.path;
  final chaves = url.queryParameters.keys.toList()..sort();
  final query = chaves.map((c) => '$c=${url.queryParameters[c]}').join('&');
  return '${url.path}?$query';
}

/// Anúncios de mentira: o que se verifica é *quando* o app pede um intersticial (RN-151).
class AnunciosDeTeste extends Anuncios {
  int intersticiais = 0;
  int preparos = 0;
  int descartes = 0;
  bool temIntersticial = true;

  /// `52a` — segura o "fechar" do anúncio, para ver o que a tela faz enquanto ele cobre tudo.
  Completer<void>? fechar;

  @override
  Future<void> preparar() async {
    preparos++;
    notifyListeners();
  }

  @override
  Widget? faixa(LugarDaFaixa lugar) => SizedBox(key: Key('faixa-${lugar.name}'), height: 50);

  @override
  Future<void> prepararIntersticial() async {}

  @override
  Future<bool> mostrarIntersticial() async {
    intersticiais++;
    await fechar?.future;
    return temIntersticial;
  }

  @override
  Future<void> descartar() async => descartes++;
}

/// Lembretes de mentira: guardam o que teria sido agendado (`1l`).
class LembretesDeTeste implements Lembretes {
  int preparos = 0;

  /// O que o celular responde ao pedido de permissão — e se deixa o app notificar.
  bool permitidas = true;
  final List<({bool atraso, bool diario, int atrasados, String? nome})> agendados = [];

  @override
  Future<bool> preparar() async {
    preparos++;
    return permitidas;
  }

  @override
  Future<bool> bloqueadas() async => !permitidas;

  @override
  Future<void> sincronizar({
    required bool avisarAtraso,
    required bool todoDia,
    required LembreteDeHoje hoje,
  }) async {
    agendados.add((
      atraso: avisarAtraso,
      diario: todoDia,
      atrasados: hoje.atrasados,
      nome: hoje.primeiroNome,
    ));
  }
}

class AgendaComContato implements Agenda {
  const AgendaComContato(this.nome);

  final String nome;

  @override
  Future<ContatoEscolhido?> escolher() async => ContatoEscolhido(nome: nome);
}

/// Um evento do Play. `pendingCompletePurchase` é o "ainda não confirmado ao Play".
PurchaseDetails compraDoPlay(
  PurchaseStatus status, {
  String produto = 'pro_mensal',
  String token = 'token-do-play',
  bool aConfirmar = true,
  IAPError? erro,
}) =>
    PurchaseDetails(
        productID: produto,
        verificationData: PurchaseVerificationData(
          localVerificationData: 'local',
          serverVerificationData: token,
          source: 'google_play',
        ),
        transactionDate: '1756000000000',
        status: status,
      )
      ..pendingCompletePurchase = aConfirmar
      ..error = erro;

/// A loja de mentira. Os eventos chegam pelo fluxo, como no Play — nunca pela folha que abriu.
class LojaDeTeste implements Loja {
  LojaDeTeste({
    this.oferecida,
    this.tokenDaCompra,
    this.aoAbrir,
    this.restauradas = const [],
    this.falhaAoAbrir,
  });

  final OfertaDoPro? oferecida;

  /// A compra que a folha aprova. Sem ela, a pessoa fecha a folha: o Android responde
  /// "cancelada", sem produto.
  final String? tokenDaCompra;

  /// O que a folha devolve, quando o roteiro é outro (pendente, recusa).
  final List<PurchaseDetails>? aoAbrir;

  /// O Play que recusa abrir a folha (sem conta Google no aparelho, por exemplo).
  final Object? falhaAoAbrir;

  /// O que a conta já tem no Play, devolvido a cada `restaurar` (RN-140).
  List<PurchaseDetails> restauradas;

  final _fluxo = StreamController<List<PurchaseDetails>>.broadcast();
  int compras = 0;

  /// A conta do Me Deve com que a última folha foi aberta (RN-140).
  String? conta;
  int restauracoes = 0;
  final List<String> concluidas = [];

  void emitir(List<PurchaseDetails> eventos) => _fluxo.add(eventos);

  @override
  Future<bool> disponivel() async => oferecida != null;

  @override
  Future<OfertaDoPro?> oferta() async => oferecida;

  @override
  Stream<List<PurchaseDetails>> get eventos => _fluxo.stream;

  @override
  Future<void> abrirCompra(OfertaDoPro oferta, {required String conta}) async {
    compras++;
    this.conta = conta;
    final falha = falhaAoAbrir;
    if (falha != null) throw falha;
    final token = tokenDaCompra;
    emitir(
      aoAbrir ??
          [
            if (token != null)
              compraDoPlay(PurchaseStatus.purchased, produto: oferta.id, token: token)
            else
              compraDoPlay(PurchaseStatus.canceled, produto: '', aConfirmar: false),
          ],
    );
  }

  /// Falha do Billing ao restaurar (aparelho sem conta Google).
  Object? falhaAoRestaurar;

  /// Como o plugin: a restauração reescreve o status de toda compra para `restored`. A
  /// pendente sai como pendente porque o adaptador (`LojaDoPlay`) lê o estado real no Billing.
  @override
  Future<void> restaurar() async {
    restauracoes++;
    final falha = falhaAoRestaurar;
    if (falha != null) throw falha;
    if (restauradas.isEmpty) return;
    emitir([
      for (final compra in restauradas)
        compra
          ..status = compra.status == PurchaseStatus.pending
              ? PurchaseStatus.pending
              : PurchaseStatus.restored,
    ]);
  }

  @override
  Future<void> concluir(PurchaseDetails compra) async {
    concluidas.add(compra.verificationData.serverVerificationData);
  }
}

/// A loja cuja oferta só chega quando o teste mandar — o Play que demora a responder.
class LojaQueDemora extends LojaDeTeste {
  LojaQueDemora(this._resposta);

  final Future<OfertaDoPro?> _resposta;

  @override
  Future<OfertaDoPro?> oferta() => _resposta;
}

class EscutaDeTeste implements Escuta {
  EscutaDeTeste({this.tem = true, this.concede = true, this.texto = 'Carlos pagou cem'});

  bool tem;

  /// Se o pedido de permissão é aceito. `false` reproduz quem recusa (`12c`).
  final bool concede;

  final String texto;
  int preparos = 0;
  int cancelamentos = 0;
  int ajustesAbertos = 0;

  @override
  Future<bool> preparar() async {
    preparos++;
    tem = concede;
    return concede;
  }

  @override
  Future<bool> disponivel() async => tem;

  @override
  Future<void> abrirAjustes() async => ajustesAbertos++;

  @override
  Future<void> ouvir(void Function(String texto, bool definitivo) aoOuvir) async {
    aoOuvir(texto, true);
  }

  @override
  Future<void> parar() async {}

  @override
  Future<void> cancelar() async => cancelamentos++;
}

/// Abre a conversa do Téo pelo texto da barra do Início.
///
/// O microfone da barra é outro caminho: ele abre `3c` já ouvindo (`5a`).
/// `22a` — o caminho para o Téo é o disco no meio da barra de abas.
Future<void> tocarNoTeo(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
  await tester.pumpAndSettle();
}

({Widget arvore, SaidasAnotadas saidas, CofreEmMemoria cofre, EntradaAnotada entrada}) montar(
  ApiDeTeste api, {
  ConviteAberto? convite,
  Loja? loja,
  Escuta? escuta,
  Agenda? agenda,
  Anuncios? anuncios,
  Lembretes? lembretes,
  VoidCallback? aoSair,
}) {
  final saidas = SaidasAnotadas();
  final cofre = CofreEmMemoria();
  // `49a` — o convite que chegou antes do login, já guardado. O referrer já foi lido.
  final entrada = EntradaAnotada();
  if (convite != null) cofre.gravar('convite_aberto', convite.token);
  cofre.gravar('referrer_lido', 'sim');
  cofre.gravar('token_de_acesso', 'a');
  cofre.gravar('token_de_renovacao', 'r');
  // O roteiro que sobra reprova o teste: senão uma asserção sobre uma chamada que a tela nunca
  // faz passaria despercebida.
  addTearDown(api.semRoteiroSobrando);

  return (
    arvore: ProviderScope(
      overrides: [
        cofreProvider.overrideWithValue(cofre),
        clienteHttpProvider.overrideWithValue(api.cliente),
        enderecoProvider.overrideWithValue('http://teste'),
        saidasProvider.overrideWithValue(saidas),
        agendaProvider.overrideWithValue(agenda ?? const AgendaVazia()),
        lojaProvider.overrideWithValue(loja ?? const LojaIndisponivel()),
        // Fronteira de plataforma como as outras: o número da versão é escolhido aqui.
        versaoProvider.overrideWithValue(const VersaoFixa('1.0.0')),
        entradaDeConvitesProvider.overrideWithValue(entrada),
        // Quem carrega o convite é a raiz do app; aqui, a casca nasce com ele já carregando.
        conviteProvider.overrideWith((ref) {
          final guarda = GuardaDoConvite(cofre: cofre, entrada: entrada);
          unawaited(guarda.carregar());
          return guarda;
        }),
        anunciosProvider.overrideWith((ref) => anuncios ?? SemAnuncios()),
        lembretesProvider.overrideWithValue(lembretes ?? const SemLembretes()),
        // O padrão tem microfone: sem ele a barra do Início vira a pílula de `12c` e some o
        // botão de falar, que é por onde quase todo teste entra no Téo. Quem testa `12c` passa
        // a escuta explicitamente.
        escutaProvider.overrideWithValue(escuta ?? EscutaDeTeste()),
      ],
      // O `Consumer` existe para o `themeMode` abaixo: sem ele o arnês pintava sempre claro, e
      // a pele ficava inobservável — apagar a pintura otimista inteira de `_mudarAparencia`
      // deixava a suíte verde. As mesmas três coisas da raiz do app: os dois temas, o modo
      // escolhido, e a sincronia do perfil.
      child: Consumer(
        builder: (context, ref, _) {
          ref.listen(perfilProvider, (_, perfil) {
            if (perfil != null) {
              unawaited(ref.read(temaEscolhidoProvider.notifier).sincronizar(perfil.tema));
            }
          });
          return MaterialApp(
            theme: construirTema(),
            darkTheme: construirTemaEscuro(),
            themeMode: ref.watch(temaEscolhidoProvider),
            navigatorObservers: [EsconderAvisoAoAbrir()],
            // A mesma configuração de idioma da raiz do app: o calendário depende dela.
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: CascaDoApp(aoSairDaConta: aoSair ?? () {}, hoje: DateTime(2026, 8, 27)),
          );
        },
      ),
    ),
    saidas: saidas,
    cofre: cofre,
    entrada: entrada,
  );
}

void usarFrameDoDesign(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

/// O caminho comum: Início carregado, com o Carlos na lista.
/// As saídas do último `montar` do grupo `47c`–`47h`.
late SaidasAnotadas _saidasDoUltimo;

ApiDeTeste apiComInicio() => ApiDeTeste()
  ..responder('GET /devedores', 200, lista)
  ..responder('GET /configuracoes', 200, perfil());

/// O Carlos com um pagamento na dívida, usado pelos testes de `11d`.
Map<String, dynamic> comPagamentoNaDivida() => detalhe(
  dividas: [
    divida(
      pagamentos: [
        {
          'id': 'pag-1',
          'valor_centavos': 15000,
          'valor_formatado': r'R$ 150,00',
          'pago_em': '2026-07-10',
          'saldo_apos_centavos': 45000,
          'saldo_apos_formatado': r'R$ 450,00',
          'desfeito': false,
          'origem': 'manual',
        },
      ],
    ),
  ],
);

/// O aviso inteiro acima de [alvo]: tocar nele não acerta o aviso.
void esperarAvisoAcimaDe(WidgetTester tester, Finder alvo) {
  expect(
    tester.getRect(find.byType(ToastDoTeo)).bottom,
    lessThanOrEqualTo(tester.getRect(alvo).top),
    reason: 'o aviso cobre $alvo',
  );
}

void main() {
  group('navegação do Início', () {
    testWidgets('tocar no card abre o detalhe da pessoa', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text('Registrar pagamento'), findsOneWidget);
      expect(api.chamadas, contains('GET /devedores/dev-1'));
    });

    testWidgets('`47a` — o detalhe lê a linha de acompanhamento da pessoa', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder(
          'GET /devedores/dev-1/acompanhamento',
          200,
          acompanhamento(
            estado: 'ativo',
            nomeDaConta: 'Carlos Henrique Souza',
            desde: '2026-11-09T13:30:00Z',
          ),
        );

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      expect(find.text('Acompanhado por Carlos Henrique Souza'), findsOneWidget);
      await tester.tap(find.text('Acompanhado por Carlos Henrique Souza'));
      await tester.pumpAndSettle();
    });

    group('`47c`–`47h` — convidar, o convite pendente e quem acompanha', () {
      Future<ApiDeTeste> abrir(
        WidgetTester tester,
        Map<String, dynamic> estado, {
        void Function(ApiDeTeste api)? roteiro,
        List<String>? textos,
      }) async {
        usarFrameDoDesign(tester);
        final api = apiComInicio()
          ..responder('GET /devedores/dev-1', 200, detalhe())
          ..responder('GET /devedores/dev-1/acompanhamento', 200, estado);
        roteiro?.call(api);
        final montado = montar(api);
        await tester.pumpWidget(montado.arvore);
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(LinhaDeAcompanhamento));
        await tester.pumpAndSettle();
        textos?.addAll(montado.saidas.textos);
        _saidasDoUltimo = montado.saidas;
        return api;
      }

      Map<String, dynamic> criado({String por = 'email', String? link}) => {
        'link': link,
        'por': por,
        'vale_ate': '2026-11-16T13:00:00Z',
      };

      Map<String, dynamic> pendente(String por) => acompanhamento(
        estado: 'convidado',
        convitePor: por,
        conviteEnviadoEm: '2026-11-09T13:00:00Z',
        conviteValeAte: '2026-11-16T13:00:00Z',
      );

      const recusa = {'mensagem': 'Algo deu errado.'};

      testWidgets('`47c`/`47d` — o e-mail exato, e a resposta única', (tester) async {
        final api = await abrir(
          tester,
          acompanhamento(),
          roteiro: (api) => api.responder('POST /devedores/dev-1/convite', 201, criado()),
        );
        expect(find.text('Convidar Carlos Silva pra acompanhar'), findsOneWidget);

        await tester.tap(find.text('Enviar convite'));
        await tester.pump();
        expect(find.text('Digite um e-mail válido'), findsOneWidget);

        // O "enviar" do teclado faz o mesmo que o botão.
        await tester.enterText(find.byType(TextField), 'carlos.h@gmail.com');
        await tester.testTextInput.receiveAction(TextInputAction.send);
        await tester.pumpAndSettle();
        expect(api.corpos.last, {'email': 'carlos.h@gmail.com'});
        expect(find.text('Convite enviado'), findsOneWidget);
        expect(find.text('Vale até 16/11. Depois disso, expira sozinho.'), findsOneWidget);

        final leituras = api.chamadas.where((c) => c.endsWith('/acompanhamento')).length;
        await tester.tap(find.text('Pronto'));
        await tester.pumpAndSettle();
        expect(api.chamadas.where((c) => c.endsWith('/acompanhamento')).length, leituras + 1);
      });

      testWidgets('`47c` — o link vai pela folha do sistema, sem valor nenhum', (tester) async {
        final api = await abrir(
          tester,
          acompanhamento(),
          roteiro: (api) => api.responder(
            'POST /devedores/dev-1/convite',
            201,
            criado(por: 'link', link: 'https://medeve.atoslogos.com/convite#abc'),
          ),
        );
        await tester.tap(find.text('Compartilhar link'));
        await tester.pumpAndSettle();

        expect(api.corpos.last, {'email': null});
        expect(_saidasDoUltimo.textos.single, contains('convite#abc'));
        expect(_saidasDoUltimo.textos.single, contains('te convidou pra acompanhar'));
        expect(find.text('Convidar Carlos Silva pra acompanhar'), findsNothing);
      });

      testWidgets('`47i` — o limite do dia: a faixa no lugar do campo', (tester) async {
        await abrir(
          tester,
          acompanhamento(),
          roteiro: (api) => api.responder('POST /devedores/dev-1/convite', 422, {
            'mensagem': 'Você chegou ao limite de convites por e-mail de hoje.',
            'regra': 'RN-191',
            'campo': 'email',
          }),
        );
        await tester.enterText(find.byType(TextField), 'carlos.h@gmail.com');
        await tester.tap(find.text('Enviar convite'));
        await tester.pumpAndSettle();

        expect(find.byType(TextField), findsNothing);
        expect(find.textContaining('limite de convites por e-mail de hoje'), findsOneWidget);
      });

      testWidgets('`47c` — a falha no envio ou no link avisa e a folha fica', (tester) async {
        await abrir(
          tester,
          acompanhamento(),
          roteiro: (api) => api
            ..responder('POST /devedores/dev-1/convite', 500, recusa)
            ..responder('POST /devedores/dev-1/convite', 500, recusa),
        );
        await tester.enterText(find.byType(TextField), 'carlos.h@gmail.com');
        await tester.tap(find.text('Enviar convite'));
        await tester.pumpAndSettle();
        expect(find.text('Algo deu errado.'), findsOneWidget);
        await tester.tap(find.text('Compartilhar link'));
        await tester.pumpAndSettle();

        expect(find.text('Algo deu errado.'), findsOneWidget);
        expect(find.text('Convidar Carlos Silva pra acompanhar'), findsOneWidget);
        expect(_saidasDoUltimo.textos, isEmpty);
      });

      testWidgets('`47c` — o "enviar" do teclado com o envio no ar não manda de novo', (
        tester,
      ) async {
        final api = await abrir(
          tester,
          acompanhamento(),
          roteiro: (api) => api.responder('POST /devedores/dev-1/convite', 201, criado()),
        );
        final envio = api.segurar('POST /devedores/dev-1/convite');
        await tester.enterText(find.byType(TextField), 'carlos.h@gmail.com');
        await tester.tap(find.text('Enviar convite'));
        await tester.pump();
        await tester.testTextInput.receiveAction(TextInputAction.send);
        await tester.pump();
        envio.complete();
        await tester.pumpAndSettle();

        expect(api.chamadas.where((c) => c == 'POST /devedores/dev-1/convite'), hasLength(1));
        expect(find.text('Convite enviado'), findsOneWidget);
      });

      for (final (estado, folha) in [
        (acompanhamento(), 'Convidar Carlos Silva pra acompanhar'),
        (pendente('email'), 'Convite pendente'),
      ]) {
        testWidgets('`47c`/`47e` — sem o perfil, relê antes de abrir; sem rede, avisa ($folha)', (
          tester,
        ) async {
          usarFrameDoDesign(tester);
          // A casca lê o perfil uma vez e engole a falha: a folha não pode depender dela.
          final api = ApiDeTeste()
            ..responder('GET /devedores', 200, lista)
            ..responder('GET /configuracoes', 500, recusa)
            ..responder('GET /configuracoes', 500, recusa)
            ..responder('GET /configuracoes', 200, perfil())
            ..responder('GET /devedores/dev-1', 200, detalhe())
            ..responder('GET /devedores/dev-1/acompanhamento', 200, estado);
          await tester.pumpWidget(montar(api).arvore);
          await tester.pumpAndSettle();
          await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
          await tester.pumpAndSettle();

          await tester.tap(find.byType(LinhaDeAcompanhamento));
          await tester.pumpAndSettle();
          expect(find.text('Algo deu errado.'), findsOneWidget);
          expect(find.text(folha), findsNothing);

          await tester.tap(find.byType(LinhaDeAcompanhamento));
          await tester.pumpAndSettle();
          expect(find.text(folha), findsOneWidget);
        });
      }

      testWidgets('`47e` — reenviar o e-mail dá a resposta única de novo', (tester) async {
        final api = await abrir(
          tester,
          pendente('email'),
          roteiro: (api) => api.responder('POST /devedores/dev-1/convite/reenviar', 201, criado()),
        );
        expect(find.text('Convite pendente'), findsOneWidget);
        expect(find.text('Por e-mail'), findsOneWidget);
        await tester.tap(find.text('Reenviar o e-mail'));
        await tester.pumpAndSettle();

        expect(api.chamadas, contains('POST /devedores/dev-1/convite/reenviar'));
        expect(find.text('Convite enviado'), findsOneWidget);
        await tester.tap(find.text('Pronto'));
        await tester.pumpAndSettle();
      });

      testWidgets('`47e` — por link, um link novo pela folha do sistema', (tester) async {
        await abrir(
          tester,
          pendente('link'),
          roteiro: (api) => api.responder(
            'POST /devedores/dev-1/convite/reenviar',
            201,
            criado(por: 'link', link: 'https://medeve.atoslogos.com/convite#novo'),
          ),
        );
        await tester.tap(find.text('Compartilhar um link novo'));
        await tester.pumpAndSettle();

        expect(_saidasDoUltimo.textos.single, contains('convite#novo'));
        expect(find.text('Convite enviado'), findsNothing);
      });

      testWidgets('`47e` — cancelar avisa; convidar de outro jeito abre a folha com a faixa', (
        tester,
      ) async {
        await abrir(
          tester,
          pendente('email'),
          roteiro: (api) => api.responderVazio('DELETE /devedores/dev-1/convite', 204),
        );
        await tester.tap(find.text('Convidar de outro jeito'));
        await tester.pumpAndSettle();
        const faixa =
            'Isso cancela o convite pendente. Ele foi por e-mail e vale a'
            'té 16/11. Mandar um novo, por e-mail ou por link, faz o anterior parar de funcionar.';
        expect(find.text(faixa), findsOneWidget);
        Navigator.of(tester.element(find.text(faixa))).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.byType(LinhaDeAcompanhamento));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancelar convite'));
        await tester.pumpAndSettle();
        expect(find.text('Convite cancelado'), findsOneWidget);
      });

      for (final (rotulo, rota) in [
        ('Reenviar o e-mail', 'POST /devedores/dev-1/convite/reenviar'),
        ('Cancelar convite', 'DELETE /devedores/dev-1/convite'),
      ]) {
        testWidgets('`47e` — a falha em "$rotulo" avisa e a folha fica', (tester) async {
          await abrir(
            tester,
            pendente('email'),
            roteiro: (api) => api.responder(rota, 500, recusa),
          );
          await tester.tap(find.text(rotulo));
          await tester.pumpAndSettle();
          expect(find.text('Algo deu errado.'), findsOneWidget);
          expect(find.text('Convite pendente'), findsOneWidget);
        });
      }

      testWidgets('`47e` — o aviso de falha não cobre "Cancelar convite"', (tester) async {
        final api = await abrir(
          tester,
          pendente('email'),
          roteiro: (api) => api
            ..responder('POST /devedores/dev-1/convite/reenviar', 500, recusa)
            ..responderVazio('DELETE /devedores/dev-1/convite', 204),
        );
        await tester.tap(find.text('Reenviar o e-mail'));
        await tester.pumpAndSettle();
        expect(find.text('Algo deu errado.'), findsOneWidget);
        await tester.tap(find.text('Cancelar convite'));
        await tester.pumpAndSettle();
        expect(api.chamadas, contains('DELETE /devedores/dev-1/convite'));
      });

      testWidgets('`47e` — uma ação por vez: o toque duplo não queima o link novo', (tester) async {
        final api = await abrir(
          tester,
          pendente('link'),
          roteiro: (api) => api.responder(
            'POST /devedores/dev-1/convite/reenviar',
            201,
            criado(por: 'link', link: 'https://medeve.atoslogos.com/convite#novo'),
          ),
        );
        final reenvio = api.segurar('POST /devedores/dev-1/convite/reenviar');
        await tester.tap(find.text('Compartilhar um link novo'));
        await tester.pump();
        await tester.tap(find.text('Compartilhar um link novo'), warnIfMissed: false);
        await tester.tap(find.text('Cancelar convite'));
        await tester.pump();
        reenvio.complete();
        await tester.pumpAndSettle();

        expect(
          api.chamadas.where((c) => c.startsWith('POST /devedores/dev-1/convite')),
          hasLength(1),
        );
        expect(api.chamadas, isNot(contains('DELETE /devedores/dev-1/convite')));
        expect(_saidasDoUltimo.textos.single, contains('convite#novo'));
      });

      Map<String, dynamic> ativo() => acompanhamento(
        estado: 'ativo',
        nomeDaConta: 'Carlos Henrique Souza',
        desde: '2026-11-09T13:30:00Z',
        tambemAcompanha: const ['Carlinhos'],
      );

      testWidgets('`47f`/`47g` — parar de compartilhar, com a confirmação', (tester) async {
        final api = await abrir(
          tester,
          ativo(),
          roteiro: (api) => api.responderVazio('DELETE /devedores/dev-1/acompanhamento', 204),
        );
        expect(find.text('Quem acompanha'), findsOneWidget);
        expect(find.textContaining('"Carlinhos"'), findsOneWidget);
        await tester.tap(find.text('Parar de compartilhar'));
        await tester.pumpAndSettle();
        expect(find.text('Parar de compartilhar com Carlos Henrique Souza?'), findsOneWidget);
        await tester.tap(find.text('Parar de compartilhar'));
        await tester.pumpAndSettle();

        expect(api.chamadas, contains('DELETE /devedores/dev-1/acompanhamento'));
        expect(find.text('Carlos Henrique Souza não acompanha mais'), findsOneWidget);
      });

      testWidgets('`47f`/`47g` — fechar, desistir e a falha não mexem em nada', (tester) async {
        final api = await abrir(
          tester,
          ativo(),
          roteiro: (api) => api.responder('DELETE /devedores/dev-1/acompanhamento', 500, recusa),
        );
        await tester.tap(find.text('Fechar'));
        await tester.pumpAndSettle();

        await tester.tap(find.byType(LinhaDeAcompanhamento));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Parar de compartilhar'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(api.chamadas, isNot(contains('DELETE /devedores/dev-1/acompanhamento')));

        await tester.tap(find.byType(LinhaDeAcompanhamento));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Parar de compartilhar'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Parar de compartilhar'));
        await tester.pumpAndSettle();
        expect(find.text('Algo deu errado.'), findsOneWidget);
      });

      for (final (estado, titulo, subtitulo, folha) in [
        (
          'nenhum',
          'Convidar pra acompanhar',
          'a pessoa vê as dívidas e os pagamentos, sem mexer',
          'Convidar Carlos Silva pra acompanhar',
        ),
        (
          'encerrado',
          'Convidar pra acompanhar',
          'Carlos Henrique Souza não acompanha mais desde 12/11',
          'Convidar Carlos Silva pra acompanhar',
        ),
        ('convidado', 'Ver convite pendente', 'por e-mail · vale até 16/11', 'Convite pendente'),
        (
          'ativo',
          'Quem acompanha · Carlos Henrique Souza',
          'desde 09/11 · só vê, não mexe',
          'Quem acompanha',
        ),
      ]) {
        testWidgets('`47h`/`47l` — o menu ⋯ leva à mesma folha ($estado)', (tester) async {
          usarFrameDoDesign(tester);
          final api = apiComInicio()
            ..responder('GET /devedores/dev-1', 200, detalhe())
            ..responder('GET /devedores/dev-1/acompanhamento', 200, switch (estado) {
              'convidado' => pendente('email'),
              'ativo' => ativo(),
              'encerrado' => acompanhamento(
                encerradoNome: 'Carlos Henrique Souza',
                encerradoEm: '2026-11-12T13:00:00Z',
              ),
              _ => acompanhamento(),
            });
          await tester.pumpWidget(montar(api).arvore);
          await tester.pumpAndSettle();
          await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
          await tester.pumpAndSettle();
          await tester.tap(find.bySemanticsLabel('Mais opções'));
          await tester.pumpAndSettle();
          // A linha `47b` também lembra o fim do vínculo: o que conta aqui é o menu.
          expect(
            find.descendant(of: find.byType(MenuDoDevedor), matching: find.text(subtitulo)),
            findsOneWidget,
          );
          await tester.tap(find.text(titulo).last);
          await tester.pumpAndSettle();
          expect(find.text(folha), findsOneWidget);
        });
      }
    });

    testWidgets('`47a` — sem a linha, o detalhe abre do mesmo jeito', (tester) async {
      // Um servidor ainda sem a rota responde erro só nela: a pessoa continua acessível.
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('GET /devedores/dev-1/acompanhamento'));
      expect(find.text('Registrar pagamento'), findsOneWidget);
      expect(find.byType(LinhaDeAcompanhamento), findsNothing);
    });

    testWidgets('RN-163 — o detalhe carrega em esqueleto, nunca em spinner de tela cheia', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());
      api.segurar('GET /devedores/dev-1');

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // `11a` vale para toda tela que lê da nuvem: o esqueleto diz o que está vindo, o spinner
      // de tela cheia esconde tudo e não diz nada.
      expect(find.byType(EsqueletoDeCard), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      api.soltar('GET /devedores/dev-1');
      await tester.pumpAndSettle();
      expect(find.text('Registrar pagamento'), findsOneWidget);
      expect(find.byType(EsqueletoDeCard), findsNothing);
    });

    testWidgets('o FAB abre "Nova dívida" e volta para o detalhe do que foi criado', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('POST /dividas', 201, detalhe())
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Nova dívida'));
      await tester.pumpAndSettle();
      expect(find.text('Nova dívida'), findsWidgets);

      // Nome que ainda não está na lista: é o caminho de `1g`, com o botão "Salvar".
      await tester.enterText(find.byType(TextField).first, 'Bianca Ramos');
      await tester.enterText(find.byType(TextField).at(1), '60000');
      await tester.pump();
      await tester.tap(find.text('Salvar dívida'));
      await tester.pumpAndSettle();

      expect(api.corpos.first['nome'], 'Bianca Ramos');
      expect(api.corpos.first['valor_centavos'], 60000);
      expect(find.text('Registrar pagamento'), findsOneWidget);
    });

    testWidgets('o prazo escolhido no calendário é o que chega ao servidor', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('POST /dividas', 201, detalhe())
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Nova dívida'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Bianca Ramos');
      await tester.enterText(find.byType(TextField).at(1), '60000');
      await tester.tap(find.bySemanticsLabel(RegExp('^Vai pagar até')).last);
      await tester.pumpAndSettle();
      expect(find.byType(CalendarDatePicker), findsOneWidget);

      // Sem prazo anterior, o calendário abre no mês do relógio do aparelho, não no `hoje` da
      // casca: o teste usa a data que o campo passa a mostrar, seja qual for o mês.
      await tester.tap(find.text('28'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final mostrada = tester
          .widget<Text>(find.textContaining(RegExp(r'^28/\d\d/\d{4}$')))
          .data!
          .split('/');
      await tester.tap(find.text('Salvar dívida'));
      await tester.pumpAndSettle();

      // Uma dívida com prazo enviada com `vence_em` do empréstimo nasce vencida.
      expect(api.corpos.first['emprestado_em'], '2026-08-27');
      expect(api.corpos.first['vence_em'], '${mostrada[2]}-${mostrada[1]}-28');
    });

    testWidgets('7a — o aviso diz em que pé está a dívida de quem foi reconhecido', (tester) async {
      usarFrameDoDesign(tester);
      final emDia = Map<String, dynamic>.from(lista);
      // `5a` só traz quem ainda deve (RN-070): um "quitada" com R$ 450 de saldo seria um corpo
      // que a API nunca devolve.
      emDia['devedores'] = [
        {
          ...carlosNaLista,
          'status': 'em_dia',
          'dias_de_atraso': 0,
          'dias_para_vencer': 5,
          'descricao': null,
        },
        {...outroNaLista('dev-2', 'Rafael Costa'), 'descricao': 'Show'},
      ];
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, emDia)
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, emDia);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Nova dívida'));
      await tester.pumpAndSettle();

      // Sem observação, o aviso fica só com o estado.
      await tester.enterText(find.byType(TextField).first, 'Carlos Silva');
      await tester.pumpAndSettle();
      expect(
        find.text(r'Carlos já te deve R$ 450 (em dia). A nova entra na mesma lista.'),
        findsOneWidget,
      );
    });

    testWidgets('7a — quem não tem data combinada aparece "sem prazo", e não "em dia"', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final semData = Map<String, dynamic>.from(lista)
        ..['devedores'] = [
          {
            ...carlosNaLista,
            'status': 'em_dia',
            'dias_de_atraso': 0,
            'dias_para_vencer': null,
            'descricao': 'Show',
          },
        ];
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, semData)
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, semData);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Nova dívida'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Carlos Silva');
      await tester.pumpAndSettle();

      expect(
        find.text(r'Carlos já te deve R$ 450 (show, sem prazo). A nova entra na mesma lista.'),
        findsOneWidget,
      );
    });

    testWidgets('7a — reconhecer o nome não trava a digitação', (tester) async {
      // O campo virava um cartão no instante do casamento: o teclado fechava em "Carlos Silva"
      // e não havia como chegar a "Carlos Silva Junior", que é outra pessoa.
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores', 200, lista);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Nova dívida'));
      await tester.pumpAndSettle();

      final campo = find.byType(TextField).first;
      await tester.enterText(campo, 'Carlos Silva');
      await tester.pumpAndSettle();
      expect(find.textContaining('já te deve'), findsOneWidget);
      final digitando = tester.state<EditableTextState>(find.byType(EditableText).first);
      expect(digitando.widget.focusNode.hasFocus, isTrue);

      await tester.enterText(campo, 'Carlos Silva Junior');
      await tester.pumpAndSettle();

      // O mesmo campo, ainda com o teclado: o nome segue, e o aviso sai porque não casa mais.
      expect(tester.state<EditableTextState>(find.byType(EditableText).first), same(digitando));
      expect(digitando.widget.focusNode.hasFocus, isTrue);
      expect(find.text('Carlos Silva Junior'), findsOneWidget);
      expect(find.textContaining('já te deve'), findsNothing);
      expect(find.text('Salvar dívida'), findsOneWidget);
    });

    testWidgets('7a — sem a lista, a tela segue sendo `1g`', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores', 503, {'mensagem': 'fora do ar'});

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Nova dívida'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Carlos Silva');
      await tester.pumpAndSettle();

      // O aviso de `7a` é um extra: sem a lista, ninguém é reconhecido e o botão segue "Salvar".
      expect(find.textContaining('já te deve'), findsNothing);
      expect(find.text('Salvar dívida'), findsOneWidget);
    });

    testWidgets('7a — digitar o nome de quem já deve mostra o aviso e troca o botão', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('POST /dividas', 201, detalhe())
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Nova dívida'));
      await tester.pumpAndSettle();

      // Antes de digitar, a tela é `1g`.
      expect(find.text('Salvar dívida'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'carlos silva');
      await tester.pumpAndSettle();

      // Sem diferenciar maiúsculas, como o servidor faz (RN-011).
      expect(
        find.text(
          r'Carlos já te deve R$ 450 (conserto do carro, atrasada). '
          'A nova entra na mesma lista.',
        ),
        findsOneWidget,
      );
      expect(find.text('Adicionar às dívidas de Carlos'), findsOneWidget);
      expect(find.text('Salvar dívida'), findsNothing);

      // O nome continua sendo campo (`7a` só o veste), então o valor é o segundo.
      await tester.enterText(find.byType(TextField).at(1), '3000');
      await tester.pump();
      await tester.tap(find.text('Adicionar às dívidas de Carlos'));
      await tester.pumpAndSettle();

      // Vai o nome como está guardado, não como foi digitado: é a mesma pessoa (RN-011).
      expect(api.corpos.first['nome'], 'Carlos Silva');
      expect(find.text('Registrar pagamento'), findsOneWidget);
    });

    testWidgets('`27a` — o chip filtra a lista no servidor, e desligar volta', (tester) async {
      // Filtrar no aparelho só alcançaria as trinta pessoas já baixadas — com 36 na conta, o
      // recorte mentiria a partir da 31ª.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores?filtro=atrasados', 200, lista)
        ..responder('GET /devedores?filtro=em_dia', 200, lista)
        ..responder('GET /devedores', 200, lista);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Atrasados · 1'));
      await tester.pumpAndSettle();
      expect(api.urls.last.query, contains('filtro=atrasados'));

      // O outro chip troca o recorte em vez de somar: são dois recortes, não dois filtros.
      // A fileira de chips rola para o lado quando não cabe — na fonte larga do teste, e na
      // fonte grande do aparelho.
      await tester.ensureVisible(find.text('Em dia · 2'));
      await tester.tap(find.text('Em dia · 2'));
      await tester.pumpAndSettle();
      expect(api.urls.last.query, contains('filtro=em_dia'));

      // Tocar no chip ligado desliga: sem isso a pessoa ficaria presa no recorte.
      await tester.ensureVisible(find.text('Em dia · 2'));
      await tester.tap(find.text('Em dia · 2'));
      await tester.pumpAndSettle();
      expect(api.urls.last.query, isEmpty);
    });

    testWidgets('`27a` — a busca leva o nome ao servidor e diz o que está filtrando', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores?busca=joelma', 200, lista);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Buscar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'joelma');
      // Pelo teclado, que é o gesto que a pessoa faz sem pensar.
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(api.urls.last.query, contains('busca=joelma'));
      // A lista diz o recorte: sem isso, uma lista curta se lê como "acabou".
      expect(find.text('Mostrando "joelma"'), findsOneWidget);
    });

    testWidgets('`27a` — busca sem resultado não se passa por conta vazia', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores?busca=ninguem', 200, paginaCom(const []));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Buscar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'ninguem');
      await tester.tap(find.text('Buscar').last);
      await tester.pumpAndSettle();

      // "Ninguém aqui" sozinho se leria como "você não tem ninguém".
      expect(find.text('Ninguém com "ninguem"'), findsOneWidget);
      expect(find.text('Mostrar todo mundo'), findsOneWidget);

      await tester.tap(find.text('Mostrar todo mundo'));
      await tester.pumpAndSettle();
      expect(api.urls.last.query, isEmpty);
    });

    testWidgets('`27a` — desistir da busca deixa a lista como estava', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio();

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      final antes = api.urls.length;

      await tester.tap(find.bySemanticsLabel('Buscar'));
      await tester.pumpAndSettle();
      // Fechada pelo véu, sem procurar nada: a lista não recarrega.
      await tester.tapAt(const Offset(206, 40));
      await tester.pumpAndSettle();

      expect(api.urls.length, antes);
      expect(find.text('Carlos Silva'), findsOneWidget);
    });

    testWidgets('`27a` — "Mostrar todo mundo" desfaz a busca de dentro da folha', (tester) async {
      // Quem buscou "jo" e não achou ninguém precisa de volta sem ter de apagar o campo.
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores?busca=jo', 200, paginaCom(const []));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Buscar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'jo');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('Ninguém com "jo"'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Buscar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mostrar todo mundo').last);
      await tester.pumpAndSettle();

      expect(api.urls.last.query, isEmpty);
      expect(find.text('Carlos Silva'), findsOneWidget);
    });

    testWidgets('"Quitados" abre a lista de quem já acertou', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/quitados', 200, quitadosCom([carlosNaLista]));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Quitados, 1'));
      await tester.pumpAndSettle();

      expect(find.text('Quitados'), findsOneWidget);
      expect(find.text('Carlos Silva'), findsOneWidget);
    });

    Map<String, dynamic> quitadosComCartao(Duration falta) =>
        quitadosCom([carlosNaLista])
          ..['quitacoes_recentes'] = <Map<String, dynamic>>[
            {
              'journal_id': 'j-q',
              'expira_em': DateTime.now().add(falta).toUtc().toIso8601String(),
              'devedor_id': 'dev-1',
              'nome': 'Carlos Silva',
              'quantidade': 1,
              'divida': {
                'descricao': 'Conserto do carro',
                'valor_formatado': r'R$ 600,00',
                'emprestado_em': '2026-06-02',
              },
            },
          ];

    Future<void> abrirQuitados(WidgetTester tester, ApiDeTeste api) async {
      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Quitados, 1'));
      await tester.pumpAndSettle();
    }

    int desfazeres(ApiDeTeste api) =>
        api.chamadas.where((c) => c == 'POST /journal/j-q/desfazer').length;

    testWidgets('`52k` — "Desfazer quitação" em Quitados devolve a pessoa à lista', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/quitados', 200, quitadosComCartao(const Duration(minutes: 4)))
        ..responderVazio('POST /journal/j-q/desfazer', 204)
        ..responder('GET /devedores/quitados', 200, quitadosCom([]));

      await abrirQuitados(tester, api);
      expect(find.byType(FaixaDoDesfazer), findsOneWidget);
      await tocarPelaSemantica(tester, 'Desfazer quitação de Carlos Silva');
      await tester.pumpAndSettle();

      expect(desfazeres(api), 1);
      expect(find.text('Desfeito'), findsOneWidget);
      expect(find.byType(FaixaDoDesfazer), findsNothing);
      // Relida pelo sinal, uma vez só.
      expect(api.chamadas.where((c) => c == 'GET /devedores/quitados'), hasLength(2));
    });

    testWidgets('`52k` — um desfazer feito no detalhe faz Quitados reler', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/quitados', 200, quitadosComCartao(const Duration(minutes: 4)))
        ..responder(
          'GET /devedores/dev-1',
          200,
          detalhe(saldo: 0)
            ..['quitacao_recente'] = {
              'journal_id': 'j-q',
              'expira_em': DateTime.now().add(const Duration(minutes: 4)).toUtc().toIso8601String(),
              'valor_formatado': r'R$ 450,00',
              'dividas': ['div-1'],
              'abertas_depois': 0,
            },
        )
        ..responderVazio('POST /journal/j-q/desfazer', 204)
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('GET /devedores/quitados', 200, quitadosCom([]));

      await abrirQuitados(tester, api);
      await tester.tap(find.text('Carlos Silva'));
      await tester.pumpAndSettle();
      await tocarPelaSemantica(tester, 'Desfazer quitação');
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();

      expect(api.chamadas.where((c) => c == 'GET /devedores/quitados').length, greaterThan(1));
      expect(find.byType(FaixaDoDesfazer), findsNothing);
      expect(find.text('Carlos Silva'), findsNothing);
    });

    testWidgets('`52k` — o cartão some quando a janela fecha', (tester) async {
      usarFrameDoDesign(tester);
      final bia = {...carlosNaLista, 'id': 'dev-2', 'nome': 'Bia'};
      final lista = quitadosComCartao(const Duration(minutes: 1))
        ..['devedores'] = [carlosNaLista, bia];
      final cartoes = lista['quitacoes_recentes'] as List<Map<String, dynamic>>;
      // Uma segunda, de outra pessoa, que ainda tem tempo: fica.
      cartoes.add({
        ...cartoes.first,
        'journal_id': 'j-bia',
        'devedor_id': 'dev-2',
        'expira_em': DateTime.now().add(const Duration(minutes: 4)).toUtc().toIso8601String(),
      });
      final api = apiComInicio()..responder('GET /devedores/quitados', 200, lista);

      await abrirQuitados(tester, api);
      expect(find.byType(FaixaDoDesfazer), findsNWidgets(2));
      await tester.pump(const Duration(seconds: 61));
      await tester.pumpAndSettle();
      expect(find.byType(FaixaDoDesfazer), findsOneWidget);
      expect(find.bySemanticsLabel('Desfazer quitação de Bia'), findsOneWidget);
    });

    testWidgets('`52k` — a falha avisa, e a lista é relida', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/quitados', 200, quitadosComCartao(const Duration(minutes: 4)))
        ..responder('POST /journal/j-q/desfazer', 410, {
          'mensagem': 'O prazo para desfazer já passou.',
          'regra': 'RN-121',
        })
        ..responder('GET /devedores/quitados', 200, quitadosCom([carlosNaLista]));

      await abrirQuitados(tester, api);
      await tocarPelaSemantica(tester, 'Desfazer quitação de Carlos Silva');
      await tester.pumpAndSettle();

      expect(find.text('O prazo para desfazer já passou.'), findsOneWidget);
      expect(find.byType(FaixaDoDesfazer), findsNothing);
      expect(api.chamadas.where((c) => c == 'GET /devedores/quitados'), hasLength(2));
    });

    testWidgets('`52k` — dois toques mandam um desfazer só; a leitura velha sai no toque', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/quitados', 200, quitadosComCartao(const Duration(minutes: 4)))
        ..responderVazio('POST /journal/j-q/desfazer', 204);

      await abrirQuitados(tester, api);
      final desfazer = api.segurar('POST /journal/j-q/desfazer');
      await tocarPelaSemantica(tester, 'Desfazer quitação de Carlos Silva');
      await tocarPelaSemantica(tester, 'Desfazer quitação de Carlos Silva');
      desfazer.complete();
      await tester.pumpAndSettle();
      expect(desfazeres(api), 1);

      // A releitura ainda traz o cartão (o servidor um instante atrás): o toque só o tira.
      expect(find.byType(FaixaDoDesfazer), findsOneWidget);
      await tocarPelaSemantica(tester, 'Desfazer quitação de Carlos Silva');
      await tester.pumpAndSettle();
      expect(desfazeres(api), 1);
      expect(find.byType(FaixaDoDesfazer), findsNothing);
    });

    testWidgets('as abas trocam entre Início, Resumo e Ajustes', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /resumo/extrato', 200, extrato);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Resumo'));
      await tester.pumpAndSettle();
      expect(find.text('Recebi em outubro'), findsOneWidget);

      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      expect(find.text('Lembretes de cobrança'), findsOneWidget);

      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();
      expect(find.text('Carlos Silva'), findsOneWidget);
    });

    testWidgets('`45a` — a linha vermelha abre o Início nos atrasados', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /resumo/extrato', 200, extrato)
        ..responder('GET /devedores?filtro=atrasados', 200, lista);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resumo'));
      await tester.pumpAndSettle();

      await tester.tap(find.text(r'R$ 985.931,25 atrasados com 3 pessoas'));
      await tester.pumpAndSettle();

      // O sino lê `GET /notificacoes` junto: o que importa é a última leitura da lista.
      expect(
        api.chamadas.lastWhere((c) => c.startsWith('GET /devedores')),
        'GET /devedores?filtro=atrasados',
      );
      expect(find.text('Recebi em outubro'), findsNothing);

      // O filtro não fica salvo (`39c`): de volta ao Início por outra aba, a lista é "Todos".
      await tester.tap(find.text('Resumo').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();
      // O sino lê `GET /notificacoes` junto: o que importa é a última leitura da lista.
      expect(api.chamadas.lastWhere((c) => c.startsWith('GET /devedores')), 'GET /devedores');
    });
  });

  group('`49a`/`49d` — o convite aberto por link, com a pessoa dentro', () {
    const token = 'e.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
    const convite = ConviteAberto(token);

    Map<String, dynamic> previa({int quantas = 2, bool jaAcompanha = false}) => {
      'quem_convidou': 'Marina Alves',
      'quantidade_de_dividas': quantas,
      'ja_acompanha': jaAcompanha,
      'vale_ate': '2026-09-03T13:00:00Z',
    };
    const indisponivel = {
      'mensagem': 'Este convite não está mais disponível',
      'campo': 'convite',
      'regra': 'RN-191',
    };
    const recusa = {'mensagem': 'Algo deu errado.'};

    Future<({ApiDeTeste api, CofreEmMemoria cofre, EntradaAnotada entrada})> abrir(
      WidgetTester tester,
      void Function(ApiDeTeste api) roteiro, {
      ConviteAberto? guardado = convite,
      VoidCallback? aoSair,
    }) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio();
      roteiro(api);
      final montado = montar(api, convite: guardado, aoSair: aoSair);
      _saidasDoUltimo = montado.saidas;
      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      return (api: api, cofre: montado.cofre, entrada: montado.entrada);
    }

    testWidgets('`49a` — de quem é e quantas, e aceitar leva ao detalhe em "Eu devo"', (
      tester,
    ) async {
      final aberto = await abrir(
        tester,
        (api) => api
          ..responder('POST /convites/previa', 200, previa())
          ..responder('POST /convites/aceitar', 200, {
            'quem_emprestou_id': 'u-1',
            'nome': 'Marina Alves',
          })
          ..responder(
            'GET /acompanhando',
            200,
            acompanhamentos(
              quem: [
                quemEmprestou(dividas: [dividaAcompanhada()]),
              ],
            ),
          ),
      );
      expect(find.text('Marina Alves te convidou pra acompanhar o que você deve'), findsOneWidget);
      expect(find.text('2 dívidas anotadas'), findsOneWidget);
      expect(find.text('Convite válido até 03/09.'), findsOneWidget);
      expect(find.textContaining('que Marina anotar'), findsOneWidget);
      // A contrapartida: o nome da conta de quem aceita.
      expect(find.textContaining('com o nome da sua conta: Marina Souza.'), findsOneWidget);
      // O token vai como veio, com a marca do e-mail: a API tira.
      expect(aberto.api.corpos.first, {'token': token, 'convite_id': null});

      await tester.tap(find.text('Aceitar e ver as dívidas'));
      await tester.pumpAndSettle();
      expect(find.text('Agora você acompanha Marina Alves'), findsOneWidget);
      // `50b` — direto no detalhe de quem emprestou, e o Início passa a abrir em "Eu devo".
      expect(find.text('Só acompanho · quem anota é Marina'), findsOneWidget);
      expect(await aberto.cofre.ler('convite_aberto'), isNull);
      expect(await aberto.cofre.ler('metade_do_inicio'), 'eu_devo');
    });

    testWidgets('`49a` — uma dívida, e quem já acompanha ganha o "Mais"', (tester) async {
      await abrir(
        tester,
        (api) => api.responder('POST /convites/previa', 200, previa(quantas: 1, jaAcompanha: true)),
      );
      expect(find.text('Mais 1 dívida anotada'), findsOneWidget);
    });

    testWidgets('`49a` — recusar volta ao Início com "Convite recusado"', (tester) async {
      final aberto = await abrir(
        tester,
        (api) => api
          ..responder('POST /convites/previa', 200, previa())
          ..responderVazio('POST /convites/recusar', 204),
      );
      await tester.tap(find.text('Recusar'));
      await tester.pumpAndSettle();
      expect(find.text('Convite recusado'), findsOneWidget);
      expect(await aberto.cofre.ler('convite_aberto'), isNull);
    });

    testWidgets('`49a` — o ✕ deixa para depois e tira o convite do cofre', (tester) async {
      final aberto = await abrir(
        tester,
        (api) => api.responder('POST /convites/previa', 200, previa()),
      );
      await tester.tap(find.bySemanticsLabel('Fechar'));
      await tester.pumpAndSettle();
      expect(find.text('Quem me deve'), findsOneWidget);
      expect(await aberto.cofre.ler('convite_aberto'), isNull);
    });

    testWidgets('`49a` — o voltar do sistema também tira o convite do cofre', (tester) async {
      // Guardado, ele reabria a cada login, também para outra conta no mesmo aparelho.
      final aberto = await abrir(
        tester,
        (api) => api.responder('POST /convites/previa', 200, previa()),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Quem me deve'), findsOneWidget);
      expect(await aberto.cofre.ler('convite_aberto'), isNull);
    });

    for (final (rotulo, rota) in [
      ('Aceitar e ver as dívidas', 'POST /convites/aceitar'),
      ('Recusar', 'POST /convites/recusar'),
    ]) {
      testWidgets('`49a` — a falha em "$rotulo" avisa e a tela fica', (tester) async {
        final aberto = await abrir(
          tester,
          (api) => api
            ..responder('POST /convites/previa', 200, previa())
            ..responder(rota, 500, recusa),
        );
        await tester.tap(find.text(rotulo));
        await tester.pumpAndSettle();
        expect(find.text('Algo deu errado.'), findsOneWidget);
        expect(find.text('Aceitar e ver as dívidas'), findsOneWidget);
        expect(await aberto.cofre.ler('convite_aberto'), token);
      });

      testWidgets('`49d` — o convite que deixou de servir em "$rotulo"', (tester) async {
        await abrir(
          tester,
          (api) => api
            ..responder('POST /convites/previa', 200, previa())
            ..responder(rota, 422, indisponivel),
        );
        await tester.tap(find.text(rotulo));
        await tester.pumpAndSettle();
        expect(find.text('Este convite não está mais disponível'), findsOneWidget);
      });
    }

    testWidgets('`49d` — uma resposta só, e "Ir pro Início"', (tester) async {
      final aberto = await abrir(
        tester,
        (api) => api.responder('POST /convites/previa', 422, indisponivel),
      );
      expect(find.text('Este convite não está mais disponível'), findsOneWidget);
      expect(find.text('Conectado como Marina Souza'), findsOneWidget);
      await tester.tap(find.text('Ir pro Início'));
      await tester.pumpAndSettle();
      expect(find.text('Quem me deve'), findsOneWidget);
      expect(await aberto.cofre.ler('convite_aberto'), isNull);
    });

    testWidgets('`49d` — sem o perfil, a linha "Conectado como" some e o botão fica', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 500, recusa)
        ..responder('POST /convites/previa', 422, indisponivel);
      await tester.pumpWidget(montar(api, convite: convite).arvore);
      await tester.pumpAndSettle();
      expect(find.text('Este convite não está mais disponível'), findsOneWidget);
      expect(find.textContaining('Conectado como'), findsNothing);
      expect(find.text('Trocar de conta'), findsOneWidget);
    });

    testWidgets('`49d` — o voltar do sistema também tira o convite do cofre', (tester) async {
      final aberto = await abrir(
        tester,
        (api) => api.responder('POST /convites/previa', 422, indisponivel),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Quem me deve'), findsOneWidget);
      expect(await aberto.cofre.ler('convite_aberto'), isNull);
    });

    testWidgets('`49d` — "Trocar de conta" sai e deixa o convite guardado', (tester) async {
      var saiu = false;
      final aberto = await abrir(
        tester,
        (api) => api
          ..responder('POST /convites/previa', 200, previa())
          ..responder('POST /convites/aceitar', 422, indisponivel)
          ..responderVazio('POST /auth/sair', 204),
        aoSair: () => saiu = true,
      );
      // Mandado para outro e-mail: a conta certa ainda pode aceitar, então ele fica no cofre.
      await tester.tap(find.text('Aceitar e ver as dívidas'));
      await tester.pumpAndSettle();
      expect(await aberto.cofre.ler('convite_aberto'), token);
      await tester.tap(find.text('Trocar de conta'));
      await tester.pumpAndSettle();
      expect(aberto.api.chamadas, contains('POST /auth/sair'));
      expect(saiu, isTrue);
      expect(await aberto.cofre.ler('convite_aberto'), token);
    });

    testWidgets('`49a` — sem rede, a tela de erro; tentar de novo abre o convite', (tester) async {
      final aberto = await abrir(
        tester,
        (api) => api
          ..responder('POST /convites/previa', 500, recusa)
          ..responder('POST /convites/previa', 500, recusa)
          ..responder('POST /convites/previa', 200, previa()),
      );
      expect(find.text('Tentar de novo'), findsOneWidget);
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      // RN-162 — da segunda falha seguida em diante, o suporte.
      await tester.tap(find.text('Falar com o suporte'));
      await tester.pumpAndSettle();
      expect(_saidasDoUltimo.enderecos, isNotEmpty);
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.text('Aceitar e ver as dívidas'), findsOneWidget);
      expect(aberto.api.chamadas.where((c) => c == 'POST /convites/previa'), hasLength(3));
    });

    for (final (primeiro, segundo, rota) in [
      ('Aceitar e ver as dívidas', 'Recusar', 'POST /convites/aceitar'),
      ('Recusar', 'Aceitar e ver as dívidas', 'POST /convites/recusar'),
    ]) {
      testWidgets('`49a` — com "$primeiro" no ar, "$segundo" não sai', (tester) async {
        final aberto = await abrir(
          tester,
          // Só a rota do primeiro: se o segundo sair, ele aparece nas chamadas e reprova.
          (api) => rota == 'POST /convites/aceitar'
              ? (api
                  ..responder('POST /convites/previa', 200, previa())
                  ..responder(rota, 200, {'quem_emprestou_id': 'u', 'nome': 'M'}))
              : (api
                  ..responder('POST /convites/previa', 200, previa())
                  ..responderVazio(rota, 204)),
        );
        final noAr = aberto.api.segurar(rota);
        await tester.tap(find.text(primeiro));
        await tester.pump();
        await tester.tap(find.text(segundo), warnIfMissed: false);
        await tester.pump();
        noAr.complete();
        await tester.pumpAndSettle();
        final decisoes = aberto.api.chamadas.where(
          (c) => c == 'POST /convites/aceitar' || c == 'POST /convites/recusar',
        );
        expect(decisoes, [rota]);
      });
    }

    testWidgets('`49a` — o link que chega com o app aberto abre o convite, um por vez', (
      tester,
    ) async {
      final aberto = await abrir(
        tester,
        (api) => api.responder('POST /convites/previa', 200, previa()),
        guardado: null,
      );
      expect(find.text('Quem me deve'), findsOneWidget);
      aberto.entrada.abrir('https://medeve.atoslogos.com/convite#$token');
      await tester.pumpAndSettle();
      expect(find.text('Aceitar e ver as dívidas'), findsOneWidget);
      // Um segundo link com a tela aberta espera esta decisão.
      aberto.entrada.abrir('https://medeve.atoslogos.com/convite#BBBBBBBBBBBBBBBBBBBBBBBBBBBB');
      await tester.pumpAndSettle();
      expect(find.text('Aceitar e ver as dívidas'), findsOneWidget);
      expect(aberto.api.chamadas.where((c) => c == 'POST /convites/previa'), hasLength(1));
    });
  });

  group('`48a`–`48e` — o sino, as notificações e a prova do e-mail', () {
    const recusa = {'mensagem': 'Algo deu errado.'};
    Map<String, dynamic> convite(String id, String quem, String estado, {String? resolvido}) => {
      'id': id,
      'quem_convidou': quem,
      'criado_em': '2026-08-27T13:00:00Z',
      'vale_ate': '2026-09-03T13:00:00Z',
      'estado': estado,
      'resolvido_em': resolvido,
    };
    Map<String, dynamic> lidas({bool confirmado = true, int novas = 0, List<Object>? convites}) => {
      'email_confirmado': confirmado,
      'novas': novas,
      'convites': convites ?? <Object>[],
    };
    final todos = [
      convite('c-1', 'Marina Alves', 'pendente'),
      convite('c-2', 'Bianca Andrade', 'aceito', resolvido: '2026-08-02T13:00:00Z'),
      convite('c-3', 'Tio Zé', 'expirou'),
      convite('c-4', 'Léo', 'recusado', resolvido: '2026-08-10T13:00:00Z'),
      convite('c-5', 'Duda', 'indisponivel', resolvido: '2026-08-11T13:00:00Z'),
      {...convite('c-6', 'Rafa', 'pendente'), 'criado_em': '2026-08-20T13:00:00Z'},
    ];

    Future<({ApiDeTeste api, CofreEmMemoria cofre})> abrirSino(
      WidgetTester tester,
      void Function(ApiDeTeste api) roteiro, {
      int novas = 1,
    }) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /notificacoes', 200, lidas(novas: novas));
      roteiro(api);
      final montado = montar(api);
      _saidasDoUltimo = montado.saidas;
      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Notificações')));
      await tester.pumpAndSettle();
      return (api: api, cofre: montado.cofre);
    }

    testWidgets('`48a` — o ponto âmbar só com convite novo', (tester) async {
      usarFrameDoDesign(tester);
      final comNovo = apiComInicio()..responder('GET /notificacoes', 200, lidas(novas: 1));
      await tester.pumpWidget(montar(comNovo).arvore);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Notificações, com convite novo'), findsOneWidget);
    });

    testWidgets('`48a` — o sino também na conta nova, de quem só deve', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, {
          'devedores': <Object>[],
          'proximo_cursor': null,
          'total_aberto_centavos': 0,
          'total_aberto_formatado': r'R$ 0,00',
          'total_recebido_centavos': 0,
          'total_recebido_formatado': r'R$ 0,00',
          'percentual_recebido': 0,
          'quantidade_quitados': 0,
        })
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /notificacoes', 200, lidas(novas: 1));
      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      expect(find.text('Ninguém te deve nada — ainda.'), findsOneWidget);
      expect(find.bySemanticsLabel('Notificações, com convite novo'), findsOneWidget);
    });

    testWidgets('`48b` — novos em cima, o histórico em "Antes", e o ponto marcado como visto', (
      tester,
    ) async {
      final aberto = await abrirSino(
        tester,
        (api) => api
          ..responder('GET /notificacoes', 200, lidas(novas: 1, convites: todos))
          ..responderVazio('POST /notificacoes/vistas', 204),
      );
      expect(find.text('NOVOS'), findsOneWidget);
      expect(find.text('Hoje · vale até 03/09'), findsOneWidget);
      expect(find.text('20/08 · vale até 03/09'), findsOneWidget);
      expect(find.text('ANTES'), findsOneWidget);
      expect(find.text('Você aceitou · 02/08'), findsOneWidget);
      expect(find.text('Expirou · 03/09'), findsOneWidget);
      expect(find.text('Você recusou · 10/08'), findsOneWidget);
      expect(find.text('Não está mais disponível · 11/08'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Por enquanto, só convites aparecem aqui.'), 200);
      expect(find.text('Por enquanto, só convites aparecem aqui.'), findsOneWidget);
      // Sem valor nem quantidade: só quem convidou.
      expect(find.textContaining('R\$'), findsNothing);
      expect(aberto.api.chamadas, contains('POST /notificacoes/vistas'));
    });

    testWidgets('`48b` — "Ver convite" abre a `49a` pelo id; recusar volta sem aviso e relê', (
      tester,
    ) async {
      final aberto = await abrirSino(
        tester,
        (api) => api
          ..responder('GET /notificacoes', 200, lidas(novas: 1, convites: [todos.first]))
          ..responder('POST /notificacoes/vistas', 500, recusa)
          ..responder('POST /convites/previa', 200, {
            'quem_convidou': 'Marina Alves',
            'quantidade_de_dividas': 2,
            'ja_acompanha': false,
            'vale_ate': '2026-09-03T13:00:00Z',
          })
          ..responderVazio('POST /convites/recusar', 204),
      );
      // Um convite de link guardado: abrir pela notificação não mexe nele.
      await aberto.cofre.gravar('convite_aberto', 'AAAAAAAAAAAAAAAAAAAAAAAA');
      final leituras = aberto.api.chamadas.where((c) => c == 'GET /notificacoes').length;
      await tester.tap(find.text('Ver convite'));
      await tester.pumpAndSettle();
      expect(aberto.api.corpos.last, {'token': null, 'convite_id': 'c-1'});
      await tester.tap(find.text('Recusar'));
      await tester.pumpAndSettle();
      expect(find.text('Convite recusado'), findsNothing);
      expect(find.text('NOVOS'), findsOneWidget);
      expect(aberto.api.chamadas.where((c) => c == 'GET /notificacoes').length, leituras + 1);
      expect(await aberto.cofre.ler('convite_aberto'), 'AAAAAAAAAAAAAAAAAAAAAAAA');
    });

    testWidgets('`48b` → `49d` — "Trocar de conta" também sai daqui', (tester) async {
      usarFrameDoDesign(tester);
      var saiu = false;
      final api = apiComInicio()
        ..responder('GET /notificacoes', 200, lidas(novas: 1, convites: [todos.first]))
        ..responderVazio('POST /notificacoes/vistas', 204)
        ..responder('POST /convites/previa', 422, {
          'mensagem': 'Este convite não está mais disponível',
          'campo': 'convite',
          'regra': 'RN-191',
        })
        ..responderVazio('POST /auth/sair', 204);
      await tester.pumpWidget(montar(api, aoSair: () => saiu = true).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Notificações')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver convite'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Trocar de conta'));
      await tester.pumpAndSettle();
      expect(saiu, isTrue);
    });

    testWidgets('`48e` — vazia, e o voltar leva ao Início', (tester) async {
      await abrirSino(
        tester,
        (api) => api
          ..responder('GET /notificacoes', 200, lidas())
          ..responderVazio('POST /notificacoes/vistas', 204),
        novas: 0,
      );
      expect(find.text('Nenhuma notificação'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Quem me deve'), findsOneWidget);
    });

    testWidgets('`48b` — sem rede, a tela de erro; tentar de novo e o suporte', (tester) async {
      await abrirSino(
        tester,
        (api) => api
          ..responder('GET /notificacoes', 500, recusa)
          ..responder('GET /notificacoes', 500, recusa)
          ..responder('GET /notificacoes', 200, lidas())
          ..responderVazio('POST /notificacoes/vistas', 204),
      );
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Falar com o suporte'));
      await tester.pumpAndSettle();
      expect(_saidasDoUltimo.enderecos, isNotEmpty);
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.text('Nenhuma notificação'), findsOneWidget);
    });

    Future<ApiDeTeste> abrirCodigo(WidgetTester tester, void Function(ApiDeTeste) roteiro) async {
      final aberto = await abrirSino(tester, (api) {
        api
          ..responder('GET /notificacoes', 200, lidas(confirmado: false))
          ..responderVazio('POST /notificacoes/vistas', 204)
          ..responderVazio('POST /conta/email/codigo', 204);
        roteiro(api);
      }, novas: 0);
      expect(find.text('Confirme seu e-mail pra receber convites aqui'), findsOneWidget);
      expect(
        find.text('Os convites aparecem aqui depois que você confirmar o e-mail.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pumpAndSettle();
      expect(find.text('Digite o código'), findsOneWidget);
      return aberto.api;
    }

    testWidgets('`48c`/`48d` — o código certo confirma e volta às notificações', (tester) async {
      final api = await abrirCodigo(
        tester,
        (api) => api
          ..responder('POST /conta/email/confirmar', 422, {
            'mensagem': 'Código errado. Confira e tente de novo.',
            'regra': 'RN-190',
            'campo': 'codigo',
          })
          ..responderVazio('POST /conta/email/confirmar', 204)
          ..responder('GET /notificacoes', 200, lidas()),
      );
      expect(find.text('Não chegou? Dá pra pedir outro em 1:00.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '12a34');
      await tester.pump();
      // O TalkBack acha o campo invisível por baixo das caixas.
      expect(find.bySemanticsLabel(RegExp('Código de 6 números')), findsOneWidget);
      // Cinco números: o erro aparece, e nada vai à API (gastaria uma das 5 tentativas).
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pump();
      expect(find.text('Código errado. Confira e tente de novo.'), findsOneWidget);
      expect(api.chamadas, isNot(contains('POST /conta/email/confirmar')));

      // `48f` — mexeu no código, a mensagem some.
      await tester.enterText(find.byType(TextField), '481999');
      await tester.pump();
      expect(find.text('Código errado. Confira e tente de novo.'), findsNothing);
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pumpAndSettle();
      expect(find.text('Código errado. Confira e tente de novo.'), findsOneWidget);
      // Os números ficam, para a pessoa conferir.
      expect(find.text('9'), findsNWidgets(3));

      // O "enviar" do teclado faz o mesmo que o botão.
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(api.corpos.last, {'codigo': '481999'});
      expect(find.text('E-mail confirmado'), findsOneWidget);
      expect(find.text('Nenhuma notificação'), findsOneWidget);
    });

    testWidgets('`48f` — a contagem é só texto; no zero, "Reenviar código", e a falha avisa', (
      tester,
    ) async {
      final api = await abrirCodigo(
        tester,
        (api) => api
          ..responder('POST /conta/email/codigo', 422, {
            'mensagem': 'Espere um pouco antes de pedir outro código.',
            'regra': 'RN-190',
            'campo': 'codigo',
          })
          ..responderVazio('POST /conta/email/codigo', 204),
      );
      await tester.pump(const Duration(seconds: 59));
      expect(find.text('Não chegou? Dá pra pedir outro em 0:01.'), findsOneWidget);
      expect(find.text('Reenviar código'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Reenviar código'));
      await tester.pumpAndSettle();
      expect(find.text('Espere um pouco antes de pedir outro código.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '481');
      await tester.tap(find.text('Reenviar código'));
      await tester.pump();
      // Código novo: as caixas se limpam, o aviso sai e a contagem volta a 1:00.
      expect(find.text('Mandamos um código novo'), findsOneWidget);
      expect(find.text('Não chegou? Dá pra pedir outro em 1:00.'), findsOneWidget);
      expect(find.text('4'), findsNothing);
      expect(api.chamadas.where((c) => c == 'POST /conta/email/codigo'), hasLength(3));
      // Voltar sem confirmar não relê nada.
      final leituras = api.chamadas.where((c) => c == 'GET /notificacoes').length;
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(api.chamadas.where((c) => c == 'GET /notificacoes'), hasLength(leituras));
    });

    testWidgets('`48f` — o quinto erro mata o código: tudo travado até pedir outro', (
      tester,
    ) async {
      final api = await abrirCodigo(
        tester,
        (api) => api
          ..responder('POST /conta/email/confirmar', 422, {
            'mensagem': 'Muitas tentativas. Peça um código novo.',
            'regra': 'RN-190',
            'campo': null,
          })
          ..responderVazio('POST /conta/email/codigo', 204),
      );
      await tester.enterText(find.byType(TextField), '481999');
      await tester.pump();
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pumpAndSettle();
      expect(find.text('Muitas tentativas. Peça um código novo.'), findsOneWidget);
      // As caixas ficam vazias e sem toque, e o botão desligado.
      expect(find.text('9'), findsNothing);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pump();
      expect(api.chamadas.where((c) => c == 'POST /conta/email/confirmar'), hasLength(1));

      // `48g` — de volta ao `48c` antes do minuto: nada de código novo, e continua travado.
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pumpAndSettle();
      expect(find.text('Muitas tentativas. Peça um código novo.'), findsOneWidget);
      expect(find.textContaining('ainda vale'), findsNothing);
      expect(api.chamadas.where((c) => c == 'POST /conta/email/codigo'), hasLength(1));

      await tester.pump(const Duration(seconds: 60));
      await tester.tap(find.text('Reenviar código'));
      await tester.pumpAndSettle();
      expect(find.text('Muitas tentativas. Peça um código novo.'), findsNothing);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
    });

    testWidgets('`48g` — de volta antes do minuto, o código de antes ainda vale', (tester) async {
      final api = await abrirCodigo(
        tester,
        (api) => api.responderVazio('POST /conta/email/codigo', 204),
      );
      await tester.pump(const Duration(seconds: 20));
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pumpAndSettle();
      expect(find.textContaining('há pouco ainda vale'), findsOneWidget);
      // A contagem continua de onde parou, e nenhum código sai.
      expect(find.text('Não chegou? Dá pra pedir outro em 0:40.'), findsOneWidget);
      expect(api.chamadas.where((c) => c == 'POST /conta/email/codigo'), hasLength(1));

      // Passado o minuto, o toque manda um código novo e a frase de cima volta.
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 41));
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Mandamos 6 números'), findsOneWidget);
      expect(api.chamadas.where((c) => c == 'POST /conta/email/codigo'), hasLength(2));
    });

    testWidgets('`48c` — o pedido do código recusado avisa e fica', (tester) async {
      await abrirSino(
        tester,
        (api) => api
          ..responder('GET /notificacoes', 200, lidas(confirmado: false))
          ..responderVazio('POST /notificacoes/vistas', 204)
          ..responder('POST /conta/email/codigo', 422, {
            'mensagem': 'Você já pediu códigos demais hoje. Amanhã dá pra pedir de novo.',
            'regra': 'RN-190',
            'campo': 'codigo',
          }),
        novas: 0,
      );
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pumpAndSettle();
      expect(find.textContaining('códigos demais hoje'), findsOneWidget);
      expect(find.text('Digite o código'), findsNothing);
    });

    testWidgets('`48d` — com a confirmação no ar, o "enviar" do teclado não manda de novo', (
      tester,
    ) async {
      final api = await abrirCodigo(
        tester,
        (api) => api
          ..responderVazio('POST /conta/email/confirmar', 204)
          ..responder('GET /notificacoes', 200, lidas()),
      );
      await tester.enterText(find.byType(TextField), '481999');
      await tester.pump();
      final noAr = api.segurar('POST /conta/email/confirmar');
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      noAr.complete();
      await tester.pumpAndSettle();
      expect(api.chamadas.where((c) => c == 'POST /conta/email/confirmar'), hasLength(1));
    });

    testWidgets('`48g` — quem sai com o pedido do código no ar e volta cai no "ainda vale"', (
      tester,
    ) async {
      final aberto = await abrirSino(
        tester,
        (api) => api
          ..responder('GET /notificacoes', 200, lidas(confirmado: false))
          ..responderVazio('POST /notificacoes/vistas', 204)
          ..responderVazio('POST /conta/email/codigo', 204)
          ..responder('GET /notificacoes', 200, lidas(confirmado: false))
          ..responderVazio('POST /notificacoes/vistas', 204),
        novas: 0,
      );
      final noAr = aberto.api.segurar('POST /conta/email/codigo');
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      noAr.complete();
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Notificações')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pumpAndSettle();
      expect(find.textContaining('há pouco ainda vale'), findsOneWidget);
      expect(aberto.api.chamadas.where((c) => c == 'POST /conta/email/codigo'), hasLength(1));
    });

    testWidgets('`48f` — com o chute no ar, "Reenviar código" não responde', (tester) async {
      final api = await abrirCodigo(
        tester,
        (api) => api.responder('POST /conta/email/confirmar', 422, {
          'mensagem': 'Muitas tentativas. Peça um código novo.',
          'regra': 'RN-190',
          'campo': null,
        }),
      );
      await tester.pump(const Duration(seconds: 60));
      await tester.enterText(find.byType(TextField), '481999');
      await tester.pump();
      final noAr = api.segurar('POST /conta/email/confirmar');
      await tester.tap(find.text('Confirmar e-mail'));
      await tester.pump();
      await tester.tap(find.text('Reenviar código'));
      await tester.pump();
      noAr.complete();
      await tester.pumpAndSettle();
      expect(api.chamadas.where((c) => c == 'POST /conta/email/codigo'), hasLength(1));
      expect(find.text('Muitas tentativas. Peça um código novo.'), findsOneWidget);
    });
  });

  group('`50a`–`50j` — "Eu devo", o lado de quem deve', () {
    const recusa = {'mensagem': 'Algo deu errado.'};
    final marina = quemEmprestou(
      status: 'atrasada',
      diasDeAtraso: 86,
      dividas: [
        dividaAcompanhada(
          id: 'm-1',
          valor: 45000,
          pago: 15000,
          venceEm: '2026-06-02',
          status: 'atrasada',
          diasDeAtraso: 86,
          pagamentos: [
            pagamentoAcompanhado(5000, '2026-07-28'),
            pagamentoAcompanhado(10000, '2026-07-12'),
          ],
        ),
        dividaAcompanhada(id: 'm-2', valor: 18000, emprestadoEm: '2026-07-27'),
        dividaAcompanhada(id: 'm-3', valor: 18000, emprestadoEm: '2026-07-27'),
        dividaAcompanhada(
          id: 'm-4',
          valor: 12000,
          pago: 12000,
          emprestadoEm: '2026-07-10',
          status: 'quitada',
          quitadaEm: '2026-08-10',
          pagamentos: [pagamentoAcompanhado(12000, '2026-08-10')],
        ),
      ],
    );
    final bianca = quemEmprestou(
      id: 'u-2',
      nome: 'Bianca Andrade',
      diasParaVencer: 11,
      dividas: [dividaAcompanhada(id: 'b-1', valor: 20000, venceEm: '2026-09-07')],
    );

    Future<({ApiDeTeste api, CofreEmMemoria cofre})> abrirEuDevo(
      WidgetTester tester,
      void Function(ApiDeTeste api) roteiro, {
      bool euDevo = true,
    }) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio();
      roteiro(api);
      final montado = montar(api);
      _saidasDoUltimo = montado.saidas;
      if (euDevo) await montado.cofre.gravar('metade_do_inicio', 'eu_devo');
      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      return (api: api, cofre: montado.cofre);
    }

    testWidgets('`50a` — quem anota pra mim, contando dívidas, e o cadeado no fim', (tester) async {
      await abrirEuDevo(
        tester,
        (api) => api.responder('GET /acompanhando', 200, acompanhamentos(quem: [marina, bianca])),
      );
      expect(find.text('Acompanho · anotado por quem me emprestou'), findsOneWidget);
      expect(find.text('4 dívidas'), findsOneWidget);
      expect(find.textContaining('1 atrasada'), findsOneWidget);
      expect(find.textContaining('3 em dia'), findsOneWidget);
      expect(find.text('3 dívidas · falta pagar'), findsOneWidget);
      expect(find.text('1 dívida · falta pagar'), findsOneWidget);
      expect(find.text('Quitadas · 1 →'), findsOneWidget);
      expect(find.textContaining('Aqui você só acompanha.'), findsOneWidget);
      // RN-198 — a mesma faixa de anúncio do Início para quem não é Pro.
      expect(find.byType(BannerDeAnuncio), findsOneWidget);
      // Sem "+": nada se anota aqui.
      expect(find.byType(BotaoNovaDivida), findsNothing);
    });

    testWidgets('`48a`/`50a` — a troca muda a metade e a guarda no aparelho', (tester) async {
      final aberto = await abrirEuDevo(
        tester,
        (api) => api.responder('GET /acompanhando', 200, acompanhamentos(quem: [bianca])),
        euDevo: false,
      );
      expect(find.text('Quem me deve'), findsOneWidget);
      // O TalkBack troca pela ação do nó, sem tocar no lugar.
      tester.semantics.tap(find.semantics.byLabel('Eu devo'));
      await tester.pumpAndSettle();
      expect(find.text('1 dívida'), findsOneWidget);
      expect(await aberto.cofre.ler('metade_do_inicio'), 'eu_devo');
      // Tocar na metade ativa não faz nada.
      await tester.tap(find.bySemanticsLabel('Eu devo'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Me devem'));
      await tester.pumpAndSettle();
      expect(find.text('Quem me deve'), findsOneWidget);
      expect(await aberto.cofre.ler('metade_do_inicio'), 'me_devem');
    });

    testWidgets('`50a` — as abas e o Téo continuam na barra de "Eu devo"', (tester) async {
      await abrirEuDevo(
        tester,
        (api) => api.responder('GET /acompanhando', 200, acompanhamentos(quem: [bianca])),
      );
      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      await tester.pumpAndSettle();
      expect(find.text('Quem anota pra mim'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      expect(find.text('Quem anota pra mim'), findsNothing);
    });

    testWidgets('`50e` — ninguém compartilhou, sem anúncio, e "Ver notificações"', (tester) async {
      final aberto = await abrirEuDevo(
        tester,
        (api) => api
          ..responder('GET /acompanhando', 200, acompanhamentos())
          ..responder('GET /notificacoes', 200, {
            'email_confirmado': true,
            'novas': 0,
            'convites': <Object>[],
          })
          ..responderVazio('POST /notificacoes/vistas', 204),
      );
      expect(find.text('Nada pra acompanhar'), findsOneWidget);
      expect(find.text('Ninguém compartilhou dívidas com você'), findsOneWidget);
      expect(find.byType(BannerDeAnuncio), findsNothing);
      // Como no `38a`, sem lupa no vazio: não há o que buscar.
      expect(find.bySemanticsLabel('Buscar'), findsNothing);
      await tester.tap(find.text('Ver notificações'));
      await tester.pumpAndSettle();
      expect(find.text('Nenhuma notificação'), findsOneWidget);
      expect(aberto.api.chamadas, contains('POST /notificacoes/vistas'));
    });

    testWidgets('`50f` — tudo pago: as quitadas aparecem direto', (tester) async {
      final soQuitadas = quemEmprestou(
        nome: 'Bianca Andrade',
        status: 'quitada',
        dividas: [
          dividaAcompanhada(
            id: 'q-1',
            valor: 20000,
            pago: 20000,
            emprestadoEm: '2026-07-14',
            status: 'quitada',
            quitadaEm: '2026-08-05',
            pagamentos: [pagamentoAcompanhado(20000, '2026-08-05')],
          ),
        ],
      );
      final variasQuitadas = quemEmprestou(
        id: 'u-3',
        nome: 'Marina Alves',
        status: 'quitada',
        dividas: [
          dividaAcompanhada(
            id: 'q-2',
            valor: 30000,
            pago: 30000,
            status: 'quitada',
            quitadaEm: '2026-07-20',
            pagamentos: [
              pagamentoAcompanhado(10000, '2026-07-20'),
              pagamentoAcompanhado(20000, '2026-07-02'),
            ],
          ),
          dividaAcompanhada(
            id: 'q-3',
            valor: 33000,
            pago: 33000,
            status: 'quitada',
            quitadaEm: '2026-07-28',
            pagamentos: [pagamentoAcompanhado(33000, '2026-07-28')],
          ),
          dividaAcompanhada(
            id: 'q-4',
            valor: 1000,
            pago: 1000,
            status: 'quitada',
            pagamentos: [pagamentoAcompanhado(1000, '2026-07-01')],
          ),
        ],
      );
      await abrirEuDevo(
        tester,
        (api) => api.responder(
          'GET /acompanhando',
          200,
          acompanhamentos(quem: [soQuitadas, variasQuitadas]),
        ),
      );
      expect(find.text('Tudo pago'), findsOneWidget);
      expect(find.text('Nada em aberto com quem você acompanha'), findsOneWidget);
      // A contagem de pagamentos nunca some: toda quitação gera pelo menos um.
      expect(
        find.text('Peguei R\$ 200,00 em 14/07 · 1 pagamento · quitada em 05/08'),
        findsOneWidget,
      );
      expect(find.text('3 dívidas · 4 pagamentos · quitadas em 28/07'), findsOneWidget);
      expect(
        find.text('Elas continuam aqui enquanto você acompanhar quem te emprestou.'),
        findsOneWidget,
      );
      // O cartão abre o detalhe: só quitadas, e o resumo conta as dívidas.
      await tester.tap(find.text('3 dívidas · 4 pagamentos · quitadas em 28/07'));
      await tester.pumpAndSettle();
      expect(find.text('QUITADAS'), findsOneWidget);
      expect(find.text('3 dívidas'), findsOneWidget);
    });

    testWidgets('`50g` — a faixa do fim aparece até o ✕', (tester) async {
      final aberto = await abrirEuDevo(
        tester,
        (api) => api
          ..responder(
            'GET /acompanhando',
            200,
            acompanhamentos(
              quem: [bianca],
              avisos: [
                {'id': 'a-1', 'nome': 'Marina Alves'},
                {'id': 'a-2', 'nome': 'Tio Zé'},
              ],
            ),
          )
          ..responder('DELETE /acompanhando/avisos/a-1', 500, recusa),
      );
      expect(find.textContaining('Você não acompanha mais as dívidas de'), findsNWidgets(2));
      await tester.tap(find.bySemanticsLabel('Fechar o aviso').first);
      await tester.pumpAndSettle();
      // Some na hora, só o dispensado; a falha do servidor o traz de volta na próxima abertura.
      expect(find.textContaining('Você não acompanha mais as dívidas de'), findsOneWidget);
      expect(aberto.api.chamadas, contains('DELETE /acompanhando/avisos/a-1'));
    });

    Future<ApiDeTeste> abrirMarina(WidgetTester tester, void Function(ApiDeTeste) mais) async {
      final aberto = await abrirEuDevo(tester, (api) {
        api.responder('GET /acompanhando', 200, acompanhamentos(quem: [marina, bianca]));
        mais(api);
      });
      await tester.tap(find.bySemanticsLabel(RegExp('^Marina Alves,')));
      await tester.pumpAndSettle();
      return aberto.api;
    }

    testWidgets('`50a` — a lupa busca só nesta metade, sem acento e com as quitadas', (
      tester,
    ) async {
      final antonio = quemEmprestou(
        id: 'u-3',
        nome: 'Bruno Antônio',
        status: 'quitada',
        dividas: [
          dividaAcompanhada(
            id: 'q-1',
            valor: 20000,
            pago: 20000,
            status: 'quitada',
            quitadaEm: '2026-08-05',
            pagamentos: [pagamentoAcompanhado(20000, '2026-08-05')],
          ),
        ],
      );
      await abrirEuDevo(
        tester,
        (api) => api.responder(
          'GET /acompanhando',
          200,
          acompanhamentos(quem: [marina, bianca, antonio]),
        ),
      );
      Future<void> buscar(String termo) async {
        await tester.tap(find.bySemanticsLabel('Buscar'));
        await tester.pumpAndSettle();
        expect(find.text('Buscar quem me emprestou'), findsOneWidget);
        await tester.enterText(find.byType(TextField), termo);
        await tester.tap(find.widgetWithText(BotaoMeDeve, 'Buscar'));
        await tester.pumpAndSettle();
      }

      // Fechar a folha sem buscar não muda nada.
      await tester.tap(find.bySemanticsLabel('Buscar'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();
      expect(find.text('Marina Alves'), findsOneWidget);

      await buscar('BIAN');
      expect(find.text('Mostrando "BIAN"'), findsOneWidget);
      expect(find.text('Bianca Andrade'), findsOneWidget);
      expect(find.text('Marina Alves'), findsNothing);

      // Quem só tem quitadas aparece na linha de "Quitadas"; "antonio" acha "Antônio".
      await buscar('antonio');
      expect(find.text('Quitadas'), findsOneWidget);
      expect(find.text('Bruno Antônio'), findsOneWidget);
      expect(find.text('Bianca Andrade'), findsNothing);

      await buscar('zz');
      expect(find.text('Ninguém com "zz"'), findsOneWidget);
      await tester.tap(find.text('Mostrar todo mundo'));
      await tester.pumpAndSettle();
      expect(find.text('Marina Alves'), findsOneWidget);
      expect(find.text('Bianca Andrade'), findsOneWidget);
    });

    testWidgets('`50b` — só para ver: o título é valor e data, e os pagamentos com o que sobrou', (
      tester,
    ) async {
      await abrirMarina(tester, (_) {});
      expect(find.text('Só acompanho · quem anota é Marina'), findsOneWidget);
      expect(find.text('Falta pagar no total'), findsOneWidget);
      expect(find.text('Peguei R\$ 450,00 em 02/06'), findsOneWidget);
      // O cartão do `7b`: o prazo embaixo do título, e o status ao lado.
      expect(find.text('era pra 02/06'), findsOneWidget);
      expect(find.text('atrasada há 86 dias'), findsOneWidget);
      expect(find.text('Dívidas (3)'), findsOneWidget);
      expect(find.text('Toque numa dívida para ver os pagamentos dela'), findsOneWidget);
      // O saldo do `27b`, na voz de quem deve.
      expect(find.textContaining('Já paguei ('), findsOneWidget);
      expect(find.text('Peguei'), findsOneWidget);
      // Duas do mesmo dia e do mesmo valor: a mais nova ganha "· 2ª do dia".
      expect(find.text('Peguei R\$ 180,00 em 27/07'), findsOneWidget);
      expect(find.text('Peguei R\$ 180,00 em 27/07 · 2ª do dia'), findsOneWidget);
      expect(find.text('sem prazo'), findsNWidgets(2));
      expect(find.text('em dia'), findsNWidgets(2));
      // Sem nenhum botão de ação.
      expect(find.text('Registrar pagamento'), findsNothing);
      expect(find.text('Cobrar pelo WhatsApp'), findsNothing);

      await tester.tap(find.text('Peguei R\$ 450,00 em 02/06'));
      await tester.pumpAndSettle();
      expect(find.textContaining('28/07 · sobrou'), findsOneWidget);
      expect(find.textContaining('12/07 · sobrou'), findsOneWidget);
      await tester.tap(find.text('Peguei R\$ 450,00 em 02/06'));
      await tester.pumpAndSettle();
      expect(find.textContaining('28/07 · sobrou'), findsNothing);

      await tester.scrollUntilVisible(find.text('QUITADAS'), 200);
      // O título já diz "Peguei…": embaixo, só o resto.
      expect(find.text('1 pagamento · quitada em 10/08'), findsOneWidget);
      await tester.tap(find.text('Peguei R\$ 120,00 em 10/07'));
      await tester.pumpAndSettle();
    });

    testWidgets('`50c` — parar de acompanhar, com a confirmação, volta a "Eu devo"', (
      tester,
    ) async {
      final api = await abrirMarina(
        tester,
        (api) => api
          // O detalhe relê a lista; depois de parar, "Eu devo" relê sem a Marina.
          ..responder('GET /acompanhando', 200, acompanhamentos(quem: [marina, bianca]))
          ..responderVazio('DELETE /acompanhando/u-1', 204)
          ..responder('GET /acompanhando', 200, acompanhamentos(quem: [bianca])),
      );
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      // `50d` — o cabeçalho do `47h` e uma linha só.
      expect(find.textContaining('você deve R\$'), findsOneWidget);
      expect(find.text('você deixa de ver estas dívidas'), findsOneWidget);
      await tester.tap(find.text('Parar de acompanhar'));
      await tester.pumpAndSettle();
      expect(find.text('Parar de acompanhar Marina Alves?'), findsOneWidget);
      await tester.tap(find.text('Parar de acompanhar').last);
      await tester.pumpAndSettle();
      expect(api.chamadas, contains('DELETE /acompanhando/u-1'));
      expect(find.text('Você não acompanha mais Marina Alves'), findsOneWidget);
      expect(find.text('1 dívida'), findsOneWidget);
    });

    testWidgets('`50c` — desistir não sai; a falha avisa e fica', (tester) async {
      final api = await abrirMarina(
        tester,
        (api) => api.responder('DELETE /acompanhando/u-1', 500, recusa),
      );
      Future<void> pedir() async {
        await tester.tap(find.bySemanticsLabel('Mais opções'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Parar de acompanhar'));
        await tester.pumpAndSettle();
      }

      await pedir();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(api.chamadas, isNot(contains('DELETE /acompanhando/u-1')));
      await pedir();
      await tester.tap(find.text('Parar de acompanhar').last);
      await tester.pumpAndSettle();
      expect(find.text('Algo deu errado.'), findsOneWidget);
      expect(find.text('Só acompanho · quem anota é Marina'), findsOneWidget);
    });

    testWidgets('`50g` — o único vínculo acabou: a faixa vem antes do vazio', (tester) async {
      final aberto = await abrirEuDevo(
        tester,
        (api) => api
          ..responder(
            'GET /acompanhando',
            200,
            acompanhamentos(
              avisos: [
                {'id': 'a-1', 'nome': 'Marina Alves'},
              ],
            ),
          )
          ..responderVazio('DELETE /acompanhando/avisos/a-1', 204),
      );
      expect(find.textContaining('Você não acompanha mais as dívidas de'), findsOneWidget);
      expect(find.text('Ninguém compartilhou dívidas com você'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Fechar o aviso'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Você não acompanha mais as dívidas de'), findsNothing);
      expect(aberto.api.chamadas, contains('DELETE /acompanhando/avisos/a-1'));
    });

    testWidgets('`50a` — sem rede em "Eu devo", a troca continua e leva de volta ao "Me devem"', (
      tester,
    ) async {
      final aberto = await abrirEuDevo(
        tester,
        (api) => api.responder('GET /acompanhando', 500, recusa),
      );
      expect(find.text('Tentar de novo'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Me devem'));
      await tester.pumpAndSettle();
      expect(find.text('Quem me deve'), findsOneWidget);
      expect(await aberto.cofre.ler('metade_do_inicio'), 'me_devem');
    });

    testWidgets('`45a` — a linha vermelha do Resumo leva ao "Me devem", mesmo vindo de "Eu devo"', (
      tester,
    ) async {
      final aberto = await abrirEuDevo(
        tester,
        (api) => api
          ..responder('GET /acompanhando', 200, acompanhamentos(quem: [bianca]))
          ..responder('GET /resumo/extrato', 200, extrato)
          ..responder('GET /devedores?filtro=atrasados', 200, lista),
      );
      await tester.tap(find.text('Resumo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(r'R$ 985.931,25 atrasados com 3 pessoas'));
      await tester.pumpAndSettle();
      expect(aberto.api.chamadas, contains('GET /devedores?filtro=atrasados'));
      expect(await aberto.cofre.ler('metade_do_inicio'), 'me_devem');
    });

    testWidgets('`50h` — com a tela aberta: voltar ao app relê, e o vínculo que acabou some', (
      tester,
    ) async {
      await abrirEuDevo(
        tester,
        (api) => api
          ..responder('GET /acompanhando', 200, acompanhamentos(quem: [marina]))
          ..responder('GET /acompanhando', 200, acompanhamentos(quem: [marina]))
          ..responder('GET /acompanhando', 200, acompanhamentos()),
      );
      await tester.tap(find.bySemanticsLabel(RegExp('^Marina Alves,')));
      await tester.pumpAndSettle();
      expect(find.text('Só acompanho · quem anota é Marina'), findsOneWidget);
      // Para o fundo e de volta, na ordem que o Android segue.
      for (final estado in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(estado);
      }
      await tester.pumpAndSettle();
      expect(find.text('Você não acompanha mais estas dívidas'), findsOneWidget);
    });

    testWidgets('`50h` — parar quando o outro lado já encerrou cai no `50h`, sem aviso', (
      tester,
    ) async {
      await abrirEuDevo(
        tester,
        (api) => api
          ..responder('GET /acompanhando', 200, acompanhamentos(quem: [marina]))
          ..responder('GET /acompanhando', 200, acompanhamentos(quem: [marina]))
          ..responder('DELETE /acompanhando/u-1', 404, {'mensagem': 'Não encontrado.'})
          ..responder('GET /acompanhando', 200, acompanhamentos()),
      );
      await tester.tap(find.bySemanticsLabel(RegExp('^Marina Alves,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Parar de acompanhar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Parar de acompanhar').last);
      await tester.pumpAndSettle();
      expect(find.text('Você não acompanha mais estas dívidas'), findsOneWidget);
      expect(find.text('Não encontrado.'), findsNothing);
    });

    testWidgets('`50h` — o detalhe de um vínculo que acabou não mostra os valores', (tester) async {
      await abrirEuDevo(
        tester,
        (api) => api
          ..responder('GET /acompanhando', 200, acompanhamentos(quem: [marina]))
          ..responder('GET /acompanhando', 200, acompanhamentos()),
      );
      await tester.tap(find.bySemanticsLabel(RegExp('^Marina Alves,')));
      await tester.pumpAndSettle();
      expect(find.text('Você não acompanha mais estas dívidas'), findsOneWidget);
      expect(find.textContaining('R\$'), findsNothing);
      await tester.tap(find.text('Voltar pra Eu devo'));
      await tester.pumpAndSettle();
      expect(find.text('Nada pra acompanhar'), findsOneWidget);
    });

    testWidgets('`50i` — as quitadas por mês, e o cartão abre quem emprestou', (tester) async {
      // Uma quitada sem data (servidor antigo) vai para o mês de hoje, e não derruba a lista.
      final biancaComQuitada = quemEmprestou(
        id: 'u-2',
        nome: 'Bianca Andrade',
        diasParaVencer: 11,
        dividas: [
          dividaAcompanhada(id: 'b-1', valor: 20000, venceEm: '2026-09-07'),
          dividaAcompanhada(id: 'b-2', valor: 9000, pago: 9000, status: 'quitada'),
        ],
      );
      await abrirEuDevo(
        tester,
        (api) => api.responder(
          'GET /acompanhando',
          200,
          acompanhamentos(quem: [marina, biancaComQuitada]),
        ),
      );
      await tester.tap(find.text('Quitadas · 2 →'));
      await tester.pumpAndSettle();
      expect(find.text('AGOSTO'), findsOneWidget);
      expect(
        find.text('Peguei R\$ 120,00 em 10/07 · 1 pagamento · quitada em 10/08'),
        findsOneWidget,
      );
      await tester.tap(find.text('Marina Alves'));
      await tester.pumpAndSettle();
      expect(find.text('Só acompanho · quem anota é Marina'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Quem anota pra mim'), findsOneWidget);
    });

    testWidgets('`50a`/`50b` — sem rede, a tela de erro, e tentar de novo', (tester) async {
      await abrirEuDevo(
        tester,
        (api) => api
          ..responder('GET /acompanhando', 500, recusa)
          ..responder('GET /acompanhando', 500, recusa)
          ..responder('GET /acompanhando', 200, acompanhamentos(quem: [marina]))
          ..responder('GET /acompanhando', 500, recusa)
          ..responder('GET /acompanhando', 500, recusa)
          ..responder('GET /acompanhando', 200, acompanhamentos(quem: [marina])),
      );
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Falar com o suporte'));
      await tester.pumpAndSettle();
      expect(_saidasDoUltimo.enderecos, isNotEmpty);
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Marina Alves,')));
      await tester.pumpAndSettle();
      expect(find.text('Tentar de novo'), findsOneWidget);
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Falar com o suporte'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.text('Só acompanho · quem anota é Marina'), findsOneWidget);
    });
  });

  group('detalhe e pagamento', () {
    Future<void> abrirDetalhe(WidgetTester tester, ApiDeTeste api, {Loja? loja}) async {
      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
    }

    testWidgets('registrar pagamento manda os centavos e mostra "Desfazer"', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000));

      await abrirDetalhe(tester, api);
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();

      // O campo do sheet, e não o da observação que está atrás dele.
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      expect(api.corpos.last['valor_centavos'], 10000);
      expect(find.text(r'Pagamento de R$ 100,00 anotado'), findsOneWidget);
      expect(find.text('Desfazer'), findsOneWidget);
    });

    Map<String, dynamic> carlosAtivo() => acompanhamento(
      estado: 'ativo',
      nomeDaConta: 'Carlos Henrique Souza',
      desde: '2026-11-09T13:30:00Z',
    );

    testWidgets('`47a` — na primeira abertura a linha entra junto com o detalhe', (tester) async {
      // Chegando depois, a lista já desenhada descia, e o dedo que ia numa dívida caía em outra.
      usarFrameDoDesign(tester);
      const rota = 'GET /devedores/dev-1/acompanhamento';
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder(rota, 200, carlosAtivo());
      api.segurar(rota);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Registrar pagamento'), findsNothing, reason: 'a pessoa sem a linha');

      api.soltar(rota);
      await tester.pump();
      expect(find.text('Registrar pagamento'), findsOneWidget);
      expect(find.text('Acompanhado por Carlos Henrique Souza'), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets('`47a` — a linha lenta não prende a pessoa no esqueleto', (tester) async {
      usarFrameDoDesign(tester);
      const rota = 'GET /devedores/dev-1/acompanhamento';
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder(rota, 200, carlosAtivo());
      api.segurar(rota);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      // Tempo contado, e não `pumpAndSettle`: o esqueleto pulsa, e o `pumpAndSettle` avançaria o
      // relógio até qualquer teto disparar — um minuto de espera passaria igual.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));
      expect(find.text('Registrar pagamento'), findsOneWidget);
      expect(find.byType(LinhaDeAcompanhamento), findsNothing);

      // Quando ela chega, entra.
      api.soltar(rota);
      await tester.pumpAndSettle();
      expect(find.text('Acompanhado por Carlos Henrique Souza'), findsOneWidget);
    });

    testWidgets('`47a` — o pagamento não espera a linha: o saldo e o "Desfazer" vêm na hora', (
      tester,
    ) async {
      // Esperando a rota nova, o saldo velho e "Registrar pagamento" ficavam na tela depois de o
      // pagamento entrar — e o segundo toque registrava o mesmo pagamento de novo.
      usarFrameDoDesign(tester);
      const rota = 'GET /devedores/dev-1/acompanhamento';
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder(rota, 200, carlosAtivo())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000));

      await abrirDetalhe(tester, api);
      api.segurar(rota);
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      expect(find.text('Desfazer'), findsOneWidget);
      expect(find.textContaining('350'), findsWidgets);
      expect(find.text('Acompanhado por Carlos Henrique Souza'), findsOneWidget);
      api.soltar(rota);
      await tester.pumpAndSettle();
    });

    testWidgets('o rodapé fica travado até o detalhe novo chegar — sem pagar duas vezes', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000));

      await abrirDetalhe(tester, api);
      api.segurar('GET /devedores/dev-1');
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // O sheet fechou e o detalhe novo ainda não chegou: o segundo toque não abre outro.
      await tester.tap(find.byType(BotaoMeDeve).first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SheetDePagamento), findsNothing);

      api.soltar('GET /devedores/dev-1');
      await tester.pumpAndSettle();
      expect(api.chamadas.where((c) => c == 'POST /devedores/dev-1/pagamentos'), hasLength(1));
      expect(find.text('Desfazer'), findsOneWidget);
    });

    testWidgets('`47a` — uma falha passageira só da linha não apaga a linha certa', (tester) async {
      usarFrameDoDesign(tester);
      final ativo = acompanhamento(
        estado: 'ativo',
        nomeDaConta: 'Carlos Henrique Souza',
        desde: '2026-11-09T13:30:00Z',
      );
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('GET /devedores/dev-1/acompanhamento', 200, ativo)
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responder('GET /devedores/dev-1/acompanhamento', 503, {'mensagem': 'fora'});

      await abrirDetalhe(tester, api);
      expect(find.text('Acompanhado por Carlos Henrique Souza'), findsOneWidget);

      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      expect(api.chamadas.where((c) => c == 'GET /devedores/dev-1/acompanhamento'), hasLength(2));
      expect(find.text('Acompanhado por Carlos Henrique Souza'), findsOneWidget);
    });

    testWidgets('o aviso de "Desfazer" não cobre as ações do rodapé', (tester) async {
      // A jornada em emulador achou: o aviso, fixo no fim da tela, cobria "Marcar como
      // quitado" — quem pagava e quitava em seguida tocava no aviso, e nada acontecia.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000));

      await abrirDetalhe(tester, api);
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      final aviso = tester.getRect(find.byType(ToastDoTeo));
      for (final acao in ['Registrar pagamento', 'Cobrar pelo WhatsApp', 'Marcar como quitado']) {
        final botao = tester.getRect(find.text(acao));
        expect(aviso.bottom, lessThanOrEqualTo(botao.top), reason: 'o aviso cobre "$acao"');
      }
      // E o toque no botão chega ao botão.
      final alvo = tester.hitTestOnBinding(tester.getCenter(find.text('Marcar como quitado')));
      expect(
        alvo.path.any(
          (e) =>
              e.target is RenderParagraph &&
              (e.target as RenderParagraph).text.toPlainText() == 'Marcar como quitado',
        ),
        isTrue,
      );
    });

    testWidgets('de volta ao Início, o aviso que veio junto fica acima das abas', (tester) async {
      // A reserva do detalhe ficava valendo depois de fechado, ou o Início não tinha a sua: o
      // aviso caía em cima de "Resumo" e "Ajustes".
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000));

      await abrirDetalhe(tester, api);
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();

      expect(find.byType(ToastDoTeo), findsOneWidget);
      esperarAvisoAcimaDe(tester, find.byType(BarraDeAbas));
      // E do FAB, que fica acima das abas.
      esperarAvisoAcimaDe(tester, find.byType(BotaoNovaDivida));
    });

    testWidgets('RN-120 — "Desfazer" chama o journal e avisa', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responderVazio('POST /journal/j-1/desfazer', 204)
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirDetalhe(tester, api);
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      // O campo do sheet, e não o da observação que está atrás dele.
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('POST /journal/j-1/desfazer'));
      expect(find.text('Pagamento desfeito'), findsOneWidget);
      // E o saldo volta: o detalhe é relido depois do journal.
      final desfez = api.chamadas.indexOf('POST /journal/j-1/desfazer');
      expect(api.chamadas.sublist(desfez), contains('GET /devedores/dev-1'));
    });

    Future<void> pagarCem(WidgetTester tester) async {
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();
    }

    testWidgets('RN-120 — "Desfazer" com outra ação em voo desfaz mesmo assim', (tester) async {
      // A trava de "uma ação por vez" descartava o toque: o aviso sumia, o journal nunca era
      // chamado, e a pessoa achava que o pagamento tinha saído do histórico.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responder('POST /devedores/dev-1/quitar', 201, pagamentoRegistrado(quitou: true))
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      await pagarCem(tester);

      final quitar = api.segurar('POST /devedores/dev-1/quitar');
      await tester.tap(find.text('Marcar como quitado'));
      await tester.pump();
      await tester.tap(find.text('Desfazer'));
      await tester.pump();

      // Na fila: o desfazer espera a quitação terminar, e não cruza com ela.
      expect(api.chamadas, isNot(contains('POST /journal/j-1/desfazer')));
      quitar.complete();
      await tester.pumpAndSettle();

      final quitou = api.chamadas.indexOf('POST /devedores/dev-1/quitar');
      final desfez = api.chamadas.indexOf('POST /journal/j-1/desfazer');
      expect(desfez, greaterThan(quitou));
      // O último aviso conta o que aconteceu por último, e o detalhe é relido depois dele.
      expect(find.text('Pagamento desfeito'), findsOneWidget);
      expect(api.chamadas.sublist(desfez), contains('GET /devedores/dev-1'));
    });

    testWidgets('RN-120 — "Desfazer" tocado já no Início desfaz e avisa', (tester) async {
      // O aviso sobrevive à tela; o toque chamava `setState` numa tela descartada e morria ali.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      await pagarCem(tester);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Quem me deve'), findsOneWidget);

      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('POST /journal/j-1/desfazer'));
      expect(find.text('Pagamento desfeito'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // E o Início lê de novo: com o saldo de antes do desfazer na tela, ele mentia.
      final depois = api.chamadas.sublist(api.chamadas.indexOf('POST /journal/j-1/desfazer'));
      expect(depois, contains('GET /devedores'));
    });

    testWidgets('RN-120 — sair da tela com o desfazer na fila não o perde', (tester) async {
      // Tocado com a quitação em voo, o desfazer espera; a pessoa volta ao Início antes de a
      // quitação terminar. A chamada sai mesmo assim, e o Início relê.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responder('POST /devedores/dev-1/quitar', 201, pagamentoRegistrado(quitou: true))
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      await pagarCem(tester);
      final quitar = api.segurar('POST /devedores/dev-1/quitar');
      await tester.tap(find.text('Marcar como quitado'));
      await tester.pump();
      await tester.tap(find.text('Desfazer'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();

      quitar.complete();
      await tester.pumpAndSettle();
      expect(api.chamadas, contains('POST /journal/j-1/desfazer'));
      final desfez = api.chamadas.indexOf('POST /journal/j-1/desfazer');
      expect(api.chamadas.sublist(desfez), contains('GET /devedores'));
    });

    testWidgets('RN-120 — sair da tela com o desfazer no ar ainda avisa e relê o Início', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      await pagarCem(tester);
      final desfazer = api.segurar('POST /journal/j-1/desfazer');
      await tester.tap(find.text('Desfazer'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();

      // O Início já leu ao fechar o detalhe, antes de o journal responder: conta só o que vem
      // depois da resposta.
      final antesDaResposta = api.chamadas.length;
      desfazer.complete();
      await tester.pumpAndSettle();
      expect(find.text('Pagamento desfeito'), findsOneWidget);
      expect(api.chamadas.sublist(antesDaResposta), contains('GET /devedores'));
    });

    testWidgets('RN-120 — com o desfazer no ar, o rodapé não aceita outra ação', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      await pagarCem(tester);
      final desfazer = api.segurar('POST /journal/j-1/desfazer');
      await tester.tap(find.text('Desfazer'));
      await tester.pump();
      await tester.tap(find.byType(BotaoMeDeve).first, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(SheetDePagamento), findsNothing);

      desfazer.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('RN-120 — o detalhe reaberto da mesma pessoa relê depois do desfazer', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      await pagarCem(tester);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();
      final desfez = api.chamadas.indexOf('POST /journal/j-1/desfazer');
      expect(api.chamadas.sublist(desfez), contains('GET /devedores/dev-1'));
    });

    testWidgets('RN-121 — sair da tela com o desfazer no ar ainda mostra a recusa', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responder('POST /journal/j-1/desfazer', 410, {
          'mensagem': 'O prazo para desfazer já passou.',
          'regra': 'RN-121',
        });

      await abrirDetalhe(tester, api);
      await pagarCem(tester);
      final desfazer = api.segurar('POST /journal/j-1/desfazer');
      await tester.tap(find.text('Desfazer'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();

      desfazer.complete();
      await tester.pumpAndSettle();
      expect(find.text('O prazo para desfazer já passou.'), findsOneWidget);
    });

    Map<String, dynamic> pagamentoDesfazivel(DateTime expiraEm, {String id = 'p-1'}) => {
      'id': id,
      'valor_centavos': 10000,
      'valor_formatado': r'R$ 100,00',
      'pago_em': '2026-08-27',
      'saldo_apos_centavos': 35000,
      'saldo_apos_formatado': r'R$ 350,00',
      'desfeito': false,
      'origem': 'manual',
      'desfazer': {
        'journal_id': id == 'p-1' ? 'j-1' : 'j-$id',
        'expira_em': expiraEm.toUtc().toIso8601String(),
      },
    };

    /// O detalhe de um devedor com um pagamento ainda desfazível até [expiraEm].
    Map<String, dynamic> comDesfazivel(DateTime expiraEm) => detalhe(
      saldo: 35000,
      dividas: [
        divida(saldo: 35000, pagamentos: [pagamentoDesfazivel(expiraEm)]),
      ],
    );

    DateTime daquiA(Duration falta) => DateTime.now().add(falta);

    testWidgets('`52c` — o "Desfazer" da linha chama o journal e avisa', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comDesfazivel(daquiA(const Duration(minutes: 4))))
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('POST /journal/j-1/desfazer'));
      expect(find.text('Pagamento desfeito'), findsOneWidget);
    });

    Map<String, dynamic> quitadoComCartao(DateTime expiraEm) =>
        detalhe(saldo: 0)
          ..['quitacao_recente'] = {
            'journal_id': 'j-q',
            'expira_em': expiraEm.toUtc().toIso8601String(),
            'valor_formatado': r'R$ 450,00',
            'dividas': ['div-1'],
          };

    testWidgets('`52h` — "Desfazer quitação" chama o journal e avisa', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /devedores/dev-1',
          200,
          quitadoComCartao(daquiA(const Duration(minutes: 4))),
        )
        ..responderVazio('POST /journal/j-q/desfazer', 204)
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirDetalhe(tester, api);
      expect(find.byType(CartaoDaQuitacao), findsOneWidget);
      await tocarPelaSemantica(tester, 'Desfazer quitação');
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('POST /journal/j-q/desfazer'));
      expect(find.text('Desfeito'), findsOneWidget);
      expect(find.byType(CartaoDaQuitacao), findsNothing);
    });

    testWidgets('`52h` — desfeita, o cartão sai mesmo que a releitura falhe', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /devedores/dev-1',
          200,
          quitadoComCartao(daquiA(const Duration(minutes: 4))),
        )
        ..responder('GET /devedores/dev-1', 500, {'mensagem': 'Falhou.'})
        ..responderVazio('POST /journal/j-q/desfazer', 204);

      await abrirDetalhe(tester, api);
      await tocarPelaSemantica(tester, 'Desfazer quitação');
      await tester.pumpAndSettle();

      expect(find.text('Desfeito'), findsOneWidget);
      expect(find.byType(CartaoDaQuitacao), findsNothing);
    });

    testWidgets('`52h` — fechada a janela, o cartão da quitação some sem reler', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /devedores/dev-1',
          200,
          quitadoComCartao(daquiA(const Duration(minutes: 1))),
        );

      await abrirDetalhe(tester, api);
      expect(find.byType(CartaoDaQuitacao), findsOneWidget);
      await tester.pump(const Duration(seconds: 61));
      await tester.pumpAndSettle();
      expect(find.byType(CartaoDaQuitacao), findsNothing);
    });

    testWidgets('`52c` — fechada a janela de 5 minutos, o botão sai da linha sem reler', (
      tester,
    ) async {
      // Sem reler: a releitura esbarrava na trava, falhava sem rede, e com o relógio adiantado
      // nem saía — o botão ficava para sempre.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comDesfazivel(daquiA(const Duration(minutes: 1))));

      await abrirDetalhe(tester, api);
      expect(find.byType(DesfazerDaFaixa), findsOneWidget);
      final leituras = api.chamadas.where((c) => c == 'GET /devedores/dev-1').length;
      await tester.pump(const Duration(seconds: 61));
      await tester.pumpAndSettle();

      expect(find.byType(DesfazerDaFaixa), findsNothing);
      expect(find.textContaining('agora'), findsNothing);
      expect(api.chamadas.where((c) => c == 'GET /devedores/dev-1').length, leituras);
    });

    testWidgets('`52c` — cada "Desfazer" sai na hora da sua janela, não na da primeira', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /devedores/dev-1',
          200,
          detalhe(
            saldo: 35000,
            dividas: [
              divida(
                saldo: 35000,
                pagamentos: [
                  pagamentoDesfazivel(daquiA(const Duration(minutes: 3)), id: 'p-3'),
                  pagamentoDesfazivel(daquiA(const Duration(minutes: 1)), id: 'p-1'),
                  pagamentoDesfazivel(daquiA(const Duration(minutes: 2)), id: 'p-2'),
                ],
              ),
            ],
          ),
        );

      await abrirDetalhe(tester, api);
      expect(find.byType(DesfazerDaFaixa), findsNWidgets(3));
      await tester.pump(const Duration(seconds: 61));
      expect(find.byType(DesfazerDaFaixa), findsNWidgets(2));
      await tester.pump(const Duration(seconds: 60));
      expect(find.byType(DesfazerDaFaixa), findsNWidgets(1));
      await tester.pump(const Duration(seconds: 60));
      expect(find.byType(DesfazerDaFaixa), findsNothing);
    });

    testWidgets('`52c` — já vencido para o relógio do aparelho, o botão não fica', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /devedores/dev-1',
          200,
          comDesfazivel(daquiA(const Duration(seconds: -30))),
        );

      await abrirDetalhe(tester, api);
      await tester.pumpAndSettle();
      expect(find.byType(DesfazerDaFaixa), findsNothing);
    });

    testWidgets('`52c` — dois toques na pílula mandam um desfazer só', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comDesfazivel(daquiA(const Duration(minutes: 4))))
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      final desfazer = api.segurar('POST /journal/j-1/desfazer');
      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      desfazer.complete();
      await tester.pumpAndSettle();

      expect(api.chamadas.where((c) => c == 'POST /journal/j-1/desfazer'), hasLength(1));
      expect(find.text('Pagamento desfeito'), findsOneWidget);
    });

    testWidgets('`52c` — o servidor diz que a janela fechou: o botão sai da linha', (tester) async {
      // O relógio do aparelho atrasado, ou a volta de uma suspensão em que o timer não andou.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comDesfazivel(daquiA(const Duration(minutes: 4))))
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responder('POST /journal/j-1/desfazer', 410, {
          'mensagem': 'O prazo para desfazer já passou.',
          'regra': 'RN-121',
        });

      await abrirDetalhe(tester, api);
      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      await tester.pumpAndSettle();

      expect(find.text('O prazo para desfazer já passou.'), findsOneWidget);
      expect(find.byType(DesfazerDaFaixa), findsNothing);
      // O 410 vem também de um desfazer feito em outro lugar (RN-122): o saldo daqui está velho.
      final recusa = api.chamadas.indexOf('POST /journal/j-1/desfazer');
      expect(api.chamadas.sublist(recusa), contains('GET /devedores/dev-1'));
    });

    testWidgets('`52c` — desfeito, o botão sai mesmo que a releitura falhe', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comDesfazivel(daquiA(const Duration(minutes: 4))))
        ..responder('GET /devedores/dev-1', 500, {'mensagem': 'Falhou.'})
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      await tester.pumpAndSettle();

      expect(find.text('Pagamento desfeito'), findsOneWidget);
      expect(find.byType(DesfazerDaFaixa), findsNothing);
    });

    testWidgets('`52c` — uma falha devolve a vez: o segundo toque manda de novo', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comDesfazivel(daquiA(const Duration(minutes: 4))))
        ..responder('POST /journal/j-1/desfazer', 500, {'mensagem': 'Falhou.'})
        ..responderVazio('POST /journal/j-1/desfazer', 204)
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 45000));

      await abrirDetalhe(tester, api);
      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      await tester.pumpAndSettle();
      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      await tester.pumpAndSettle();

      expect(api.chamadas.where((c) => c == 'POST /journal/j-1/desfazer'), hasLength(2));
      expect(find.text('Pagamento desfeito'), findsOneWidget);
    });

    testWidgets(
      '`52c` — o segundo toque com o primeiro no ar não tira a faixa, que fica se ele falha',
      (tester) async {
        usarFrameDoDesign(tester);
        final api = apiComInicio()
          ..responder(
            'GET /devedores/dev-1',
            200,
            comDesfazivel(daquiA(const Duration(minutes: 4))),
          )
          ..responder('POST /journal/j-1/desfazer', 500, {'mensagem': 'Falhou.'});

        await abrirDetalhe(tester, api);
        final desfazer = api.segurar('POST /journal/j-1/desfazer');
        await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
        await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
        expect(find.byType(DesfazerDaFaixa), findsOneWidget);
        desfazer.complete();
        await tester.pumpAndSettle();

        expect(api.chamadas.where((c) => c == 'POST /journal/j-1/desfazer'), hasLength(1));
        expect(find.byType(DesfazerDaFaixa), findsOneWidget, reason: 'o caminho segue aberto');
      },
    );

    testWidgets('`52c` — a faixa que volta numa leitura velha sai no toque, sem mandar de novo', (
      tester,
    ) async {
      // A leitura velha: o servidor ainda mandando o desfazer de um journal já desfeito (a
      // corrida de AN16/AN17). O toque não pode ficar mudo.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comDesfazivel(daquiA(const Duration(minutes: 4))))
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      await tester.pumpAndSettle();
      expect(find.byType(DesfazerDaFaixa), findsOneWidget, reason: 'a releitura velha a trouxe');

      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      await tester.pumpAndSettle();
      expect(find.byType(DesfazerDaFaixa), findsNothing);
      expect(api.chamadas.where((c) => c == 'POST /journal/j-1/desfazer'), hasLength(1));
    });

    testWidgets('RN-120 — o toast de uma tela fechada, com o desfazer já no ar, não manda outro', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, comDesfazivel(daquiA(const Duration(minutes: 4))))
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      await pagarCem(tester);
      final desfazer = api.segurar('POST /journal/j-1/desfazer');
      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: find.byType(ToastDoTeo), matching: find.text('Desfazer')),
      );
      await tester.pump();
      desfazer.complete();
      await tester.pumpAndSettle();

      expect(api.chamadas.where((c) => c == 'POST /journal/j-1/desfazer'), hasLength(1));
    });

    testWidgets('RN-120 — o toast da tela velha e a pílula da reaberta mandam um desfazer só', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, comDesfazivel(daquiA(const Duration(minutes: 4))))
        ..responderVazio('POST /journal/j-1/desfazer', 204);

      await abrirDetalhe(tester, api);
      await pagarCem(tester);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      final desfazer = api.segurar('POST /journal/j-1/desfazer');
      await tester.tap(
        find.descendant(of: find.byType(ToastDoTeo), matching: find.text('Desfazer')),
      );
      await tester.pump();
      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      desfazer.complete();
      await tester.pumpAndSettle();

      expect(api.chamadas.where((c) => c == 'POST /journal/j-1/desfazer'), hasLength(1));
      expect(find.text('Pagamento desfeito'), findsOneWidget);
      expect(find.text('O prazo para desfazer já passou.'), findsNothing);
    });

    testWidgets('RN-121 — "Desfazer" fora do prazo, já no Início, também avisa', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responder('POST /journal/j-1/desfazer', 410, {
          'mensagem': 'O prazo para desfazer já passou.',
          'regra': 'RN-121',
        });

      await abrirDetalhe(tester, api);
      await pagarCem(tester);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();

      expect(find.text('O prazo para desfazer já passou.'), findsOneWidget);
      expect(find.text('Pagamento desfeito'), findsNothing);
    });

    testWidgets('RN-121 — "Desfazer" fora do prazo avisa, em vez de sumir', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
        ..responder('POST /journal/j-1/desfazer', 410, {
          'mensagem': 'O prazo para desfazer já passou.',
          'regra': 'RN-121',
        });

      await abrirDetalhe(tester, api);
      await pagarCem(tester);
      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();

      expect(find.text('O prazo para desfazer já passou.'), findsOneWidget);
    });

    testWidgets('1t — quitar com o pagamento leva à comemoração', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado(quitou: true))
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 0));

      await abrirDetalhe(tester, api);
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '45000');
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      expect(find.text('Dívida quitada!'), findsOneWidget);
    });

    testWidgets('cobrar abre o WhatsApp com a mensagem pronta', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Cobrar pelo WhatsApp'));
      await tester.pumpAndSettle();

      expect(montado.saidas.mensagens.single, contains('Oi Carlos!'));
    });

    testWidgets('4e — o menu edita a dívida', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('PATCH /dividas/div-1', 200, {'devedor': detalhe(), 'desfazer': null})
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirDetalhe(tester, api);
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();

      expect(find.text('Editar dívida'), findsWidgets);
      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('PATCH /dividas/div-1'));
    });

    testWidgets('4c — apagar passa pela confirmação que nomeia a perda', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responderVazio('DELETE /devedores/dev-1', 204);

      await abrirDetalhe(tester, api);
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar dívida'));
      await tester.pumpAndSettle();

      expect(find.text('Tem certeza?'), findsOneWidget);
      expect(find.textContaining('Não dá pra desfazer'), findsOneWidget);

      await tester.tap(find.text('Apagar dívida').last);
      await tester.pumpAndSettle();

      // Era a única dívida: a pessoa vai junto e a tela volta para o Início — sem isso ela
      // ficaria no banco sem aparecer em tela nenhuma.
      expect(api.chamadas, contains('DELETE /devedores/dev-1'));
      expect(find.text('Quem me deve'), findsOneWidget);
    });

    testWidgets('4c — com duas dívidas, apagar uma pergunta qual e mantém a pessoa', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final duas = detalhe(
        dividas: [
          divida(),
          divida(id: 'div-2', valor: 30000, saldo: 30000),
        ],
      );
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, duas)
        ..responderVazio('DELETE /dividas/div-2', 204)
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirDetalhe(tester, api);
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar dívida'));
      await tester.pumpAndSettle();

      // O desenho não previu a escolha; sem ela, a segunda dívida era inalcançável.
      expect(find.text('Apagar qual dívida?'), findsOneWidget);
      await tester.tap(find.text('Conserto do carro').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar dívida').last);
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('DELETE /dividas/div-2'));
      expect(find.text('Registrar pagamento'), findsOneWidget);
    });

    testWidgets('desistir da confirmação não apaga nada', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirDetalhe(tester, api);
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar dívida'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(api.chamadas, isNot(contains('DELETE /dividas/div-1')));
    });

    testWidgets('quitar pelo menu encerra com o que já foi pago', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /dividas/div-1/quitar', 200, pagamentoRegistrado(quitou: true))
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 0));

      await abrirDetalhe(tester, api);
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marcar como quitada'));
      await tester.pumpAndSettle();

      // RN-055 — o item do menu encerra **esta** dívida; quem quita tudo é o rodapé (RN-056).
      expect(api.chamadas, contains('POST /dividas/div-1/quitar'));
      expect(find.text('Dívida quitada'), findsOneWidget);
    });

    testWidgets('quitar recusado vira aviso, não "Dívida quitada"', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /dividas/div-1/quitar', 422, {
          'mensagem': 'Essa dívida já estava quitada.',
          'campo': null,
          'regra': 'RN-055',
        });

      await abrirDetalhe(tester, api);
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marcar como quitada'));
      await tester.pumpAndSettle();

      expect(find.text('Essa dívida já estava quitada.'), findsOneWidget);
      expect(find.text('Dívida quitada'), findsNothing);
    });

    testWidgets('erro ao carregar o detalhe mostra 1m e tenta de novo', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 500, {'detail': 'Internal Server Error'})
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirDetalhe(tester, api);
      expect(find.text('Ops, algo deu errado'), findsOneWidget);

      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.text('Registrar pagamento'), findsOneWidget);
    });
  });

  group('ajustes e conta', () {
    Future<void> abrirAjustes(WidgetTester tester, ApiDeTeste api, {VoidCallback? aoSair}) async {
      await tester.pumpWidget(montar(api, aoSair: aoSair).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
    }

    testWidgets('o toggle salva e volta sozinho se a chamada falhar', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('PATCH /configuracoes', 500, {'detail': 'Internal Server Error'});

      await abrirAjustes(tester, api);
      await tester.tap(find.text('Lembretes de cobrança'));
      await tester.pumpAndSettle();

      expect(api.corpos.last['lembrete_atraso'], false);

      // Falhou: o interruptor volta a ligado, para a tela não mentir sobre o que está salvo.
      final linha = tester.widget<LinhaComToggle>(
        find.ancestor(
          of: find.text('Lembretes de cobrança'),
          matching: find.byType(LinhaComToggle),
        ),
      );
      expect(linha.ligado, isTrue);
    });

    testWidgets('RN-149 — escolher a aparência salva na conta', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('PATCH /configuracoes', 200, {
          'perfil': perfil(tema: 'escuro'),
          'journal_id': null,
        });

      await abrirAjustes(tester, api);
      await tester.tap(find.text('Escuro'));
      await tester.pumpAndSettle();

      expect(api.corpos.last['tema'], 'escuro');
      // Só a aparência: os interruptores vão nulos, e RN-149 os deixa como estão.
      expect(api.corpos.last['lembrete_atraso'], isNull);
      expect(api.corpos.last['lembrete_diario'], isNull);
    });

    testWidgets('RN-149 — tocar na pele que já está escolhida não chama o servidor', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await abrirAjustes(tester, api);
      await tester.tap(find.text('Sistema'));
      await tester.pumpAndSettle();

      // Sem roteiro para o PATCH: se a tela chamasse, o teste morreria na chamada não prevista.
      expect(api.chamadas, isNot(contains('PATCH /configuracoes')));
    });

    testWidgets('RN-149 — aparência que não salva volta à pele anterior', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('PATCH /configuracoes', 500, {'detail': 'Internal Server Error'});

      await abrirAjustes(tester, api);
      await tester.tap(find.text('Escuro'));
      await tester.pumpAndSettle();

      // A tela não mente sobre o que está salvo: o segmentado volta para "Sistema", e a pessoa
      // fica sabendo por quê.
      final escolha = tester.widget<EscolhaDeAparencia>(find.byType(EscolhaDeAparencia));
      expect(escolha.escolhido, ThemeMode.system);
      expect(find.textContaining('nuvem'), findsWidgets);
    });

    ThemeMode peleNaTela(WidgetTester tester) =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;

    testWidgets('RN-145 — o número de relatórios vem da conta, não da tela', (tester) async {
      // A ligação `perfil.relatoriosNoMes → TelaAssinaturaAtiva` é uma linha só, e é a única
      // que faz o número ser real. Trocá-la por um literal deixava toda a suíte verde, porque
      // os testes de tela montavam a `12b` com o número na mão.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true, relatorios: 7));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await rolarAteVer(tester, find.text('Gerenciar assinatura'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gerenciar assinatura'));
      await tester.pumpAndSettle();

      expect(find.text('7 relatórios gerados este mês'), findsOneWidget);
    });

    testWidgets('RN-149 — mexer num lembrete depois não desfaz a aparência', (tester) async {
      // O perfil em memória guardava o `tema` da abertura, e `_mudarLembretes` o remontava com
      // esse valor velho. A raiz sincroniza a pele pelo perfil, então o toque no interruptor
      // devolvia o app ao tema anterior — sem erro nenhum, e corrompendo o cache junto.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('PATCH /configuracoes', 200, {
          'perfil': perfil(tema: 'escuro'),
          'journal_id': null,
        });

      await abrirAjustes(tester, api);
      await tester.tap(find.text('Escuro'));
      await tester.pumpAndSettle();
      expect(peleNaTela(tester), ThemeMode.dark);

      // O que segura a regra: o perfil em memória passa a ser o que o servidor devolveu. Sem
      // isto ele guarda o tema da abertura, e qualquer remontagem — um toque num interruptor —
      // o devolve para a raiz, que repinta o app com a pele velha.
      final container = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
      expect(container.read(perfilProvider)!.tema, 'escuro');

      api.responder('PATCH /configuracoes', 200, {
        'perfil': perfil(tema: 'escuro', diario: true),
        'journal_id': 'j1',
      });
      await tester.tap(find.text('Lembretes de cobrança'));
      // Sem `pumpAndSettle`: o defeito acontecia **antes** da resposta chegar. A tela remonta o
      // perfil na hora, para o interruptor mexer sem esperar a rede, e era essa remontagem que
      // carregava o tema velho. Esperar a resposta esconderia a piscada.
      await tester.pump();
      expect(peleNaTela(tester), ThemeMode.dark);

      await tester.pumpAndSettle();
      expect(peleNaTela(tester), ThemeMode.dark);
    });

    testWidgets('RN-149 — servidor que ignora o campo não passa por salvo', (tester) async {
      // Um servidor anterior a RN-149 descarta `tema` do pedido e responde 200. A escolha
      // morreria no cofre, e a primeira recarga de perfil a desfaria sem nada dizer.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('PATCH /configuracoes', 200, {'perfil': perfil(), 'journal_id': null});

      await abrirAjustes(tester, api);
      await tester.tap(find.text('Escuro'));
      await tester.pumpAndSettle();

      expect(peleNaTela(tester), ThemeMode.system);
      expect(find.textContaining('aparência'), findsWidgets);
    });

    testWidgets('9b — sair limpa a sessão', (tester) async {
      usarFrameDoDesign(tester);
      var saiu = false;
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responderVazio('POST /auth/sair', 204);

      await abrirAjustes(tester, api, aoSair: () => saiu = true);
      await tester.tap(find.text('Sair da conta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sair'));
      await tester.pumpAndSettle();

      expect(saiu, isTrue);
    });

    testWidgets('9b — servidor fora não prende ninguém na conta', (tester) async {
      usarFrameDoDesign(tester);
      var saiu = false;
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('POST /auth/sair', 503, {
          'mensagem': 'fora do ar',
          'campo': null,
          'regra': null,
        });

      await abrirAjustes(tester, api, aoSair: () => saiu = true);
      await tester.tap(find.text('Sair da conta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sair'));
      await tester.pumpAndSettle();

      // Quem pediu para sair, sai: a sessão local vai embora mesmo sem resposta da nuvem.
      expect(saiu, isTrue);
    });

    testWidgets('9a — alterar senha manda a atual e a nova, e guarda o par novo', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('PATCH /auth/senha', 200, {
          'token_de_acesso': 'acesso-novo',
          'token_de_renovacao': 'renovacao-nova',
          'expira_em': '2026-08-27T13:30:00Z',
        });
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alterar senha'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'senha-boa');
      await tester.enterText(find.byType(TextField).last, 'nova-senha');
      await tester.pump();
      await tester.tap(find.text('Salvar nova senha'));
      await tester.pumpAndSettle();

      expect(api.corpos.last['senha_atual'], 'senha-boa');
      expect(api.corpos.last['nova_senha'], 'nova-senha');
      expect(find.text('Lembretes de cobrança'), findsOneWidget);

      // RN-105 derruba todas as sessões: sem guardar o par que veio na resposta, a próxima
      // renovação expulsaria quem acabou de trocar a senha.
      expect(await montado.cofre.ler('token_de_acesso'), 'acesso-novo');
      expect(await montado.cofre.ler('token_de_renovacao'), 'renovacao-nova');
    });

    testWidgets('9c — excluir conta pede a senha e sai', (tester) async {
      usarFrameDoDesign(tester);
      var saiu = false;
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responderVazio('POST /auth/conta/excluir', 204);

      await abrirAjustes(tester, api, aoSair: () => saiu = true);
      await tester.tap(find.text('Excluir conta'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'senha-boa');
      await tester.pump();
      await tester.tap(find.text('Excluir minha conta'));
      await tester.pumpAndSettle();
      await rolarAteVer(tester, find.text('Excluir minha conta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir minha conta').last);
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('POST /auth/conta/excluir'));
      expect(api.corpos.last['senha'], 'senha-boa');
      expect(saiu, isTrue);
    });

    testWidgets('1l — os links do rodapé abrem no navegador', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Termos de Uso'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Termos de Uso'));
      await tester.pumpAndSettle();

      expect(montado.saidas.enderecos.single, contains('termos'));

      // O Play exige a exclusão fora do app, e o desenho a quer linkada aqui também (`12f`).
      await tester.tap(find.text('Excluir conta pelo site'));
      await tester.pumpAndSettle();
      expect(montado.saidas.enderecos.last, contains('excluir-conta'));
    });
  });

  group('Pro', () {
    testWidgets('2a — assinar valida a compra no servidor (RN-140)', (tester) async {
      usarFrameDoDesign(tester);
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        tokenDaCompra: 'token-do-play',
      );
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('POST /assinatura/validar', 200, perfil(pro: true));

      final montado = montar(api, loja: loja);
      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Experimentar 1 mês grátis'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      // O preço do card de `1l` é o que a loja informou — não um "R$ 7,99" escrito no app, que
      // mentiria em outro país ou depois de um reajuste.
      expect(find.text(r'depois R$ 7,99/mês · cancele pelo Google Play'), findsOneWidget);

      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();

      // Abriu `2a`; o segundo toque é o da tela do plano.
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();

      expect(loja.compras, 1);
      expect(api.corpos.last['token_de_compra'], 'token-do-play');
      // Virou Pro: a tela troca para `12b`.
      expect(find.textContaining('Você é Pro, Marina'), findsOneWidget);
      // E só depois o Play fica sabendo da entrega.
      expect(loja.concluidas, ['token-do-play']);
      // A compra foi aberta em nome da conta do Me Deve que está dentro (RN-140).
      expect(loja.conta, perfil()['id']);
    });

    Future<void> abrirOPlano(WidgetTester tester) async {
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
    }

    Future<void> assinarNoPlano(WidgetTester tester) async {
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
    }

    testWidgets('RN-140 — servidor fora: a compra não é confirmada ao Play', (tester) async {
      usarFrameDoDesign(tester);
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        tokenDaCompra: 'token-do-play',
      );
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        // O Google já cobrou; o servidor não respondeu.
        ..responder('POST /assinatura/validar', 503, {'mensagem': 'fora do ar'});

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await abrirOPlano(tester);
      await assinarNoPlano(tester);

      expect(find.text('fora do ar'), findsOneWidget);
      // Sem a confirmação, o Play devolve a compra na próxima abertura — e, se o servidor nunca
      // a validar, reembolsa em três dias. Confirmar aqui deixaria a pessoa cobrada e sem Pro.
      expect(loja.concluidas, isEmpty);
    });

    testWidgets('RN-140 — a compra que o app não confirmou volta na abertura e é validada', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      // O app morreu entre a cobrança e a resposta: o Play ainda tem a compra sem confirmação.
      // E a conta tem outra compra, de outro produto, que não é da conta do Me Deve decidir.
      final loja = LojaDeTeste(
        restauradas: [
          compraDoPlay(PurchaseStatus.purchased, produto: 'outro_produto', token: 'outro'),
          compraDoPlay(PurchaseStatus.purchased),
        ],
      );
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('POST /assinatura/validar', 200, perfil(pro: true));

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();

      expect(api.corpos.map((c) => c['token_de_compra']), ['token-do-play']);
      expect(loja.concluidas, ['token-do-play']);
    });

    testWidgets('RN-140 — assinante em dia não reconfere a cada abertura', (tester) async {
      usarFrameDoDesign(tester);
      // A restauração devolve a assinatura já confirmada; o servidor já sabe dela.
      final loja = LojaDeTeste(
        restauradas: [compraDoPlay(PurchaseStatus.restored, aConfirmar: false)],
      );
      // O roteiro explícito: `apiComInicio` já responde o primeiro perfil sem Pro.
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 200, perfil(pro: true));

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();

      expect(loja.restauracoes, 1);
      expect(api.chamadas, isNot(contains('POST /assinatura/validar')));
    });

    testWidgets('2a — pagamento pendente: aviso neutro e botão desligado', (tester) async {
      usarFrameDoDesign(tester);
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        aoAbrir: [compraDoPlay(PurchaseStatus.pending, aConfirmar: false)],
      );
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await abrirOPlano(tester);
      await assinarNoPlano(tester);

      expect(
        find.text('Pagamento em análise pelo Google. O Pro liga sozinho quando for aprovado.'),
        findsOneWidget,
      );
      // Tocar de novo abriria uma segunda compra por cima da que o Google ainda analisa.
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      expect(loja.compras, 1);

      // Dias depois, o Google aprova — com a tela aberta ou não, o vigia valida e confirma.
      api.responder('POST /assinatura/validar', 200, perfil(pro: true));
      loja.emitir([compraDoPlay(PurchaseStatus.purchased)]);
      await tester.pumpAndSettle();

      expect(find.textContaining('Você é Pro, Marina'), findsOneWidget);
      expect(loja.concluidas, ['token-do-play']);
    });

    testWidgets('RN-140 — recusa definitiva do servidor é confirmada ao Play e explicada', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        tokenDaCompra: 'token-do-play',
      );
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('POST /assinatura/validar', 422, {
          'mensagem': 'Essa compra já está ligada a outra conta.',
          'campo': 'token_de_compra',
          'regra': 'RN-140',
        });

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await abrirOPlano(tester);
      await assinarNoPlano(tester);

      expect(find.text('Essa compra já está ligada a outra conta.'), findsOneWidget);
      // A resposta foi dada: sem confirmar, o Play voltaria com ela a cada abertura.
      expect(loja.concluidas, ['token-do-play']);
    });

    testWidgets('2a — a folha que nem abre diz o que houve e libera o botão', (tester) async {
      usarFrameDoDesign(tester);
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        falhaAoAbrir: StateError('o Google Play não devolveu o produto'),
      );
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await abrirOPlano(tester);
      await assinarNoPlano(tester);

      // A mesma tela de servidor fora (RN-160) que qualquer falha sem forma conhecida mostra —
      // e o botão volta: preso no spinner, não havia como tentar de novo.
      expect(find.textContaining('Não conseguimos falar com a nuvem'), findsOneWidget);
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      expect(loja.compras, 2);
    });

    testWidgets('2a — recusa do Play é confirmada, e só "já assina" pede a restauração', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      // Cartão recusado: o Play nomeia o produto e pede a confirmação do evento.
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        aoAbrir: [compraDoPlay(PurchaseStatus.error)],
      );
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await abrirOPlano(tester);
      await assinarNoPlano(tester);

      expect(loja.concluidas, ['token-do-play']);
      expect(loja.restauracoes, 1);
      expect(api.chamadas, isNot(contains('POST /assinatura/validar')));
    });

    testWidgets('RN-140 — pendente que volta na restauração continua pendente', (tester) async {
      usarFrameDoDesign(tester);
      // Pix ainda não pago, app reaberto. O plugin entrega a compra como `restored`; o
      // adaptador devolve o estado real. Lida como paga, ia ao servidor, voltava recusada e era
      // confirmada ao Play ainda pendente.
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        restauradas: [compraDoPlay(PurchaseStatus.pending)],
      );
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await abrirOPlano(tester);

      expect(
        find.text('Pagamento em análise pelo Google. O Pro liga sozinho quando for aprovado.'),
        findsOneWidget,
      );
      expect(api.chamadas, isNot(contains('POST /assinatura/validar')));
      expect(loja.concluidas, isEmpty);
    });

    testWidgets('RN-140 — restauração recusada que ninguém pediu não vira erro na tela', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      // A conta Google do aparelho assina para outra conta do Me Deve.
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        restauradas: [compraDoPlay(PurchaseStatus.purchased, aConfirmar: false)],
      );
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('POST /assinatura/validar', 422, {
          'mensagem': 'Essa compra já está ligada a outra conta.',
          'campo': 'token_de_compra',
          'regra': 'RN-140',
        });

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await abrirOPlano(tester);

      expect(find.text('Essa compra já está ligada a outra conta.'), findsNothing);
    });

    testWidgets('restauração que falha não derruba a abertura do app', (tester) async {
      usarFrameDoDesign(tester);
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
      )..falhaAoRestaurar = StateError('restore_transactions_failed');
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();

      expect(loja.restauracoes, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('2a — resposta "comprado" sem produto também libera o botão', (tester) async {
      usarFrameDoDesign(tester);
      // OK com a lista vazia: o plugin a entrega como `purchased` sem produto.
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        aoAbrir: [compraDoPlay(PurchaseStatus.purchased, produto: '', aConfirmar: false)],
      );
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await abrirOPlano(tester);
      await assinarNoPlano(tester);
      await assinarNoPlano(tester);

      expect(loja.compras, 2);
      expect(api.chamadas, isNot(contains('POST /assinatura/validar')));
    });

    testWidgets('2a — "já assina" com a restauração vazia não deixa o botão girando', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      // O Billing caiu na hora de restaurar, ou devolveu a lista vazia: nenhum evento chega.
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        aoAbrir: [
          compraDoPlay(
            PurchaseStatus.error,
            produto: '',
            aConfirmar: false,
            erro: IAPError(
              source: 'google_play',
              code: 'purchase_error',
              message: 'BillingResponse.itemAlreadyOwned',
            ),
          ),
        ],
      );
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await abrirOPlano(tester);
      await assinarNoPlano(tester);
      await assinarNoPlano(tester);

      expect(loja.compras, 2);
    });

    testWidgets('RN-140 — compra de outra conta do Me Deve não é confirmada ao Play', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      // Marina assinou com o servidor fora e saiu; Bob entrou no mesmo aparelho. A compra é
      // dela: confirmada por Bob, Marina perderia o reembolso automático se não voltasse.
      final loja = LojaDeTeste(restauradas: [compraDoPlay(PurchaseStatus.purchased)]);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('POST /assinatura/validar', 422, {
          'mensagem': 'Essa compra foi feita por outra conta do Me Deve.',
          'campo': 'conta',
          'regra': 'RN-140',
        });

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('POST /assinatura/validar'));
      expect(loja.concluidas, isEmpty);
    });

    testWidgets('2a — sem o perfil da abertura, a tela do plano o busca antes de assinar', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        tokenDaCompra: 'token-do-play',
      );
      // A leitura da abertura falhou (a casca a engole); a de `2a` também; a do toque, não.
      final api = ApiDeTeste()
        ..responder('GET /configuracoes', 503, {'mensagem': 'fora', 'campo': null, 'regra': null})
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('POST /assinatura/validar', 200, perfil(pro: true));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cofreProvider.overrideWithValue(cofre),
            clienteHttpProvider.overrideWithValue(api.cliente),
            enderecoProvider.overrideWithValue('http://teste'),
            lojaProvider.overrideWithValue(loja),
          ],
          child: MaterialApp(theme: construirTema(), home: const FluxoDoPro()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();

      // Sem a busca, "Tente de novo" voltava para sempre: nada em `2a` lia o perfil.
      expect(loja.compras, 1);
      expect(loja.conta, perfil()['id']);
      expect(find.textContaining('Você é Pro, Marina'), findsOneWidget);
    });

    testWidgets('2a — dois toques enquanto o perfil chega abrem uma compra só', (tester) async {
      usarFrameDoDesign(tester);
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
      );
      final api = ApiDeTeste()
        ..responder('GET /configuracoes', 503, {'mensagem': 'fora', 'campo': null, 'regra': null})
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cofreProvider.overrideWithValue(cofre),
            clienteHttpProvider.overrideWithValue(api.cliente),
            enderecoProvider.overrideWithValue('http://teste'),
            lojaProvider.overrideWithValue(loja),
          ],
          child: MaterialApp(theme: construirTema(), home: const FluxoDoPro()),
        ),
      );
      await tester.pumpAndSettle();
      // A rede está lenta: a leitura do perfil fica no ar entre os dois toques.
      api.segurar('GET /configuracoes');
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pump();
      await tester.tap(find.text('Experimentar 1 mês grátis'), warnIfMissed: false);
      await tester.pump();
      api.soltar('GET /configuracoes');
      await tester.pumpAndSettle();

      expect(loja.compras, 1);
    });

    group('o vigia sem a tela', () {
      ProviderContainer recipiente(ApiDeTeste api, LojaDeTeste loja) {
        final cofre = CofreEmMemoria()
          ..gravar('token_de_acesso', 'a')
          ..gravar('token_de_renovacao', 'r');
        final container = ProviderContainer(
          overrides: [
            cofreProvider.overrideWithValue(cofre),
            clienteHttpProvider.overrideWithValue(api.cliente),
            enderecoProvider.overrideWithValue('http://teste'),
            lojaProvider.overrideWithValue(loja),
          ],
        );
        addTearDown(container.dispose);
        return container;
      }

      for (final (status, corpo) in [
        (200, perfil(pro: true)),
        (503, <String, Object?>{'mensagem': 'fora do ar', 'campo': null, 'regra': null}),
      ]) {
        test(
          'RN-140 — sair durante a validação ($status) não mexe na conta de quem entra',
          () async {
            final api = ApiDeTeste()..responder('POST /assinatura/validar', status, corpo);
            api.segurar('POST /assinatura/validar');
            final loja = LojaDeTeste(restauradas: [compraDoPlay(PurchaseStatus.purchased)]);
            final container = recipiente(api, loja);
            container.read(perfilProvider.notifier).state = Perfil.fromJson(perfil())!;

            await container.read(vigiaDeComprasProvider).iniciar();
            await pumpEventQueue();
            expect(api.chamadas, ['POST /assinatura/validar']);

            // Sair, como `app.dart` faz, com a validação ainda no ar.
            container.read(perfilProvider.notifier).state = null;
            container.invalidate(vigiaDeComprasProvider);
            api.soltar('POST /assinatura/validar');
            await pumpEventQueue();

            expect(container.read(perfilProvider), isNull);
            // E a compra fica sem confirmação: volta na próxima abertura, com a conta certa dentro.
            expect(loja.concluidas, isEmpty);
            // E o vigia novo não herda o erro da validação do vigia velho.
            expect(container.read(vigiaDeComprasProvider).erro, isNull);
          },
        );
      }

      test('uma compra por vez, venha o pedido de onde vier', () async {
        final loja = LojaDeTeste(
          oferecida: const OfertaDoPro(id: 'pro_mensal', preco: 'x'),
        );
        final container = recipiente(ApiDeTeste(), loja);
        container.read(perfilProvider.notifier).state = Perfil.fromJson(perfil())!;
        final vigia = container.read(vigiaDeComprasProvider);
        const oferta = OfertaDoPro(id: 'pro_mensal', preco: 'x');

        // O segundo pedido chega com a folha do primeiro ainda aberta.
        await Future.wait([vigia.assinar(oferta), vigia.assinar(oferta)]);

        expect(loja.compras, 1);
      });

      test('RN-140 — sem perfil carregado, a compra não abre sem dono', () async {
        final loja = LojaDeTeste(
          oferecida: const OfertaDoPro(id: 'pro_mensal', preco: 'x'),
        );
        final container = recipiente(ApiDeTeste(), loja);

        final vigia = container.read(vigiaDeComprasProvider);
        await vigia.assinar(const OfertaDoPro(id: 'pro_mensal', preco: 'x'));

        expect(loja.compras, 0);
        expect(vigia.erro, 'Não conseguimos carregar a sua conta. Tente de novo.');
      });
    });

    testWidgets('1l e 2a — quem já usou o mês grátis não o vê prometido', (tester) async {
      usarFrameDoDesign(tester);
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99', mesGratis: false),
      );
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await rolarAteVer(tester, find.text('Assinar o Pro'));
      await tester.pumpAndSettle();

      // O card de `1l`: sem o selo, sem o "depois", sem a promessa no botão.
      expect(find.text('1º MÊS GRÁTIS'), findsNothing);
      expect(find.text(r'R$ 7,99/mês · cancele pelo Google Play'), findsOneWidget);

      await tester.tap(find.text('Assinar o Pro'));
      await tester.pumpAndSettle();

      // E `2a` também: a faixa sem a oferta, o botão sem o mês grátis.
      expect(find.text('1º MÊS GRÁTIS'), findsNothing);
      expect(find.text('Assinar o Pro'), findsOneWidget);
      expect(find.textContaining('mês grátis'), findsNothing);
    });

    testWidgets('2a — a conta do Google que já assina restaura em vez de comprar', (tester) async {
      usarFrameDoDesign(tester);
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        aoAbrir: [
          compraDoPlay(
            PurchaseStatus.error,
            produto: '',
            aConfirmar: false,
            erro: IAPError(
              source: 'google_play',
              code: 'purchase_error',
              message: 'BillingResponse.itemAlreadyOwned',
            ),
          ),
        ],
      );
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await abrirOPlano(tester);
      // A compra que a conta Google já tem — ligada a outra conta do Me Deve.
      loja.restauradas = [compraDoPlay(PurchaseStatus.purchased, aConfirmar: false)];
      api.responder('POST /assinatura/validar', 422, {
        'mensagem': 'Essa compra já está ligada a outra conta.',
        'campo': 'token_de_compra',
        'regra': 'RN-140',
      });
      await assinarNoPlano(tester);

      // Uma na abertura do app, outra porque o Play disse que a conta já tem o Pro.
      expect(loja.restauracoes, 2);
      // E aqui a pessoa pediu: a recusa é explicada, em vez de o botão só parar de girar.
      expect(find.text('Essa compra já está ligada a outra conta.'), findsOneWidget);
    });

    testWidgets('sem loja no aparelho, a tela diz o porquê', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Experimentar 1 mês grátis'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();

      expect(
        find.text('A loja do Google Play não está disponível neste aparelho.'),
        findsOneWidget,
      );
    });

    testWidgets('12b — assinante vê a assinatura e o atalho do Play', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 200, perfil(pro: true, carencia: true))
        ..responder('GET /configuracoes', 200, perfil(pro: true, carencia: true));
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();

      // Assinante não vê o convite: no lugar dele, o card da assinatura ativa. Ele fica
      // depois do bloco "Seus dados" de `25a`, então a lista rola até lá primeiro.
      await rolarAteVer(tester, find.text('Me Deve Pro'));
      expect(find.text('Experimentar 1 mês grátis'), findsNothing);
      expect(find.text('Me Deve Pro'), findsOneWidget);
      expect(find.text('Não conseguimos cobrar — atualize o pagamento no Play'), findsOneWidget);

      await tester.tap(find.text('Me Deve Pro'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Você é Pro, Marina'), findsOneWidget);
      expect(find.text('Gerenciar no Google Play'), findsOneWidget);
    });
  });

  group('Téo', () {
    Future<void> abrirTeo(
      WidgetTester tester,
      ApiDeTeste api, {
      Escuta? escuta,
      Loja? loja,
      bool comConvite = true,
    }) async {
      await tester.pumpWidget(montar(api, escuta: escuta, loja: loja).arvore);
      await tester.pumpAndSettle();
      // Toca na dica da barra, não no botão de microfone: sem permissão o botão dá lugar à
      // pílula de `12c`, e a barra inteira continua sendo o caminho para a conversa.
      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      await tester.pumpAndSettle();

      // Sem Pro e com a conversa vazia, o convite de `4f` abre antes; entrar nela é o primeiro
      // toque. Quem já tem histórico não vê convite nenhum (RN-144). O helper assere os dois
      // casos: com um `if` aqui, todo teste passaria com ou sem o convite na tela.
      if (comConvite) {
        expect(find.text('Usar comando grátis'), findsOneWidget);
        await tester.tap(find.text('Usar comando grátis'));
        await tester.pumpAndSettle();
      } else {
        expect(find.text('Usar comando grátis'), findsNothing);
      }
    }

    testWidgets('3b — a conversa carrega e a mensagem vai e volta', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaDoTeo())
        ..responder(
          'POST /teo/mensagens',
          200,
          respostaDoTeo([
            {'tipo': 'texto', 'texto': 'O Carlos ainda deve R\$ 450,00.'},
            {'tipo': 'devedor', 'devedor': carlosNaLista},
          ], restantes: 2),
        );

      await abrirTeo(tester, api);
      expect(find.text('2 de 3 comandos grátis hoje'), findsNothing);

      await tester.enterText(find.byType(TextField), 'Quanto o Carlos me deve?');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Enviar'));
      await tester.pumpAndSettle();

      expect(find.text('Quanto o Carlos me deve?'), findsOneWidget);
      expect(find.text(r'O Carlos ainda deve R$ 450,00.'), findsOneWidget);
      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text('1 de 3 comandos grátis hoje'), findsOneWidget);
    });

    testWidgets('RN-171 — a proposta só executa no toque', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaDoTeo())
        ..responder(
          'POST /teo/mensagens',
          200,
          respostaDoTeo([
            {'tipo': 'texto', 'texto': 'Entendi assim — confere?'},
            {
              'tipo': 'proposta',
              'titulo': 'Entendi assim — confere?',
              'detalhe': 'Bianca Ramos',
              'proposta_id': 'p-1',
              'rotulo_da_acao': 'Criar dívida',
              'campos': [
                {'rotulo': 'Valor', 'valor': r'R$ 80,00', 'nota': null},
              ],
            },
          ], restantes: 2),
        )
        ..responder(
          'POST /teo/propostas/p-1/confirmar',
          200,
          respostaDoTeo([
            {'tipo': 'texto', 'texto': 'Pronto — anotei a dívida de Bianca Ramos.'},
          ], restantes: 2),
        );

      await abrirTeo(tester, api);
      await tester.enterText(find.byType(TextField), 'Bianca pegou 80');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Enviar'));
      await tester.pumpAndSettle();

      expect(find.text('Bianca Ramos'), findsOneWidget);
      expect(api.chamadas, isNot(contains('POST /teo/propostas/p-1/confirmar')));

      await tester.tap(find.text('Criar dívida'));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('POST /teo/propostas/p-1/confirmar'));
      expect(find.text('Pronto — anotei a dívida de Bianca Ramos.'), findsOneWidget);
      // O card usado sai da conversa.
      expect(find.text('Criar dívida'), findsNothing);
    });

    testWidgets('`22a` — o disco abre a conversa, e falar é o botão de dentro', (tester) async {
      usarFrameDoDesign(tester);
      final escuta = EscutaDeTeste(texto: 'Carlos pagou cem');
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaDoTeo(restantes: null, pro: true));

      await tester.pumpWidget(montar(api, escuta: escuta).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      await tester.pumpAndSettle();

      // O disco leva a `3b`, com o histórico — não direto ao microfone: quem ainda não assina
      // precisa ver o convite de `4f` antes, e `12c` pede que o Téo funcione inteiro por texto.
      expect(find.text('TÉO ESTÁ OUVINDO…'), findsNothing);
      expect(find.byType(TextField), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Falar com o Téo'));
      await tester.pumpAndSettle();
      expect(find.text('TÉO ESTÁ OUVINDO…'), findsOneWidget);
      expect(find.text('"Carlos pagou cem"'), findsOneWidget);
    });

    testWidgets('4d — "Compartilhar" manda o PDF do mês pela folha do sistema', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /teo/mensagens',
          200,
          conversaDoTeo(
            mensagens: [
              {
                'id': 'm-0',
                'papel': 'teo',
                'texto': 'Prontinho.',
                'blocos': [
                  {
                    'tipo': 'feito',
                    'titulo': 'PDF de agosto pronto',
                    'detalhe': r'12 pagamentos · R$ 320 recebidos',
                    'rotulo_da_acao': 'Compartilhar',
                    'exportacao': {'ano': 2026, 'mes': 8},
                  },
                ],
              },
            ],
            restantes: null,
            pro: true,
          ),
        )
        ..responder('GET /exportacoes/mensal.pdf?ano=2026&mes=8', 200, {
          'nome': 'agosto-2026-historico.pdf',
          'tipo': 'application/pdf',
          'conteudo_base64': base64Encode(utf8.encode('o PDF de agosto')),
          'resumo': r'12 pagamentos · R$ 320 recebidos',
        });
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tocarNoTeo(tester);

      expect(find.text('PDF de agosto pronto'), findsOneWidget);
      await tester.tap(find.text('Compartilhar'));
      await tester.pumpAndSettle();

      final enviado = montado.saidas.arquivos.single;
      expect(enviado.nome, 'agosto-2026-historico.pdf');
      expect(enviado.tipo, 'application/pdf');
      // O PDF do mês é o arquivo em si, sem mensagem de cobrança de ninguém.
      expect(enviado.texto, isNull);
    });

    testWidgets('4d — falha ao buscar o PDF vira uma fala do Téo', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /teo/mensagens',
          200,
          conversaDoTeo(
            mensagens: [
              {
                'id': 'm-0',
                'papel': 'teo',
                'texto': 'Prontinho.',
                'blocos': [
                  {
                    'tipo': 'feito',
                    'titulo': 'PDF de agosto pronto',
                    'detalhe': r'12 pagamentos · R$ 320 recebidos',
                    'rotulo_da_acao': 'Compartilhar',
                    'exportacao': {'ano': 2026, 'mes': 8},
                  },
                ],
              },
            ],
            restantes: null,
            pro: true,
          ),
        )
        ..responder('GET /exportacoes/mensal.pdf?ano=2026&mes=8', 503, {'mensagem': 'fora do ar'});
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tocarNoTeo(tester);

      await tester.tap(find.text('Compartilhar'));
      await tester.pumpAndSettle();

      expect(montado.saidas.arquivos, isEmpty);
      // O Téo conta o que houve na própria conversa, em vez de a tela virar um erro.
      expect(find.text('fora do ar'), findsOneWidget);
    });

    testWidgets('4b — "Ver na lista" abre quem acabou de entrar', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /teo/mensagens',
          200,
          conversaDoTeo(
            mensagens: [
              {
                'id': 'm-0',
                'papel': 'teo',
                'texto': 'Pronto — anotei a dívida de Carlos Silva.',
                'blocos': [
                  {
                    'tipo': 'feito',
                    'titulo': 'Dívida criada',
                    'detalhe': 'Carlos já aparece na sua lista',
                    'rotulo_da_acao': 'Ver na lista',
                    'devedor': carlosNaLista,
                  },
                ],
              },
            ],
          ),
        )
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tocarNoTeo(tester);

      expect(find.text('Dívida criada'), findsOneWidget);
      expect(find.text('Carlos já aparece na sua lista'), findsOneWidget);

      await tester.tap(find.text('Ver na lista'));
      await tester.pumpAndSettle();
      expect(find.text('Registrar pagamento'), findsOneWidget);
    });

    testWidgets('"Corrigir" descarta a proposta sem chamar nada', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /teo/mensagens',
          200,
          conversaDoTeo(
            mensagens: [
              {
                'id': 'm-0',
                'papel': 'teo',
                'texto': 'Entendi assim — confere?',
                'blocos': [
                  {
                    'tipo': 'proposta',
                    'detalhe': 'Bianca Ramos',
                    'proposta_id': 'p-1',
                    'rotulo_da_acao': 'Criar dívida',
                    'campos': <Object>[],
                  },
                ],
              },
            ],
          ),
        );

      await abrirTeo(tester, api, comConvite: false);
      await tester.tap(find.text('Corrigir'));
      await tester.pumpAndSettle();

      expect(find.text('Criar dívida'), findsNothing);
      expect(api.chamadas, isNot(contains('POST /teo/propostas/p-1/confirmar')));
    });

    testWidgets('RN-144 — o 4º comando abre o convite de 4f', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaDoTeo(restantes: 1))
        ..responder('POST /teo/mensagens', 402, {
          'mensagem': 'Seus comandos grátis de hoje acabaram.',
          'campo': null,
          'regra': 'RN-144',
        });

      await abrirTeo(tester, api);
      await tester.enterText(find.byType(TextField), 'oi');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Enviar'));
      await tester.pumpAndSettle();

      expect(find.text('Assinar Pro · 1 mês grátis'), findsOneWidget);
      expect(find.text('Seus comandos grátis de hoje acabaram'), findsOneWidget);
    });

    testWidgets('4f — a resposta do Play que chega com o convite aberto o corrige', (tester) async {
      usarFrameDoDesign(tester);
      // O convite de entrada abre assim que a conversa chega — antes, às vezes, do Play.
      final resposta = Completer<OfertaDoPro?>();
      final loja = LojaQueDemora(resposta.future);
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaDoTeo());

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      await tester.pumpAndSettle();
      expect(find.text('Assinar Pro · 1 mês grátis'), findsOneWidget);

      resposta.complete(const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99', mesGratis: false));
      await tester.pumpAndSettle();

      // O sheet é outra rota: sem o notificador, a promessa ficava enquanto ele estivesse aberto.
      expect(find.text('Usar comando grátis'), findsOneWidget);
      expect(find.textContaining('mês grátis'), findsNothing);
    });

    testWidgets('4f — quem já usou o mês grátis não o vê prometido no convite', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaDoTeo(restantes: 1))
        ..responder('POST /teo/mensagens', 402, {
          'mensagem': 'Seus comandos grátis de hoje acabaram.',
          'campo': null,
          'regra': 'RN-144',
        });
      // O Google não oferece o teste a esta conta: a folha cobraria na hora.
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99', mesGratis: false),
      );

      await abrirTeo(tester, api, loja: loja);
      await tester.enterText(find.byType(TextField), 'oi');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Enviar'));
      await tester.pumpAndSettle();

      // O convite abriu, e nada promete o mês grátis: "Assinar Pro" é o botão dele e a pílula
      // do cabeçalho do Téo (`12c`), que já dizia isso.
      expect(find.text('Usar comando grátis'), findsOneWidget);
      expect(find.text('Assinar Pro'), findsNWidgets(2));
      expect(find.textContaining('mês grátis'), findsNothing);
    });

    testWidgets('RN-145 — o 402 do Pro não zera os comandos grátis', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaDoTeo())
        ..responder('POST /teo/mensagens', 402, {
          'mensagem': 'Isso faz parte do Me Deve Pro.',
          'campo': null,
          'regra': 'RN-145',
        });

      await abrirTeo(tester, api);
      await tester.enterText(find.byType(TextField), 'me manda o PDF de agosto');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Enviar'));
      await tester.pumpAndSettle();

      // Pedir um recurso do Pro não gasta comando: o contador continua onde estava, e a
      // conversa segue — o convite de `4f` é para quando os três acabam (RN-144).
      expect(find.text('Isso faz parte do Me Deve Pro.'), findsOneWidget);
      expect(find.text('Seus comandos grátis de hoje acabaram'), findsNothing);
      // Nenhum comando gasto: o contador continua em "0 de 3", não em "3 de 3".
      expect(find.text('0 de 3 comandos grátis hoje'), findsOneWidget);
    });

    testWidgets('4f — sem comando sobrando, o convite abre já na entrada', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaDoTeo(restantes: 0));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tocarNoTeo(tester);

      expect(find.text('Seus comandos grátis de hoje acabaram'), findsOneWidget);
      expect(find.text('Assinar Pro · 1 mês grátis'), findsOneWidget);
    });

    testWidgets('12c — sem microfone, o disco continua o mic e pede permissão', (tester) async {
      // O disco verde é sempre o microfone: o Téo é agente de voz. Virando teclado, ele
      // oferecia o que o campo de texto ao lado já oferece, e escondia a permissão que falta.
      usarFrameDoDesign(tester);
      final escuta = EscutaDeTeste(tem: false);
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaDoTeo());

      await abrirTeo(tester, api, escuta: escuta);
      expect(find.bySemanticsLabel('Digitar'), findsNothing);
      expect(find.bySemanticsLabel('Falar com o Téo'), findsWidgets);

      await tester.tap(find.bySemanticsLabel('Falar com o Téo').last);
      await tester.pumpAndSettle();
      expect(find.text('Deixa o Téo ouvir você?'), findsOneWidget);

      await tester.tap(find.text('Permitir'));
      await tester.pumpAndSettle();
      expect(escuta.preparos, 1);
    });

    testWidgets('3c — o que foi dito vira mensagem', (tester) async {
      usarFrameDoDesign(tester);
      final escuta = EscutaDeTeste(texto: 'Anota que o Carlos pagou cem');
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaDoTeo())
        ..responder(
          'POST /teo/mensagens',
          200,
          respostaDoTeo([
            {'tipo': 'texto', 'texto': 'Anotado!'},
          ], restantes: 2),
        );

      await abrirTeo(tester, api, escuta: escuta);
      await tester.tap(find.bySemanticsLabel('Falar com o Téo'));
      await tester.pumpAndSettle();

      expect(find.text('TÉO ESTÁ OUVINDO…'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Enviar o que eu falei'));
      await tester.pumpAndSettle();

      expect(find.text('Anota que o Carlos pagou cem'), findsOneWidget);
      expect(find.text('Anotado!'), findsOneWidget);
    });
  });

  group('caminhos de erro e voltas', () {
    testWidgets('11c — erro ao listar quitados mostra 1m e tenta de novo', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/quitados', 500, {'detail': 'Internal Server Error'})
        ..responder('GET /devedores/quitados', 200, quitadosCom([carlosNaLista]));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Quitados, 1'));
      await tester.pumpAndSettle();

      expect(find.text('Ops, algo deu errado'), findsOneWidget);
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.text('Carlos Silva'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      // `27a` — o link virou o terceiro chip do topo.
      expect(find.text('Quitados · 1 →'), findsOneWidget);
    });

    testWidgets('45g — erro no resumo explica e tenta de novo', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /resumo/extrato', 500, {'detail': 'Internal Server Error'})
        ..responder('GET /resumo/extrato', 200, extrato);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resumo'));
      await tester.pumpAndSettle();

      expect(find.text('Não conseguimos carregar o resumo'), findsOneWidget);
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.text('Recebi em outubro'), findsOneWidget);
    });

    testWidgets('45a — a linha do extrato abre a pessoa', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /resumo/extrato', 200, extrato)
        ..responder('GET /devedores/dev-ana', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resumo'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ana Paula'));
      await tester.pumpAndSettle();

      expect(find.text('Registrar pagamento'), findsOneWidget);

      // De volta, o extrato é pedido de novo: o que se registrou no detalhe tem de aparecer, e
      // a linha vermelha não pode levar a um atraso que já não existe.
      // O voltar do sistema, como no aparelho.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(api.chamadas.where((c) => c == 'GET /resumo/extrato'), hasLength(2));
    });

    testWidgets('45a — escolher outro mês troca os números do mês', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /resumo/extrato', 200, extrato);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resumo'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('julho de 2026'));
      await tester.pumpAndSettle();
      expect(find.text('Recebi em julho'), findsOneWidget);
      expect(find.text('Nada aconteceu em julho'), findsOneWidget);
    });

    testWidgets('1l — erro ao carregar ajustes mostra 1m', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 500, {'detail': 'Internal Server Error'})
        ..responder('GET /configuracoes', 500, {'detail': 'Internal Server Error'})
        ..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();

      expect(find.text('Ops, algo deu errado'), findsOneWidget);
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.text('Lembretes de cobrança'), findsOneWidget);
    });

    testWidgets('1g — erro de validação aparece embaixo do campo', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('POST /dividas', 422, {
          'mensagem': 'Digite um valor maior que zero',
          'campo': 'valor_centavos',
          'regra': 'RN-021',
        });

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Nova dívida'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Bianca');
      await tester.enterText(find.byType(TextField).at(1), '8000');
      await tester.pump();
      await tester.tap(find.text('Salvar dívida'));
      await tester.pumpAndSettle();

      expect(find.text('Digite um valor maior que zero'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Carlos Silva'), findsOneWidget);
    });

    testWidgets('pagamento recusado pelo servidor vira aviso, não tela branca', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 422, {
          'mensagem': 'Essa dívida já foi quitada em outro aparelho.',
          'campo': null,
          'regra': 'RN-082',
        });

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      // Valor dentro do saldo: a recusa tem de vir do servidor, senão o teste passaria pela
      // validação local e não provaria nada sobre o 422.
      // O campo do sheet, e não o da observação que está atrás dele.
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('POST /devedores/dev-1/pagamentos'));
      expect(find.text('Essa dívida já foi quitada em outro aparelho.'), findsOneWidget);
      // O sheet continua aberto, com o valor digitado onde estava: fechar jogaria fora o que a
      // pessoa acabou de escrever, e a recusa viraria um toast solto (`11b`, `12d`).
      expect(find.text('Confirmar pagamento'), findsOneWidget);
      expect(find.text(r'R$ 100,00'), findsWidgets);
    });

    testWidgets('acima do saldo, a recusa é local e o servidor nem é chamado', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '50000');
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      // RN-084 — o teto é o saldo em aberto; nada sai do aparelho.
      expect(find.text(r'Maior que os R$ 450 em aberto — confere o valor?'), findsOneWidget);
      expect(api.chamadas, isNot(contains('POST /devedores/dev-1/pagamentos')));
    });

    testWidgets('fechar o sheet de pagamento sem confirmar não chama nada', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();

      // Toque no véu fecha o sheet.
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();

      expect(api.chamadas, isNot(contains('POST /devedores/dev-1/pagamentos')));
    });

    testWidgets('7c — o pagamento escolhe de qual dívida abater', (tester) async {
      usarFrameDoDesign(tester);
      final duas = detalhe(
        dividas: [
          divida(),
          divida(id: 'div-2', valor: 30000, saldo: 30000),
        ],
      );
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, duas)
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, duas);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();

      // `7c` — os chips de "Abater de" aparecem quando há mais de uma dívida em aberto.
      // Os chips de `7c` ficam no sheet; o da dívida mais antiga é o primeiro deles.
      await tester.tap(
        find
            .descendant(of: find.byType(ChipMeDeve), matching: find.textContaining('Conserto'))
            .first,
      );
      await tester.pump();
      // O campo do sheet, e não o da observação que está atrás dele.
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      expect(api.corpos.last['divida_id'], 'div-1');
    });

    testWidgets('editar com erro do servidor mantém a tela e avisa', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('PATCH /dividas/div-1', 422, {
          'mensagem': r'Já recebeu R$ 150,00 desta dívida',
          'campo': 'valor_centavos',
          'regra': 'RN-110',
        });

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      expect(find.text(r'Já recebeu R$ 150,00 desta dívida'), findsOneWidget);
      expect(find.text('Salvar alterações'), findsOneWidget);
    });

    testWidgets('apagar pela tela de edição volta para o detalhe', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responderVazio('DELETE /devedores/dev-1', 204);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Apagar esta dívida'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar dívida').last);
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('DELETE /devedores/dev-1'));
      expect(find.text('Quem me deve'), findsOneWidget);
    });

    testWidgets('escolher a data do pagamento passa pelo calendário', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Quando?'));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarDatePicker), findsOneWidget);

      // Escolhe o dia 20 de agosto de 2026 e confirma o calendário.
      await tester.tap(find.text('20'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // O campo do sheet, e não o da observação que está atrás dele.
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      // A data escolhida é a que vai no pedido — não o dia de hoje (RN-031, que é quem manda na
      // data do pagamento).
      expect(api.corpos.last['pago_em'], '2026-08-20');
    });
  });

  group('cantos do detalhe', () {
    testWidgets('7b — dívida quitada aparece como "quitada" na lista', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /devedores/dev-1',
          200,
          detalhe(
            dividas: [
              divida(saldo: 45000),
              divida(id: 'div-2', valor: 20000, saldo: 0, status: 'quitada'),
            ],
          ),
        );

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      expect(find.text('quitada'), findsOneWidget);
    });

    testWidgets('1i — dívida sem observação vira "Dívida de DD/MM" no chip de escolha', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /devedores/dev-1',
          200,
          detalhe(
            dividas: [
              divida(saldo: 45000, descricao: ''),
              divida(id: 'div-2', valor: 20000, saldo: 20000, descricao: null),
            ],
          ),
        );

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();

      // Sem descrição o chip diz "Dívida" e a data do empréstimo, que separa uma da outra (a
      // regra do rateio dirigido é RN-085, mas o rótulo é decisão de tela). Uma das duas tem
      // descrição vazia e a outra nula — os dois lados da guarda.
      expect(find.textContaining(RegExp(r'^Dívida de \d{2}/\d{2} ·')), findsNWidgets(2));
    });

    testWidgets('pessoa sem dívida nenhuma: o menu não tem o que escolher', (tester) async {
      usarFrameDoDesign(tester);
      // RN-111 — editar mexe na dívida, não na pessoa: sem dívida nenhuma não há o que
      // escolher, e o menu tem de voltar sem estourar. (RN-132 é a contagem do Resumo, e não
      // tem nada a ver com este menu.)
      final semDividas = detalhe()..['dividas'] = <Object>[];
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, semDividas);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();

      expect(find.text('Editar qual dívida?'), findsNothing);
      expect(find.text('Carlos Silva'), findsOneWidget);
    });
  });

  group('RN-162 — "Falar com o suporte" em toda tela de erro', () {
    /// Duas falhas seguidas na mesma tela: é a segunda que faz o botão aparecer (`1m`).
    Future<void> conferirSuporte(
      WidgetTester tester,
      ApiDeTeste api,
      Future<void> Function(WidgetTester) chegarNaTela, {
      String titulo = 'Ops, algo deu errado',
    }) async {
      usarFrameDoDesign(tester);
      final montado = montar(api);
      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await chegarNaTela(tester);

      // A primeira falha é só `1m`: sem esta metade, o teste passaria com o botão aparecendo
      // desde sempre, e RN-162 ("a partir da segunda falha seguida") não estaria verificada.
      expect(find.text(titulo), findsOneWidget);
      expect(find.text('Falar com o suporte'), findsNothing);

      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();

      expect(find.text('Falar com o suporte'), findsOneWidget);
      await tester.tap(find.text('Falar com o suporte'));
      await tester.pumpAndSettle();
      expect(montado.saidas.enderecos.single, contains('suporte'));
    }

    ApiDeTeste comFalhaEm(String rota, {int vezes = 2}) {
      final api = ApiDeTeste()..responder('GET /configuracoes', 200, perfil());
      if (rota != 'GET /devedores') api.responder('GET /devedores', 200, lista);
      for (var i = 0; i < vezes; i++) {
        api.responder(rota, 503, {'mensagem': 'fora do ar', 'campo': null, 'regra': null});
      }
      return api;
    }

    testWidgets('Início', (tester) async {
      await conferirSuporte(tester, comFalhaEm('GET /devedores'), (_) async {});
    });

    testWidgets('Quitados', (tester) async {
      final api = comFalhaEm('GET /devedores/quitados');
      await conferirSuporte(tester, api, (tester) async {
        await tester.tap(find.textContaining('Quitados ·'));
        await tester.pumpAndSettle();
      });
    });

    testWidgets('Resumo', (tester) async {
      final api = comFalhaEm('GET /resumo/extrato');
      // `45g` — o Resumo tem o erro dele, com as abas por baixo.
      await conferirSuporte(tester, api, (tester) async {
        await tester.tap(find.text('Resumo'));
        await tester.pumpAndSettle();
      }, titulo: 'Não conseguimos carregar o resumo');
    });

    testWidgets('Téo', (tester) async {
      final api = comFalhaEm('GET /teo/mensagens');
      await conferirSuporte(tester, api, tocarNoTeo);
    });

    testWidgets('detalhe da pessoa', (tester) async {
      final api = comFalhaEm('GET /devedores/dev-1');
      await conferirSuporte(tester, api, (tester) async {
        await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
        await tester.pumpAndSettle();
      });
    });
  });

  group('respostas sem corpo e desistências', () {
    testWidgets('pagamento com 204 não inventa toast', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responderVazio('POST /devedores/dev-1/pagamentos', 204)
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      // O campo do sheet, e não o da observação que está atrás dele.
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      // Sem corpo não há o que anunciar nem o que desfazer — e a tela continua de pé.
      expect(find.text('Desfazer'), findsNothing);
      expect(find.text('Carlos Silva'), findsOneWidget);
    });

    testWidgets('2a — desistir da compra no Play não valida nada', (tester) async {
      usarFrameDoDesign(tester);
      // A loja devolve `null`: a pessoa fechou a folha do Google Play.
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
      );
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Experimentar 1 mês grátis'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();

      expect(loja.compras, 1);
      expect(api.chamadas, isNot(contains('POST /assinatura/validar')));
      expect(find.text('Experimentar 1 mês grátis'), findsOneWidget);
    });
  });

  group('RN-072 — a lista pagina', () {
    testWidgets('chegar no fim traz a levada seguinte', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, paginaCom([carlosNaLista], cursor: 'dev-1'))
        ..responder(
          'GET /devedores?cursor=dev-1',
          200,
          paginaCom([outroNaLista('dev-2', 'Bruna Lima')]),
        );

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      // O rodapé de carregamento é construído junto com o fim da lista e dispara a busca.
      expect(api.chamadas, contains('GET /devedores?cursor=dev-1'));
      expect(find.text('Bruna Lima'), findsOneWidget);
      expect(find.text('Carlos Silva'), findsOneWidget);
    });

    testWidgets('RN-182 — a levada seguinte não apaga os chips do topo', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, paginaCom([carlosNaLista], cursor: 'dev-1'))
        ..responder(
          'GET /devedores?cursor=dev-1',
          200,
          paginaCom([outroNaLista('dev-2', 'Bruna Lima')]),
        );

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      // As contagens vêm em toda página; remontar a lista sem copiá-las as jogava no zero do
      // cliente gerado, e os dois chips **sumiam** ao rolar até o fim — com o filtro ligado,
      // some junto o único caminho de volta para a lista inteira.
      expect(find.text('Bruna Lima'), findsOneWidget);
      expect(find.text('Atrasados · 1'), findsOneWidget);
      expect(find.text('Em dia · 2'), findsOneWidget);
    });

    testWidgets('a levada velha não reescreve a lista já filtrada', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, paginaCom([carlosNaLista], cursor: 'dev-1'))
        ..responder(
          'GET /devedores?cursor=dev-1',
          200,
          paginaCom([outroNaLista('dev-2', 'Bruna Lima')]),
        )
        ..responder('GET /devedores?filtro=atrasados', 200, paginaCom([carlosNaLista]));

      final segurada = api.segurar('GET /devedores?cursor=dev-1');
      await tester.pumpWidget(montar(api).arvore);
      // Com a levada presa, o esqueleto de `11a` pulsa para sempre e `pumpAndSettle` não volta.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // Com a paginação no ar, a pessoa toca no chip: a lista filtrada chega e a tela fica
      // certa. Só então a levada antiga responde.
      await tester.tap(find.text('Atrasados · 1'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Bruna Lima'), findsNothing);

      segurada.complete();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // A resposta que já não é a mais recente não escreve nada: sem isso a lista voltava
      // inteira com o chip aceso, dizendo que estava filtrada.
      expect(find.text('Bruna Lima'), findsNothing);
      expect(find.text('Carlos Silva'), findsOneWidget);
    });

    testWidgets('a levada velha que falha também não mexe na tela', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, paginaCom([carlosNaLista], cursor: 'dev-1'))
        ..responder('GET /devedores?cursor=dev-1', 500, {'detail': 'Internal Server Error'})
        ..responder('GET /devedores?filtro=atrasados', 200, paginaCom([carlosNaLista]));

      final segurada = api.segurar('GET /devedores?cursor=dev-1');
      await tester.pumpWidget(montar(api).arvore);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('Atrasados · 1'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      segurada.complete();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // O aviso de "não deu para carregar mais" é de uma lista que já não está na tela.
      expect(find.textContaining('Não deu para carregar'), findsNothing);
      expect(find.text('Carlos Silva'), findsOneWidget);
    });

    testWidgets('sem cursor, nenhuma levada extra é pedida', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio();

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      expect(api.chamadas.where((c) => c.startsWith('GET /devedores?')), isEmpty);
    });

    testWidgets('enquanto uma levada está no ar, o rodapé não pede outra', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, paginaCom([carlosNaLista], cursor: 'dev-1'))
        ..responder(
          'GET /devedores?cursor=dev-1',
          200,
          paginaCom([outroNaLista('dev-2', 'Bruna Lima')], cursor: 'dev-2'),
        )
        ..responder(
          'GET /devedores?cursor=dev-2',
          200,
          paginaCom([outroNaLista('dev-3', 'Caio Prado')]),
        );
      api.segurar('GET /devedores?cursor=dev-1');

      await tester.pumpWidget(montar(api).arvore);
      await tester.pump();
      await tester.pump();

      // O esqueleto do rodapé é reconstruído a cada quadro e volta a pedir; a levada em voo é
      // uma só.
      await tester.pump();
      await tester.pump();
      expect(api.chamadas.where((c) => c == 'GET /devedores?cursor=dev-1').length, 1);

      api.soltar('GET /devedores?cursor=dev-1');
      await tester.pumpAndSettle();
      expect(find.text('Caio Prado'), findsOneWidget);
    });

    testWidgets('levada sem corpo também vira "Tentar de novo"', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, paginaCom([carlosNaLista], cursor: 'dev-1'))
        ..responderVazio('GET /devedores?cursor=dev-1', 204);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text('Tentar de novo'), findsOneWidget);
    });

    testWidgets('levada que falha deixa a lista de pé e oferece tentar de novo', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, paginaCom([carlosNaLista], cursor: 'dev-1'))
        ..responder('GET /devedores?cursor=dev-1', 503, {
          'mensagem': 'fora do ar',
          'campo': null,
          'regra': null,
        })
        ..responder(
          'GET /devedores?cursor=dev-1',
          200,
          paginaCom([outroNaLista('dev-2', 'Bruna Lima')]),
        );

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      // A falha de uma levada não derruba `5a` para `1m`: o que já veio continua na tela.
      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text('Ops, algo deu errado'), findsNothing);

      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.text('Bruna Lima'), findsOneWidget);
    });
  });

  group('Pro e anúncios', () {
    testWidgets('erro ao validar a compra aparece na tela do plano', (tester) async {
      usarFrameDoDesign(tester);
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        tokenDaCompra: 'token-do-play',
      );
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('POST /assinatura/validar', 503, {
          'mensagem': 'Não conseguimos falar com o Google Play agora.',
          'campo': null,
          'regra': 'RN-140',
        });

      await tester.pumpWidget(montar(api, loja: loja).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Experimentar 1 mês grátis'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();

      expect(find.text('Não conseguimos falar com o Google Play agora.'), findsOneWidget);
    });

    testWidgets('12b — assinante gerencia no Play e volta', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /teo/mensagens', 200, conversaDoTeo(restantes: null, pro: true));
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();

      // Sem convite em Ajustes, o caminho do assinante para `12b` é o cabeçalho do Téo.
      await tocarNoTeo(tester);
      expect(find.text('incluído no Pro'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      expect(find.text('Experimentar 1 mês grátis'), findsNothing);
    });

    // `1j` é a tela da rede, não uma tela nossa: o que é do app é **quando** o intersticial é
    // pedido (RN-151) e para quem ele nunca é pedido (RN-152). Não há widget de `1j` para
    // desenhar, e é por isso que ele não tem golden nem teste de layout.
    testWidgets('RN-151 — `1j` é pedido no 3º pagamento, depois de confirmar', (tester) async {
      usarFrameDoDesign(tester);
      final anuncios = AnunciosDeTeste();
      final api = apiComInicio();
      for (var i = 0; i < 3; i++) {
        api
          ..responder('GET /devedores/dev-1', 200, detalhe())
          ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
          ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
          ..responder('GET /devedores', 200, lista);
      }

      await tester.pumpWidget(montar(api, anuncios: anuncios).arvore);
      await tester.pumpAndSettle();

      for (var i = 1; i <= 3; i++) {
        await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Registrar pagamento'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, '1000');
        await tester.pump();
        await tester.tap(find.text('Confirmar pagamento'));
        await tester.pumpAndSettle();

        if (i < 3) {
          expect(anuncios.intersticiais, 0);
          await tester.tap(find.bySemanticsLabel('Voltar'));
          await tester.pumpAndSettle();
        }
      }

      // Só no terceiro, e depois da ação: o anúncio nunca é pedido antes de anotar.
      expect(anuncios.intersticiais, 1);
      expect(find.text('Registrar pagamento'), findsOneWidget);
    });

    testWidgets('`52a` — o toast do pagamento só aparece quando o anúncio fecha', (tester) async {
      // Contando por baixo do anúncio, o "Desfazer" sumia antes de a pessoa vê-lo.
      usarFrameDoDesign(tester);
      final anuncios = AnunciosDeTeste()..fechar = Completer<void>();
      final api = apiComInicio();
      for (var i = 0; i < 3; i++) {
        api
          ..responder('GET /devedores/dev-1', 200, detalhe())
          ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
          ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
          ..responder('GET /devedores', 200, lista);
      }

      await tester.pumpWidget(montar(api, anuncios: anuncios).arvore);
      await tester.pumpAndSettle();
      for (var i = 1; i <= 3; i++) {
        await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Registrar pagamento'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).first, '1000');
        await tester.pump();
        await tester.tap(find.text('Confirmar pagamento'));
        await tester.pumpAndSettle();
        if (i < 3) {
          await tester.tap(find.bySemanticsLabel('Voltar'));
          await tester.pumpAndSettle();
        }
      }

      expect(anuncios.intersticiais, 1);
      expect(find.text('Desfazer'), findsNothing, reason: 'o anúncio ainda cobre a tela');
      anuncios.fechar!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Desfazer'), findsOneWidget);
    });

    testWidgets('RN-152 — assinante não carrega nem faixa nem intersticial', (tester) async {
      usarFrameDoDesign(tester);
      final anuncios = AnunciosDeTeste();
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000));

      await tester.pumpWidget(montar(api, anuncios: anuncios).arvore);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('faixa-inicio')), findsNothing);
      expect(anuncios.preparos, 0);
      expect(anuncios.descartes, 1);

      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '1000');
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      expect(anuncios.intersticiais, 0);
    });

    testWidgets('5a — a faixa mostra o criativo quando ele carrega', (tester) async {
      usarFrameDoDesign(tester);
      final anuncios = AnunciosDeTeste();
      final api = apiComInicio();

      await tester.pumpWidget(montar(api, anuncios: anuncios).arvore);
      await tester.pumpAndSettle();

      expect(anuncios.preparos, 1);
      expect(find.byKey(const Key('faixa-inicio')), findsOneWidget);
    });

    testWidgets('`12f` — o Início e o Resumo têm cada um a sua faixa', (tester) async {
      // Na troca de aba as duas telas ficam montadas juntas durante o fade. Com um anúncio só
      // para as duas, o plugin recusava o segundo `AdWidget` ("already in the Widget tree") e
      // a faixa do Resumo ficava cinza.
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /resumo/extrato', 200, extrato);

      await tester.pumpWidget(montar(api, anuncios: AnunciosDeTeste()).arvore);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('faixa-inicio')), findsOneWidget);

      await tester.tap(find.text('Resumo'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('faixa-resumo')), findsOneWidget);
      expect(find.byKey(const Key('faixa-inicio')), findsNothing);
    });
  });

  group('mais Téo', () {
    Future<void> abrirTeo(
      WidgetTester tester,
      ApiDeTeste api, {
      Escuta? escuta,
      bool comConvite = true,
    }) async {
      await tester.pumpWidget(montar(api, escuta: escuta).arvore);
      await tester.pumpAndSettle();
      // Toca na dica da barra, não no botão de microfone: sem permissão o botão dá lugar à
      // pílula de `12c`, e a barra inteira continua sendo o caminho para a conversa.
      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      await tester.pumpAndSettle();

      // Sem Pro e com a conversa vazia, o convite de `4f` abre antes; entrar nela é o primeiro
      // toque. Quem já tem histórico não vê convite nenhum (RN-144). O helper assere os dois
      // casos: com um `if` aqui, todo teste passaria com ou sem o convite na tela.
      if (comConvite) {
        expect(find.text('Usar comando grátis'), findsOneWidget);
        await tester.tap(find.text('Usar comando grátis'));
        await tester.pumpAndSettle();
      } else {
        expect(find.text('Usar comando grátis'), findsNothing);
      }
    }

    Map<String, dynamic> conversaVazia() => conversaDoTeo();

    testWidgets('erro ao abrir a conversa mostra 1m e tenta de novo', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 500, {'detail': 'Internal Server Error'})
        ..responder('GET /teo/mensagens', 200, conversaVazia());

      await abrirTeo(tester, api, comConvite: false);
      expect(find.text('Ops, algo deu errado'), findsOneWidget);

      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Usar comando grátis'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Anota que o Carlos pagou 100'), findsOneWidget);
    });

    testWidgets('falha no envio vira uma fala do Téo, não uma tela de erro', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaVazia())
        ..responder('POST /teo/mensagens', 500, {'detail': 'Internal Server Error'});

      await abrirTeo(tester, api);
      await tester.enterText(find.byType(TextField), 'oi');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Enviar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Não conseguimos falar com a nuvem'), findsOneWidget);
      expect(find.text('oi'), findsOneWidget);
    });

    testWidgets('dois toques em "Compartilhar" geram um PDF só', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /teo/mensagens',
          200,
          conversaDoTeo(
            mensagens: [
              mensagemDoTeo(
                id: 'm-1',
                papel: 'teo',
                texto: 'Prontinho.',
                blocos: [
                  {
                    'tipo': 'feito',
                    'titulo': 'PDF de agosto pronto',
                    'detalhe': r'12 pagamentos · R$ 320 recebidos',
                    'rotulo_da_acao': 'Compartilhar',
                    'exportacao': {'ano': 2026, 'mes': 8},
                  },
                ],
              ),
            ],
            restantes: null,
            pro: true,
          ),
        )
        ..responder(
          'GET /exportacoes/mensal.pdf?ano=2026&mes=8',
          200,
          arquivoExportado(nome: 'agosto.pdf'),
        );

      final montado = montar(api);
      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      await tester.pumpAndSettle();

      final pdf = api.segurar('GET /exportacoes/mensal.pdf?ano=2026&mes=8');
      await tester.tap(find.text('Compartilhar'));
      await tester.pump();
      await tester.tap(find.text('Compartilhar'), warnIfMissed: false);
      await tester.pump();
      pdf.complete();
      await tester.pumpAndSettle();

      // Um arquivo, uma folha de compartilhamento.
      expect(api.chamadas.where((c) => c.contains('mensal.pdf')), hasLength(1));
      expect(montado.saidas.arquivos, hasLength(1));
    });

    testWidgets('dois toques em "Desfazer" no card verde chamam o journal uma vez', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /teo/mensagens',
          200,
          conversaDoTeo(
            mensagens: [
              mensagemDoTeo(
                id: 'm-1',
                papel: 'teo',
                texto: 'Desliguei.',
                blocos: [
                  {
                    'tipo': 'feito',
                    'titulo': 'Lembrete diário desligado',
                    'detalhe': 'você pode ligar de novo quando quiser',
                    'journal_id': 'j-9',
                  },
                ],
              ),
            ],
            restantes: null,
            pro: true,
          ),
        )
        ..responderVazio('POST /journal/j-9/desfazer', 204);

      await abrirTeo(tester, api, comConvite: false);

      // O "Desfazer" do card verde não fica desabilitado enquanto a chamada corre: sem a trava,
      // o segundo toque voltava com 410 e o Téo dizia "o prazo já passou" logo depois de
      // "Pronto, desfeito".
      final desfazer = api.segurar('POST /journal/j-9/desfazer');
      await tester.tap(find.text('Desfazer'));
      await tester.pump();
      await tester.tap(find.text('Desfazer'), warnIfMissed: false);
      await tester.pump();
      desfazer.complete();
      await tester.pumpAndSettle();

      expect(api.chamadas.where((c) => c.contains('desfazer')), hasLength(1));
      expect(find.text('Pronto, desfeito.'), findsOneWidget);
      expect(find.textContaining('prazo'), findsNothing);
    });

    testWidgets('RN-173 — "Desfazer" no card verde chama o journal', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /teo/mensagens',
          200,
          conversaDoTeo(
            mensagens: [
              {
                'id': 'm-0',
                'papel': 'teo',
                'texto': 'Anotado!',
                'blocos': [
                  {
                    'tipo': 'feito',
                    'titulo': r'Pagamento de R$ 100,00 anotado',
                    'detalhe': r'Carlos Silva · faltam R$ 350,00',
                    'journal_id': 'j-9',
                  },
                ],
              },
            ],
          ),
        )
        ..responderVazio('POST /journal/j-9/desfazer', 204);

      await abrirTeo(tester, api, comConvite: false);
      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('POST /journal/j-9/desfazer'));
      expect(find.text('Pronto, desfeito.'), findsOneWidget);
    });

    testWidgets('desfazer fora do prazo diz o que aconteceu', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /teo/mensagens',
          200,
          conversaDoTeo(
            mensagens: [
              {
                'id': 'm-0',
                'papel': 'teo',
                'texto': 'Anotado!',
                'blocos': [
                  {
                    'tipo': 'feito',
                    'titulo': 'Anotado',
                    'detalhe': 'faltam R\$ 350',
                    'journal_id': 'j-9',
                  },
                ],
              },
            ],
          ),
        )
        ..responder('POST /journal/j-9/desfazer', 410, {
          'mensagem': 'O prazo para desfazer já passou.',
          'campo': null,
          'regra': 'RN-121',
        });

      await abrirTeo(tester, api, comConvite: false);
      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();

      expect(find.text('O prazo para desfazer já passou.'), findsOneWidget);
    });

    testWidgets('confirmar a proposta com erro não some com o card', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /teo/mensagens',
          200,
          conversaDoTeo(
            mensagens: [
              {
                'id': 'm-0',
                'papel': 'teo',
                'texto': 'Confere?',
                'blocos': [
                  {
                    'tipo': 'proposta',
                    'detalhe': 'Bianca Ramos',
                    'proposta_id': 'p-1',
                    'rotulo_da_acao': 'Criar dívida',
                    'campos': <Object>[],
                  },
                ],
              },
            ],
          ),
        )
        ..responder('POST /teo/propostas/p-1/confirmar', 404, {
          'mensagem': 'Não encontramos isso por aqui.',
          'campo': null,
          'regra': 'RN-091',
        });

      await abrirTeo(tester, api, comConvite: false);
      await tester.tap(find.text('Criar dívida'));
      await tester.pumpAndSettle();

      expect(find.text('Não encontramos isso por aqui.'), findsOneWidget);
      expect(find.text('Criar dívida'), findsOneWidget);
    });

    testWidgets('3b — o card do devedor leva ao detalhe e ao WhatsApp', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /teo/mensagens',
          200,
          conversaDoTeo(
            mensagens: [
              {
                'id': 'm-0',
                'papel': 'teo',
                'texto': 'O Carlos deve R\$ 450,00.',
                'blocos': [
                  {'tipo': 'devedor', 'devedor': carlosNaLista},
                ],
              },
            ],
          ),
        )
        ..responder('GET /devedores/dev-1', 200, detalhe());
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tocarNoTeo(tester);

      await tester.tap(find.text('Cobrar no WhatsApp'));
      await tester.pumpAndSettle();
      expect(montado.saidas.mensagens.single, contains('Oi Carlos!'));

      await tester.tap(find.text('Ver detalhe'));
      await tester.pumpAndSettle();
      expect(find.text('Registrar pagamento'), findsOneWidget);
    });

    testWidgets('4d — "Ver resumo completo" troca para a aba do Resumo', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder(
          'GET /teo/mensagens',
          200,
          conversaDoTeo(
            mensagens: [
              {
                'id': 'm-0',
                'papel': 'teo',
                'texto': 'Você recebeu R\$ 320 em agosto.',
                'blocos': [
                  {'tipo': 'resumo', 'resumo': resumo},
                ],
              },
            ],
          ),
        )
        ..responder('GET /resumo/extrato', 200, extrato);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tocarNoTeo(tester);

      await tester.tap(find.text('Ver resumo completo'));
      await tester.pumpAndSettle();

      expect(find.text('Recebi em outubro'), findsOneWidget);
    });

    testWidgets('12c — o cabeçalho sem Pro leva ao plano', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaVazia());

      await abrirTeo(tester, api);
      await tester.tap(find.text('Assinar Pro'));
      await tester.pumpAndSettle();

      expect(find.text('Experimentar 1 mês grátis'), findsOneWidget);
    });

    testWidgets('RN-140 — compra devolvida na abertura que a validação recusa diz o que houve', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('POST /assinatura/validar', 503, {
          'mensagem': 'Não conseguimos falar com o Google Play agora. Tente de novo em instantes.',
          'campo': null,
          'regra': 'RN-140',
        });
      // O que sobra de uma compra paga cuja validação não terminou: o Play a devolve sem
      // confirmação a cada abertura, até o servidor validá-la (RN-140).
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        restauradas: [compraDoPlay(PurchaseStatus.purchased)],
      );
      final montado = montar(api, loja: loja);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();

      // A falha aparece na tela. Sem isso ela sumia, e quem já tinha pago via um "Experimentar
      // 1 mês grátis" como se nada tivesse sido tentado.
      expect(
        find.text('Não conseguimos falar com o Google Play agora. Tente de novo em instantes.'),
        findsOneWidget,
      );
      // E a compra segue sem confirmação: é o que dá a próxima chance.
      expect(loja.concluidas, isEmpty);
    });

    testWidgets('3c — fechar o sheet pelo véu desliga o microfone', (tester) async {
      usarFrameDoDesign(tester);
      final escuta = EscutaDeTeste();
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaVazia());

      await abrirTeo(tester, api, escuta: escuta);
      await tester.tap(find.bySemanticsLabel('Falar com o Téo'));
      await tester.pumpAndSettle();

      // O sheet também fecha por arrasto, pelo véu e pelo "voltar" do Android — nenhum desses
      // passa pelos botões. Sem desligar no `dispose`, o motor seguia gravando com a tela fora.
      Navigator.of(tester.element(find.byType(SheetDeEscuta))).pop();
      await tester.pumpAndSettle();

      expect(escuta.cancelamentos, 1);
      expect(find.byType(SheetDeEscuta), findsNothing);
    });

    testWidgets('3c — cancelar a escuta não manda nada', (tester) async {
      usarFrameDoDesign(tester);
      final escuta = EscutaDeTeste();
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaVazia());

      await abrirTeo(tester, api, escuta: escuta);
      await tester.tap(find.bySemanticsLabel('Falar com o Téo'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Cancelar'));
      await tester.pumpAndSettle();

      expect(escuta.cancelamentos, 1);
      expect(api.chamadas, isNot(contains('POST /teo/mensagens')));
    });

    testWidgets('3c — "Aa" devolve o que já foi dito para o teclado', (tester) async {
      usarFrameDoDesign(tester);
      final escuta = EscutaDeTeste(texto: 'Carlos pagou cem');
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaVazia())
        ..responder(
          'POST /teo/mensagens',
          200,
          respostaDoTeo([
            {'tipo': 'texto', 'texto': 'Anotado!'},
          ], restantes: 2),
        );

      await abrirTeo(tester, api, escuta: escuta);
      await tester.tap(find.bySemanticsLabel('Falar com o Téo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aa'));
      await tester.pumpAndSettle();

      expect(find.text('Carlos pagou cem'), findsOneWidget);
      expect(escuta.cancelamentos, 1);
    });
  });

  group('últimos caminhos', () {
    testWidgets('11c — de Quitados dá para abrir a pessoa', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/quitados', 200, quitadosCom([carlosNaLista]))
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Quitados, 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      expect(find.text('Registrar pagamento'), findsOneWidget);
    });

    testWidgets('1h — "Marcar como quitado" no rodapé encerra a dívida', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/quitar', 200, pagamentoRegistrado(quitou: true))
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 0));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marcar como quitado'));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('POST /devedores/dev-1/quitar'));
    });

    testWidgets('quitar recusado vira aviso na tela', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/quitar', 422, {
          'mensagem': 'Não há nada em aberto para quitar',
          'campo': 'divida_id',
          'regra': 'RN-055',
        });

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marcar como quitado'));
      await tester.pumpAndSettle();

      expect(find.text('Não há nada em aberto para quitar'), findsOneWidget);
    });

    testWidgets('dois toques em "Marcar como quitado" mandam uma quitação só', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/quitar', 201, pagamentoRegistrado(quitou: true))
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 0));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      final quitar = api.segurar('POST /devedores/dev-1/quitar');
      await tester.tap(find.text('Marcar como quitado'));
      await tester.pump();
      // O segundo toque, com a primeira chamada ainda no ar, não pode virar outra quitação: ela
      // voltaria com "não há nada em aberto" e o aviso de erro tomaria o lugar do toast de
      // sucesso — levando junto o "Desfazer" da quitação que deu certo (RN-120).
      await tester.tap(find.text('Marcar como quitado'), warnIfMissed: false);
      await tester.pump();

      quitar.complete();
      await tester.pumpAndSettle();

      expect(api.chamadas.where((c) => c.endsWith('/quitar')), hasLength(1));
      expect(find.text('Carlos Silva quitado'), findsOneWidget);
      expect(find.text('Desfazer'), findsOneWidget);
    });

    testWidgets('o rodapé segue travado enquanto o detalhe novo não chega', (tester) async {
      // A escrita entrou, a recarga está no ar: o saldo na tela ainda é o velho, e um segundo
      // toque em "Marcar como quitado" não pode virar outra chamada.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/quitar', 201, pagamentoRegistrado(quitou: true))
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 0));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      api.segurar('GET /devedores/dev-1');
      await tester.tap(find.text('Marcar como quitado'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Marcar como quitado'), warnIfMissed: false);
      await tester.pump();

      api.soltar('GET /devedores/dev-1');
      await tester.pumpAndSettle();
      expect(api.chamadas.where((c) => c.endsWith('/quitar')), hasLength(1));
    });

    testWidgets('com uma ação em voo, o menu não dispara outra', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/quitar', 201, pagamentoRegistrado(quitou: true))
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 0));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      // A quitação fica em voo; o menu "⋯" continua acessível e oferece "Marcar como quitada".
      // Sem a trava, essa segunda chamada voltava com RN-055 ("não há nada em aberto para
      // quitar") e o aviso de erro tomava o lugar do toast com o "Desfazer" de RN-120.
      final quitar = api.segurar('POST /devedores/dev-1/quitar');
      await tester.tap(find.text('Marcar como quitado'));
      await tester.pump();

      // Sem `pumpAndSettle`: o botão primário está girando, e o spinner nunca assenta.
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Marcar como quitada'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      quitar.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(api.chamadas.where((c) => c.endsWith('/quitar')), hasLength(1));
      expect(find.text('Carlos Silva quitado'), findsOneWidget);
      expect(find.text('Desfazer'), findsOneWidget);
      expect(find.text('Não há nada em aberto para quitar'), findsNothing);
    });

    testWidgets('1t — o agradecimento fecha a comemoração', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado(quitou: true))
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 0));

      final montado = montar(api);
      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '45000');
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      expect(find.text('Dívida quitada!'), findsOneWidget);
      // `1t` — "quitou os R$ 450 que faltavam": o saldo encerrado, que vem do servidor. O total
      // emprestado é R$ 600 e estava aparecendo no lugar.
      // Quitou tudo: o total recebido é o valor inteiro da dívida, não o que já havia entrado
      // antes. O fixture fixava "R$ 150,00" e o teste consagrava a conta errada.
      expect(
        find.textContaining(r'Carlos quitou os R$ 450 que faltavam — R$ 600 recebidos'),
        findsOneWidget,
      );
      await tester.tap(find.text('Agradecer no WhatsApp'));
      await tester.pumpAndSettle();
      expect(find.text('Dívida quitada!'), findsNothing);

      // O botão nomeia o canal: ele abre a conversa com o agradecimento, como o de cobrança abre
      // com a cobrança. Antes o toque só fechava o sheet.
      expect(montado.saidas.mensagens.single, contains('Oi Carlos!'));
    });

    testWidgets('o toast some sozinho depois de alguns segundos', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/quitar', 200, pagamentoRegistrado(quitou: true))
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 0));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marcar como quitado'));
      await tester.pumpAndSettle();
      expect(find.text('Carlos Silva quitado'), findsOneWidget);

      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.text('Carlos Silva quitado'), findsNothing);
    });

    testWidgets('11d — a seta volta da edição sem salvar', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();

      expect(find.text('Registrar pagamento'), findsOneWidget);
      expect(api.chamadas, isNot(contains('PATCH /dividas/div-1')));
    });

    testWidgets('1g — contatos e calendário na nova dívida', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio();

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Nova dívida'));
      await tester.pumpAndSettle();

      // Sem contato escolhido, a tela segue como estava.
      await tester.tap(find.bySemanticsLabel('Escolher dos contatos'));
      await tester.pumpAndSettle();
      expect(find.text('Salvar dívida'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel(RegExp(r'^Quando emprestei:')));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarDatePicker), findsOneWidget);
      await tester.tap(find.text('Cancelar').last);
      await tester.pumpAndSettle();
      expect(find.text('Salvar dívida'), findsOneWidget);
    });

    testWidgets('1l — os outros dois links do rodapé e o toggle diário', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responderVazio('PATCH /configuracoes', 200);
      // Ligar um lembrete pede a permissão antes de salvar; o padrão dos testes a recusa.
      final montado = montar(api, lembretes: LembretesDeTeste());

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Lembrar todo dia'));
      await tester.pumpAndSettle();
      expect(api.corpos.last['lembrete_diario'], true);

      await tester.scrollUntilVisible(
        find.text('Política de Privacidade'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Política de Privacidade'));
      await tester.pumpAndSettle();
      expect(montado.saidas.enderecos.single, contains('privacidade'));
    });

    testWidgets('9b — desistir de sair mantém a sessão', (tester) async {
      usarFrameDoDesign(tester);
      var saiu = false;
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, aoSair: () => saiu = true).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sair da conta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(saiu, isFalse);
      expect(api.chamadas, isNot(contains('POST /auth/sair')));
    });

    testWidgets('9a — senha atual errada aparece no campo dela', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('PATCH /auth/senha', 401, {
          'mensagem': 'Senha incorreta',
          'campo': null,
          'regra': 'RN-105',
        });
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alterar senha'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'errada');
      await tester.enterText(find.byType(TextField).last, 'nova-senha');
      await tester.pump();
      await tester.tap(find.text('Salvar nova senha'));
      await tester.pumpAndSettle();

      expect(find.text('Senha incorreta'), findsOneWidget);

      // RN-103 — quem não lembra a senha atual sai por `11e`, com o e-mail da conta já preenchido,
      // e não por uma página de suporte.
      api.responderVazio('POST /auth/esqueci-senha', 204);
      await tester.tap(find.text('Esqueci minha senha'));
      await tester.pumpAndSettle();
      expect(find.text('Esqueceu a senha?'), findsOneWidget);
      // O campo vem preenchido: quem já está na conta não digita o próprio e-mail de novo.
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'marina@gmail.com',
      );
      expect(montado.saidas.enderecos, isEmpty);

      await tester.tap(find.text('Enviar link'));
      await tester.pumpAndSettle();
      expect(find.text('Link enviado'), findsOneWidget);

      await tester.tap(find.text('Abrir e-mail'));
      await tester.pumpAndSettle();
      expect(find.text('Alterar senha'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Lembretes de cobrança'), findsOneWidget);
    });

    testWidgets('11e dentro de `9a` — falha ao enviar aparece, e a seta volta', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('POST /auth/esqueci-senha', 503, {
          'mensagem': 'fora do ar',
          'campo': null,
          'regra': null,
        });
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alterar senha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Esqueci minha senha'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Enviar link'));
      await tester.pumpAndSettle();
      // A recusa aparece embaixo do campo, e a tela continua de pé.
      expect(find.text('fora do ar'), findsOneWidget);
      expect(find.text('Enviar link'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Alterar senha'), findsOneWidget);
    });

    testWidgets('1l — o interruptor que não gravou volta e diz por quê', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('PATCH /configuracoes', 503, {
          'mensagem': 'Não conseguimos falar com a nuvem agora.',
          'campo': null,
          'regra': null,
        });

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Lembretes de cobrança'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // O interruptor volta ao que estava — e a pessoa fica sabendo por quê. Voltar em silêncio
      // parecia o toque não ter funcionado.
      expect(tester.widget<LinhaComToggle>(find.byType(LinhaComToggle).first).ligado, isTrue);
      expect(find.text('Não conseguimos falar com a nuvem agora.'), findsOneWidget);

      // E o aviso sai sozinho, como todo toast do app (`12f`): 6 segundos.
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();
      expect(find.text('Não conseguimos falar com a nuvem agora.'), findsNothing);
    });

    testWidgets('12b — mexer num interruptor não apaga "assinante desde" nem o cancelamento', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true, cancelada: true))
        ..responder('PATCH /configuracoes', 200, {
          'lembrete_atraso': false,
          'lembrete_diario': false,
        });

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lembretes de cobrança'));
      await tester.pumpAndSettle();

      // A manchete de `12b` traz desde quando a pessoa assina. Remontar o perfil sem esse campo
      // apagava o "desde 27/08" no primeiro toque em qualquer interruptor.
      await rolarAteVer(tester, find.text('Gerenciar assinatura'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gerenciar assinatura'));
      await tester.pumpAndSettle();

      expect(find.textContaining('tudo liberado desde 27/08'), findsOneWidget);
      // RN-142 — cancelada no Play: a faixa diz até quando vale, e não promete outra cobrança.
      expect(find.text('PRO ATÉ 27/09'), findsOneWidget);
      expect(find.textContaining('PRÓXIMA COBRANÇA'), findsNothing);
    });

    testWidgets('9c — o Play exige a exclusão pelo site, e ela está linkada em Ajustes', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();

      // O link mora no rodapé de `1l` (`12f`), não dentro de `9c`: a tela de exclusão tem os
      // dois botões do desenho e mais nada.
      await tester.scrollUntilVisible(find.text('Excluir conta pelo site'), 200);
      // Mais um empurrão: o rodapé para embaixo da barra de abas, que come o toque.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir conta pelo site'));
      await tester.pumpAndSettle();
      expect(montado.saidas.enderecos.single, 'https://medeve.atoslogos.com/excluir-conta');

      await tester.tap(find.text('Excluir conta'));
      await tester.pumpAndSettle();
      expect(find.text('Excluir minha conta'), findsOneWidget);
      expect(find.text('Excluir pelo site'), findsNothing);
    });

    testWidgets('9c — senha errada na exclusão não apaga nada', (tester) async {
      usarFrameDoDesign(tester);
      var saiu = false;
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        // O que a API devolve de verdade neste caso: 422 com RN-092, a regra da exclusão de
        // conta. 401 com RN-105 é outra história — e um duplo que responde o que o servidor
        // nunca responde deixa a tela ser testada contra um servidor imaginário.
        ..responder('POST /auth/conta/excluir', 422, {
          'mensagem': 'Senha incorreta',
          'campo': 'senha',
          'regra': 'RN-092',
        });

      await tester.pumpWidget(montar(api, aoSair: () => saiu = true).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir conta'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'errada');
      await tester.pump();
      await tester.tap(find.text('Excluir minha conta'));
      await tester.pumpAndSettle();
      await rolarAteVer(tester, find.text('Excluir minha conta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir minha conta').last);
      await tester.pumpAndSettle();

      expect(saiu, isFalse);
      expect(find.text('Senha incorreta'), findsOneWidget);

      await tester.tap(find.text('Cancelar').first);
      await tester.pumpAndSettle();
      expect(find.text('Lembretes de cobrança'), findsOneWidget);
    });

    testWidgets('1m — "Falar com o suporte" abre a página', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 500, {'detail': 'Internal Server Error'})
        ..responder('GET /configuracoes', 500, {'detail': 'Internal Server Error'})
        ..responder('GET /configuracoes', 500, {'detail': 'Internal Server Error'});
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();

      expect(find.text('Falar com o suporte'), findsOneWidget);
      await tester.tap(find.text('Falar com o suporte'));
      await tester.pumpAndSettle();
      expect(montado.saidas.enderecos.single, contains('suporte'));
    });

    testWidgets('12b — sem data de início, a manchete perde o rabo', (tester) async {
      usarFrameDoDesign(tester);
      // Assinatura antiga, de antes de o servidor guardar a data de início.
      final semData = perfil(pro: true)..['assinante_desde'] = null;
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, semData)
        ..responder('GET /configuracoes', 200, semData);
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await rolarAteVer(tester, find.text('Gerenciar assinatura'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gerenciar assinatura'));
      await tester.pumpAndSettle();

      // Sem data, a manchete fica só com o nome — e não com "desde —".
      expect(find.text('Você é Pro, Marina'), findsOneWidget);
      expect(find.textContaining('tudo liberado desde'), findsNothing);
    });

    testWidgets('9a — o assinante abre "Alterar senha" e volta para Ajustes', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 200, perfil(pro: true));
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alterar senha'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Lembretes de cobrança'), findsOneWidget);
    });

    testWidgets('4f — do convite dá para assinar ou usar o comando grátis', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaDoTeo(restantes: 0))
        ..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tocarNoTeo(tester);

      // RN-144 — sem comando sobrando o botão fica inerte: nada é enviado e o convite continua
      // na tela. O caminho é assinar.
      expect(find.text('Seus comandos grátis de hoje acabaram'), findsOneWidget);
      await tester.tap(find.text('Usar comando grátis'));
      await tester.pumpAndSettle();
      expect(api.chamadas, isNot(contains('POST /teo/mensagens')));
      expect(find.text('Assinar Pro · 1 mês grátis'), findsOneWidget);

      await tester.tap(find.text('Assinar Pro · 1 mês grátis'));
      await tester.pumpAndSettle();
      expect(find.text('Experimentar 1 mês grátis'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Fale ou digite…'), findsOneWidget);
    });

    testWidgets('12c — "Prefiro digitar" fecha o pedido de microfone', (tester) async {
      usarFrameDoDesign(tester);
      final escuta = EscutaDeTeste(tem: false);
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaDoTeo());

      await tester.pumpWidget(montar(api, escuta: escuta).arvore);
      await tester.pumpAndSettle();
      // Toca na dica da barra, não no botão de microfone: sem permissão o botão dá lugar à
      // pílula de `12c`, e a barra inteira continua sendo o caminho para a conversa.
      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Usar comando grátis'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Falar com o Téo').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prefiro digitar'));
      await tester.pumpAndSettle();

      expect(escuta.preparos, 0);
      expect(find.text('Fale ou digite…'), findsOneWidget);
    });
  });

  group('fechando as pontas', () {
    testWidgets('4f — sem Pro, a conversa começa pelo convite', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaDoTeo());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tocarNoTeo(tester);

      expect(find.text('0 de 3 comandos grátis usados'), findsOneWidget);
      await tester.tap(find.text('Usar comando grátis'));
      await tester.pumpAndSettle();

      expect(find.text('Fale ou digite…'), findsOneWidget);
    });

    testWidgets('assinante entra direto na conversa, sem convite', (tester) async {
      usarFrameDoDesign(tester);
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /teo/mensagens', 200, conversaDoTeo(restantes: null, pro: true));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tocarNoTeo(tester);

      expect(find.text('Usar comando grátis'), findsNothing);
      expect(find.text('incluído no Pro'), findsOneWidget);
    });

    testWidgets('1g — o contato escolhido preenche o nome', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio();

      await tester.pumpWidget(montar(api, agenda: const AgendaComContato('Bianca Ramos')).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Nova dívida'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Escolher dos contatos'));
      await tester.pumpAndSettle();

      expect(find.text('Bianca Ramos'), findsOneWidget);
    });

    testWidgets('12b — gerenciar no Play e voltar', (tester) async {
      usarFrameDoDesign(tester);
      final loja = LojaDeTeste(
        oferecida: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        tokenDaCompra: 'token-do-play',
      );
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('POST /assinatura/validar', 200, perfil(pro: true))
        ..responder('GET /configuracoes', 200, perfil(pro: true));
      final montado = montar(api, loja: loja);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Experimentar 1 mês grátis'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await rolarAteVer(tester, find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Gerenciar no Google Play'));
      await tester.pumpAndSettle();
      expect(montado.saidas.enderecos.single, contains('play.google.com'));

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      // Voltou para Ajustes, agora sem o convite: quem assina não vê oferta.
      expect(find.text('Experimentar 1 mês grátis'), findsNothing);
    });

    testWidgets('9c — a seta volta da exclusão', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir conta'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Lembretes de cobrança'), findsOneWidget);
    });
  });

  group('1l — lembretes de cobrança', () {
    // RN-148 — enquanto não existe FCM, o lembrete é local e é reagendado a cada abertura, a
    // partir do que a lista trouxe. É por isso que abrir o Início já sincroniza o agendamento.
    testWidgets('RN-148 — o que a lista trouxe vira o lembrete, a cada abertura', (tester) async {
      usarFrameDoDesign(tester);
      final lembretes = LembretesDeTeste();
      final api = apiComInicio();

      await tester.pumpWidget(montar(api, lembretes: lembretes).arvore);
      await tester.pumpAndSettle();

      expect(lembretes.preparos, 1);
      expect(lembretes.agendados.last.atraso, isTrue);
      expect(lembretes.agendados.last.diario, isFalse);
      expect(lembretes.agendados.last.atrasados, 1);
      expect(lembretes.agendados.last.nome, 'Carlos');
    });

    testWidgets('RN-148 — sem ninguém atrasado, o lembrete é sincronizado vazio', (tester) async {
      usarFrameDoDesign(tester);
      final lembretes = LembretesDeTeste();
      final emDia = Map<String, dynamic>.from(lista)..['quantidade_atrasados'] = 0;
      emDia['devedores'] = [
        {...carlosNaLista, 'status': 'em_dia', 'dias_de_atraso': 0},
      ];
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, emDia)
        ..responder('GET /configuracoes', 200, perfil());

      await tester.pumpWidget(montar(api, lembretes: lembretes).arvore);
      await tester.pumpAndSettle();

      expect(lembretes.agendados.last.atrasados, 0);
      expect(lembretes.agendados.last.nome, isNull);
    });

    testWidgets('com o aviso desligado, a permissão nem é pedida', (tester) async {
      usarFrameDoDesign(tester);
      final lembretes = LembretesDeTeste();
      final semAviso = Map<String, dynamic>.from(perfil())..['lembrete_atraso'] = false;
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 200, semAviso);

      await tester.pumpWidget(montar(api, lembretes: lembretes).arvore);
      await tester.pumpAndSettle();

      expect(lembretes.preparos, 0);
      expect(lembretes.agendados.last.atraso, isFalse);
    });

    Map<String, dynamic> semAviso({bool diario = false}) =>
        Map<String, dynamic>.from(perfil(diario: diario))..['lembrete_atraso'] = false;

    Future<void> abrirAjustesCom(WidgetTester tester, ApiDeTeste api, Lembretes lembretes) async {
      await tester.pumpWidget(montar(api, lembretes: lembretes).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
    }

    testWidgets('RN-148 — ligar o aviso em Ajustes pede a permissão e agenda na hora', (
      tester,
    ) async {
      // Antes, ligar aqui só salvava no servidor: sem `preparar` e sem reagendar, o aviso só
      // passava a existir depois de fechar e reabrir o app.
      usarFrameDoDesign(tester);
      final lembretes = LembretesDeTeste();
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 200, semAviso())
        ..responder('PATCH /configuracoes', 200, {'perfil': perfil(), 'journal_id': null});

      await abrirAjustesCom(tester, api, lembretes);
      expect(lembretes.preparos, 0);
      final antes = lembretes.agendados.length;

      await tester.tap(find.text('Lembretes de cobrança'));
      await tester.pumpAndSettle();

      expect(lembretes.preparos, 1);
      expect(lembretes.agendados.length, antes + 1);
      expect(lembretes.agendados.last.atraso, isTrue);
      // O que o Início viu ao abrir: Carlos, o único atrasado.
      expect(lembretes.agendados.last.atrasados, 1);
      expect(lembretes.agendados.last.nome, 'Carlos');
    });

    testWidgets('RN-148 — desligar o aviso em Ajustes cancela na hora, sem pedir nada', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final lembretes = LembretesDeTeste();
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('PATCH /configuracoes', 200, {'perfil': semAviso(), 'journal_id': null});

      await abrirAjustesCom(tester, api, lembretes);
      final preparos = lembretes.preparos;

      await tester.tap(find.text('Lembretes de cobrança'));
      await tester.pumpAndSettle();

      expect(lembretes.preparos, preparos);
      expect(lembretes.agendados.last.atraso, isFalse);
    });

    testWidgets('RN-148 — "Lembrar todo dia" confere a permissão e reagenda repetindo', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final lembretes = LembretesDeTeste();
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('PATCH /configuracoes', 200, {
          'perfil': perfil(diario: true),
          'journal_id': null,
        });

      await abrirAjustesCom(tester, api, lembretes);
      final preparos = lembretes.preparos;

      await tester.tap(find.text('Lembrar todo dia'));
      await tester.pumpAndSettle();

      // Já concedida, o Android responde sem mostrar nada. Bloqueada, é o caso abaixo.
      expect(lembretes.preparos, preparos + 1);
      expect(lembretes.agendados.last.atraso, isTrue);
      expect(lembretes.agendados.last.diario, isTrue);
    });

    testWidgets('interruptor que não salvou não mexe no agendamento', (tester) async {
      // O servidor recusou: o interruptor volta, e o aviso tem de continuar como estava.
      usarFrameDoDesign(tester);
      final lembretes = LembretesDeTeste();
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 200, semAviso())
        ..responder('PATCH /configuracoes', 500, {'detail': 'Internal Server Error'});

      await abrirAjustesCom(tester, api, lembretes);
      final antes = lembretes.agendados.length;

      await tester.tap(find.text('Lembretes de cobrança'));
      await tester.pumpAndSettle();

      expect(lembretes.agendados.length, antes);
    });

    bool ligado(WidgetTester tester, String titulo) => tester
        .widget<LinhaComToggle>(
          find.ancestor(of: find.text(titulo), matching: find.byType(LinhaComToggle)),
        )
        .ligado;

    testWidgets('permissão recusada: o interruptor não liga, nada é salvo e a pessoa sabe onde '
        'liberar', (tester) async {
      // Antes salvava primeiro e pedia depois: recusar deixava o interruptor ligado e nenhum
      // lembrete chegando. Da segunda recusa em diante o Android nem mostra o pedido.
      usarFrameDoDesign(tester);
      final lembretes = LembretesDeTeste()..permitidas = false;
      final api = ApiDeTeste()
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /configuracoes', 200, semAviso());

      await abrirAjustesCom(tester, api, lembretes);
      await tester.tap(find.text('Lembretes de cobrança'));
      await tester.pumpAndSettle();

      expect(lembretes.preparos, 1);
      expect(api.chamadas.where((c) => c.startsWith('PATCH')), isEmpty);
      expect(ligado(tester, 'Lembretes de cobrança'), isFalse);
      expect(find.textContaining('bloqueando as notificações'), findsOneWidget);
    });

    testWidgets('notificação bloqueada depois, no celular: os interruptores aparecem desligados '
        'até liberar', (tester) async {
      usarFrameDoDesign(tester);
      final lembretes = LembretesDeTeste()..permitidas = false;
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil(diario: true));

      await abrirAjustesCom(tester, api, lembretes);
      // A conta continua pedindo lembrete; é o celular que não deixa. A tela mostra o que vai
      // acontecer de fato.
      expect(ligado(tester, 'Lembretes de cobrança'), isFalse);
      expect(ligado(tester, 'Lembrar todo dia'), isFalse);

      // Liberou nas configurações e voltou para o app: relido na volta, sem tocar em nada.
      lembretes.permitidas = true;
      for (final estado in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(estado);
      }
      await tester.pumpAndSettle();

      expect(ligado(tester, 'Lembretes de cobrança'), isTrue);
      expect(ligado(tester, 'Lembrar todo dia'), isTrue);
    });

    testWidgets('RN-148 — filtrar a lista não cancela o aviso de quem está fora do recorte', (
      tester,
    ) async {
      // Com o chip "Em dia" ligado a página não traz o Carlos, e o lembrete era refeito com zero
      // atrasados — ou seja, cancelado. A contagem vem da lista inteira.
      usarFrameDoDesign(tester);
      final lembretes = LembretesDeTeste();
      final soEmDia = Map<String, dynamic>.from(lista)
        ..['devedores'] = [
          {...carlosNaLista, 'id': 'dev-2', 'nome': 'Ana Paula', 'status': 'em_dia'},
        ];
      final api = apiComInicio()
        ..responder('GET /devedores?filtro=em_dia', 200, soEmDia)
        ..responder('GET /devedores', 200, lista);

      await tester.pumpWidget(montar(api, lembretes: lembretes).arvore);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Em dia · 2'));
      await tester.tap(find.text('Em dia · 2'));
      await tester.pumpAndSettle();

      expect(api.urls.last.query, contains('filtro=em_dia'));
      expect(lembretes.agendados.last.atrasados, 1);
      // O nome não está na página; o texto cai para a contagem, que continua certa.
      expect(lembretes.agendados.last.nome, isNull);
    });
  });

  group('25a, 25b e 25c — a exportação de Ajustes', () {
    Map<String, dynamic> previa({
      int dividas = 38,
      int pagamentos = 51,
      int pessoas = 4,
      String titulo = 'Tudo',
    }) => {'dividas': dividas, 'pagamentos': pagamentos, 'pessoas': pessoas, 'titulo': titulo};

    Future<void> abrirExportar(WidgetTester tester, ApiDeTeste api) async {
      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exportar dados'));
      await tester.pumpAndSettle();
    }

    testWidgets('`25b` — a frase conta o que o arquivo vai trazer', (tester) async {
      // RN-177 — o número da frase é o do arquivo, e vem do servidor: contado no app, ele
      // precisaria de uma lista que o app não tem inteira.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa());

      await abrirExportar(tester, api);

      expect(find.text('Exportar dados'), findsWidgets);
      expect(find.text('CSV'), findsOneWidget);
      expect(find.text('PDF'), findsOneWidget);
      expect(
        find.textContaining('1 planilha com 38 dívidas e 51 pagamentos', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Gerar planilha'), findsOneWidget);
    });

    testWidgets('`25b` — o formato muda o rótulo do botão e a frase', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa());

      await abrirExportar(tester, api);
      await tester.tap(find.text('PDF'));
      await tester.pumpAndSettle();

      expect(find.text('Gerar relatório'), findsOneWidget);
      expect(find.textContaining('1 relatório com 38 dívidas', findRichText: true), findsOneWidget);
    });

    testWidgets('`25b` — trocar o período pede a prévia daquele recorte', (tester) async {
      // RN-177 — a frase antiga some junto com o recorte antigo: mantida, ela prometeria por um
      // instante a contagem de outro período, que é justamente o número que a pessoa está lendo.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder(
          'GET /exportacoes/previa?periodo=mes',
          200,
          previa(dividas: 2, pagamentos: 1, titulo: 'Agosto de 2026'),
        );

      await abrirExportar(tester, api);
      await tester.tap(find.text('Este mês'));
      await tester.pumpAndSettle();

      expect(api.urls.last.query, contains('periodo=mes'));
      expect(
        find.textContaining('1 planilha com 2 dívidas e 1 pagamento', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('`25c` — gerar entrega o arquivo pela folha do sistema', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder(
          'GET /exportacoes/dados.csv?periodo=tudo',
          200,
          arquivoExportado(
            nome: 'me-deve-tudo-2026-08-27.csv',
            resumo: '38 dívidas · 51 pagamentos',
          ),
        );
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exportar dados'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gerar planilha'));
      await tester.pumpAndSettle();

      // `25c` — o arquivo pronto, com o nome que carrega o recorte (RN-178).
      expect(find.text('Planilha pronta'), findsOneWidget);
      expect(find.text('me-deve-tudo-2026-08-27.csv'), findsOneWidget);
      expect(find.textContaining('38 dívidas · 51 pagamentos'), findsOneWidget);
      expect(
        find.text('O arquivo fica no seu celular. A gente não envia pra ninguém.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Compartilhar'));
      await tester.pumpAndSettle();

      final enviado = montado.saidas.arquivos.single;
      expect(enviado.nome, 'me-deve-tudo-2026-08-27.csv');
      expect(enviado.tipo, 'text/csv; charset=utf-8');
      // Os bytes entregues são os que a API mandou: conferir só que existem deixaria passar um
      // arquivo truncado.
      expect(utf8.decode(enviado.conteudo), 'conteúdo do arquivo');
      // A exportação geral não leva mensagem de cobrança junto: ela não é de uma pessoa.
      expect(enviado.texto, isNull);
    });

    testWidgets('gerar de novo depois de entregar abre o arquivo novo pronto para entregar', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder(
          'GET /exportacoes/dados.csv?periodo=tudo',
          200,
          arquivoExportado(nome: 'me-deve-tudo.csv', resumo: '38 dívidas'),
        )
        ..responder(
          'GET /exportacoes/dados.pdf?periodo=tudo',
          200,
          arquivoExportado(nome: 'me-deve-tudo.pdf', resumo: '38 dívidas'),
        );
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exportar dados'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gerar planilha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Compartilhar'));
      await tester.pumpAndSettle();

      // A folha de `25b` continua aberta: o segundo arquivo sai dela. A marca de "entregando"
      // do primeiro ficava ligada, e `25c` nascia girando, com o toque ignorado.
      await tester.tap(find.text('PDF'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gerar relatório'));
      await tester.pumpAndSettle();
      expect(find.text('Relatório pronto'), findsOneWidget);
      await tester.tap(find.text('Compartilhar'));
      await tester.pumpAndSettle();

      expect(montado.saidas.arquivos.map((a) => a.nome), ['me-deve-tudo.csv', 'me-deve-tudo.pdf']);
    });

    testWidgets('RN-145 — sem Pro o botão vira "Assinar pra exportar" e abre o plano', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /configuracoes', 200, perfil());

      await abrirExportar(tester, api);

      // A folha abre inteira: o que a assinatura compra é o botão de gerar, e escondê-la
      // esconderia o que se está vendendo.
      expect(find.text('CSV'), findsOneWidget);
      expect(find.text('Assinar pra exportar'), findsOneWidget);
      // E nem pede prévia: a rota também é Pro, e o 402 só faria barulho.
      expect(api.chamadas.where((c) => c.contains('previa')), isEmpty);

      await tester.tap(find.text('Assinar pra exportar'));
      await tester.pumpAndSettle();
      expect(find.text('Experimentar 1 mês grátis'), findsOneWidget);
    });

    testWidgets('RN-145 — o 402 na geração abre o plano, e não uma mensagem de erro', (
      tester,
    ) async {
      // O perfil pode estar velho: quem assinou e deixou vencer chega aqui como Pro na tela e
      // não-Pro no servidor.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder('GET /exportacoes/dados.csv?periodo=tudo', 402, {
          'mensagem': 'Isso faz parte do Me Deve Pro.',
          'campo': null,
          'regra': 'RN-145',
        });

      await abrirExportar(tester, api);
      await tester.tap(find.text('Gerar planilha'));
      await tester.pumpAndSettle();

      // A folha fecha e a área do Pro abre — aqui `12b`, porque o perfil que a tela tem ainda
      // diz que a assinatura está ativa. É lá que a pessoa vê o que houve com ela; ficar na
      // folha com uma mensagem de erro não levaria a lugar nenhum.
      expect(find.text('Gerar planilha'), findsNothing);
      expect(find.textContaining('Você é Pro, Marina'), findsOneWidget);
    });

    testWidgets('a falha ao gerar vira aviso, e a folha continua aberta', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder('GET /exportacoes/dados.csv?periodo=tudo', 500, {
          'detail': 'Internal Server Error',
        });

      await abrirExportar(tester, api);
      await tester.tap(find.text('Gerar planilha'));
      await tester.pumpAndSettle();

      // O recorte montado continua na tela: fechar a folha jogaria fora a escolha inteira.
      expect(find.text('Gerar planilha'), findsOneWidget);
      expect(find.textContaining('Não consegui'), findsWidgets);
      // E quem quer tentar de novo toca no botão, não no aviso.
      esperarAvisoAcimaDe(tester, find.text('Gerar planilha'));
    });

    testWidgets('`25b` — o PDF sai pelo mesmo caminho, com o outro título', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder(
          'GET /exportacoes/dados.pdf?periodo=tudo',
          200,
          arquivoExportado(nome: 'me-deve-tudo-2026-08-27.pdf', conteudo: 'pdf'),
        );
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exportar dados'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PDF'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gerar relatório'));
      await tester.pumpAndSettle();

      expect(find.text('Relatório pronto'), findsOneWidget);
      // Arquivo pequeno sai em bytes: "0 KB" pareceria arquivo vazio.
      expect(find.textContaining('3 B'), findsOneWidget);

      await tester.tap(find.text('Salvar no celular'));
      await tester.pumpAndSettle();
      expect(montado.saidas.arquivos.single.tipo, 'application/pdf');
    });

    testWidgets('a prévia que não vem não impede exportar', (tester) async {
      // RN-177 — a frase é um extra: sem ela a folha diz o que vai sair sem prometer número,
      // e o erro de verdade aparece se a geração falhar.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 500, {'detail': 'oops'});

      await abrirExportar(tester, api);

      expect(
        find.textContaining('o histórico do recorte escolhido', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Gerar planilha'), findsOneWidget);
    });

    testWidgets('`25b` — escolher datas manda o intervalo para o servidor', (tester) async {
      // O calendário é o do sistema, e ele abre no mês corrente com o futuro desabilitado: as
      // datas do teste saem do relógio de verdade, senão o teste só passaria no mês em que foi
      // escrito.
      usarFrameDoDesign(tester);
      // O mesmo dia que a casca injeta: o calendário abre no mês **dele**, e não no do relógio
      // do aparelho — foi o que a correção do fuso mudou.
      final hoje = DateTime(2026, 8, 27);
      final primeiro = DateTime(hoje.year, hoje.month);

      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
      // A prévia do novo recorte não é roteirizada de propósito: o que este teste prova é
      // que o intervalo escolhido no calendário chega ao servidor. Que a frase suporta a
      // prévia faltando está no teste acima.
      ;

      await abrirExportar(tester, api);
      await tester.tap(find.text('Escolher datas'));
      await tester.pumpAndSettle();

      // Dois calendários: "de" e "até".
      await tester.tap(find.text('1').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      // O segundo já abre em hoje, que é o fim do intervalo: basta confirmar.
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      String ddmm(DateTime dia) =>
          '${dia.day.toString().padLeft(2, '0')}/${dia.month.toString().padLeft(2, '0')}';
      expect(find.text('${ddmm(primeiro)} a ${ddmm(hoje)}'), findsOneWidget);
      // O formato exato que trafega, e não só "tem periodo=datas": o servidor espera `date`, e
      // a data local com fuso ("T03:00:00.000Z") era recusada com 422 nas três rotas.
      final query = Uri.decodeQueryComponent(api.urls.last.query);
      expect(query, contains('de=${primeiro.toIso8601String().split('T').first}T00:00:00.000Z'));
      expect(query, contains('periodo=datas'));
    });

    testWidgets('desistir do calendário deixa o recorte como estava', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa());

      await abrirExportar(tester, api);
      await tester.tap(find.text('Escolher datas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(find.text('Escolher datas'), findsOneWidget);
      expect(find.text('Gerar planilha'), findsOneWidget);
    });

    testWidgets('`25b` — "Escolher pessoas" filtra o arquivo', (tester) async {
      // É este filtro que cobre o export de uma pessoa, no lugar do item que saiu do menu `4e`.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder('GET /devedores', 200, lista)
        // A lista traz também quem já quitou: o item que exportava uma pessoa saiu do menu
        // `4e`, e sem os quitados eles ficariam sem caminho nenhum.
        ..responder('GET /devedores/quitados', 200, quitadosCom([]))
        ..responder(
          'GET /exportacoes/previa?periodo=tudo&pessoas=dev-1',
          200,
          previa(dividas: 1, pagamentos: 1, pessoas: 1),
        );

      await abrirExportar(tester, api);
      await tester.tap(find.text('Escolher pessoas'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Carlos Silva'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Usar 1 escolhida'));
      await tester.pumpAndSettle();

      expect(find.text('1 pessoa'), findsOneWidget);
      expect(api.urls.last.query, contains('pessoas=dev-1'));
    });

    testWidgets('o tamanho aparece em KB quando o arquivo passa de mil bytes', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder(
          'GET /exportacoes/dados.csv?periodo=tudo',
          200,
          arquivoExportado(
            nome: 'me-deve-tudo-2026-08-27.csv',
            conteudo: 'a' * 2600,
            resumo: '38 dívidas · 51 pagamentos',
          ),
        );

      await abrirExportar(tester, api);
      await tester.tap(find.text('Gerar planilha'));
      await tester.pumpAndSettle();

      // Contado sobre os bytes, e não sobre o base64, que é um terço maior. E para baixo: com
      // arredondamento, 2600 bytes viravam "3 KB" — mais do que o arquivo tem.
      expect(find.textContaining('2 KB'), findsOneWidget);
    });

    testWidgets('desistir da lista de pessoas e do segundo calendário não muda nada', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder('GET /devedores', 200, lista)
        ..responder('GET /devedores/quitados', 200, quitadosCom([]));

      await abrirExportar(tester, api);

      // A lista de pessoas, fechada pelo véu.
      await tester.tap(find.text('Escolher pessoas'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(206, 40));
      await tester.pumpAndSettle();
      expect(find.text('Escolher pessoas'), findsOneWidget);

      // E o intervalo abandonado no segundo calendário: sem as duas datas não há recorte.
      await tester.tap(find.text('Escolher datas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Escolher datas'), findsOneWidget);

      // "Todo mundo" já era o recorte: tocar nele de novo não pede prévia nenhuma.
      final antes = api.urls.length;
      await tester.tap(find.text('Todo mundo'));
      await tester.pumpAndSettle();
      expect(api.urls.length, antes);
    });

    testWidgets('resposta sem corpo não vira frase nem arquivo', (tester) async {
      // O client devolve nulo quando o corpo vem vazio. Sem a guarda, a folha abriria `25c`
      // com um arquivo que não existe.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responderVazio('GET /exportacoes/previa?periodo=tudo', 204)
        ..responderVazio('GET /exportacoes/dados.csv?periodo=tudo', 204);

      await abrirExportar(tester, api);
      expect(
        find.textContaining('o histórico do recorte escolhido', findRichText: true),
        findsOneWidget,
      );

      await tester.tap(find.text('Gerar planilha'));
      await tester.pumpAndSettle();

      expect(find.text('Planilha pronta'), findsNothing);
      expect(find.text('Gerar planilha'), findsOneWidget);
    });

    testWidgets('a prévia velha não escreve por cima da nova', (tester) async {
      // Trocar de chip duas vezes deixa duas prévias no ar. Sem a guarda, a que responder por
      // último vence — e a frase fica com os números do período que a pessoa já abandonou.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder(
          'GET /exportacoes/previa?periodo=mes',
          200,
          previa(dividas: 2, pagamentos: 1, titulo: 'Agosto'),
        )
        ..responder(
          'GET /exportacoes/previa?periodo=ano',
          200,
          previa(dividas: 9, pagamentos: 7, titulo: '2026'),
        );
      final segurada = api.segurar('GET /exportacoes/previa?periodo=mes');

      await abrirExportar(tester, api);
      await tester.tap(find.text('Este mês'));
      await tester.pump();
      await tester.tap(find.text('${DateTime.now().year}'));
      await tester.pumpAndSettle();

      // A do ano já chegou; a do mês estava presa e chega agora, atrasada.
      segurada.complete();
      await tester.pumpAndSettle();

      expect(
        find.textContaining('1 planilha com 9 dívidas e 7 pagamentos', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('trocar de formato não refaz a conta', (tester) async {
      // O formato muda o arquivo, não a seleção: a prévia pedida de novo traria os mesmos
      // números, e a frase piscava para o texto genérico a cada toque.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa());

      await abrirExportar(tester, api);
      final antes = api.chamadas.where((c) => c.contains('previa')).length;

      await tester.tap(find.text('PDF'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CSV'));
      await tester.pumpAndSettle();

      expect(api.chamadas.where((c) => c.contains('previa')).length, antes);
      // E a frase continua com os números, trocando só a palavra.
      expect(find.textContaining('1 planilha com 38 dívidas', findRichText: true), findsOneWidget);
    });

    testWidgets('a lista de pessoas vai até a última página e traz quem quitou', (tester) async {
      // `/devedores` devolve trinta por vez e deixa de fora quem já acertou. Só a primeira
      // página, e quem quitou ficava sem caminho nenhum: o item que exportava a pessoa saiu do
      // menu `4e` neste mesmo turno.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder('GET /devedores', 200, paginaCom([carlosNaLista], cursor: 'p2'))
        ..responder(
          'GET /devedores?cursor=p2',
          200,
          paginaCom([
            {...carlosNaLista, 'id': 'dev-31', 'nome': 'Zulmira Trinta e Um'},
          ]),
        )
        ..responder(
          'GET /devedores/quitados',
          200,
          quitadosCom([
            {...carlosNaLista, 'id': 'dev-9', 'nome': 'Rafael Quitado'},
          ]),
        );

      await abrirExportar(tester, api);
      await tester.tap(find.text('Escolher pessoas'));
      await tester.pumpAndSettle();

      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text('Zulmira Trinta e Um'), findsOneWidget);
      expect(find.text('Rafael Quitado'), findsOneWidget);
    });

    testWidgets('um export grande sai em MB, e o botão gira enquanto entrega', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder(
          'GET /exportacoes/dados.csv?periodo=tudo',
          200,
          arquivoExportado(
            nome: 'me-deve-tudo-2026-08-27.csv',
            conteudo: 'a' * (1024 * 1024 * 2 + 500),
            resumo: '38 dívidas · 51 pagamentos',
          ),
        );

      await abrirExportar(tester, api);
      await tester.tap(find.text('Gerar planilha'));
      await tester.pumpAndSettle();

      expect(find.textContaining('2.0 MB'), findsOneWidget);
    });

    testWidgets('dois toques em Compartilhar entregam uma vez só', (tester) async {
      // Escrever o arquivo e abrir a folha do sistema leva o tempo de um segundo toque, e dois
      // `pop` seguidos fechariam `25c` **e** `25b` — a pessoa voltaria para Ajustes sem
      // entender por quê.
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responder(
          'GET /exportacoes/dados.csv?periodo=tudo',
          200,
          arquivoExportado(nome: 'me-deve-tudo-2026-08-27.csv'),
        );
      final montado = montar(api);

      await tester.pumpWidget(montado.arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Exportar dados'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gerar planilha'));
      await tester.pumpAndSettle();

      // A entrega fica presa: é a janela em que o segundo toque cabe, no aparelho.
      montado.saidas.segurada = Completer<void>();
      await tester.tap(find.text('Compartilhar'), warnIfMissed: false);
      await tester.tap(find.text('Compartilhar'), warnIfMissed: false);
      montado.saidas.segurada!.complete();
      await tester.pumpAndSettle();

      expect(montado.saidas.arquivos.length, 1);
      // E `25b` continua aberta, porque só um `pop` aconteceu.
      expect(find.text('Gerar planilha'), findsOneWidget);
    });

    testWidgets('lista de pessoas sem corpo não abre a folha vazia', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /configuracoes', 200, perfil(pro: true))
        ..responder('GET /exportacoes/previa?periodo=tudo', 200, previa())
        ..responderVazio('GET /devedores', 204)
        ..responder('GET /devedores/quitados', 200, quitadosCom([]));

      await abrirExportar(tester, api);
      await tester.tap(find.text('Escolher pessoas'));
      await tester.pumpAndSettle();

      expect(find.text('Você ainda não anotou nenhuma dívida.'), findsOneWidget);
    });

    testWidgets('`4e` — o menu do detalhe não exporta mais', (tester) async {
      // Um caminho só para exportar: o item saiu daqui e virou o bloco "Seus dados" de `25a`.
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();

      expect(find.text('Compartilhar histórico'), findsNothing);
      expect(find.text('Editar dívida'), findsOneWidget);
    });
  });

  group('7b — duas dívidas', () {
    testWidgets('tocar numa dívida abre os pagamentos dela', (tester) async {
      usarFrameDoDesign(tester);
      final duas = detalhe(
        dividas: [
          divida(
            pagamentos: [
              {
                'id': 'p-1',
                'valor_centavos': 15000,
                'valor_formatado': r'R$ 150,00',
                'pago_em': '2026-07-10',
                'saldo_apos_centavos': 45000,
                'saldo_apos_formatado': r'R$ 450,00',
                'desfeito': false,
                'origem': 'manual',
              },
            ],
          ),
          divida(id: 'div-2', valor: 3000, saldo: 3000),
        ],
      );
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, duas);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      expect(find.text('Dívidas (2)'), findsOneWidget);
      expect(find.textContaining('sobrou'), findsNothing);

      await tester.tap(find.byType(LinhaDeDivida).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('sobrou'), findsOneWidget);

      // Tocar de novo fecha. Aberta, a linha cresce e o centro dela sai da tela: o toque vai
      // no topo, que é onde o dedo iria.
      await tester.tapAt(
        tester.getTopLeft(find.byType(LinhaDeDivida).first) + const Offset(40, 20),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('sobrou'), findsNothing);
    });

    testWidgets('dívida sem pagamento diz isso ao abrir', (tester) async {
      usarFrameDoDesign(tester);
      final duas = detalhe(
        dividas: [
          divida(),
          divida(id: 'div-2', valor: 3000, saldo: 3000),
        ],
      );
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, duas);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(LinhaDeDivida).first);
      await tester.pumpAndSettle();

      expect(find.text('Nenhum pagamento nesta dívida.'), findsOneWidget);
    });

    testWidgets('editar com duas dívidas pergunta qual', (tester) async {
      usarFrameDoDesign(tester);
      final duas = detalhe(
        dividas: [
          divida(),
          divida(id: 'div-2', valor: 3000, saldo: 3000),
        ],
      );
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, duas)
        ..responder('PATCH /dividas/div-2', 200, {'devedor': duas, 'desfazer': null})
        ..responder('GET /devedores/dev-1', 200, duas);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();

      expect(find.text('Editar qual dívida?'), findsOneWidget);
      await tester.tap(find.text('Conserto do carro').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();
      expect(api.chamadas, contains('PATCH /dividas/div-2'));
    });

    testWidgets('desistir da escolha não faz nada', (tester) async {
      usarFrameDoDesign(tester);
      final duas = detalhe(
        dividas: [
          divida(),
          divida(id: 'div-2', valor: 3000, saldo: 3000),
        ],
      );
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, duas);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Marcar como quitada'));
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();

      expect(find.text('Registrar pagamento'), findsOneWidget);
      expect(api.chamadas.where((c) => c.contains('quitar')), isEmpty);
    });
  });

  group('o app aguenta um servidor mais antigo que ele', () {
    testWidgets('o detalhe abre mesmo sem os campos que a versão nova acrescentou', (tester) async {
      usarFrameDoDesign(tester);

      // Exatamente o que um servidor ainda não atualizado devolve: o pagamento sem `origem`.
      // Um campo de resposta obrigatório no cliente derruba a tela inteira — foi assim que o
      // detalhe do devedor parou de abrir no aparelho, com a lista funcionando ao lado.
      final antigo = detalhe(
        dividas: [
          divida(
            pagamentos: [
              {
                'id': 'pag-1',
                'valor_centavos': 15000,
                'valor_formatado': r'R$ 150,00',
                'pago_em': '2026-07-10',
                'saldo_apos_centavos': 45000,
                'saldo_apos_formatado': r'R$ 450,00',
                'desfeito': false,
              },
            ],
          ),
        ],
      );
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, antigo);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();

      expect(find.text('Registrar pagamento'), findsOneWidget);
      expect(find.textContaining('Não deu para carregar'), findsNothing);
    });
  });

  group('paridade criar → editar (`11d`, `4e`)', () {
    /// O Carlos com um pagamento já registrado, para a linha de `11d` ter o que editar.
    Map<String, dynamic> comPagamento() => detalhe(
      dividas: [
        divida(
          pagamentos: [
            {
              'id': 'pag-1',
              'valor_centavos': 15000,
              'valor_formatado': r'R$ 150,00',
              'pago_em': '2026-07-10',
              'saldo_apos_centavos': 45000,
              'saldo_apos_formatado': r'R$ 450,00',
              'desfeito': false,
              'origem': 'manual',
            },
          ],
        ),
      ],
    );

    Future<void> abrirMenu(WidgetTester tester, ApiDeTeste api) async {
      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
    }

    testWidgets('`4e` — renomear corrige o nome em todas as dívidas dela', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('PATCH /devedores/dev-1', 200, detalhe())
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirMenu(tester, api);
      await tester.tap(find.text('Renomear pessoa'));
      await tester.pumpAndSettle();

      // O nome que já existe vem dentro do campo: corrigir não é digitar tudo de novo.
      final campo = find.descendant(
        of: find.byType(SheetDeRenomear),
        matching: find.byType(TextField),
      );
      expect(tester.widget<TextField>(campo).controller?.text, 'Carlos Silva');

      await tester.enterText(campo, 'Carlos Silva Júnior');
      await tester.tap(find.text('Salvar nome'));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('PATCH /devedores/dev-1'));
      expect(find.textContaining('Agora é Carlos Silva Júnior'), findsOneWidget);
    });

    testWidgets('`11d` — "Trocar" leva a dívida para outra pessoa', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder(
          'GET /devedores',
          200,
          paginaCom([
            carlosNaLista,
            {...carlosNaLista, 'id': 'dev-2', 'nome': 'Ana Beatriz', 'inicial': 'A'},
          ]),
        )
        ..responder('GET /devedores/quitados', 200, quitadosCom([]))
        ..responder('PATCH /dividas/div-1', 200, {'devedor': detalhe(), 'desfazer': null})
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirMenu(tester, api);
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Trocar'));
      await tester.pumpAndSettle();

      expect(find.text('Passar esta dívida para quem?'), findsOneWidget);
      // A própria pessoa não aparece na lista: passar a dívida para ela mesma não é troca.
      expect(find.bySemanticsLabel(RegExp('^Carlos Silva,')), findsNothing);

      await tester.tap(find.bySemanticsLabel(RegExp('^Ana Beatriz,')));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('PATCH /dividas/div-1'));
    });

    testWidgets('`11d` — o pagamento se corrige na linha, e o saldo acompanha', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comPagamento())
        ..responder('PATCH /dividas/div-1', 200, {'devedor': comPagamento(), 'desfazer': null})
        ..responder('GET /devedores/dev-1', 200, comPagamento());

      await abrirMenu(tester, api);
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Editar'));
      await tester.pumpAndSettle();
      // `11d` tem um ponto de confirmação só: o botão do rodapé leva a linha aberta junto.
      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      // Um pedido só: a tela tem um ponto de confirmação, e o servidor julga o conjunto.
      expect(api.chamadas, contains('PATCH /dividas/div-1'));
      expect(api.chamadas, isNot(contains('PATCH /pagamentos/pag-1')));
    });

    testWidgets('`11d` — remover o pagamento pede confirmação que diz o que muda', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comPagamento())
        ..responder('DELETE /pagamentos/pag-1', 200, detalhe())
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirMenu(tester, api);
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Editar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Remover'));
      await tester.pumpAndSettle();

      // A confirmação nomeia a consequência exata, e não só "tem certeza?".
      expect(find.textContaining('volta a contar'), findsOneWidget);
      expect(api.chamadas, isNot(contains('DELETE /pagamentos/pag-1')));

      await tester.tap(find.text('Remover pagamento'));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('DELETE /pagamentos/pag-1'));
    });
  });

  group('paridade criar → editar — quando dá errado', () {
    Future<void> abrirEdicao(WidgetTester tester, ApiDeTeste api) async {
      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();
    }

    testWidgets('sem outra pessoa, "Trocar" diz isso em vez de abrir uma lista vazia', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('GET /devedores', 200, paginaCom([carlosNaLista]))
        ..responder('GET /devedores/quitados', 200, quitadosCom([]));

      await abrirEdicao(tester, api);
      await tester.tap(find.bySemanticsLabel('Trocar'));
      await tester.pumpAndSettle();

      // O sheet abre mesmo assim: o toast do detalhe ficaria atrás desta tela.
      expect(find.text('Passar esta dívida para quem?'), findsOneWidget);
      expect(find.textContaining('ainda não tem outra pessoa'), findsOneWidget);
    });

    testWidgets('a lista que não vem vira aviso, e a edição continua na tela', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('GET /devedores', 500, {'detail': 'Internal Server Error'});

      await abrirEdicao(tester, api);
      await tester.tap(find.bySemanticsLabel('Trocar'));
      await tester.pumpAndSettle();

      expect(find.text('Editar dívida'), findsOneWidget);
    });

    testWidgets('desistir da troca não move nada', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder(
          'GET /devedores',
          200,
          paginaCom([
            carlosNaLista,
            {...carlosNaLista, 'id': 'dev-2', 'nome': 'Ana Beatriz', 'inicial': 'A'},
          ]),
        )
        ..responder('GET /devedores/quitados', 200, quitadosCom([]));

      await abrirEdicao(tester, api);
      await tester.tap(find.bySemanticsLabel('Trocar'));
      await tester.pumpAndSettle();
      // Fecha o sheet pelo véu, sem escolher ninguém.
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();

      expect(api.chamadas, isNot(contains('PATCH /dividas/div-1')));
    });

    testWidgets('desistir do renomear não chama nada', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Renomear pessoa'));
      await tester.pumpAndSettle();

      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();

      expect(api.chamadas, isNot(contains('PATCH /devedores/dev-1')));
    });

    testWidgets('renomear para vazio para antes de sair da tela', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Renomear pessoa'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.descendant(of: find.byType(SheetDeRenomear), matching: find.byType(TextField)),
        '   ',
      );
      await tester.tap(find.text('Salvar nome'));
      await tester.pumpAndSettle();

      expect(find.text('Digite o nome da pessoa'), findsOneWidget);
      expect(api.chamadas, isNot(contains('PATCH /devedores/dev-1')));
    });

    testWidgets('desistir de remover o pagamento mantém a linha', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, comPagamentoNaDivida());

      await abrirEdicao(tester, api);
      await tester.tap(find.bySemanticsLabel('Editar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Remover'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(api.chamadas, isNot(contains('DELETE /pagamentos/pag-1')));
    });

    testWidgets('a troca fecha a edição: a dívida não é mais desta pessoa', (tester) async {
      usarFrameDoDesign(tester);
      final semADivida = detalhe(dividas: [divida(id: 'outra')]);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder(
          'GET /devedores',
          200,
          paginaCom([
            carlosNaLista,
            {...carlosNaLista, 'id': 'dev-2', 'nome': 'Ana Beatriz', 'inicial': 'A'},
          ]),
        )
        ..responder('GET /devedores/quitados', 200, quitadosCom([]))
        ..responder('PATCH /dividas/div-1', 200, {'devedor': semADivida, 'desfazer': null})
        ..responder('GET /devedores/dev-1', 200, semADivida);

      await abrirEdicao(tester, api);
      await tester.tap(find.bySemanticsLabel('Trocar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Ana Beatriz,')));
      await tester.pumpAndSettle();

      expect(find.text('Editar dívida'), findsNothing);
    });

    testWidgets('o servidor recusando mantém a edição aberta', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comPagamentoNaDivida())
        ..responder('PATCH /dividas/div-1', 422, {
          'regra': 'RN-113',
          'mensagem': 'Isso passa do total da dívida',
          'campo': 'valor',
        });

      await abrirEdicao(tester, api);
      await tester.tap(find.bySemanticsLabel('Editar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      // A recusa de RN-113 pertence ao campo, e a tela fica: ninguém perde o que digitou.
      expect(find.text('Editar dívida'), findsOneWidget);
      expect(find.text('Isso passa do total da dívida'), findsOneWidget);
    });

    testWidgets('remover que falha também mantém a edição aberta', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comPagamentoNaDivida())
        ..responder('DELETE /pagamentos/pag-1', 500, {'detail': 'Internal Server Error'});

      await abrirEdicao(tester, api);
      await tester.tap(find.bySemanticsLabel('Editar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Remover'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remover pagamento'));
      await tester.pumpAndSettle();

      expect(find.text('Editar dívida'), findsOneWidget);
    });

    testWidgets('a troca que falha não fecha nada', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder(
          'GET /devedores',
          200,
          paginaCom([
            carlosNaLista,
            {...carlosNaLista, 'id': 'dev-2', 'nome': 'Ana Beatriz', 'inicial': 'A'},
          ]),
        )
        ..responder('GET /devedores/quitados', 200, quitadosCom([]))
        ..responder('PATCH /dividas/div-1', 500, {'detail': 'Internal Server Error'});

      await abrirEdicao(tester, api);
      await tester.tap(find.bySemanticsLabel('Trocar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Ana Beatriz,')));
      await tester.pumpAndSettle();

      expect(find.text('Editar dívida'), findsOneWidget);
    });

    testWidgets('"+ Registrar" de dentro da edição usa o sheet de `1i`', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirEdicao(tester, api);
      await tester.tap(find.bySemanticsLabel('+ Registrar'));
      await tester.pumpAndSettle();

      expect(find.text('Carlos pagou quanto?'), findsOneWidget);

      // Fechando o sheet, a edição continua na tela — ela não foi trocada por outra rota.
      await tester.tapAt(const Offset(200, 40));
      await tester.pumpAndSettle();

      expect(find.text('Editar dívida'), findsOneWidget);
    });

    testWidgets('o aviso do pagamento registrado na edição fica acima do rodapé dela', (
      tester,
    ) async {
      // Valia a reserva do detalhe, que está atrás: o aviso caía em cima de "Apagar esta dívida".
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado())
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000));

      await abrirEdicao(tester, api);
      await tester.tap(find.bySemanticsLabel('+ Registrar'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      expect(find.text('Editar dívida'), findsOneWidget);
      esperarAvisoAcimaDe(tester, find.text('Salvar alterações'));
      esperarAvisoAcimaDe(tester, find.text('Apagar esta dívida'));
    });
  });

  group('`11d` — o que a revisão adversarial encontrou', () {
    Future<void> abrirEdicaoDe(WidgetTester tester, ApiDeTeste api) async {
      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();
    }

    Map<String, dynamic> comOutraPessoa() => paginaCom([
      carlosNaLista,
      {...carlosNaLista, 'id': 'dev-2', 'nome': 'Ana Beatriz', 'inicial': 'A'},
    ]);

    testWidgets('depois de "Trocar", apagar fala da pessoa nova — não da que abriu a tela', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final daAna = {...detalhe(), 'id': 'dev-2', 'nome': 'Ana Beatriz', 'inicial': 'A'};
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('GET /devedores', 200, comOutraPessoa())
        ..responder('GET /devedores/quitados', 200, quitadosCom([]))
        ..responder('PATCH /dividas/div-1', 200, {'devedor': daAna, 'desfazer': null})
        ..responder('GET /devedores/dev-1', 200, detalhe(dividas: []));

      await abrirEdicaoDe(tester, api);
      await tester.tap(find.bySemanticsLabel('Trocar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Ana Beatriz,')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Apagar esta dívida'));
      await tester.pumpAndSettle();

      // A dívida é da Ana agora. Apagar pelo devedor capturado na abertura apagava o Carlos
      // inteiro e deixava a dívida de pé.
      expect(find.textContaining('de Ana Beatriz'), findsOneWidget);
      expect(find.textContaining('de Carlos Silva'), findsNothing);
    });

    testWidgets('o aviso aparece por cima de `11d`, com o "Desfazer" alcançável', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('POST /devedores/dev-1/pagamentos', 201, {
          'devedor': detalhe(saldo: 35000),
          'quitou': false,
          'quitado_centavos': 0,
          'quitado_formatado': r'R$ 0,00',
          'desfazer': {'journal_id': 'j-1', 'expira_em': '2026-08-27T12:05:00Z'},
        })
        ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000));

      await abrirEdicaoDe(tester, api);
      await tester.tap(find.bySemanticsLabel('+ Registrar'));
      await tester.pumpAndSettle();
      // O campo do sheet, e não o da observação que está atrás dele.
      await tester.enterText(
        find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
        '10000',
      );
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      // O toast era desenhado na rota do detalhe, atrás da edição: quem registrava daqui não
      // via confirmação nenhuma, e o "Desfazer" de RN-120 ficava inalcançável nesse caminho.
      expect(find.text('Editar dívida'), findsOneWidget);
      expect(find.textContaining('anotado'), findsOneWidget);
      expect(find.text('Desfazer'), findsOneWidget);
    });

    testWidgets('"Trocar" alcança quem está além da primeira página e quem já quitou', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('GET /devedores', 200, paginaCom([carlosNaLista], cursor: 'pag-2'))
        ..responder(
          'GET /devedores?cursor=pag-2',
          200,
          paginaCom([
            {...carlosNaLista, 'id': 'dev-2', 'nome': 'Ana Beatriz', 'inicial': 'A'},
          ]),
        )
        ..responder(
          'GET /devedores/quitados',
          200,
          quitadosCom([
            {...carlosNaLista, 'id': 'dev-3', 'nome': 'João Pedro', 'inicial': 'J'},
          ]),
        );

      await abrirEdicaoDe(tester, api);
      await tester.tap(find.bySemanticsLabel('Trocar'));
      await tester.pumpAndSettle();

      // A lista principal traz 30 por vez e só quem tem saldo em aberto: sem percorrer as
      // páginas e sem os quitados, mover uma dívida para essas pessoas era impossível.
      expect(find.bySemanticsLabel(RegExp('^Ana Beatriz,')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^João Pedro,')), findsOneWidget);
    });

    testWidgets('uma página que volta vazia encerra a busca em vez de repetir', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('GET /devedores', 200, paginaCom([carlosNaLista], cursor: 'pag-2'))
        ..responderVazio('GET /devedores?cursor=pag-2', 204)
        ..responder('GET /devedores/quitados', 200, quitadosCom([]));

      await abrirEdicaoDe(tester, api);
      await tester.tap(find.bySemanticsLabel('Trocar'));
      await tester.pumpAndSettle();

      // Sem ninguém para receber, o sheet abre e diz isso — não fica pedindo página nenhuma.
      expect(find.textContaining('ainda não tem outra pessoa'), findsOneWidget);
    });

    testWidgets('desistir de apagar mantém a edição aberta', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirEdicaoDe(tester, api);
      await tester.tap(find.text('Apagar esta dívida'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(find.text('Editar dívida'), findsOneWidget);
      expect(api.chamadas, isNot(contains('DELETE /devedores/dev-1')));
    });

    testWidgets('"Trocar" duas vezes não oferece quem já é o dono', (tester) async {
      usarFrameDoDesign(tester);
      final daAna = {...detalhe(), 'id': 'dev-2', 'nome': 'Ana Beatriz', 'inicial': 'A'};
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('GET /devedores', 200, comOutraPessoa())
        ..responder('GET /devedores/quitados', 200, quitadosCom([]))
        ..responder('PATCH /dividas/div-1', 200, {'devedor': daAna, 'desfazer': null})
        ..responder('GET /devedores/dev-1', 200, detalhe(dividas: []))
        ..responder('GET /devedores', 200, comOutraPessoa())
        ..responder('GET /devedores/quitados', 200, quitadosCom([]));

      await abrirEdicaoDe(tester, api);
      await tester.tap(find.bySemanticsLabel('Trocar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Ana Beatriz,')));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Trocar'));
      await tester.pumpAndSettle();

      // A dívida já é da Ana: oferecê-la de novo era uma escolha que não fazia nada.
      expect(find.bySemanticsLabel(RegExp('^Ana Beatriz,')), findsNothing);
      expect(find.bySemanticsLabel(RegExp('^Carlos Silva,')), findsOneWidget);
    });

    testWidgets('remover o pagamento fecha a linha — o "Salvar" seguinte não leva id morto', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, comPagamentoNaDivida())
        ..responder('DELETE /pagamentos/pag-1', 200, detalhe())
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('PATCH /dividas/div-1', 200, {'devedor': detalhe(), 'desfazer': null})
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirEdicaoDe(tester, api);
      await tester.tap(find.bySemanticsLabel('Editar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Remover'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remover pagamento'));
      await tester.pumpAndSettle();

      // A linha sumiu, e com ela o id que o estado guardava: salvar agora corrigia um
      // pagamento apagado, levava 404 e não salvava a dívida.
      expect(find.bySemanticsLabel('Remover'), findsNothing);

      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      expect(api.chamadas, contains('PATCH /dividas/div-1'));
    });

    testWidgets('"+ Registrar" de dentro de `11d` aponta para a dívida aberta', (tester) async {
      usarFrameDoDesign(tester);
      final duas = detalhe(
        dividas: [
          divida(),
          divida(id: 'div-2', valor: 3000, saldo: 3000),
        ],
      );
      final api = apiComInicio()..responder('GET /devedores/dev-1', 200, duas);

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();
      // Com duas dívidas, `4e` pergunta qual editar.
      await tester.tap(find.text('Conserto do carro').last);
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('+ Registrar'));
      await tester.pumpAndSettle();

      // `7c` continua perguntando de qual abater — mas já com a dívida da edição escolhida:
      // quem entrou por "+ Registrar" de dentro dela não espera o dinheiro rateado entre as
      // outras (RN-080).
      expect(
        tester.widget<SheetDePagamento>(find.byType(SheetDePagamento)).dividaPreSelecionada,
        'div-2',
      );
    });

    testWidgets('tirar o prazo é possível, e não é o mesmo que não mexer nele', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /devedores/dev-1', 200, detalhe())
        ..responder('PATCH /dividas/div-1', 200, {'devedor': detalhe(), 'desfazer': null})
        ..responder('GET /devedores/dev-1', 200, detalhe());

      await abrirEdicaoDe(tester, api);
      await tester.tap(find.bySemanticsLabel('Tirar a data'));
      await tester.pumpAndSettle();

      expect(find.text('Escolher data'), findsOneWidget);

      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      expect(api.corpos.last['limpar_vencimento'], isTrue, reason: '${api.corpos.last}');
    });
  });

  group('`22a` — o Téo na barra de abas', () {
    testWidgets('o disco leva ao Téo das três abas, não só do Início', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /resumo/extrato', 200, extrato)
        ..responder('GET /teo/mensagens', 200, conversaDoTeo(restantes: null, pro: true))
        ..responder('GET /teo/mensagens', 200, conversaDoTeo(restantes: null, pro: true));

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      for (final aba in ['Resumo', 'Ajustes']) {
        await tester.tap(find.text(aba));
        await tester.pumpAndSettle();

        await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsOneWidget, reason: 'o Téo não abriu de $aba');

        await tester.tap(find.bySemanticsLabel('Voltar'));
        await tester.pumpAndSettle();
      }
    });
  });

  group('`3b` — a conversa fica ancorada no fim', () {
    /// Onde a lista da conversa está, e até onde ela vai.
    ({double onde, double fim}) rolagem(WidgetTester tester) {
      // A conversa em si, e não o campo de escrever, que também rola quando o texto é longo.
      final posicao = tester
          .state<ScrollableState>(
            find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first,
          )
          .position;
      return (onde: posicao.pixels, fim: posicao.maxScrollExtent);
    }

    /// Uma conversa comprida o bastante para não caber na tela.
    Map<String, dynamic> conversaComprida() => conversaDoTeo(
      restantes: null,
      pro: true,
      mensagens: [
        for (var i = 0; i < 14; i++) ...[
          {
            'id': 'p-$i',
            'papel': 'usuario',
            'texto': 'Quanto o Carlos me deve?',
            'blocos': <Map<String, dynamic>>[],
          },
          {
            'id': 't-$i',
            'papel': 'teo',
            'texto': r'O Carlos ainda deve R$ 450,00 e está 12 dias atrasado.',
            'blocos': <Map<String, dynamic>>[],
          },
        ],
      ],
    );

    testWidgets('abrir a conversa mostra o fim dela, não o começo', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaComprida());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      await tester.pumpAndSettle();

      final onde = rolagem(tester);
      expect(onde.fim, greaterThan(0), reason: 'a conversa precisa ser maior que a tela');
      expect(onde.onde, onde.fim, reason: 'entrar no Téo é entrar no fim da conversa');
    });

    testWidgets('quem rola para trás não é puxado de volta', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaComprida());

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      await tester.pumpAndSettle();
      expect(rolagem(tester).onde, rolagem(tester).fim);

      // A pessoa arrasta para ver uma mensagem antiga, e o dedo continua na tela: o Téo não
      // pode puxá-la de volta para o fim no meio da leitura.
      final dedo = await tester.startGesture(tester.getCenter(find.byType(ListView)));
      await dedo.moveBy(const Offset(0, 220));
      await tester.pump();

      expect(rolagem(tester).onde, lessThan(rolagem(tester).fim));

      await dedo.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a resposta que chega não nasce fora da tela', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaComprida())
        ..responder(
          'POST /teo/mensagens',
          200,
          respostaDoTeo([
            {
              'tipo': 'texto',
              'texto':
                  r'O Carlos ainda deve R$ 450,00 — e está 12 dias atrasado. '
                  r'Ele já pagou R$ 150 dos R$ 600 que pegou em junho.',
            },
            {'tipo': 'devedor', 'devedor': carlosNaLista},
          ], restantes: null),
        );

      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Quanto o Carlos me deve?');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Enviar'));
      await tester.pumpAndSettle();

      // O card do devedor chega junto do texto e cresce depois do primeiro quadro: um pulo só
      // pousava numa extensão que ainda ia aumentar.
      final onde = rolagem(tester);
      expect(onde.onde, onde.fim, reason: 'a resposta ficou abaixo da dobra');
    });
  });

  group('t15 — o Téo em movimento', () {
    Future<void> abrirTeo(WidgetTester tester, ApiDeTeste api, {Escuta? escuta}) async {
      await tester.pumpWidget(montar(api, escuta: escuta).arvore);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      await tester.pumpAndSettle();
      if (find.text('Usar comando grátis').evaluate().isNotEmpty) {
        await tester.tap(find.text('Usar comando grátis'));
        await tester.pumpAndSettle();
      }
    }

    /// Em que momento o Téo está, lido do orbe que está na tela.
    EstadoDoTeo momento(WidgetTester tester) =>
        tester.widget<OrbeDoTeo>(find.byType(OrbeDoTeo).first).estado;

    testWidgets('`15b` — o Téo entra quando a barra aparece, não antes', (tester) async {
      usarFrameDoDesign(tester);
      comMovimento(tester);

      await tester.pumpWidget(montar(apiComInicio()).arvore);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // A entrada só se gasta no quadro em que a barra existe: marcá-la durante `11a`, que não
      // tem barra do Téo, faria o Téo aparecer já em repouso, sem ninguém o ver chegar.
      expect(momento(tester), EstadoDoTeo.chegando);

      await tester.pump(const Duration(milliseconds: 500));
      expect(momento(tester), EstadoDoTeo.repouso, reason: 'a entrada termina no repouso');
    });

    testWidgets('`15b` — a entrada é uma vez por sessão, não a cada volta de aba', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio();
      await tester.pumpWidget(montar(api).arvore);
      await tester.pumpAndSettle();

      // A primeira montagem já consumiu a chegada — o que a tela mostra agora é o repouso.
      expect(momento(tester), EstadoDoTeo.repouso);

      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();

      expect(momento(tester), EstadoDoTeo.repouso, reason: 'voltar de aba não é chegar');
    });

    testWidgets('`15k` — enquanto a lista rola, o Téo para', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(montar(apiComInicio()).arvore);
      await tester.pumpAndSettle();

      final gesto = await tester.startGesture(
        tester.getCenter(find.byType(CustomScrollView).first),
      );
      await gesto.moveBy(const Offset(0, -60));
      await tester.pump();
      expect(momento(tester), EstadoDoTeo.repouso);

      await gesto.up();
      await tester.pumpAndSettle();
      expect(momento(tester), EstadoDoTeo.repouso);
    });

    testWidgets('`15i` — falar sem ser entendido dá a tremida e o "pode repetir?"', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaDoTeo());

      // O reconhecimento devolveu vazio: a pessoa falou, o aparelho não pegou nada.
      await abrirTeo(tester, api, escuta: EscutaDeTeste(texto: ''));
      await tester.tap(find.bySemanticsLabel('Falar com o Téo'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Enviar o que eu falei'));
      await tester.pumpAndSettle();

      expect(find.text('Não peguei o que você falou. Pode repetir?'), findsOneWidget);
      // Nada foi mandado ao servidor: não havia o que mandar.
      expect(api.chamadas, isNot(contains('POST /teo/mensagens')));
    });

    testWidgets('cancelar a escuta não é falha — o Téo não tremba', (tester) async {
      usarFrameDoDesign(tester);
      final api = apiComInicio()..responder('GET /teo/mensagens', 200, conversaDoTeo());

      await abrirTeo(tester, api, escuta: EscutaDeTeste(texto: ''));
      await tester.tap(find.bySemanticsLabel('Falar com o Téo'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Cancelar'));
      await tester.pumpAndSettle();

      expect(find.text('Não peguei o que você falou. Pode repetir?'), findsNothing);
      expect(momento(tester), EstadoDoTeo.repouso);
    });

    /// Confirma uma proposta e para o relógio logo depois, com o saldo que o servidor devolve.
    Future<void> confirmarProposta(WidgetTester tester, int saldoDepois) async {
      final api = apiComInicio()
        ..responder('GET /teo/mensagens', 200, conversaDoTeo())
        ..responder(
          'POST /teo/mensagens',
          200,
          respostaDoTeo([
            {'tipo': 'texto', 'texto': 'Entendi assim — confere?'},
            {
              'tipo': 'proposta',
              'titulo': 'Entendi assim — confere?',
              'detalhe': 'Carlos Silva',
              'proposta_id': 'p-1',
              'rotulo_da_acao': 'Registrar',
              'campos': [
                {'rotulo': 'Valor', 'valor': r'R$ 80,00', 'nota': null},
              ],
            },
          ], restantes: 2),
        )
        ..responder(
          'POST /teo/propostas/p-1/confirmar',
          200,
          respostaDoTeo([
            {'tipo': 'texto', 'texto': 'Pronto.'},
            {
              'tipo': 'devedor',
              'devedor': {...carlosNaLista, 'saldo_centavos': saldoDepois},
            },
          ], restantes: 2),
        );

      await abrirTeo(tester, api);
      await tester.enterText(find.byType(TextField), 'Carlos pagou 80');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Enviar'));
      await tester.pumpAndSettle();

      // Daqui para a frente o movimento fica ligado: uma reação de 380ms que termina no mesmo
      // quadro em que nasce não pode ser vista, e é justamente ela que estes testes afirmam.
      comMovimento(tester);
      await tester.pump();

      await tester.tap(find.text('Registrar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
    }

    testWidgets('`15g` — pagamento anotado encolhe e vira ✓, sem comemorar', (tester) async {
      usarFrameDoDesign(tester);
      await confirmarProposta(tester, 37000);
      expect(momento(tester), EstadoDoTeo.anotado, reason: 'ainda deve: `15g`, não `15h`');
    });

    testWidgets('`15h` — o pulo é só da dívida quitada por completo', (tester) async {
      usarFrameDoDesign(tester);
      await confirmarProposta(tester, 0);
      expect(momento(tester), EstadoDoTeo.quitou);
    });
  });
}
