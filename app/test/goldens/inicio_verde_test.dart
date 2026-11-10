@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/inicio_verde.dart' show TrocaDasMetades;
import 'package:medeve/design/cores.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve_api/api.dart';

import '../apoio/fontes.dart';
import '../telas/inicio_test.dart' show hojeDoRetratoVerde, retratoVerde;
import 'telas_test.dart' show retratar;

/// `36b` a `39f` — o Início verde, em pares escuro/claro. O primeiro código de cada par é o
/// escuro, como no desenho.
void main() {
  setUpAll(carregarFontes);

  TelaInicio tela({
    EstadoDoInicio estado = EstadoDoInicio.comDados,
    PaginaDeDevedores? pagina,
    bool anuncio = false,
    String filtro = '',
    int notificacoesNovas = 0,
  }) => TelaInicio(
    hoje: hojeDoRetratoVerde,
    estado: estado,
    nome: 'Marina',
    pagina: pagina ?? (estado == EstadoDoInicio.comDados ? retratoVerde() : null),
    mostrarAnuncio: anuncio,
    filtro: filtro,
    aoFiltrar: (_) {},
    aoBuscar: () {},
    // `48a` — o sino está em todo Início do app.
    aoNotificacoes: () {},
    notificacoesNovas: notificacoesNovas,
    // `50a` — a troca "Me devem · Eu devo" está em todo Início do app.
    troca: TrocaDasMetades(euDevo: false, aoTrocar: (_) {}),
    aoAbrirDevedor: (_) {},
    aoNovaDivida: () {},
    aoAbrirQuitados: () {},
    aoTrocarAba: (_) {},
    aoAbrirTeo: () {},
    aoTentarDeNovo: () {},
  );

  // `36b`/`37b` — o caso Pro com atraso: sem anúncio.
  testWidgets('36b — Início verde, escuro', (tester) async {
    await retratar(tester, tela(), '36b-inicio', paleta: paletaEscura);
  });
  testWidgets('37b — Início verde, claro', (tester) async {
    await retratar(tester, tela(), '37b-inicio');
  });
  testWidgets('48a — o sino com o ponto âmbar', (tester) async {
    await retratar(tester, tela(notificacoesNovas: 1), '48a-sino');
  });

  final pares = <(String, String, String, TelaInicio Function())>[
    ('38a', '38b', 'conta-nova', () => tela(estado: EstadoDoInicio.vazio)),
    ('38c', '38d', 'ninguem-atrasado', () => tela(pagina: retratoVerde(comAtraso: false))),
    ('38e', '38f', 'com-anuncio', () => tela(anuncio: true)),
    ('39a', '39b', 'filtro', () => tela(pagina: retratoVerde(comHojeEAmanha: true))),
    (
      '39c',
      '39d',
      'filtro-atrasados',
      () => tela(
        filtro: 'atrasados',
        pagina: retratoVerde(comHojeEAmanha: true, filtro: 'atrasados'),
      ),
    ),
  ];
  for (final (escuro, claro, nome, construir) in pares) {
    testWidgets('$escuro — $nome, escuro', (tester) async {
      await retratar(tester, construir(), '$escuro-$nome', paleta: paletaEscura);
    });
    testWidgets('$claro — $nome, claro', (tester) async {
      await retratar(tester, construir(), '$claro-$nome');
    });
  }

  // `39e` — rolada: a folha sobe até a linha do selo, o total encolhe e o cabeçalho fica preso.
  Future<void> rolar(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
  }

  testWidgets('39e — rolada, escuro', (tester) async {
    await retratar(
      tester,
      tela(pagina: retratoVerde(comHojeEAmanha: true)),
      '39e-rolada',
      paleta: paletaEscura,
      antes: rolar,
    );
  });
  testWidgets('39f — rolada, claro', (tester) async {
    await retratar(
      tester,
      tela(pagina: retratoVerde(comHojeEAmanha: true)),
      '39f-rolada',
      antes: rolar,
    );
  });
}
