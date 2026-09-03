import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/sessao.dart';
import 'package:medeve/estado/tema.dart';

/// `16d` — qual pele o app veste, e o que sobrevive ao fechar do app.
void main() {
  group('escolha de aparência', () {
    test('sem escolha guardada, segue o sistema', () async {
      final tema = TemaEscolhido(CofreEmMemoria());
      await Future<void>.delayed(Duration.zero);

      expect(tema.state, ThemeMode.system);
    });

    test('a escolha sobrevive ao fechar do app', () async {
      // Trocar de tema e ver o app voltar ao anterior na próxima abertura é pior que não ter a
      // opção: a pessoa acha que o app ignorou o que ela pediu.
      final cofre = CofreEmMemoria();
      await TemaEscolhido(cofre).escolher(ThemeMode.dark);

      final depoisDeReabrir = TemaEscolhido(cofre);
      await Future<void>.delayed(Duration.zero);

      expect(depoisDeReabrir.state, ThemeMode.dark);
      expect(await cofre.ler(chaveDoTema), 'dark');
    });

    test('escolher já vale na hora, antes de o cofre responder', () async {
      // A tela muda no toque; gravar é consequência, não pré-requisito.
      final tema = TemaEscolhido(CofreEmMemoria());
      final gravando = tema.escolher(ThemeMode.light);

      expect(tema.state, ThemeMode.light);
      await gravando;
    });

    test('a conta manda: o perfil que chega troca a pele', () async {
      // RN-149 — entrar em outro aparelho traz o tema escolhido, sem escolher de novo.
      final cofre = CofreEmMemoria();
      final tema = TemaEscolhido(cofre);
      await Future<void>.delayed(Duration.zero);

      await tema.sincronizar('escuro');

      expect(tema.state, ThemeMode.dark);
      // E o cache passa a valer o mesmo, para a próxima abertura não piscar.
      expect(await cofre.ler(chaveDoTema), 'dark');
    });

    test('perfil com a mesma pele não escreve no cofre de novo', () async {
      // O perfil chega a cada abertura e a cada salvamento em Ajustes; gravar em toda passagem
      // seria escrita no Keystore por nada.
      final cofre = CofreEmMemoria();
      final tema = TemaEscolhido(cofre);
      await Future<void>.delayed(Duration.zero);

      await tema.sincronizar('sistema');

      expect(await cofre.ler(chaveDoTema), isNull);
    });

    test('tema que este app não conhece cai no sistema', () async {
      // RN-149 — servidor mais novo que o app instalado não pode deixar a tela sem pele.
      final tema = TemaEscolhido(CofreEmMemoria());
      await Future<void>.delayed(Duration.zero);
      await tema.sincronizar('claro');

      await tema.sincronizar('contraste-alto');

      expect(tema.state, ThemeMode.system);
    });

    test('as três peles vão e voltam da conta pelo mesmo nome', () async {
      // RN-149 — a tradução é a borda entre o português do domínio e o inglês do Flutter.
      for (final modo in ThemeMode.values) {
        expect(TemaEscolhido.daConta(TemaEscolhido.nomeNaConta(modo)), modo);
      }
      expect(TemaEscolhido.nomeNaConta(ThemeMode.light), 'claro');
      expect(TemaEscolhido.nomeNaConta(ThemeMode.dark), 'escuro');
      expect(TemaEscolhido.nomeNaConta(ThemeMode.system), 'sistema');
    });

    test('o cofre respondendo tarde não atropela a conta', () async {
      // A primeira leitura do Keystore inicializa o provedor de cripto do Android e pode chegar
      // **depois** do perfil. Sem guarda, o cache velho ganhava da conta — e quem trocou de
      // tema noutro aparelho abria este no tema antigo, que é o defeito que RN-149 corrige.
      final cofre = CofreLento()..gravado[chaveDoTema] = 'light';
      final tema = TemaEscolhido(cofre);

      await tema.sincronizar('escuro');
      cofre.responder();
      await Future<void>.delayed(Duration.zero);

      expect(tema.state, ThemeMode.dark);
    });

    test('tema que este app não conhece não apaga o cache', () async {
      // Servidor mais novo mandando uma pele que este app não sabe pintar: ele pinta como o
      // sistema, mas gravar isso apagaria a escolha real, e a próxima abertura fria começaria
      // errada por causa de um valor que nem é dela.
      final cofre = CofreEmMemoria();
      await cofre.gravar(chaveDoTema, 'dark');
      final tema = TemaEscolhido(cofre);
      await Future<void>.delayed(Duration.zero);

      await tema.sincronizar('contraste-alto');

      expect(tema.state, ThemeMode.system);
      expect(await cofre.ler(chaveDoTema), 'dark');
    });

    test('sair da conta não deixa a pele da pessoa anterior', () async {
      // A pele é da conta. Sem isto, ela ficava na tela de entrar e nos primeiros quadros de
      // quem entrasse depois.
      final cofre = CofreEmMemoria();
      final tema = TemaEscolhido(cofre);
      await tema.escolher(ThemeMode.dark);

      await tema.esquecer();

      expect(tema.state, ThemeMode.system);
      expect(await cofre.ler(chaveDoTema), isNull);
    });

    test('valor estranho no cofre volta a seguir o sistema', () async {
      // Versão futura que grave outro nome, ou dado corrompido: o app abre no modo do sistema
      // em vez de quebrar.
      final cofre = CofreEmMemoria();
      await cofre.gravar(chaveDoTema, 'arco-íris');

      final tema = TemaEscolhido(cofre);
      await Future<void>.delayed(Duration.zero);

      expect(tema.state, ThemeMode.system);
    });
  });
}

/// Um cofre que só responde quando mandarem — é o que a leitura por canal de plataforma faz na
/// primeira vez, enquanto o Android inicializa o provedor de cripto.
class CofreLento implements CofreDeTokens {
  final Map<String, String> gravado = {};
  final List<({Completer<String?> quem, String? valor})> _pendentes = [];

  void responder() {
    for (final pendente in _pendentes) {
      pendente.quem.complete(pendente.valor);
    }
    _pendentes.clear();
  }

  @override
  Future<String?> ler(String chave) {
    final completer = Completer<String?>();
    // O valor é fotografado **agora**: é o que a leitura do canal de plataforma leva consigo.
    // Resolver no `responder` faria a leitura enxergar o que foi gravado depois dela, e aí o
    // teste nunca veria o cache velho atropelar a conta.
    _pendentes.add((quem: completer, valor: gravado[chave]));
    return completer.future;
  }

  @override
  Future<void> gravar(String chave, String valor) async => gravado[chave] = valor;

  @override
  Future<void> apagar(String chave) async => gravado.remove(chave);
}
