// Os fixtures dos testes de tela contra o contrato de verdade.
//
// Toda tela é verificada contra `ApiDeTeste`, que devolve os JSON de `test/apoio/fixtures.dart`.
// Se um deles divergir do OpenAPI — campo com outro nome, tipo trocado, obrigatório ausente —,
// os testes continuam verdes e o app quebra em produção contra a API real.
//
// Aqui cada fixture passa pelo modelo gerado do OpenAPI e volta. A ida prova que o contrato
// aceita o corpo; a volta, comparada campo a campo, prova que nada se perdeu no caminho — que é
// como um campo escrito errado passaria despercebido.

import 'package:flutter_test/flutter_test.dart';
import 'package:medeve_api/api.dart';

import '../apoio/fixtures.dart';

/// Desserializa pelo client gerado e serializa de volta, comparando com o original.
void confereContrato<T>(
  String nome,
  Map<String, dynamic> fixture,
  T? Function(dynamic) desserializar,
  Map<String, dynamic> Function(T) serializar,
) {
  test('$nome bate com o contrato', () {
    final modelo = desserializar(fixture);
    expect(modelo, isNotNull, reason: '$nome não desserializa pelo client gerado');

    final voltou = serializar(modelo as T);
    for (final campo in fixture.keys) {
      expect(
        voltou.containsKey(campo),
        isTrue,
        reason: '$nome tem "$campo", que o contrato não conhece',
      );
    }
    for (final campo in voltou.keys) {
      expect(
        fixture.containsKey(campo),
        isTrue,
        reason: '$nome não tem "$campo", que o contrato exige',
      );
    }
  });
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
    confereContrato<RespostaDoTeo>(
      'resposta do Téo',
      respostaDoTeo(const [
        {'tipo': 'texto', 'texto': 'Anotado!'},
      ], restantes: 2),
      RespostaDoTeo.fromJson,
      (m) => m.toJson().cast<String, dynamic>(),
    );
  });
}
