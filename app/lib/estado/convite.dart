import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dados/convite.dart';
import '../dados/sessao.dart';
import 'provedores.dart';

/// O convite que espera a pessoa entrar ou criar a conta (`49b`, `49c`) e decidir (`49a`).
///
/// Fica no cofre: quem fecha o app no meio do cadastro, ou sai para trocar de conta (`49d`), volta
/// com o convite ainda guardado. Sai dele quando a pessoa decide, ou quando ele não funciona.
class GuardaDoConvite extends StateNotifier<ConviteAberto?> {
  GuardaDoConvite({required CofreDeTokens cofre, required EntradaDeConvites entrada})
    : _cofre = cofre,
      _entrada = entrada,
      super(null);

  final CofreDeTokens _cofre;
  final EntradaDeConvites _entrada;
  StreamSubscription<String>? _assinatura;

  static const _chave = 'convite_aberto';

  /// O `referrer` só tem o que dizer na primeira abertura depois de instalar. Lido de novo, ele
  /// devolveria o mesmo convite a cada abertura, mesmo depois de a pessoa decidir.
  static const _chaveDoReferrer = 'referrer_lido';

  /// Na abertura do app. O mais novo vence: o link que abriu o app, depois o da loja, depois o
  /// guardado.
  Future<void> carregar() async {
    final guardado = await _cofre.ler(_chave);
    var convite = guardado == null ? null : ConviteAberto(guardado);
    if (await _cofre.ler(_chaveDoReferrer) == null) {
      await _cofre.gravar(_chaveDoReferrer, 'sim');
      convite = conviteDoReferrer(await _entrada.referrer()) ?? convite;
    }
    convite = conviteDoLink(await _entrada.linkInicial()) ?? convite;
    await _guardar(convite);
    _assinatura ??= _entrada.links.listen((link) {
      final novo = conviteDoLink(link);
      if (novo != null) unawaited(_guardar(novo));
    });
  }

  /// A pessoa decidiu (`49a`) ou o convite não funciona (`49d`).
  Future<void> esquecer() => _guardar(null);

  Future<void> _guardar(ConviteAberto? convite) async {
    if (convite == null) {
      await _cofre.apagar(_chave);
    } else {
      await _cofre.gravar(_chave, convite.token);
    }
    if (mounted) state = convite;
  }

  @override
  void dispose() {
    unawaited(_assinatura?.cancel());
    super.dispose();
  }
}

/// O canal do Android. Sobrescrito nos testes pela `EntradaAnotada`.
final entradaDeConvitesProvider = Provider<EntradaDeConvites>((ref) => EntradaDoAndroid());

final conviteProvider = StateNotifierProvider<GuardaDoConvite, ConviteAberto?>(
  (ref) => GuardaDoConvite(
    cofre: ref.watch(cofreProvider),
    entrada: ref.watch(entradaDeConvitesProvider),
  ),
);
