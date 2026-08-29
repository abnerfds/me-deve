import 'package:flutter_contacts/flutter_contacts.dart';

/// Um contato escolhido na agenda do aparelho (`1g`).
///
/// Só o nome: o seletor nativo devolve nome e id sem pedir permissão nenhuma, e é o nome que o
/// campo de `1g` precisa. Pedir a permissão de agenda para preencher um campo de texto seria
/// caro demais para o que o app ganha.
class ContatoEscolhido {
  const ContatoEscolhido({required this.nome});

  final String nome;
}

/// A agenda do aparelho. Interface porque escolher um contato abre a tela do Android — não há
/// como um teste de widget passar por ali sem simular o canal nativo.
abstract interface class Agenda {
  /// Abre o seletor e devolve o contato, ou `null` se a pessoa desistir.
  Future<ContatoEscolhido?> escolher();
}

// Fora da cobertura: adaptador sobre o plugin de contatos. O comportamento observável é a tela
// do Android; quem confere é a jornada em emulador.
// coverage:ignore-start
class AgendaDoAndroid implements Agenda {
  const AgendaDoAndroid();

  @override
  Future<ContatoEscolhido?> escolher() async {
    final contato = await FlutterContacts.native.showPicker();
    final nome = contato?.displayName?.trim() ?? '';
    return nome.isEmpty ? null : ContatoEscolhido(nome: nome);
  }
}
// coverage:ignore-end

/// Agenda que não devolve ninguém — usada nos testes, onde não há contatos de verdade.
class AgendaVazia implements Agenda {
  const AgendaVazia();

  @override
  Future<ContatoEscolhido?> escolher() async => null;
}
