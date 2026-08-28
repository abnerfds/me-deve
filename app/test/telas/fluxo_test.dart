import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:medeve/app.dart';
import 'package:medeve/dados/sessao.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/estado/provedores.dart';
import 'package:medeve/telas/onboarding/fluxo.dart';

/// Respostas roteirizadas da API. Nenhum teste toca a rede.
class ApiRoteirizada {
  final List<String> chamadas = [];
  final Map<String, http.Response> respostas = {};

  http.Client get cliente => MockClient((pedido) async {
        final chave = '${pedido.method} ${pedido.url.path}';
        chamadas.add(chave);
        return respostas[chave] ?? http.Response('{"mensagem":"rota não roteirizada"}', 500);
      });

  void responder(String chave, int status, Map<String, dynamic> corpo) {
    respostas[chave] = http.Response(
      jsonEncode(corpo),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

Map<String, dynamic> get _sessao => {
      'token_de_acesso': 'acesso',
      'token_de_renovacao': 'renovacao',
      'expira_em': '2026-08-27T10:45:00-03:00',
    };

Map<String, dynamic> get _perfil => {
      'id': '00000000-0000-0000-0000-000000000001',
      'nome': 'Marina',
      'email': 'marina@gmail.com',
      'lembrete_atraso': true,
      'lembrete_diario': false,
      'pro': false,
      'pro_ate': null,
      'em_carencia': false,
    };

({Widget arvore, CofreEmMemoria cofre}) montarFluxo(
  ApiRoteirizada api, {
  PassoDaConta? passoInicial,
  VoidCallback? aoEntrar,
}) {
  final cofre = CofreEmMemoria();
  final arvore = ProviderScope(
    overrides: [
      cofreProvider.overrideWithValue(cofre),
      clienteHttpProvider.overrideWithValue(api.cliente),
      enderecoProvider.overrideWithValue('http://teste'),
    ],
    child: MaterialApp(
      theme: construirTema(),
      home: FluxoDaConta(
        aoEntrarNoApp: aoEntrar ?? () {},
        passoInicial: passoInicial,
      ),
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
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      expect(find.text('E o seu e-mail?'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      expect(find.text('Crie uma senha'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'senha-boa');
      await tester.tap(find.text('Criar conta'));
      await tester.pumpAndSettle();

      expect(entrou, isTrue);
      expect(api.chamadas, contains('POST /auth/cadastro'));
      expect(await montado.cofre.ler('token_de_acesso'), 'acesso');
      expect(await montado.cofre.ler('token_de_renovacao'), 'renovacao');
    });

    testWidgets('nada vai à rede antes do último passo', (tester) async {
      final api = ApiRoteirizada();
      await tester.pumpWidget(montarFluxo(api).arvore);

      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Marina');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      // A conta só nasce em `8b`: dá para voltar e corrigir sem deixar conta pela metade.
      expect(api.chamadas, isEmpty);
    });

    testWidgets('voltar preserva o que já foi digitado', (tester) async {
      final api = ApiRoteirizada();
      await tester.pumpWidget(montarFluxo(api).arvore);

      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Marina');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        'marina@gmail.com',
      );

      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.pumpAndSettle();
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
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'senha-boa');
      await tester.tap(find.text('Criar conta'));
      await tester.pumpAndSettle();

      expect(find.text('Esse e-mail já tem conta · Entrar'), findsOneWidget);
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
      await tester.pumpWidget(
        montarFluxo(api, passoInicial: PassoDaConta.entrar).arvore,
      );

      await tester.enterText(find.byType(TextField).first, 'marina@gmail.com');
      await tester.enterText(find.byType(TextField).last, 'chute');
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(find.text('Senha incorreta · Esqueci minha senha'), findsOneWidget);
    });

    testWidgets('RN-161 — servidor fora mostra a mensagem da nuvem', (tester) async {
      final api = ApiRoteirizada();
      api.respostas['POST /auth/login'] = http.Response('', 503);
      await tester.pumpWidget(
        montarFluxo(api, passoInicial: PassoDaConta.entrar).arvore,
      );

      await tester.enterText(find.byType(TextField).first, 'marina@gmail.com');
      await tester.enterText(find.byType(TextField).last, 'senha-boa');
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Não conseguimos falar com a nuvem agora'), findsOneWidget);
    });

    testWidgets('login com corpo vazio não trava a tela', (tester) async {
      final api = ApiRoteirizada();
      api.respostas['POST /auth/login'] = http.Response('', 200);
      await tester.pumpWidget(
        montarFluxo(api, passoInicial: PassoDaConta.entrar).arvore,
      );

      await tester.enterText(find.byType(TextField).first, 'marina@gmail.com');
      await tester.enterText(find.byType(TextField).last, 'senha-boa');
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();

      expect(find.text('Entrar'), findsOneWidget);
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
      await tester.pumpWidget(
        montarFluxo(api, passoInicial: PassoDaConta.entrar).arvore,
      );

      await tester.tap(find.text('Esqueci minha senha'));
      await tester.pumpAndSettle();
      expect(find.text('Esqueceu a senha?'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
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
      await tester.pumpWidget(
        montarFluxo(api, passoInicial: PassoDaConta.esqueciSenha).arvore,
      );

      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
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

  group('raiz do app', () {
    Widget appCom(ApiRoteirizada api, CofreEmMemoria cofre) => ProviderScope(
          overrides: [
            cofreProvider.overrideWithValue(cofre),
            clienteHttpProvider.overrideWithValue(api.cliente),
            enderecoProvider.overrideWithValue('http://teste'),
          ],
          // Sem `const`, o construtor é de fato chamado — em contexto const ele é avaliado
          // em tempo de compilação e some da medição de cobertura.
          child: AppMeDeve(key: UniqueKey()),
        );

    testWidgets('sem sessão guardada abre o onboarding', (tester) async {
      await tester.pumpWidget(appCom(ApiRoteirizada(), CofreEmMemoria()));
      await tester.pumpAndSettle();
      expect(find.text('Lembre quem te deve, sem constrangimento'), findsOneWidget);
    });

    testWidgets('com sessão guardada entra direto', (tester) async {
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');

      await tester.pumpWidget(appCom(ApiRoteirizada(), cofre));
      await tester.pumpAndSettle();

      expect(find.text('Início — em construção'), findsOneWidget);
    });

    testWidgets('RN-102 — perder a sessão devolve o usuário ao onboarding', (tester) async {
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');
      final api = ApiRoteirizada();

      late ProviderContainer recipiente;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cofreProvider.overrideWithValue(cofre),
            clienteHttpProvider.overrideWithValue(api.cliente),
            enderecoProvider.overrideWithValue('http://teste'),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              recipiente = ProviderScope.containerOf(context);
              return const AppMeDeve();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Início — em construção'), findsOneWidget);

      recipiente.read(sessaoPerdidaProvider.notifier).state++;
      await tester.pumpAndSettle();

      expect(find.text('Lembre quem te deve, sem constrangimento'), findsOneWidget);
    });
  });
}
