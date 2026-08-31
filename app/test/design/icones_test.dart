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

    test('nenhum ícone repete desenho, e o nome só repete entre as duas formas da aba', () {
      final desenhos = Icones.todos.map((i) => i.desenho).toSet();
      expect(desenhos, hasLength(Icones.todos.length));

      // `12e` — a aba tem duas formas, contornada e preenchida, e as duas se anunciam com o
      // mesmo nome: para quem ouve a tela, é o mesmo destino.
      final nomes = Icones.todos.map((i) => i.nome).toList();
      final repetidos = nomes.where((n) => nomes.where((o) => o == n).length > 1).toSet();
      expect(repetidos, {'Início', 'Resumo', 'Ajustes'});
    });

    test('todo ícone é da família arredondada, e nenhum é a versão cheia', () {
      // `fontFamily` é 'MaterialIcons' para os dois sets — arredondado e cheio —, então ele não
      // pega troca nenhuma. O que separa os dois é o `codePoint`: aqui, cada ícone do app é
      // comparado com a variante cheia correspondente, que tem de ser **outro** ponto de código.
      const cheios = <IconData>[
        Icons.arrow_back,
        Icons.mic,
        Icons.keyboard,
        Icons.send,
        Icons.visibility,
        Icons.visibility_off,
        Icons.more_horiz,
        Icons.edit,
        Icons.check_circle,
        Icons.share,
        Icons.delete,
        Icons.close,
        Icons.chevron_right,
        Icons.add,
        Icons.home,
        Icons.donut_small,
        Icons.settings,
        Icons.event,
        Icons.notifications,
        Icons.person,
      ];
      final doApp = Icones.todos.map((i) => i.desenho.codePoint).toSet();
      for (final cheio in cheios) {
        expect(
          doApp,
          isNot(contains(cheio.codePoint)),
          reason: 'algum ícone do app é a variante cheia, não a arredondada',
        );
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
