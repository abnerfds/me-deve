import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:medeve_api/api.dart';

import '../dados/sessao.dart';

/// Endereço da API. Trocado no build com `--dart-define=MEDEVE_API=...`.
const enderecoDaApi = String.fromEnvironment(
  'MEDEVE_API',
  defaultValue: 'https://api.medeve.app',
);

/// Cofre real do Android. Nos testes é sobrescrito por [CofreEmMemoria], que não depende de
/// plugin de plataforma — teste de widget não sobe canal nativo.
// Fora da cobertura: adaptador de três linhas sobre o plugin de armazenamento seguro. Não há
// lógica para verificar — cobrir exigiria simular o canal nativo, o que testaria o simulador e
// não o app. O comportamento de sessão é verificado contra `CofreEmMemoria`, e o armazenamento
// real é exercitado na jornada em emulador.
// coverage:ignore-start
class CofreSeguro implements CofreDeTokens {
  const CofreSeguro(this._armazenamento);

  final FlutterSecureStorage _armazenamento;

  @override
  Future<String?> ler(String chave) => _armazenamento.read(key: chave);

  @override
  Future<void> gravar(String chave, String valor) =>
      _armazenamento.write(key: chave, value: valor);

  @override
  Future<void> apagar(String chave) => _armazenamento.delete(key: chave);
}

final cofreProvider = Provider<CofreDeTokens>((ref) {
  return const CofreSeguro(FlutterSecureStorage());
});
// coverage:ignore-end

/// Sinaliza que a sessão caiu de vez — o app leva o usuário para "Entrar" (`8c`).
final sessaoPerdidaProvider = StateProvider<int>((ref) => 0);

final sessaoProvider = Provider<GerenciadorDeSessao>((ref) {
  return GerenciadorDeSessao(
    cofre: ref.watch(cofreProvider),
    aoPerderASessao: () => ref.read(sessaoPerdidaProvider.notifier).state++,
  );
});

/// O `Client` do `package:http`. Sobrescrito nos testes por um `MockClient`, para nenhuma
/// suíte tocar a rede.
final clienteHttpProvider = Provider<http.Client>((ref) => http.Client());

/// Cliente da API. O endereço é sobrescrito nos testes de jornada.
final clienteProvider = Provider<ApiClient>((ref) {
  final cliente = ApiClient(
    basePath: ref.watch(enderecoProvider),
    authentication: AutenticacaoPorToken(ref.watch(sessaoProvider)),
  );
  cliente.addDefaultHeader('Accept', 'application/json');
  cliente.client = ref.watch(clienteHttpProvider);
  return cliente;
});

final enderecoProvider = Provider<String>((ref) => enderecoDaApi);

final contaApiProvider = Provider<ContaApi>((ref) => ContaApi(ref.watch(clienteProvider)));

final devedoresApiProvider =
    Provider<DevedoresApi>((ref) => DevedoresApi(ref.watch(clienteProvider)));

/// Perfil de quem está logado (`1l`, `12b`). Nulo antes de entrar.
final perfilProvider = StateProvider<Perfil?>((ref) => null);

/// O que o onboarding acumulou entre os passos 2 e 4.
@immutable
class RascunhoDaConta {
  const RascunhoDaConta({this.nome = '', this.email = ''});

  final String nome;
  final String email;

  RascunhoDaConta comNome(String valor) => RascunhoDaConta(nome: valor, email: email);
  RascunhoDaConta comEmail(String valor) => RascunhoDaConta(nome: nome, email: valor);
}

final rascunhoProvider = StateProvider<RascunhoDaConta>((ref) => const RascunhoDaConta());
