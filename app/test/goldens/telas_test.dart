@Tags(['golden'])
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/ajustes/tela_ajustes.dart';
import 'package:medeve/telas/ajustes/telas_de_conta.dart';
import 'package:medeve/telas/dividas/tela_detalhe.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve/telas/pagamento/sheet_pagamento.dart';
import 'package:medeve/telas/pro/tela_plano_pro.dart';
import 'package:medeve/telas/resumo/tela_resumo.dart';
import 'package:medeve/telas/teo/tela_conversa.dart';
import 'package:medeve_api/api.dart';

import '../telas/ajustes_test.dart' show perfil;
import '../telas/detalhe_test.dart' show carlosComUmaDivida;
import '../telas/inicio_test.dart' as inicio show retrato;
import '../telas/resumo_test.dart' as resumo show retrato;
import '../telas/teo_test.dart' show daPessoa, doTeo;

/// Todas as fontes do app entram no teste — a Figtree e a dos ícones.
///
/// Sem elas o golden vira uma parede de caixas e deixa de contar qualquer coisa sobre a
/// tipografia e os ícones do desenho. A lista sai do `FontManifest.json`, que é o que o próprio
/// app usa em produção: assim ninguém precisa lembrar de acrescentar a fonte nova aqui.
Future<void> carregarFontes() async {
  final manifesto = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;

  for (final familia in manifesto.cast<Map<String, dynamic>>()) {
    final carregador = FontLoader(familia['family'] as String);
    for (final fonte in (familia['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      carregador.addFont(rootBundle.load(fonte['asset'] as String));
    }
    await carregador.load();
  }
}

/// O frame do desenho: 412×880, densidade 1. Qualquer outro tamanho muda o retrato inteiro.
Future<void> retratar(WidgetTester tester, Widget tela, String nome) async {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: construirTema(),
      // A faixa de "debug" não faz parte do desenho.
      debugShowCheckedModeBanner: false,
      home: tela,
    ),
  );
  await tester.pumpAndSettle();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('imagens/$nome.png'));
}

void main() {
  setUpAll(carregarFontes);

  testWidgets('5a — Início com o retrato canônico', (tester) async {
    await retratar(
      tester,
      TelaInicio(
        estado: EstadoDoInicio.comDados,
        nome: 'Marina',
        pagina: inicio.retrato,
        aoAbrirDevedor: (_) {},
        aoNovaDivida: () {},
        aoAbrirQuitados: () {},
        aoAbrirTeo: () {},
        aoFalarComTeo: () {},
        aoTrocarAba: (_) {},
        aoTentarDeNovo: () {},
      ),
      '5a-inicio',
    );
  });

  testWidgets('1f — Início vazio', (tester) async {
    await retratar(
      tester,
      TelaInicio(
        estado: EstadoDoInicio.vazio,
        nome: 'Marina',
        aoAbrirDevedor: (_) {},
        aoNovaDivida: () {},
        aoAbrirQuitados: () {},
        aoAbrirTeo: () {},
        aoFalarComTeo: () {},
        aoTrocarAba: (_) {},
        aoTentarDeNovo: () {},
      ),
      '1f-vazio',
    );
  });

  testWidgets('1h — detalhe com uma dívida', (tester) async {
    await retratar(
      tester,
      TelaDetalhe(
        devedor: carlosComUmaDivida,
        hoje: DateTime(2026, 8, 27),
        aoVoltar: () {},
        aoAbrirMenu: () {},
        aoRegistrarPagamento: () {},
        aoCobrarNoWhatsApp: () {},
        aoQuitar: () {},
      ),
      '1h-detalhe',
    );
  });

  testWidgets('1i — sheet de pagamento', (tester) async {
    await retratar(
      tester,
      Scaffold(
        body: SheetDePagamento(
          devedor: carlosComUmaDivida,
          hoje: DateTime(2026, 8, 27),
          aoConfirmar: (_) {},
          aoEscolherData: (a, b, c) async => null,
        ),
      ),
      '1i-pagamento',
    );
  });

  testWidgets('1k — Resumo', (tester) async {
    await retratar(
      tester,
      TelaResumo(
        estado: EstadoDoInicio.comDados,
        resumo: resumo.retrato,
        aoCobrar: (_) {},
        aoTrocarAba: (_) {},
        aoTentarDeNovo: () {},
      ),
      '1k-resumo',
    );
  });

  testWidgets('1l — Ajustes', (tester) async {
    await retratar(
      tester,
      TelaAjustes(
        estado: EstadoDoInicio.comDados,
        perfil: perfil(),
        aoMudarLembreteDeAtraso: (_, __) {},
        aoMudarLembreteDiario: (_, __) {},
        aoAlterarSenha: (_) {},
        aoSair: () {},
        aoExcluirConta: () {},
        aoAbrirPro: () {},
        aoAbrirTermos: () {},
        aoAbrirPrivacidade: () {},
        aoTrocarAba: (_) {},
        aoTentarDeNovo: () {},
      ),
      '1l-ajustes',
    );
  });

  testWidgets('2a — plano Pro', (tester) async {
    await retratar(tester, TelaPlanoPro(aoAssinar: () {}, aoVoltar: () {}), '2a-plano-pro');
  });

  testWidgets('3b — conversa com o Téo', (tester) async {
    await retratar(
      tester,
      TelaDaConversa(
        estado: EstadoDoInicio.comDados,
        pro: true,
        mensagens: [
          daPessoa('Quanto o Carlos ainda me deve?'),
          doTeo(
            r'O Carlos ainda deve R$ 450,00 — e está 12 dias atrasado. '
            r'Ele já pagou R$ 150 dos R$ 600.',
            blocos: [BlocoDaConversa(tipo: 'devedor', devedor: inicio.retrato.devedores.first)],
          ),
        ],
        aoEnviar: (_) {},
        aoFalar: () {},
        aoVoltar: () {},
        aoTentarDeNovo: () {},
        aoDesfazer: (_) {},
        aoConfirmarProposta: (_) {},
        aoCancelarProposta: (_) {},
        aoCobrarNoWhatsApp: (_) {},
        aoVerDetalhe: (_) {},
        aoVerResumo: () {},
        aoCompartilharMes: (_) {},
      ),
      '3b-teo',
    );
  });

  testWidgets('9a — alterar senha', (tester) async {
    await retratar(
      tester,
      TelaAlterarSenha(aoSalvar: (_, __) {}, aoVoltar: () {}, aoEsquecerSenha: () {}),
      '9a-alterar-senha',
    );
  });

  testWidgets('9c — excluir conta', (tester) async {
    await retratar(
      tester,
      TelaExcluirConta(
        aoExcluir: (_) {},
        aoCancelar: () {},
        aoVoltar: () {},
        aoAbrirExclusaoNaWeb: () {},
      ),
      '9c-excluir-conta',
    );
  });
}
