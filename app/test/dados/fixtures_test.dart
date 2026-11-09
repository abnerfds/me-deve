// Os fixtures dos testes de tela contra o contrato de verdade.
//
// Toda tela é verificada contra `ApiDeTeste`, que devolve os JSON de `test/apoio/fixtures.dart`.
// Se um deles divergir do OpenAPI — campo com outro nome, tipo trocado, obrigatório ausente —,
// os testes continuam verdes e o app quebra em produção contra a API real.
//
// Cada fixture passa pelo modelo gerado do OpenAPI e volta, e os dois lados são comparados por
// inteiro. O que isso pega: campo que o contrato não conhece (some na volta), campo obrigatório
// ausente (não desserializa), tipo incompatível, e conversão que muda o dado no caminho — data
// que volta noutro formato, número que vira texto.
//
// O que isso **não** pega, por construção: um valor plausível e errado. O modelo é montado a
// partir do próprio fixture, então "R$ 1,00" onde deveria haver "R$ 450,00" volta igual. Quem
// garante que os valores são os que a API produz são os testes da API — o `openapi.json` é
// gerado dela — e o cenário canônico de `tests/dominio/cenario.py`.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:medeve_api/api.dart';

import '../apoio/fixtures.dart';

/// Desserializa pelo client gerado, serializa de volta e compara **valor a valor**.
///
/// Comparar só as chaves deixaria passar o que mais dói: um número onde vai texto, uma data em
/// outro formato, um objeto aninhado com campo faltando. A ida prova que o contrato aceita o
/// corpo; a volta, comparada por inteiro, prova que nada se perdeu nem mudou no caminho.
///
/// O que o fixture não escreve, o contrato pode preencher com nulo — é o que a API faz com os
/// campos opcionais. O que ele **não** pode é mudar valor nenhum, nem inventar um campo cheio.
void confereContrato<T>(
  String nome,
  Map<String, dynamic> fixture,
  T? Function(dynamic) desserializar,
  Map<String, dynamic> Function(T) serializar,
) {
  test('$nome bate com o contrato', () {
    final modelo = desserializar(fixture);
    expect(modelo, isNotNull, reason: '$nome não desserializa pelo client gerado');

    final voltou = _canonico(serializar(modelo as T));
    final divergencias = <String>[];
    _comparar(nome, fixture, voltou, divergencias);
    expect(divergencias, isEmpty, reason: divergencias.join('\n'));
  });
}

/// Põe o que o client devolveu na mesma forma do fixture: modelos aninhados viram mapas e
/// instantes viram o texto ISO que a API manda.
Object? _canonico(Object? valor) => jsonDecode(jsonEncode(valor, toEncodable: _paraJson));

Object? _paraJson(Object? valor) {
  if (valor is DateTime) return valor.toUtc().toIso8601String();
  return (valor as dynamic).toJson();
}

/// Milissegundos zerados não são diferença de contrato: `2026-09-27T03:00:00Z` e
/// `2026-09-27T03:00:00.000Z` são o mesmo instante.
String _semMilissegundos(String texto) => texto.replaceFirst('.000Z', 'Z');

void _comparar(String onde, Object? esperado, Object? obtido, List<String> divergencias) {
  if (esperado is Map && obtido is Map) {
    for (final chave in esperado.keys) {
      if (!obtido.containsKey(chave)) {
        divergencias.add('$onde.$chave: o contrato não conhece este campo');
        continue;
      }
      _comparar('$onde.$chave', esperado[chave], obtido[chave], divergencias);
    }
    for (final chave in obtido.keys) {
      final extra = obtido[chave];
      // Nulo e lista vazia são o "não veio nada" do contrato: o fixture não precisa escrevê-los.
      final vazio = extra == null || (extra is List && extra.isEmpty);
      if (!esperado.containsKey(chave) && !vazio) {
        divergencias.add('$onde.$chave: o contrato traz "$extra" e o fixture, nada');
      }
    }
    return;
  }

  if (esperado is List && obtido is List) {
    if (esperado.length != obtido.length) {
      divergencias.add('$onde: ${esperado.length} itens no fixture, ${obtido.length} de volta');
      return;
    }
    for (var i = 0; i < esperado.length; i++) {
      _comparar('$onde[$i]', esperado[i], obtido[i], divergencias);
    }
    return;
  }

  final a = esperado is String ? _semMilissegundos(esperado) : esperado;
  final b = obtido is String ? _semMilissegundos(obtido) : obtido;
  if (a != b) divergencias.add('$onde: fixture tem "$a" e o contrato devolve "$b"');
}

void main() {
  group('os fixtures dos testes de tela seguem o OpenAPI versionado', () {
    confereContrato<Perfil>(
      'perfil',
      perfil(),
      Perfil.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<Perfil>(
      'perfil de assinante',
      perfil(pro: true),
      Perfil.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<DevedorNaLista>(
      'devedor na lista',
      carlosNaLista,
      DevedorNaLista.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<PaginaDeDevedores>(
      'página de devedores',
      lista,
      PaginaDeDevedores.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<DetalheDoDevedor>(
      'detalhe do devedor',
      detalhe(),
      DetalheDoDevedor.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<DividaLida>(
      'dívida',
      divida(),
      DividaLida.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<PagamentoRegistrado>(
      'pagamento registrado',
      pagamentoRegistrado(),
      PagamentoRegistrado.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<Resumo>(
      'resumo',
      resumo,
      Resumo.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<Extrato>(
      'extrato do Resumo',
      extrato,
      Extrato.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<Extrato>(
      'extrato da conta nova',
      extratoVazio,
      Extrato.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<RespostaDoTeo>(
      'resposta do Téo',
      respostaDoTeo(const [
        {'tipo': 'texto', 'texto': 'Anotado!'},
      ], restantes: 2),
      RespostaDoTeo.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );

    confereContrato<HistoricoDoTeo>(
      'conversa do Téo',
      conversaDoTeo(
        mensagens: [
          mensagemDoTeo(id: 'm-1', papel: 'usuario', texto: 'Quanto o Carlos me deve?'),
          mensagemDoTeo(id: 'm-2', papel: 'teo', texto: r'O Carlos ainda deve R$ 450,00.'),
        ],
      ),
      HistoricoDoTeo.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<HistoricoDoTeo>(
      'conversa do assinante',
      conversaDoTeo(restantes: null, pro: true),
      HistoricoDoTeo.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<ArquivoExportado>(
      'arquivo exportado',
      arquivoExportado(),
      ArquivoExportado.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<ArquivoExportado>(
      'arquivo exportado em CSV',
      arquivoExportado(nome: 'Carlos-Silva-historico.csv'),
      ArquivoExportado.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<ContaCriada>(
      'conta criada',
      contaCriada(),
      ContaCriada.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<EstadoDoAcompanhamento>(
      'acompanhamento ativo',
      acompanhamento(
        estado: 'ativo',
        nomeDaConta: 'Carlos Henrique Souza',
        desde: '2026-11-09T13:30:00Z',
        tambemAcompanha: ['Carlinhos'],
      ),
      EstadoDoAcompanhamento.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<EstadoDoAcompanhamento>(
      'convite pendente',
      acompanhamento(
        estado: 'convidado',
        convitePor: 'email',
        conviteEnviadoEm: '2026-11-09T13:30:00Z',
        conviteValeAte: '2026-11-16T13:30:00Z',
      ),
      EstadoDoAcompanhamento.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
    confereContrato<Sessao>(
      'sessão aberta',
      sessaoAberta,
      Sessao.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
  });
}
