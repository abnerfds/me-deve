import 'package:package_info_plus/package_info_plus.dart';

/// A versão instalada, que `1l` mostra ("Me Deve v1.0 · dados criptografados na nuvem").
///
/// Atrás de interface como as outras fronteiras de plataforma: o número vem do pacote montado,
/// não de uma constante no código — a partir da 1.0.1 a tela mentiria.
abstract class VersaoDoApp {
  Future<String> numero();
}

/// O que roda no aparelho: lê o `version` do `pubspec.yaml` embutido no pacote.
//
// Fora da cobertura: `PackageInfo.fromPlatform` é uma chamada ao canal nativo do Android, que
// não existe num teste de widget. O que dá para verificar — que a tela mostra o número que
// recebeu — está em `ajustes_test.dart`, com a implementação de teste no lugar desta.
// coverage:ignore-start
class VersaoDoPacote implements VersaoDoApp {
  const VersaoDoPacote();

  @override
  Future<String> numero() async => (await PackageInfo.fromPlatform()).version;
}
// coverage:ignore-end

/// Nos testes o número é escolhido: golden com versão variável seria golden instável.
class VersaoFixa implements VersaoDoApp {
  const VersaoFixa(this.valor);

  final String valor;

  @override
  Future<String> numero() async => valor;
}
