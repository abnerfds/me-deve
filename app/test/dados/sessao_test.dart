import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:medeve/dados/erros.dart';
import 'package:medeve/dados/sessao.dart';
import 'package:medeve_api/api.dart';

/// Monta um `ContaApi` cujas respostas HTTP são roteirizadas. Rede nunca é tocada.
({ContaApi conta, List<String> caminhos}) apiFalsa(
  Future<http.Response> Function(http.Request pedido) responder,
) {
  final caminhos = <String>[];
  final cliente = ApiClient(basePath: 'http://teste');
  cliente.client = MockClient((pedido) {
    caminhos.add(pedido.url.path);
    return responder(pedido);
  });
  return (conta: ContaApi(cliente), caminhos: caminhos);
}

http.Response json200(Map<String, dynamic> corpo) =>
    http.Response(jsonEncode(corpo), 200, headers: {'content-type': 'application/json'});

Map<String, dynamic> get sessaoNova => {
  'token_de_acesso': 'acesso-novo',
  'token_de_renovacao': 'renovacao-nova',
  'expira_em': '2026-08-27T10:45:00-03:00',
};

void main() {
  group('cofre em memória', () {
    test('grava, lê e apaga', () async {
      final cofre = CofreEmMemoria();
      expect(await cofre.ler('x'), isNull);

      await cofre.gravar('x', 'valor');
      expect(await cofre.ler('x'), 'valor');

      await cofre.apagar('x');
      expect(await cofre.ler('x'), isNull);
    });
  });

  group('sessão', () {
    test('carrega o que estava guardado entre execuções', () async {
      final cofre = CofreEmMemoria();
      await cofre.gravar('token_de_acesso', 'a');
      await cofre.gravar('token_de_renovacao', 'r');

      final sessao = GerenciadorDeSessao(cofre: cofre, aoPerderASessao: () {});
      await sessao.carregar();

      expect(sessao.autenticada, isTrue);
      expect(sessao.tokenDeAcesso, 'a');
    });

    test('cofre vazio começa deslogado', () async {
      final sessao = GerenciadorDeSessao(cofre: CofreEmMemoria(), aoPerderASessao: () {});
      await sessao.carregar();
      expect(sessao.autenticada, isFalse);
    });

    test('limpar apaga os dois tokens', () async {
      final cofre = CofreEmMemoria();
      final sessao = GerenciadorDeSessao(cofre: cofre, aoPerderASessao: () {});
      await sessao.guardar(acesso: 'a', renovacao: 'r');

      await sessao.limpar();

      expect(sessao.autenticada, isFalse);
      expect(await cofre.ler('token_de_acesso'), isNull);
      expect(await cofre.ler('token_de_renovacao'), isNull);
    });

    test('o cabeçalho só é injetado quando há token', () async {
      final sessao = GerenciadorDeSessao(cofre: CofreEmMemoria(), aoPerderASessao: () {});
      final autenticacao = AutenticacaoPorToken(sessao);

      final semToken = <String, String>{};
      await autenticacao.applyToParams([], semToken);
      expect(semToken, isEmpty);

      await sessao.guardar(acesso: 'abc', renovacao: 'r');
      final comToken = <String, String>{};
      await autenticacao.applyToParams([], comToken);
      expect(comToken['Authorization'], 'Bearer abc');
    });

    test('chamada que dá certo passa direto', () async {
      final sessao = GerenciadorDeSessao(cofre: CofreEmMemoria(), aoPerderASessao: () {});
      final api = apiFalsa((_) async => json200({}));

      final resultado = await sessao.comRenovacao(() async => 42, api.conta);

      expect(resultado, 42);
      expect(api.caminhos, isEmpty);
    });

    test('RN-102 — 401 renova e repete a chamada uma vez', () async {
      final cofre = CofreEmMemoria();
      final sessao = GerenciadorDeSessao(cofre: cofre, aoPerderASessao: () {});
      await sessao.guardar(acesso: 'velho', renovacao: 'r');

      final api = apiFalsa((_) async => json200(sessaoNova));

      var tentativas = 0;
      final resultado = await sessao.comRenovacao(() async {
        tentativas++;
        if (tentativas == 1) {
          throw ApiException(401, jsonEncode({'mensagem': 'Sessão expirada.'}));
        }
        return 'ok';
      }, api.conta);

      expect(resultado, 'ok');
      expect(tentativas, 2);
      expect(sessao.tokenDeAcesso, 'acesso-novo');
      expect(await cofre.ler('token_de_renovacao'), 'renovacao-nova');
    });

    test('renovação recusada derruba a sessão e avisa o app', () async {
      var perdeu = 0;
      final sessao = GerenciadorDeSessao(cofre: CofreEmMemoria(), aoPerderASessao: () => perdeu++);
      await sessao.guardar(acesso: 'velho', renovacao: 'r');

      final api = apiFalsa((_) async => http.Response('', 401));

      await expectLater(
        sessao.comRenovacao(
          () async => throw ApiException(401, jsonEncode({'mensagem': 'Sessão expirada.'})),
          api.conta,
        ),
        throwsA(isA<ErroDaApiLocal>()),
      );

      expect(perdeu, 1);
      expect(sessao.autenticada, isFalse);
    });

    test('RN-102 — falha de rede na renovação não apaga a sessão', () async {
      var perdeu = 0;
      final cofre = CofreEmMemoria();
      final sessao = GerenciadorDeSessao(cofre: cofre, aoPerderASessao: () => perdeu++);
      await sessao.guardar(acesso: 'velho', renovacao: 'r');

      // O token de renovação vale 60 dias; quem está sem sinal não pode ser mandado para "Entrar".
      final api = apiFalsa((_) async => throw const SocketException('sem rota'));

      await expectLater(
        sessao.comRenovacao(
          () async => throw ApiException(401, jsonEncode({'mensagem': 'Sessão expirada.'})),
          api.conta,
        ),
        throwsA(isA<ErroDeRede>().having((e) => e.semInternet, 'semInternet', isTrue)),
      );

      expect(perdeu, 0);
      expect(sessao.autenticada, isTrue);
      // O token continua guardado: é ele que vale por 60 dias e traz a pessoa de volta quando
      // o sinal voltar.
      expect(await cofre.ler('token_de_renovacao'), 'r');
    });

    test('5xx na renovação também é falha de caminho, não recusa', () async {
      var perdeu = 0;
      final sessao = GerenciadorDeSessao(cofre: CofreEmMemoria(), aoPerderASessao: () => perdeu++);
      await sessao.guardar(acesso: 'velho', renovacao: 'r');
      final api = apiFalsa((_) async => http.Response('', 503));

      await expectLater(
        sessao.comRenovacao(
          () async => throw ApiException(401, jsonEncode({'mensagem': 'Sessão expirada.'})),
          api.conta,
        ),
        throwsA(isA<ErroDeRede>().having((e) => e.semInternet, 'semInternet', isFalse)),
      );

      expect(perdeu, 0);
      expect(sessao.autenticada, isTrue);
    });

    test('5xx com o corpo JSON da API também não desloga', () async {
      // `_imprevisto` da API sempre responde `{mensagem, campo, regra}`; corpo vazio não é o
      // caso de produção, e o JSON vira `ErroDaApiLocal` — que só pode contar como recusa abaixo de 500.
      var perdeu = 0;
      final sessao = GerenciadorDeSessao(cofre: CofreEmMemoria(), aoPerderASessao: () => perdeu++);
      await sessao.guardar(acesso: 'velho', renovacao: 'r');
      final api = apiFalsa(
        (_) async => http.Response(
          jsonEncode({
            'mensagem': 'Algo deu errado do nosso lado. Tente de novo em instantes.',
            'campo': null,
            'regra': null,
          }),
          500,
          headers: {'content-type': 'application/json'},
        ),
      );

      await expectLater(
        sessao.comRenovacao(
          () async => throw ApiException(401, jsonEncode({'mensagem': 'Sessão expirada.'})),
          api.conta,
        ),
        throwsA(isA<ErroDeRede>()),
      );

      expect(perdeu, 0);
      expect(sessao.autenticada, isTrue);
    });

    test('sem token de renovação nem tenta renovar', () async {
      var perdeu = 0;
      final sessao = GerenciadorDeSessao(cofre: CofreEmMemoria(), aoPerderASessao: () => perdeu++);
      final api = apiFalsa((_) async => json200(sessaoNova));

      await expectLater(
        sessao.comRenovacao(
          () async => throw ApiException(401, jsonEncode({'mensagem': 'x'})),
          api.conta,
        ),
        throwsA(isA<ErroDaApiLocal>()),
      );

      expect(perdeu, 1);
      expect(api.caminhos, isEmpty);
    });

    test('erro que não é 401 sobe sem renovar', () async {
      final sessao = GerenciadorDeSessao(cofre: CofreEmMemoria(), aoPerderASessao: () {});
      await sessao.guardar(acesso: 'a', renovacao: 'r');
      final api = apiFalsa((_) async => json200(sessaoNova));

      await expectLater(
        sessao.comRenovacao(
          () async => throw ApiException(
            422,
            jsonEncode({'mensagem': 'Digite um valor maior que zero', 'campo': 'valor'}),
          ),
          api.conta,
        ),
        throwsA(
          isA<ErroDaApiLocal>()
              .having((e) => e.campo, 'campo', 'valor')
              .having((e) => e.status, 'status', 422),
        ),
      );
      expect(api.caminhos, isEmpty);
    });

    test('a segunda tentativa também pode falhar, e o erro sobe traduzido', () async {
      final sessao = GerenciadorDeSessao(cofre: CofreEmMemoria(), aoPerderASessao: () {});
      await sessao.guardar(acesso: 'a', renovacao: 'r');
      final api = apiFalsa((_) async => json200(sessaoNova));

      var tentativas = 0;
      await expectLater(
        sessao.comRenovacao(() async {
          tentativas++;
          if (tentativas == 1) throw ApiException(401, jsonEncode({'mensagem': 'x'}));
          throw const SocketException('sem rede');
        }, api.conta),
        throwsA(isA<ErroDeRede>().having((e) => e.semInternet, 'semInternet', isTrue)),
      );
      expect(tentativas, 2);
    });

    test('renovação com corpo vazio conta como recusa', () async {
      var perdeu = 0;
      final sessao = GerenciadorDeSessao(cofre: CofreEmMemoria(), aoPerderASessao: () => perdeu++);
      await sessao.guardar(acesso: 'a', renovacao: 'r');
      final api = apiFalsa((_) async => http.Response('', 200));

      await expectLater(
        sessao.comRenovacao(
          () async => throw ApiException(401, jsonEncode({'mensagem': 'x'})),
          api.conta,
        ),
        throwsA(isA<ErroDaApiLocal>()),
      );
      expect(perdeu, 1);
    });

    test('duas chamadas com 401 ao mesmo tempo renovam uma vez só', () async {
      final sessao = GerenciadorDeSessao(cofre: CofreEmMemoria(), aoPerderASessao: () {});
      await sessao.guardar(acesso: 'a', renovacao: 'r');
      final api = apiFalsa((_) async => json200(sessaoNova));

      var primeira = 0;
      var segunda = 0;
      await Future.wait([
        sessao.comRenovacao(() async {
          primeira++;
          if (primeira == 1) throw ApiException(401, jsonEncode({'mensagem': 'x'}));
          return 'a';
        }, api.conta),
        sessao.comRenovacao(() async {
          segunda++;
          if (segunda == 1) throw ApiException(401, jsonEncode({'mensagem': 'x'}));
          return 'b';
        }, api.conta),
      ]);

      // Uma renovação só atende as duas — senão o segundo pedido usaria um token já revogado.
      expect(api.caminhos, ['/auth/renovar']);
    });
  });
}
