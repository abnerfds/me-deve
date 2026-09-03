import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dados/sessao.dart';
import 'provedores.dart';

/// A chave do tema no cofre. Mora junto dos tokens porque é o armazenamento que já existe.
///
/// Depois de RN-149 o cofre deixou de ser a verdade e virou **cache**: quem manda é a conta. Ele
/// continua existindo por um motivo só — pintar a pele certa no primeiro quadro, antes de o
/// perfil chegar do servidor. Sem isso o app abriria claro e piscaria para escuro a cada abertura.
const chaveDoTema = 'medeve.tema';

/// Qual pele o app veste (`16d`).
///
/// Segue o sistema por padrão, que é o que o desenho pede: quem já escolheu escuro no Android
/// espera o app escuro sem ter de pedir de novo. A escolha manual em Ajustes sobrescreve.
class TemaEscolhido extends StateNotifier<ThemeMode> {
  TemaEscolhido(this._cofre) : super(ThemeMode.system) {
    _carregar();
  }

  final CofreDeTokens _cofre;

  /// Se a conta, ou a pessoa, já decidiu nesta execução.
  ///
  /// O cofre é lido por canal de plataforma, e a primeira leitura do Keystore inicializa o
  /// provedor de cripto — ela pode chegar **depois** do perfil. Sem esta guarda, o cache velho
  /// atropelava a conta e quem trocou de tema noutro aparelho abria este no tema antigo, que é
  /// exatamente o defeito que RN-149 existe para corrigir.
  bool _decidido = false;

  /// As três de `16d`, com o mesmo nome que o domínio usa (RN-149).
  static const aparencias = {'sistema', 'claro', 'escuro'};

  /// RN-149 — o que a conta guarda, traduzido para o `ThemeMode` do Flutter.
  ///
  /// O domínio fala português e o Flutter fala inglês; a tradução acontece aqui, na borda, e não
  /// espalhada pelas telas. Valor desconhecido cai em "sistema": um servidor mais novo que este
  /// app não pode deixar a tela sem pele nenhuma.
  static ThemeMode daConta(String tema) => switch (tema) {
    'claro' => ThemeMode.light,
    'escuro' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  /// O caminho de volta: o que a conta vai guardar.
  static String nomeNaConta(ThemeMode modo) => switch (modo) {
    ThemeMode.light => 'claro',
    ThemeMode.dark => 'escuro',
    ThemeMode.system => 'sistema',
  };

  Future<void> _carregar() async {
    final guardado = await _cofre.ler(chaveDoTema);
    if (guardado == null || _decidido) return;
    state = ThemeMode.values.firstWhere(
      (modo) => modo.name == guardado,
      orElse: () => ThemeMode.system,
    );
  }

  /// RN-149 — chegou o perfil: a conta manda, e o cache passa a valer o mesmo.
  ///
  /// É o que faz a pele acompanhar quem entrou. Entrar em outro aparelho, ou reinstalar, traz o
  /// tema escolhido sem ninguém escolher de novo.
  Future<void> sincronizar(String tema) async {
    _decidido = true;
    final modo = daConta(tema);
    final conhecido = aparencias.contains(tema);
    if (modo == state) return;
    state = modo;
    // Tema que este app não sabe pintar — um servidor mais novo — pinta como o sistema, mas
    // **não** entra no cache: gravar apagaria a escolha real, e a próxima abertura fria
    // começaria errada por causa de um valor que nem é dela.
    if (conhecido) await _cofre.gravar(chaveDoTema, modo.name);
  }

  /// Saiu da conta: a pele da pessoa anterior não fica na tela de entrar nem na sessão seguinte.
  Future<void> esquecer() async {
    _decidido = false;
    state = ThemeMode.system;
    await _cofre.apagar(chaveDoTema);
  }

  /// A escolha em `16d`. Pinta na hora e guarda o cache; quem manda para o servidor é a tela,
  /// que sabe desfazer a escolha se o servidor recusar.
  Future<void> escolher(ThemeMode modo) async {
    _decidido = true;
    state = modo;
    await _cofre.gravar(chaveDoTema, modo.name);
  }
}

final temaEscolhidoProvider = StateNotifierProvider<TemaEscolhido, ThemeMode>(
  (ref) => TemaEscolhido(ref.watch(cofreProvider)),
);
