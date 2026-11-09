import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/app.dart';
import 'package:medeve/dados/anuncios_do_dispositivo.dart';
import 'package:medeve/dados/lembretes.dart';
import 'package:medeve/dados/loja.dart';
import 'package:medeve/dados/sessao.dart';
import 'package:medeve/dados/versao.dart';
import 'package:medeve/design/componentes/teo.dart';
import 'package:medeve/estado/provedores.dart';
import 'package:medeve/telas/pagamento/sheet_pagamento.dart';

import '../apoio/fixtures.dart';
import 'fluxo_test.dart' show ApiRoteirizada;

Future<void> entrar(WidgetTester tester, ApiRoteirizada api) async {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  final cofre = CofreEmMemoria();
  await cofre.gravar('token_de_acesso', 'a');
  await cofre.gravar('token_de_renovacao', 'r');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        cofreProvider.overrideWithValue(cofre),
        clienteHttpProvider.overrideWithValue(api.cliente),
        enderecoProvider.overrideWithValue('http://teste'),
        lojaProvider.overrideWithValue(const LojaIndisponivel()),
        anunciosProvider.overrideWith((ref) => SemAnuncios()),
        lembretesProvider.overrideWithValue(const SemLembretes()),
        versaoProvider.overrideWithValue(const VersaoFixa('1.0.0')),
      ],
      child: AppMeDeve(key: UniqueKey()),
    ),
  );
  await tester.pumpAndSettle();
}

ApiRoteirizada base() => ApiRoteirizada()
  ..responder('GET /configuracoes', 200, perfil())
  ..responder('GET /devedores', 200, lista)
  ..enfileirar('GET /devedores/dev-1', 200, detalhe())
  ..enfileirar('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
  ..responder('GET /devedores/dev-1', 200, detalhe(saldo: 35000))
  ..responder('POST /devedores/dev-1/pagamentos', 201, pagamentoRegistrado());

Future<void> pagar(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Registrar pagamento'));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.descendant(of: find.byType(SheetDePagamento), matching: find.byType(TextField)).first,
    '10000',
  );
  await tester.pump();
  await tester.tap(find.text('Confirmar pagamento'));
  await tester.pumpAndSettle();
}

String toasts() => find
    .byType(ToastDoTeo)
    .evaluate()
    .map((e) => (e.widget as ToastDoTeo).mensagem)
    .join(' | ');

void main() {
  testWidgets('SONDA S2 sair com desfazer no ar', (tester) async {
    final erros = <Object>[];
    final api = base()
      ..responderVazio('POST /journal/j-1/desfazer', 204)
      ..responderVazio('POST /auth/sair', 204);
    final journal = api.segurados['POST /journal/j-1/desfazer'] = Completer<void>();
    await entrar(tester, api);
    await pagar(tester);
    await tester.tap(find.text('Desfazer'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajustes'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Sair da conta'));
    await tester.tap(find.text('Sair da conta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();
    final antes = FlutterError.onError;
    FlutterError.onError = (d) => erros.add(d.exception);
    await runZonedGuarded(() async {
      journal.complete();
      await tester.pumpAndSettle();
    }, (e, s) => erros.add(e));
    FlutterError.onError = antes;
    final ex = tester.takeException();
    // ignore: avoid_print
    print('SONDA S2 entrar=${find.text('Bom te ver de novo').evaluate().length} toasts=[${toasts()}] excecao=$ex erros=$erros');
  });

  testWidgets('SONDA P4 quitar em voo + desfazer', (tester) async {
    final api = base()
      ..responderVazio('POST /journal/j-1/desfazer', 204)
      ..responder('POST /devedores/dev-1/quitar', 201, pagamentoRegistrado(quitou: true));
    final quitar = api.segurados['POST /devedores/dev-1/quitar'] = Completer<void>();
    await entrar(tester, api);
    await pagar(tester);
    await tester.tap(find.text('Marcar como quitado'));
    await tester.pump();
    await tester.tap(find.text('Desfazer'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final meio = toasts();
    quitar.complete();
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('SONDA P4 meio=[$meio] fim=[${toasts()}] desfazerNoFim=${find.text('Desfazer').evaluate().length} chamadas=${api.chamadas.where((c) => c.startsWith('POST')).toList()}');
  });
}
