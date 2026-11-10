import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:medeve/dados/convite.dart';
import 'package:medeve/estado/convite.dart';
import 'package:medeve/app.dart';
import 'package:medeve/dados/anuncios_do_dispositivo.dart';
import 'package:medeve/dados/lembretes.dart';
import 'package:medeve/dados/loja.dart';
import 'package:medeve/dados/sessao.dart';
import 'package:medeve/dados/versao.dart';
import 'package:medeve/design/componentes/abertura.dart';
import 'package:medeve/design/componentes/botoes.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/estado/avisos.dart';
import 'package:medeve/estado/provedores.dart';
import 'package:medeve/estado/vigia_de_compras.dart';
import 'package:medeve/estado/tema.dart';
import 'package:medeve/design/componentes/inicio.dart';
import 'package:medeve/telas/onboarding/fluxo.dart';
import 'package:medeve_api/api.dart';

import '../apoio/fixtures.dart';
import '../flutter_test_config.dart';

/// Respostas roteirizadas da API. Nenhum teste toca a rede.
class ApiRoteirizada {
  final List<String> chamadas = [];
  final Map<String, http.Response> respostas = {};

  /// Método, caminho **e query**: `GET /devedores?cursor=…` é outra chamada, e roteirizar as
  /// duas para a mesma chave esconderia a paginação de RN-072 do roteiro.
  static String alvo(Uri url) => url.query.isEmpty ? url.path : '${url.path}?${url.query}';

  /// Respostas em ordem para o mesmo caminho, antes de cair em `respostas`: um detalhe que
  /// carrega e, na recarga seguinte, toma 401.
  final Map<String, List<http.Response>> filas = {};

  /// Segura a resposta até o teste soltar — para agir na tela **durante** a chamada.
  final Map<String, Completer<void>> segurados = {};

  http.Client get cliente => MockClient((pedido) async {
    final chave = '${pedido.method} ${alvo(pedido.url)}';
    chamadas.add(chave);
    await segurados[chave]?.future;
    final fila = filas[chave];
    if (fila != null && fila.isNotEmpty) return fila.removeAt(0);
    return respostas[chave] ?? http.Response('{"mensagem":"rota não roteirizada"}', 500);
  });

