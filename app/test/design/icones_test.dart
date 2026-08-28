import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/icones.dart';

/// `12e` — o set de ícones é único e cada um entra com o nome acessível da tabela.
void main() {
  group('12e — set de ícones', () {
    test('a tabela do desenho está inteira, com os nomes exatos', () {
      final tabela = <IconData, String>{
        Icons.arrow_back_rounded: 'Voltar',
        Icons.mic_rounded: 'Falar com o Téo',
        Icons.keyboard_rounded: 'Digitar',
        Icons.send_rounded: 'Enviar',
        Icons.visibility_rounded: 'Mostrar senha',
        Icons.visibility_off_rounded: 'Ocultar senha',
        Icons.more_horiz_rounded: 'Mais opções',
        Icons.edit_rounded: 'Editar dívida',
        Icons.check_circle_rounded: 'Marcar como quitada',
        Icons.share_rounded: 'Compartilhar histórico',
        Icons.delete_rounded: 'Apagar dívida',
        Icons.close_rounded: 'Fechar',
        Icons.chevron_right_rounded: 'Abrir',
        Icons.add_rounded: 'Nova dívida',
        Icons.home_rounded: 'Início',
        Icons.donut_small_rounded: 'Resumo',
        Icons.settings_rounded: 'Ajustes',
        Icons.event_rounded: 'Vencimento',
        Icons.notifications_rounded: 'Lembretes',
        Icons.person_rounded: 'Contatos',
      };

      final doApp = {for (final i in Icones.todos) i.desenho: i.nome};
      for (final entrada in tabela.entries) {
        expect(
          doApp[entrada.key],
          entrada.value,
          reason: 'o ícone ${entrada.value} saiu do set ou mudou de nome',
        );
      }
    });

    test('nenhum ícone repete desenho nem nome', () {
      final desenhos = Icones.todos.map((i) => i.desenho).toSet();
      final nomes = Icones.todos.map((i) => i.nome).toSet();

      expect(desenhos, hasLength(Icones.todos.length));
      expect(nomes, hasLength(Icones.todos.length));
    });

    test('a família é a arredondada do desenho', () {
      // O `codePoint` das Rounded difere das cheias: comparar com o arredondado garante que
      // ninguém trocou o set no meio do caminho.
      for (final icone in Icones.todos) {
        expect(icone.desenho.fontFamily, 'MaterialIcons');
      }
      expect(Icones.voltar.desenho, Icons.arrow_back_rounded);
      expect(Icones.voltar.desenho, isNot(Icons.arrow_back));
    });

    test('todo nome é uma ação ou um destino, nunca a forma do ícone', () {
      for (final icone in Icones.todos) {
        expect(icone.nome.trim(), isNotEmpty);
        expect(icone.nome.toLowerCase(), isNot(contains('ícone')));
        expect(icone.nome[0], icone.nome[0].toUpperCase());
      }
    });
  });
}
