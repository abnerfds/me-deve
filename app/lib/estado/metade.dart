import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dados/sessao.dart';
import 'provedores.dart';

/// `48a`/`50a` — qual metade do Início abre: a última que a pessoa usou, lembrada no aparelho. A
/// exceção é a primeira abertura depois de aceitar um convite, que cai em "Eu devo".
class LembrancaDaMetade extends StateNotifier<bool> {
  LembrancaDaMetade(this._cofre) : super(false);

  final CofreDeTokens _cofre;

  static const _chave = 'metade_do_inicio';

  /// `true` é "Eu devo".
  Future<void> carregar() async {
    final guardada = await _cofre.ler(_chave);
    if (mounted) state = guardada == 'eu_devo';
  }

  /// A metade é da conta: quem entra depois no mesmo aparelho não herda "Eu devo", que diria que
  /// a pessoa anterior deve a alguém.
  Future<void> esquecer() async {
    state = false;
    await _cofre.apagar(_chave);
  }

  Future<void> escolher({required bool euDevo}) async {
    state = euDevo;
    await _cofre.gravar(_chave, euDevo ? 'eu_devo' : 'me_devem');
  }
}

final metadeProvider = StateNotifierProvider<LembrancaDaMetade, bool>(
  (ref) => LembrancaDaMetade(ref.watch(cofreProvider)),
);
