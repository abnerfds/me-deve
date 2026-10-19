import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:medeve/dados/sessao.dart';
import 'package:medeve/estado/provedores.dart';

ProviderContainer recipiente() {
  final container = ProviderContainer(
    overrides: [
      cofreProvider.overrideWithValue(CofreEmMemoria()),
      enderecoProvider.overrideWithValue('http://teste'),
      clienteHttpProvider.overrideWithValue(MockClient((_) async => http.Response('{}', 200))),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('o cliente aponta para o endereço configurado e leva o Accept', () {
    final container = recipiente();
    final cliente = container.read(clienteProvider);

    expect(cliente.basePath, 'http://teste');
    expect(cliente.defaultHeaderMap['Accept'], 'application/json');
    expect(cliente.authentication, isA<AutenticacaoPorToken>());
  });

  test('as duas APIs compartilham o mesmo cliente', () {
    final container = recipiente();
    expect(container.read(contaApiProvider).apiClient, same(container.read(clienteProvider)));
    expect(container.read(devedoresApiProvider).apiClient, same(container.read(clienteProvider)));
  });

  test('perder a sessão incrementa o sinal que a raiz do app observa', () {
    final container = recipiente();
    expect(container.read(sessaoPerdidaProvider), 0);

    // RN-102 — é este sinal que devolve o usuário para `8c`.
    container.read(sessaoProvider).aoPerderASessao();
    expect(container.read(sessaoPerdidaProvider), 1);
  });

  test('o perfil começa vazio', () {
    expect(recipiente().read(perfilProvider), isNull);
  });

  test('o rascunho acumula nome e e-mail sem perder o outro campo', () {
    const vazio = RascunhoDaConta();
    expect(vazio.nome, '');
    expect(vazio.email, '');

    final comNome = vazio.comNome('Marina');
    expect(comNome.nome, 'Marina');
    expect(comNome.email, '');

    final completo = comNome.comEmail('marina@gmail.com');
    expect(completo.nome, 'Marina');
    expect(completo.email, 'marina@gmail.com');

    // Voltar e corrigir o nome não apaga o e-mail já digitado.
    expect(completo.comNome('Marina Souza').email, 'marina@gmail.com');
  });

  test('sem dart-define, o app aponta para a API de produção', () {
    final container = ProviderContainer(
      overrides: [cofreProvider.overrideWithValue(CofreEmMemoria())],
    );
    addTearDown(container.dispose);
    // O valor é o padrão do `String.fromEnvironment`: os testes rodam sem `--dart-define`, e
    // um endereço de desenvolvimento vazando para o build de release iria para a loja.
    expect(container.read(enderecoProvider), 'https://api.medeve.atoslogos.com');
  });
}
