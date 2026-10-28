import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:medeve/dados/erros.dart';
import 'package:medeve_api/api.dart';

/// RN-161 — **sem internet é diferente de servidor fora**. Este arquivo é o que garante que o
/// app não mostre `1m` para quem está só sem sinal.
void main() {
  group('tradução das falhas', () {
    test('erro da API vira ErroDaApiLocal com campo e regra', () {
      final erro = traduzirFalha(
        ApiException(
          422,
          jsonEncode({
            'mensagem': 'Maior que os R\$ 450 em aberto — confere o valor?',
            'campo': 'valor',
            'regra': 'RN-084',
          }),
        ),
      );

      expect(erro, isA<ErroDaApiLocal>());
      final api = erro as ErroDaApiLocal;
      expect(api.status, 422);
      expect(api.mensagem, 'Maior que os R\$ 450 em aberto — confere o valor?');
      expect(api.campo, 'valor');
      expect(api.regra, 'RN-084');
      expect(api.toString(), contains('Maior que'));
    });

    test('reconhece os status que mudam o que a tela faz', () {
      ErroDaApiLocal comStatus(int status) =>
          traduzirFalha(ApiException(status, jsonEncode({'mensagem': 'x'}))) as ErroDaApiLocal;

      expect(comStatus(401).sessaoExpirada, isTrue);
      expect(comStatus(402).precisaSerPro, isTrue);
      expect(comStatus(410).foraDoPrazo, isTrue);
      expect(comStatus(422).sessaoExpirada, isFalse);
      expect(comStatus(422).precisaSerPro, isFalse);
      expect(comStatus(422).foraDoPrazo, isFalse);
    });

    test('RN-102 — o 401 da API vem embrulhado em `detail` e ainda vira frase', () {
      // É o único `HTTPException` da API (`dependencias.py`); o FastAPI põe o corpo em `detail`.
      // Lido só no primeiro nível, o JSON cru aparecia na tela de `9c`.
      final erro =
          traduzirFalha(
                ApiException(
                  401,
                  jsonEncode({
                    'detail': {'mensagem': 'Sessão expirada. Entre de novo.'},
                  }),
                ),
              )
              as ErroDaApiLocal;
      expect(erro.mensagem, 'Sessão expirada. Entre de novo.');
      expect(erro.sessaoExpirada, isTrue);
    });

    test('corpo que não é JSON não quebra a tradução', () {
      final erro = traduzirFalha(ApiException(404, '<html>erro</html>')) as ErroDaApiLocal;
      expect(erro.status, 404);
      expect(erro.mensagem, '<html>erro</html>');
      expect(erro.campo, isNull);
    });

    test('JSON malformado cai no genérico em vez de estourar', () {
      final erro = traduzirFalha(ApiException(404, '{isto não é json')) as ErroDaApiLocal;
      expect(erro.status, 404);
    });

    test('corpo nulo tem mensagem genérica', () {
      final erro = traduzirFalha(ApiException(404, null)) as ErroDaApiLocal;
      expect(erro.mensagem, 'Algo deu errado.');
    });

    test('RN-160 — 5xx é servidor fora, não erro de campo', () {
      // Sem isto, um 500 viraria uma mensagem vazia embaixo de um campo qualquer.
      for (final status in [500, 502, 503]) {
        final erro = traduzirFalha(ApiException(status, ''));
        expect(erro, isA<ErroDeRede>(), reason: 'status $status');
        expect((erro as ErroDeRede).semInternet, isFalse);
      }
    });

    test('código 0 do client é falha de conexão, não erro da API', () {
      final erro = traduzirFalha(ApiException(0, 'falhou'));
      expect(erro, isA<ErroDeRede>());
      expect((erro as ErroDeRede).semInternet, isFalse);
    });

    test('RN-161 — falha de conexão embrulhada pelo client ainda é falta de internet', () {
      // O client gerado transforma `SocketException` em `ApiException(400)` com mensagem em
      // inglês. O que vale é o que está dentro.
      final bruto = ApiException.withInner(
        400,
        'Socket operation failed: GET /devedores',
        const SocketException('sem rota'),
        StackTrace.empty,
      );
      final erro = traduzirFalha(bruto) as ErroDeRede;
      expect(erro.semInternet, isTrue);
    });

    test('outra falha embrulhada vira "servidor fora", não erro de campo', () {
      final bruto = ApiException.withInner(
        400,
        'HTTP connection failed: GET /devedores',
        http.ClientException('conexão recusada'),
        StackTrace.empty,
      );
      final erro = traduzirFalha(bruto) as ErroDeRede;
      expect(erro.semInternet, isFalse);
    });

    test('SocketException é falta de internet — RN-161', () {
      final erro = traduzirFalha(const SocketException('sem rota')) as ErroDeRede;
      expect(erro.semInternet, isTrue);
      expect(
        erro.mensagem,
        'Você está sem internet. Suas anotações continuam salvas — a gente sincroniza '
        'quando voltar.',
      );
    });

    test('HttpException é servidor fora — mostra 1m', () {
      final erro = traduzirFalha(const HttpException('502')) as ErroDeRede;
      expect(erro.semInternet, isFalse);
      expect(
        erro.mensagem,
        'Não conseguimos falar com a nuvem agora. Suas anotações estão salvas lá — '
        'nada se perdeu.',
      );
    });

    test('qualquer outra coisa vira falha de servidor', () {
      expect(traduzirFalha(Exception('inesperado')), isA<ErroDeRede>());
      expect(traduzirFalha(StateError('inesperado')), isA<ErroDeRede>());
    });

    test('traduzir duas vezes não muda o resultado', () {
      final uma = traduzirFalha(ApiException(404, jsonEncode({'mensagem': 'sumiu'})));
      expect(traduzirFalha(uma), same(uma));

      const rede = ErroDeRede(semInternet: true);
      expect(traduzirFalha(rede), same(rede));
    });
  });
}
