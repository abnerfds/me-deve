import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dados/sessao.dart';
import 'provedores.dart';

/// A chave do tema no cofre. Mora junto dos tokens porque é o armazenamento que já existe — e
/// porque a escolha precisa sobreviver ao fechar do app, como qualquer preferência.
const chaveDoTema = 'medeve.tema';

/// Qual pele o app veste (`16d`).
///
/// Segue o sistema por padrão, que é o que o desenho pede: quem já escolheu escuro no Android
/// espera o app escuro sem ter de pedir de novo. A escolha manual em Ajustes sobrescreve, e é
/// guardada — trocar de tema e ver o app voltar ao anterior na próxima abertura é pior que não
/// ter a opção.
class TemaEscolhido extends StateNotifier<ThemeMode> {
  TemaEscolhido(this._cofre) : super(ThemeMode.system) {
    _carregar();
  }

  final CofreDeTokens _cofre;

  Future<void> _carregar() async {
    final guardado = await _cofre.ler(chaveDoTema);
    if (guardado == null) return;
    state = ThemeMode.values.firstWhere(
      (modo) => modo.name == guardado,
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> escolher(ThemeMode modo) async {
    state = modo;
    await _cofre.gravar(chaveDoTema, modo.name);
  }
}

final temaEscolhidoProvider = StateNotifierProvider<TemaEscolhido, ThemeMode>(
  (ref) => TemaEscolhido(ref.watch(cofreProvider)),
);