  void enfileirar(String chave, int status, Map<String, dynamic> corpo) {
    filas
        .putIfAbsent(chave, () => [])
        .add(
          http.Response(
            jsonEncode(corpo),
            status,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        );
  }

  void responder(String chave, int status, Map<String, dynamic> corpo) {
    respostas[chave] = http.Response(
      jsonEncode(corpo),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  void responderVazio(String chave, int status) {
    respostas[chave] = http.Response('', status);
  }

  /// Reprova o roteiro que sobrou, como o `ApiDeTeste` de `casca_test.dart`.
  ///
  /// Uma resposta roteirizada e nunca pedida quer dizer que a tela não faz a chamada que o
  /// teste supunha — e o teste passaria assim mesmo.
  void semRoteiroSobrando() {
    final sobrando = [
      ...respostas.keys.where((chave) => !chamadas.contains(chave)),
      for (final MapEntry(:key, :value) in filas.entries)
        if (value.isNotEmpty) '$key (${value.length} na fila)',
    ]..sort();
    expect(sobrando, isEmpty, reason: 'respostas roteirizadas e nunca pedidas');
  }
}

// Os corpos vêm de `test/apoio/fixtures.dart`, que passa pelo `confereContrato`: manter uma
// segunda cópia aqui era uma fonte de verdade sem a mesma trava — ela continuaria verde depois
// de um campo renomeado no contrato.
Map<String, dynamic> get _sessao => sessaoAberta;

Map<String, dynamic> get _perfil => perfil();

Map<String, dynamic> get _listaComCarlos => lista;

({Widget arvore, CofreEmMemoria cofre}) montarFluxo(
  ApiRoteirizada api, {
  PassoDaConta? passoInicial,
  VoidCallback? aoEntrar,
}) {
  final cofre = CofreEmMemoria();
  addTearDown(api.semRoteiroSobrando);
  final arvore = ProviderScope(
    overrides: [
      cofreProvider.overrideWithValue(cofre),
      clienteHttpProvider.overrideWithValue(api.cliente),
      enderecoProvider.overrideWithValue('http://teste'),
      anunciosProvider.overrideWith((ref) => SemAnuncios()),
      lembretesProvider.overrideWithValue(const SemLembretes()),
      versaoProvider.overrideWithValue(const VersaoFixa('1.0.0')),
      entradaDeConvitesProvider.overrideWithValue(EntradaAnotada()),
    ],
    child: MaterialApp(
      theme: construirTema(),
      home: FluxoDaConta(aoEntrarNoApp: aoEntrar ?? () {}, passoInicial: passoInicial),
    ),
  );
  return (arvore: arvore, cofre: cofre);
}

void main() {
  group('jornada de primeiro uso — 1b → 1c → 8a → 8b', () {
    testWidgets('cria a conta e guarda a sessão', (tester) async {
      final api = ApiRoteirizada()
        ..responder('POST /auth/cadastro', 201, {'sessao': _sessao, 'perfil': _perfil});
      var entrou = false;
      final montado = montarFluxo(api, aoEntrar: () => entrou = true);

      await tester.pumpWidget(montado.arvore);

      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'Marina');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      expect(find.text('E o seu e-mail?'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      expect(find.text('Crie uma senha'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'senha-boa');
      await tester.pump();
      await tester.tap(find.text('Criar conta'));
      await tester.pumpAndSettle();

      expect(entrou, isTrue);
      expect(api.chamadas, contains('POST /auth/cadastro'));
      expect(await montado.cofre.ler('token_de_acesso'), 'acesso');
      expect(await montado.cofre.ler('token_de_renovacao'), 'renovacao');
    });

    testWidgets('cadastro sem corpo vira erro de nuvem, não tela travada', (tester) async {
      // 204 numa rota que deveria devolver a sessão: o app não tem o que abrir e diz isso.
      final api = ApiRoteirizada()..responderVazio('POST /auth/cadastro', 204);
      var entrou = false;
      final montado = montarFluxo(api, aoEntrar: () => entrou = true);

      await tester.pumpWidget(montado.arvore);
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Marina');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'senha-boa');
      await tester.pump();
      await tester.tap(find.text('Criar conta'));
      await tester.pumpAndSettle();

      expect(entrou, isFalse);
      expect(find.textContaining('Não conseguimos falar com a nuvem agora'), findsOneWidget);
    });

    testWidgets('nada vai à rede antes do último passo', (tester) async {
      final api = ApiRoteirizada();
      await tester.pumpWidget(montarFluxo(api).arvore);

      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Marina');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      // A conta só nasce em `8b`: dá para voltar e corrigir sem deixar conta pela metade.
      expect(api.chamadas, isEmpty);
    });

    /// O botão de voltar do Android, que é o único caminho de volta em `1c`, `8a` e `8b`.
    Future<void> simularVoltarDoSistema(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    testWidgets('voltar preserva o que já foi digitado', (tester) async {
      final api = ApiRoteirizada();
      await tester.pumpWidget(montarFluxo(api).arvore);

      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Marina');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      // `1c`, `8a` e `8b` não têm seta na tela: voltar é o botão do Android, e o fluxo o trata.
      await simularVoltarDoSistema(tester);
      expect(tester.widget<TextField>(find.byType(TextField)).controller?.text, 'marina@gmail.com');

      await simularVoltarDoSistema(tester);
      expect(tester.widget<TextField>(find.byType(TextField)).controller?.text, 'Marina');
    });

    testWidgets('RN-001 — e-mail repetido aparece embaixo do campo', (tester) async {
      final api = ApiRoteirizada()
        ..responder('POST /auth/cadastro', 409, {
          'mensagem': 'Esse e-mail já tem conta · Entrar',
          'campo': 'email',
          'regra': 'RN-001',
        });
      await tester.pumpWidget(montarFluxo(api).arvore);

      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Marina');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'senha-boa');
      await tester.pump();
      await tester.tap(find.text('Criar conta'));
      await tester.pumpAndSettle();

      expect(find.text('Esse e-mail já tem conta · Entrar'), findsOneWidget);

      // `11b` — a saída sublinhada leva a `8c`, que é o que a mensagem promete.
      await tester.tap(find.text('Esse e-mail já tem conta · Entrar'));
      await tester.pumpAndSettle();
      expect(find.text('Bom te ver de novo'), findsOneWidget);
    });
  });

  group('entrar — 8c', () {
    testWidgets('login guarda a sessão', (tester) async {
      final api = ApiRoteirizada()
        ..responder('POST /auth/login', 200, {'sessao': _sessao, 'perfil': _perfil});
      var entrou = false;
      final montado = montarFluxo(
        api,
        passoInicial: PassoDaConta.entrar,
        aoEntrar: () => entrou = true,
      );

      await tester.pumpWidget(montado.arvore);
      await tester.enterText(find.byType(TextField).first, 'marina@gmail.com');
      await tester.enterText(find.byType(TextField).last, 'senha-boa');
      await tester.pump();
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(entrou, isTrue);
      expect(await montado.cofre.ler('token_de_acesso'), 'acesso');
    });

    testWidgets('RN-101 — senha errada aparece embaixo da senha', (tester) async {
      final api = ApiRoteirizada()
        ..responder('POST /auth/login', 401, {
          'mensagem': 'Senha incorreta · Esqueci minha senha',
          'campo': 'senha',
          'regra': 'RN-101',
        });
      await tester.pumpWidget(montarFluxo(api, passoInicial: PassoDaConta.entrar).arvore);

      await tester.enterText(find.byType(TextField).first, 'marina@gmail.com');
      await tester.enterText(find.byType(TextField).last, 'chute');
      await tester.pump();
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(find.text('Senha incorreta · Esqueci minha senha'), findsOneWidget);
    });

    testWidgets('RN-160 — servidor fora mostra a mensagem da nuvem', (tester) async {
      // RN-161 é o outro lado — "sem internet" tem mensagem própria e vem de falha de conexão,
      // não de um 503. Quem o verifica é `erros_test.dart` e o `1m` de `inicio_test.dart`.
      final api = ApiRoteirizada();
      api.respostas['POST /auth/login'] = http.Response('', 503);
      await tester.pumpWidget(montarFluxo(api, passoInicial: PassoDaConta.entrar).arvore);

      await tester.enterText(find.byType(TextField).first, 'marina@gmail.com');
      await tester.enterText(find.byType(TextField).last, 'senha-boa');
      await tester.pump();
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Não conseguimos falar com a nuvem agora'), findsOneWidget);
    });

    testWidgets('login com corpo vazio não trava a tela nem entra', (tester) async {
      var entrou = false;
      final api = ApiRoteirizada();
      api.respostas['POST /auth/login'] = http.Response('', 200);
      final montado = montarFluxo(
        api,
        passoInicial: PassoDaConta.entrar,
        aoEntrar: () => entrou = true,
      );
      await tester.pumpWidget(montado.arvore);

      await tester.enterText(find.byType(TextField).first, 'marina@gmail.com');
      await tester.enterText(find.byType(TextField).last, 'senha-boa');
      await tester.pump();
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      // 200 sem corpo é resposta quebrada: ninguém entra, nada é guardado, e a tela volta a
      // aceitar toque em vez de ficar girando para sempre.
      expect(entrou, isFalse);
      expect(await montado.cofre.ler('token_de_acesso'), isNull);
      expect(find.text('Bom te ver de novo'), findsOneWidget);
      final botao = tester.widget<BotaoMeDeve>(
        find.ancestor(of: find.text('Entrar'), matching: find.byType(BotaoMeDeve)),
      );
      expect(botao.carregando, isFalse);
    });

    testWidgets('o link leva ao onboarding e volta', (tester) async {
      await tester.pumpWidget(
        montarFluxo(ApiRoteirizada(), passoInicial: PassoDaConta.entrar).arvore,
      );

      await tester.tap(find.bySemanticsLabel('Primeira vez aqui? Criar conta'));
      await tester.pumpAndSettle();
      expect(find.text('Lembre quem te deve, sem constrangimento'), findsOneWidget);

      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Já tenho conta, entrar'));
      await tester.pumpAndSettle();
      expect(find.text('Bom te ver de novo'), findsOneWidget);
    });
  });

  group('esqueci minha senha — 11e', () {
    testWidgets('RN-103 — a tela vira confirmação e volta para entrar', (tester) async {
      final api = ApiRoteirizada()..responder('POST /auth/esqueci-senha', 202, {});
      await tester.pumpWidget(montarFluxo(api, passoInicial: PassoDaConta.entrar).arvore);

      await tester.tap(find.text('Esqueci minha senha'));
      await tester.pumpAndSettle();
      expect(find.text('Esqueceu a senha?'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.pump();
      await tester.tap(find.text('Enviar link'));
      await tester.pumpAndSettle();

      expect(find.text('Link enviado'), findsOneWidget);
      await tester.tap(find.text('Abrir e-mail'));
      await tester.pumpAndSettle();
      expect(find.text('Bom te ver de novo'), findsOneWidget);
    });

    testWidgets('falha de rede não engole o pedido', (tester) async {
      final api = ApiRoteirizada();
      api.respostas['POST /auth/esqueci-senha'] = http.Response('', 500);
      await tester.pumpWidget(montarFluxo(api, passoInicial: PassoDaConta.esqueciSenha).arvore);

      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.pump();
      await tester.tap(find.text('Enviar link'));
      await tester.pumpAndSettle();

      expect(find.text('Enviar link'), findsOneWidget);
      expect(find.text('Link enviado'), findsNothing);
    });

    testWidgets('a seta volta para entrar', (tester) async {
      await tester.pumpWidget(
        montarFluxo(ApiRoteirizada(), passoInicial: PassoDaConta.esqueciSenha).arvore,
      );

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Bom te ver de novo'), findsOneWidget);
    });
  });

  group('Início montado no app', () {
    testWidgets('depois do login, o Início carrega a lista da API', (tester) async {
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final api = ApiRoteirizada()
        ..responder('POST /auth/login', 200, {'sessao': _sessao, 'perfil': _perfil})
        ..responder('GET /devedores', 200, _listaComCarlos);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cofreProvider.overrideWithValue(CofreEmMemoria()),
            clienteHttpProvider.overrideWithValue(api.cliente),
            enderecoProvider.overrideWithValue('http://teste'),
            anunciosProvider.overrideWith((ref) => SemAnuncios()),
            lembretesProvider.overrideWithValue(const SemLembretes()),
            versaoProvider.overrideWithValue(const VersaoFixa('1.0.0')),
            entradaDeConvitesProvider.overrideWithValue(EntradaAnotada()),
          ],
          child: AppMeDeve(key: UniqueKey()),
        ),
      );
      await tester.pumpAndSettle();

      // Sem sessão guardada, o app abre no onboarding; o link leva ao "Entrar".
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Já tenho conta, entrar'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'marina@gmail.com');
      await tester.enterText(find.byType(TextField).last, 'senha-boa');
      await tester.pump();
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      // `27a` — a saudação saiu do topo; quem diz que a lista chegou é ela mesma.
      expect(find.text('Quem me deve'), findsOneWidget);
      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(api.chamadas, containsAllInOrder(['POST /auth/login', 'GET /devedores']));
    });
  });

  group('raiz do app', () {
    Widget appCom(ApiRoteirizada api, CofreEmMemoria cofre, {EntradaAnotada? entrada}) {
      addTearDown(api.semRoteiroSobrando);
      return ProviderScope(
        overrides: [
          cofreProvider.overrideWithValue(cofre),
          clienteHttpProvider.overrideWithValue(api.cliente),
          enderecoProvider.overrideWithValue('http://teste'),
          // Fronteira de plataforma: sem isto, o vigia de compras falaria com o Play de verdade.
          lojaProvider.overrideWithValue(const LojaIndisponivel()),
          entradaDeConvitesProvider.overrideWithValue(entrada ?? EntradaAnotada()),
        ],
        // Sem `const`, o construtor é de fato chamado — em contexto const ele é avaliado
        // em tempo de compilação e some da medição de cobertura.
        child: AppMeDeve(key: UniqueKey()),
      );
    }

    testWidgets('`29c` — a abertura fica até a entrada do Téo terminar', (tester) async {
      comMovimento(tester);
      await tester.pumpWidget(appCom(ApiRoteirizada(), CofreEmMemoria()));

      // A sessão vazia carrega na hora, e mesmo assim a abertura segura os 0,9s do `teoAppear`.
      await tester.pump();
      await tester.pump(Abertura.duracao - const Duration(milliseconds: 100));
      expect(find.byType(Abertura), findsOneWidget);
      expect(find.bySemanticsLabel('Me Deve'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 100));
      semMovimento(tester);
      await tester.pumpAndSettle();
      expect(find.byType(Abertura), findsNothing);
      expect(find.text('Lembre quem te deve, sem constrangimento'), findsOneWidget);
    });

    testWidgets('sem sessão guardada abre o onboarding', (tester) async {
      await tester.pumpWidget(appCom(ApiRoteirizada(), CofreEmMemoria()));
      await tester.pumpAndSettle();
      expect(find.text('Lembre quem te deve, sem constrangimento'), findsOneWidget);
    });

    testWidgets('`49b`/`49c` — o link sem login: entrar ou criar a conta, e o convite abre', (
      tester,
    ) async {
      final api = ApiRoteirizada()
        ..responder('POST /auth/cadastro', 201, {'sessao': _sessao, 'perfil': _perfil})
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
        ..responder('GET /configuracoes', 200, _perfil)
        ..responder('POST /convites/previa', 200, {
          'quem_convidou': 'Carlos Henrique Souza',
          'quantidade_de_dividas': 2,
          'ja_acompanha': false,
          'vale_ate': '2026-09-03T13:00:00Z',
        });
      final entrada = EntradaAnotada(
        inicial: 'https://medeve.atoslogos.com/convite#e.AAAAAAAAAAAAAAAAAAAAAAAA',
      );
      await tester.pumpWidget(appCom(api, CofreEmMemoria(), entrada: entrada));
      await tester.pumpAndSettle();

      // `49b` — "Entrar", e não as boas-vindas: a faixa não diz de quem é o convite.
      expect(find.text('Bom te ver de novo'), findsOneWidget);
      expect(find.text('Entre pra abrir o convite.'), findsOneWidget);
      expect(find.textContaining('Carlos'), findsNothing);

      // `49c` — "Criar conta" vai direto ao nome, com a faixa e a frase de quem convidou.
      await tester.tap(find.bySemanticsLabel('Primeira vez aqui? Criar conta'));
      await tester.pumpAndSettle();
      expect(find.text('Como podemos te chamar?'), findsOneWidget);
      expect(
        find.text(
          'É assim que o app e o Téo vão falar com você. Quem te convidou também vê esse nome.',
        ),
        findsOneWidget,
      );
      // Sem as boas-vindas, o cadastro tem 3 passos e começa no primeiro.
      expect(find.bySemanticsLabel('Passo 1 de 3'), findsOneWidget);
      // Por e-mail: a segunda linha pede o mesmo e-mail, sem revelá-lo.
      expect(
        find.text(
          'Crie a conta e o convite abre em seguida.\nUse o e-mail em que você recebeu o convite.',
        ),
        findsOneWidget,
      );

      // O voltar do sistema leva de volta a "Entrar".
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Entre pra abrir o convite.'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Primeira vez aqui? Criar conta'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Marina');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Use o e-mail em que você recebeu o convite.'), findsOneWidget);
      expect(find.bySemanticsLabel('Passo 2 de 3'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Crie a conta e o convite abre em seguida.'), findsOneWidget);
      expect(find.bySemanticsLabel('Passo 3 de 3'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'senha-boa');
      await tester.pump();
      await tester.tap(find.text('Criar conta'));
      await tester.pumpAndSettle();

      // `49a` — direto, sem passar pelo Início.
      expect(
        find.text('Carlos Henrique Souza te convidou pra acompanhar o que você deve'),
        findsOneWidget,
      );
    });

    testWidgets('`49b` — "Entrar" com o convite é a primeira tela: voltar sai do app', (
      tester,
    ) async {
      final entrada = EntradaAnotada(
        inicial: 'https://medeve.atoslogos.com/convite#AAAAAAAAAAAAAAAAAAAAAAAA',
      );
      await tester.pumpWidget(appCom(ApiRoteirizada(), CofreEmMemoria(), entrada: entrada));
      await tester.pumpAndSettle();
      // Convite por link: o cadastro não pede um e-mail específico.
      await tester.tap(find.bySemanticsLabel('Primeira vez aqui? Criar conta'));
      await tester.pumpAndSettle();
      expect(find.text('Crie a conta e o convite abre em seguida.'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(await tester.binding.handlePopRoute(), isFalse);
    });

    testWidgets('o canal do convite fora do ar não prende a abertura', (tester) async {
      await tester.pumpWidget(
        appCom(ApiRoteirizada(), CofreEmMemoria(), entrada: EntradaAnotada(falhar: true)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Lembre quem te deve, sem constrangimento'), findsOneWidget);
    });

    testWidgets('com sessão guardada entra direto no Início', (tester) async {
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      final api = ApiRoteirizada()
        ..responder('GET /devedores', 200, {
          'devedores': <Object>[],
          'proximo_cursor': null,
          'total_aberto_centavos': 0,
          'total_aberto_formatado': r'R$ 0,00',
          'total_recebido_centavos': 0,
          'total_recebido_formatado': r'R$ 0,00',
          'percentual_recebido': 0,
          'quantidade_quitados': 0,
        });

      await tester.pumpWidget(appCom(api, cofre));
      await tester.pumpAndSettle();

      // Lista vazia é `1f`, não uma tela em branco.
      expect(find.text('Ninguém te deve nada — ainda.'), findsOneWidget);
      expect(api.chamadas, contains('GET /devedores'));
    });

    testWidgets('RN-149 — a pele vem da conta, não do aparelho', (tester) async {
      // O cofre está vazio: é o perfil que chega do servidor que escurece o app. É o caso de
      // quem entrou noutro aparelho, ou reinstalou — o cofre não sobrevive à desinstalação.
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil(tema: 'escuro'))
        ..responder('GET /devedores', 200, {
          'devedores': <Object>[],
          'proximo_cursor': null,
          'total_aberto_centavos': 0,
          'total_aberto_formatado': r'R$ 0,00',
          'total_recebido_centavos': 0,
          'total_recebido_formatado': r'R$ 0,00',
          'percentual_recebido': 0,
          'quantidade_quitados': 0,
        });

      await tester.pumpWidget(appCom(api, cofre));
      await tester.pumpAndSettle();

      final material = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(material.themeMode, ThemeMode.dark);
      // E ficou em cache, para a próxima abertura não abrir claro e piscar.
      expect(await cofre.ler(chaveDoTema), 'dark');
    });

    testWidgets('RN-149 — sair da conta não deixa a pele da pessoa anterior', (tester) async {
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil(tema: 'escuro'))
        ..responder('GET /devedores', 401, {
          'mensagem': 'Sessão expirada.',
          'campo': null,
          'regra': null,
        })
        ..responder('POST /auth/renovar', 401, {
          'mensagem': 'Sessão expirada.',
          'campo': null,
          'regra': null,
        });

      await tester.pumpWidget(appCom(api, cofre));
      await tester.pumpAndSettle();

      // A sessão caiu (RN-102) e o app voltou para "Entrar". A pele de quem saiu não fica.
      expect(find.text('Bom te ver de novo'), findsOneWidget);
      final material = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(material.themeMode, ThemeMode.system);
      expect(await cofre.ler(chaveDoTema), isNull);
    });

    testWidgets('RN-140 — sair da conta recria o vigia de compras', (tester) async {
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, lista);

      await tester.pumpWidget(appCom(api, cofre));
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(tester.element(find.byType(AppMeDeve)));
      // O que sobrou da conta anterior: uma compra em análise e um erro.
      final antes = container.read(vigiaDeComprasProvider)
        ..etapa = EtapaDaCompra.pendente
        ..erro = 'da conta anterior';

      container.read(sessaoPerdidaProvider.notifier).state++;
      await tester.pumpAndSettle();

      final depois = container.read(vigiaDeComprasProvider);
      expect(depois, isNot(same(antes)));
      expect(depois.etapa, EtapaDaCompra.parada);
      expect(depois.erro, isNull);
    });

    testWidgets('o Início mostra 1m quando a nuvem não responde', (tester) async {
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      final api = ApiRoteirizada();
      api.respostas['GET /devedores'] = http.Response('', 503);

      await tester.pumpWidget(appCom(api, cofre));
      await tester.pumpAndSettle();

      expect(find.text('Ops, algo deu errado'), findsOneWidget);
      // Primeira falha: ainda sem a saída para o suporte.
      expect(find.text('Falar com o suporte'), findsNothing);

      // Segunda falha seguida — agora aparece (`1m`).
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.text('Falar com o suporte'), findsOneWidget);
    });

    testWidgets('RN-102 — renovação recusada devolve o usuário para "Entrar"', (tester) async {
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      final api = ApiRoteirizada();
      // O caminho de verdade: a chamada volta 401, o app tenta renovar, a renovação também é
      // recusada — e só então a sessão cai. Empurrar `sessaoPerdidaProvider` à mão provava a
      // fiação da tela, não a regra.
      api.responder('GET /devedores', 401, {
        'mensagem': 'Sessão expirada. Entre de novo.',
        'campo': null,
        'regra': null,
      });
      api.responder('POST /auth/renovar', 401, {
        'mensagem': 'Sessão expirada. Entre de novo.',
        'campo': null,
        'regra': null,
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cofreProvider.overrideWithValue(cofre),
            clienteHttpProvider.overrideWithValue(api.cliente),
            enderecoProvider.overrideWithValue('http://teste'),
            // As fronteiras de plataforma ficam de fora: teste de widget não sobe canal nativo.
            anunciosProvider.overrideWith((ref) => SemAnuncios()),
            lembretesProvider.overrideWithValue(const SemLembretes()),
            versaoProvider.overrideWithValue(const VersaoFixa('1.0.0')),
            entradaDeConvitesProvider.overrideWithValue(EntradaAnotada()),
          ],
          child: const AppMeDeve(),
        ),
      );
      await tester.pumpAndSettle();

      // Quem perdeu a sessão tem conta: volta para `8c`, não para o primeiro uso de `1b`.
      expect(find.text('Bom te ver de novo'), findsOneWidget);
      expect(find.text('Lembre quem te deve, sem constrangimento'), findsNothing);
      // E o cofre foi limpo: o token morto não pode sobreviver à queda da sessão.
      expect(await cofre.ler('token_de_acesso'), isNull);
      expect(await cofre.ler('token_de_renovacao'), isNull);
      expect(api.chamadas, contains('POST /auth/renovar'));
    });

    testWidgets('a moldura do app liga o Início: FAB, Téo, abas e cards', (tester) async {
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      final api = ApiRoteirizada()..responder('GET /devedores', 200, _listaComCarlos);

      await tester.pumpWidget(appCom(api, cofre));
      await tester.pumpAndSettle();

      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.bySemanticsLabel('Nova dívida'), findsOneWidget);
      // O arnês da casca registra o próprio observador: sem esta conferência, tirá-lo da raiz
      // do app deixava a suíte verde e o aviso de volta sobre os botões do calendário.
      expect(
        tester.widget<MaterialApp>(find.byType(MaterialApp)).navigatorObservers,
        contains(isA<EsconderAvisoAoAbrir>()),
      );
      // `22a` — o Téo vive na barra de abas, e o disco aparece com ou sem microfone: a
      // permissão é assunto da conversa, não do Início.
      expect(find.bySemanticsLabel(RegExp('^Falar com o Téo')), findsOneWidget);
      expect(find.bySemanticsLabel('Quitados, 1'), findsOneWidget);
      expect(find.text('Resumo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RN-152 — a faixa some no instante em que o perfil vira Pro', (tester) async {
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      // Só a lista: a virada para Pro é simulada no provider de perfil, que é o que a compra
      // e o recarregamento fazem. Roteirizar um login que ninguém pede era encenação.
      final api = ApiRoteirizada()..responder('GET /devedores', 200, _listaComCarlos);
      addTearDown(api.semRoteiroSobrando);

      late ProviderContainer recipiente;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cofreProvider.overrideWithValue(cofre),
            clienteHttpProvider.overrideWithValue(api.cliente),
            enderecoProvider.overrideWithValue('http://teste'),
            // As fronteiras de plataforma ficam de fora: teste de widget não sobe canal nativo.
            anunciosProvider.overrideWith((ref) => SemAnuncios()),
            lembretesProvider.overrideWithValue(const SemLembretes()),
            versaoProvider.overrideWithValue(const VersaoFixa('1.0.0')),
            entradaDeConvitesProvider.overrideWithValue(EntradaAnotada()),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              recipiente = ProviderScope.containerOf(context);
              return AppMeDeve(key: UniqueKey());
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BannerDeAnuncio), findsOneWidget);

      recipiente.read(perfilProvider.notifier).state = Perfil(
        id: '1',
        nome: 'Marina',
        email: 'marina@gmail.com',
        lembreteAtraso: true,
        lembreteDiario: false,
        pro: true,
        proAte: null,
        emCarencia: false,
      );
      await tester.pumpAndSettle();
      expect(find.byType(BannerDeAnuncio), findsNothing);
    });

    /// O app inteiro, já dentro da conta, com as fronteiras de plataforma de fora.
    Future<CofreEmMemoria> entrarNoApp(WidgetTester tester, ApiRoteirizada api) async {
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      addTearDown(api.semRoteiroSobrando);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cofreProvider.overrideWithValue(cofre),
            clienteHttpProvider.overrideWithValue(api.cliente),
            enderecoProvider.overrideWithValue('http://teste'),
            lojaProvider.overrideWithValue(const LojaIndisponivel()),
            anunciosProvider.overrideWith((ref) => SemAnuncios()),
            lembretesProvider.overrideWithValue(const SemLembretes()),
            versaoProvider.overrideWithValue(const VersaoFixa('1.0.0')),
            entradaDeConvitesProvider.overrideWithValue(EntradaAnotada()),
          ],
          child: AppMeDeve(key: UniqueKey()),
        ),
      );
      await tester.pumpAndSettle();
      return cofre;
    }

    /// Em `9c`, com a senha digitada, toca a confirmação de `4c`. Quem chama decide o que
    /// esperar: com a resposta segurada, o botão gira e `pumpAndSettle` não terminaria.
    Future<void> confirmarExclusao(WidgetTester tester) async {
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Excluir conta'));
      await tester.tap(find.text('Excluir conta'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'senha-certa');
      await tester.tap(find.text('Excluir minha conta'));
      await tester.pumpAndSettle();
      // A sheet de `4c` repete o rótulo; o da sheet é o último na árvore.
      await tester.tap(find.text('Excluir minha conta').last);
    }

    // O corpo que a API manda de verdade no 401: o FastAPI embrulha em `detail`.
    const expirada = {
      'detail': {'mensagem': 'Sessão expirada. Entre de novo.'},
    };

    testWidgets('RN-092 — a conta excluída sai da tela empilhada e vai para "Entrar"', (
      tester,
    ) async {
      // No A25, em produção: o servidor excluiu a conta e cancelou o Pro, e o app ficou parado
      // em `9c` — trocar o `home` do `MaterialApp` não fecha a rota empilhada por cima dele.
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, lista)
        ..responderVazio('POST /auth/conta/excluir', 204);

      await entrarNoApp(tester, api);
      await confirmarExclusao(tester);
      await tester.pumpAndSettle();

      expect(find.text('Bom te ver de novo'), findsOneWidget);
      expect(find.text('Isso apaga tudo, pra sempre'), findsNothing);
    });

    testWidgets('RN-092 — voltar de 9c com o pedido no ar não deixa a conta excluída dentro', (
      tester,
    ) async {
      // A exclusão cancela no Play antes de apagar: leva segundos, e o "voltar" do Android
      // desmonta a tela no meio. A conta some no servidor do mesmo jeito.
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, lista)
        ..responderVazio('POST /auth/conta/excluir', 204);
      final pedido = api.segurados['POST /auth/conta/excluir'] = Completer<void>();

      final cofre = await entrarNoApp(tester, api);
      await confirmarExclusao(tester);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.binding.handlePopRoute();
      // O botão gira com a resposta segurada: `pumpAndSettle` não terminaria. Quadros soltos
      // deixam a rota de `9c` terminar de sair.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('Isso apaga tudo, pra sempre'), findsNothing);

      pedido.complete();
      await tester.pumpAndSettle();

      expect(find.text('Bom te ver de novo'), findsOneWidget);
      expect(await cofre.ler('token_de_acesso'), isNull);
    });

    testWidgets('9b — trocar de aba com o "sair" no ar ainda tira a pessoa da conta', (
      tester,
    ) async {
      // Ajustes some ao trocar de aba; sair é do app, não da tela que pediu.
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, lista)
        ..responderVazio('POST /auth/sair', 204);
      final pedido = api.segurados['POST /auth/sair'] = Completer<void>();

      final cofre = await entrarNoApp(tester, api);
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sair da conta'));
      await tester.tap(find.text('Sair da conta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sair'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();

      pedido.complete();
      await tester.pumpAndSettle();

      expect(find.text('Bom te ver de novo'), findsOneWidget);
      expect(await cofre.ler('token_de_acesso'), isNull);
    });

    testWidgets('9b — o "sair" repetido depois da renovação chega ao servidor', (tester) async {
      // O token de acesso venceu com a pessoa em Ajustes: o primeiro `sair` toma 401, a
      // renovação passa, e a repetição tem de sair — senão a sessão segue viva no servidor.
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, lista)
        ..enfileirar('POST /auth/sair', 401, expirada)
        ..responder('POST /auth/renovar', 200, sessaoAberta);
      api.respostas['POST /auth/sair'] = http.Response('', 204);
      final pedido = api.segurados['POST /auth/sair'] = Completer<void>();

      await entrarNoApp(tester, api);
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sair da conta'));
      await tester.tap(find.text('Sair da conta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sair'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();

      pedido.complete();
      await tester.pumpAndSettle();

      expect(api.chamadas.where((c) => c == 'POST /auth/sair'), hasLength(2));
      expect(find.text('Bom te ver de novo'), findsOneWidget);
    });

    testWidgets('RN-102 — a comemoração de quem quitou não abre por cima de "Entrar"', (
      tester,
    ) async {
      // O pagamento quitou, e a recarga do detalhe derrubou a sessão: a sheet de `1t`, com o
      // nome e os valores da conta que caiu, abria por cima da tela de entrar.
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, lista)
        ..enfileirar('GET /devedores/dev-1', 200, detalhe())
        ..enfileirar('GET /devedores/dev-1', 401, expirada)
        ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado(quitou: true))
        ..responder('POST /auth/renovar', 401, expirada);

      await entrarNoApp(tester, api);
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Registrar pagamento'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '45000');
      await tester.pump();
      await tester.tap(find.text('Confirmar pagamento'));
      await tester.pumpAndSettle();

      expect(find.text('Bom te ver de novo'), findsOneWidget);
      expect(find.text('Dívida quitada!'), findsNothing);
    });

    testWidgets('RN-102 — um 401 atrasado com a pessoa já fora não reinicia o onboarding', (
      tester,
    ) async {
      // Um pedido da sessão antiga que ainda estava no ar: a renovação não salva, e o aviso de
      // sessão perdida chega quando ela já está digitando no onboarding.
      await tester.pumpWidget(appCom(ApiRoteirizada(), CofreEmMemoria()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('Lembre quem te deve, sem constrangimento'), findsNothing);

      final container = ProviderScope.containerOf(tester.element(find.byType(AppMeDeve)));
      container.read(sessaoPerdidaProvider.notifier).state++;
      await tester.pumpAndSettle();

      // Sem a guarda, o onboarding nascia de novo — em "Entrar", o passo de quem perde a sessão.
      expect(find.text('Bom te ver de novo'), findsNothing);
      expect(find.text('Lembre quem te deve, sem constrangimento'), findsNothing);
    });

    testWidgets('9b — um "sair" antigo não apaga a sessão de quem entrou de novo', (tester) async {
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, lista)
        ..responderVazio('POST /auth/sair', 204);
      final pedido = api.segurados['POST /auth/sair'] = Completer<void>();

      final cofre = await entrarNoApp(tester, api);
      await tester.tap(find.text('Ajustes'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sair da conta'));
      await tester.tap(find.text('Sair da conta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sair'));
      await tester.pumpAndSettle();

      // Com o "sair" no ar, a sessão cai por outro pedido (RN-102) e a pessoa entra de novo.
      final container = ProviderScope.containerOf(tester.element(find.byType(AppMeDeve)));
      final sessao = container.read(sessaoProvider);
      await sessao.limpar();
      container.read(sessaoPerdidaProvider.notifier).state++;
      await tester.pumpAndSettle();
      await sessao.guardar(acesso: 'nova', renovacao: 'nova-r');

      pedido.complete();
      await tester.pumpAndSettle();

      expect(await cofre.ler('token_de_acesso'), 'nova');
    });

    testWidgets('RN-092 — uma exclusão antiga não apaga a sessão de quem entrou de novo', (
      tester,
    ) async {
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, lista)
        ..responderVazio('POST /auth/conta/excluir', 204);
      final pedido = api.segurados['POST /auth/conta/excluir'] = Completer<void>();

      final cofre = await entrarNoApp(tester, api);
      await confirmarExclusao(tester);
      await tester.pump(const Duration(milliseconds: 500));

      // Com a exclusão no ar, a sessão cai por outro pedido (RN-102) e a pessoa entra de novo.
      final container = ProviderScope.containerOf(tester.element(find.byType(AppMeDeve)));
      final sessao = container.read(sessaoProvider);
      await sessao.limpar();
      container.read(sessaoPerdidaProvider.notifier).state++;
      await tester.pumpAndSettle();
      await sessao.guardar(acesso: 'nova', renovacao: 'nova-r');

      pedido.complete();
      await tester.pumpAndSettle();

      expect(await cofre.ler('token_de_acesso'), 'nova');
    });

    testWidgets('RN-102 — a sessão que cai numa tela empilhada leva para "Entrar"', (tester) async {
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, lista)
        ..responder('POST /auth/conta/excluir', 401, expirada)
        ..responder('POST /auth/renovar', 401, expirada);

      await entrarNoApp(tester, api);
      await confirmarExclusao(tester);
      await tester.pumpAndSettle();

      expect(find.text('Bom te ver de novo'), findsOneWidget);
      expect(find.text('Isso apaga tudo, pra sempre'), findsNothing);
    });

    testWidgets('RN-102 — a sessão que cai ao recarregar depois de editar não deixa tela preta', (
      tester,
    ) async {
      // A edição salva, a recarga do detalhe toma 401 e a renovação também. O app fecha as
      // rotas empilhadas; o `pop` da edição, que ainda está saindo, tirava a raiz.
      final api = ApiRoteirizada()
        ..responder('GET /configuracoes', 200, perfil())
        ..responder('GET /devedores', 200, lista)
        ..enfileirar('GET /devedores/dev-1', 200, detalhe())
        ..enfileirar('GET /devedores/dev-1', 401, expirada)
        ..responder('PATCH /dividas/div-1', 200, {'devedor': detalhe(), 'desfazer': null})
        ..responder('POST /auth/renovar', 401, expirada);

      await entrarNoApp(tester, api);
      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar dívida'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      expect(find.text('Bom te ver de novo'), findsOneWidget);
    });
  });
}
