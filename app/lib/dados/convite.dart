import 'dart:async';

import 'package:flutter/services.dart';

/// O convite aberto por um link (`49a`), do jeito que ele chegou ao app: o token com a marca
/// `e.` na frente quando o link é o do e-mail (RN-188). A API aceita com ou sem a marca, então ele
/// vai inteiro para ela.
class ConviteAberto {
  const ConviteAberto(this.token);

  final String token;

  /// `49c` — só a conta daquele e-mail pode aceitar: a faixa do cadastro pede o mesmo e-mail.
  bool get porEmail => token.startsWith('e.');

  @override
  bool operator ==(Object other) => other is ConviteAberto && other.token == token;

  @override
  int get hashCode => token.hashCode;
}

/// A forma do token, a mesma que a página `/convite` confere: o que não tem essa forma não é
/// convite, e não vai para a API.
final _forma = RegExp(r'^(e\.)?[A-Za-z0-9_-]{20,128}$');

ConviteAberto? _seTiverAForma(String token) => _forma.hasMatch(token) ? ConviteAberto(token) : null;

/// `https://medeve.atoslogos.com/convite#<token>` (o link do e-mail e o "Compartilhar link") ou
/// `/convite/<token>` (o botão da página, que abre o app por `intent://`, onde o `#` não cabe).
ConviteAberto? conviteDoLink(String? link) {
  final uri = Uri.tryParse(link ?? '');
  if (uri == null || uri.host != 'medeve.atoslogos.com') return null;
  return switch (uri.pathSegments) {
    ['convite'] => _seTiverAForma(uri.fragment),
    ['convite', final token] => _seTiverAForma(token),
    _ => null,
  };
}

/// O `referrer` da Play Store, que a página manda como `convite=<token>`. Quem instalou por outro
/// caminho chega com o `utm_…` da loja, sem convite.
ConviteAberto? conviteDoReferrer(String? referrer) =>
    _seTiverAForma(Uri.splitQueryString(referrer ?? '')['convite'] ?? '');

/// De onde o convite chega: o link que abriu o app, os que chegam com ele aberto, e o `referrer`
/// da instalação.
abstract interface class EntradaDeConvites {
  Future<String?> linkInicial();
  Future<String?> referrer();
  Stream<String> get links;
}

// Fora da cobertura: o adaptador só repassa o canal `medeve/convite` da `MainActivity`. O que o
// app faz com o que chega — ler o link, guardar, abrir `49a` — tem teste em `convite_test.dart` e
// `casca_test.dart`, pela `EntradaAnotada`; a peça Android tem o gate de
// `api/tests/qualidade/test_convite_android.py`, e a prova de ponta a ponta é no aparelho.
// coverage:ignore-start
class EntradaDoAndroid implements EntradaDeConvites {
  EntradaDoAndroid() {
    _canal.setMethodCallHandler((chamada) async {
      if (chamada.method == 'link') _links.add(chamada.arguments as String);
    });
  }

  static const _canal = MethodChannel('medeve/convite');
  final _links = StreamController<String>.broadcast();

  @override
  Future<String?> linkInicial() => _canal.invokeMethod<String>('linkInicial');

  @override
  Future<String?> referrer() => _canal.invokeMethod<String>('referrer');

  @override
  Stream<String> get links => _links.stream;
}
// coverage:ignore-end

/// Para os testes: o que o Android entregaria.
class EntradaAnotada implements EntradaDeConvites {
  EntradaAnotada({this.inicial, this.daLoja, this.falhar = false});

  final String? inicial;
  final String? daLoja;

  /// O canal que falha: a abertura do app não pode depender dele.
  final bool falhar;
  int referrersLidos = 0;
  final _links = StreamController<String>.broadcast();

  /// Um link que chega com o app aberto.
  void abrir(String link) => _links.add(link);

  @override
  Future<String?> linkInicial() async {
    if (falhar) throw StateError('canal fora do ar');
    return inicial;
  }

  @override
  Future<String?> referrer() async {
    referrersLidos++;
    return daLoja;
  }

  @override
  Stream<String> get links => _links.stream;
}
