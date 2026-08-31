import 'package:app_settings/app_settings.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// O reconhecimento de fala do aparelho (`3c`).
///
/// Interface porque o microfone é canal nativo: o teste de widget não passa por ali, e simular
/// o canal testaria o simulador. O que o app garante em teste é o que ele faz com o texto.
abstract interface class Escuta {
  /// Pede a permissão e prepara o reconhecimento. `false` quando não dá para ouvir — sem
  /// permissão ou sem serviço no aparelho — e aí o Téo segue por texto (`12c`).
  Future<bool> preparar();

  /// Se o aparelho já pode ouvir agora, sem pedir nada.
  Future<bool> disponivel();

  /// `12c` — abre os Ajustes do Android na página do app.
  ///
  /// Depois de "não perguntar de novo" o pedido do sistema não aparece mais, e o único caminho
  /// para ligar o microfone é esse. Sem ele o segundo estado de `12c` seria um botão que não
  /// leva a lugar nenhum.
  Future<void> abrirAjustes();

  /// Começa a ouvir. `aoOuvir` recebe a transcrição parcial e a final.
  Future<void> ouvir(void Function(String texto, bool definitivo) aoOuvir);

  /// Para de ouvir mantendo o que já foi transcrito.
  Future<void> parar();

  /// Desiste do que estava sendo dito.
  Future<void> cancelar();
}

/// Se o aparelho pode ouvir agora (`12c`) — a decisão, fora do adaptador.
///
/// `hasPermission` só consulta: não abre diálogo nenhum, e é o que separa "ainda não pedimos"
/// de "já foi concedida". Sem permissão, a barra do Início mostra o convite de `12c` e mais
/// nada acontece pelas costas de ninguém.
///
/// Com a permissão na mão, é preciso **ligar o motor**: `isAvailable` é falso enquanto ninguém
/// chamar `initialize`, e ninguém chamava — a barra mostrava "o mic está sem permissão" para
/// quem tinha dado a permissão no primeiro uso e reabria o app depois.
Future<bool> podeOuvir({
  required Future<bool> Function() temPermissao,
  required bool motorLigado,
  required Future<bool> Function() ligarMotor,
}) async {
  if (!await temPermissao()) return false;
  return motorLigado || await ligarMotor();
}

// Fora da cobertura: adaptador sobre o plugin de fala. Sem canal nativo não há nada a executar,
// e a verificação de verdade é a jornada em emulador. A decisão de quando o aparelho pode ouvir
// mora em `podeOuvir`, acima, e tem teste.
// coverage:ignore-start
class EscutaDoAndroid implements Escuta {
  EscutaDoAndroid([SpeechToText? motor]) : _motor = motor ?? SpeechToText();

  final SpeechToText _motor;

  @override
  Future<bool> preparar() => _motor.initialize();

  @override
  Future<bool> disponivel() => podeOuvir(
    temPermissao: () => _motor.hasPermission,
    motorLigado: _motor.isAvailable,
    ligarMotor: _motor.initialize,
  );

  @override
  Future<void> abrirAjustes() => AppSettings.openAppSettings();

  @override
  Future<void> ouvir(void Function(String texto, bool definitivo) aoOuvir) {
    return _motor.listen(
      onResult: (resultado) => aoOuvir(resultado.recognizedWords, resultado.finalResult),
      listenOptions: SpeechListenOptions(partialResults: true, localeId: 'pt_BR'),
    );
  }

  @override
  Future<void> parar() => _motor.stop();

  @override
  Future<void> cancelar() => _motor.cancel();
}
// coverage:ignore-end

/// Aparelho que não ouve — o padrão dos testes e o caminho de `12c`.
class EscutaIndisponivel implements Escuta {
  const EscutaIndisponivel();

  @override
  Future<bool> preparar() async => false;

  @override
  Future<bool> disponivel() async => false;

  @override
  Future<void> abrirAjustes() async {}

  @override
  Future<void> ouvir(void Function(String texto, bool definitivo) aoOuvir) async {}

  @override
  Future<void> parar() async {}

  @override
  Future<void> cancelar() async {}
}
