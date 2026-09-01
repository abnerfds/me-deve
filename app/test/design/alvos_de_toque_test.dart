import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/medidas.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/ajustes/tela_ajustes.dart';
import 'package:medeve/telas/ajustes/telas_de_conta.dart';
import 'package:medeve/telas/dividas/tela_detalhe.dart';
import 'package:medeve/telas/dividas/tela_nova_divida.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve/telas/onboarding/entrar.dart';
import 'package:medeve/telas/onboarding/passos.dart';
import 'package:medeve/telas/pagamento/sheet_pagamento.dart';
import 'package:medeve/telas/pro/tela_plano_pro.dart';
import 'package:medeve/telas/quitados/tela_quitados.dart';
import 'package:medeve/telas/resumo/tela_resumo.dart';
import 'package:medeve/telas/teo/tela_conversa.dart';
import 'package:medeve_api/api.dart';

import '../telas/ajustes_test.dart' show perfil;
import '../telas/detalhe_test.dart' show carlosComDuasDividas, carlosComUmaDivida;
import '../telas/inicio_test.dart' as inicio show retrato;
import '../telas/quitados_test.dart' show rafael;
import '../telas/resumo_test.dart' as resumo show retrato;
import '../telas/teo_test.dart' show daPessoa, doTeo;

/// `1u` e a auditoria de `t11`: **todo** alvo de toque tem 48dp de lado.
///
/// A regra estava escrita nos componentes um a um, e cada tela nova podia esquecê-la sem que
/// nada acusasse. `androidTapTargetGuideline` varre a árvore inteira e reprova o primeiro alvo
/// menor que 48 — inclusive os que nascem pequenos por causa do texto, como os links de rodapé.
Future<void> conferirAlvos(WidgetTester tester, Widget tela) async {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final handle = tester.ensureSemantics();
  await tester.pumpWidget(
    MaterialApp(theme: construirTema(), debugShowCheckedModeBanner: false, home: tela),
  );
  await tester.pumpAndSettle();

  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

  // O guideline pula o que não declara `tap` — e `Semantics(excludeSemantics: true)` sobre um
  // `InkWell` apaga justamente essa ação, escondendo o alvo pequeno em vez de acusá-lo. Aqui a
  // medida é do widget: todo `InkWell` e `InkResponse` da tela tem 48 de lado.
  for (final elemento in find.byType(InkWell).evaluate()) {
    final tamanho = tester.getSize(find.byWidget(elemento.widget));
    // Largura pequena é comum e legítima (o ✕ de um chip); o que não pode é a altura.
    expect(
      tamanho.height,
      greaterThanOrEqualTo(Medidas.alvoMinimo),
      reason: 'alvo de ${tamanho.height}dp de altura em ${elemento.widget.runtimeType}',
    );
  }
  handle.dispose();
}

void main() {
  final hoje = DateTime(2026, 8, 27);

  testWidgets('5a — Início', (tester) async {
    await conferirAlvos(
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
    );
  });

  testWidgets('1h — detalhe', (tester) async {
    await conferirAlvos(
      tester,
      TelaDetalhe(
        devedor: carlosComUmaDivida,
        hoje: hoje,
        aoVoltar: () {},
        aoAbrirMenu: () {},
        aoRegistrarPagamento: () {},
        aoCobrarNoWhatsApp: () {},
        aoQuitar: () {},
      ),
    );
  });

  testWidgets('7c — sheet de pagamento com escolha de dívida', (tester) async {
    await conferirAlvos(
      tester,
      Scaffold(
        body: SheetDePagamento(
          devedor: carlosComDuasDividas,
          hoje: hoje,
          aoConfirmar: (_) {},
          aoEscolherData: (a, b, c) async => null,
        ),
      ),
    );
  });

  testWidgets('1g — nova dívida', (tester) async {
    await conferirAlvos(
      tester,
      TelaNovaDivida(
        hoje: hoje,
        aoSalvar: (_) {},
        aoVoltar: () {},
        aoEscolherContato: () {},
        aoEscolherData: (a, b, c) async => null,
      ),
    );
  });

  testWidgets('1c — onboarding', (tester) async {
    await conferirAlvos(tester, TelaNome(valorInicial: '', aoContinuar: (_) {}, aoEntrar: () {}));
  });

  testWidgets('8c — entrar', (tester) async {
    await conferirAlvos(
      tester,
      TelaEntrar(aoEntrar: (_, __) {}, aoCriarConta: () {}, aoEsquecerSenha: () {}),
    );
  });

  testWidgets('11c — quitados', (tester) async {
    await conferirAlvos(
      tester,
      TelaQuitados(
        estado: EstadoDoInicio.comDados,
        quitados: [rafael],
        aoAbrirDevedor: (_) {},
        aoVoltar: () {},
        aoTentarDeNovo: () {},
      ),
    );
  });

  testWidgets('9b — sair da conta', (tester) async {
    await conferirAlvos(
      tester,
      Scaffold(
        body: SheetDeSair(aoSair: () {}, aoCancelar: () {}),
      ),
    );
  });

  testWidgets('1k — Resumo', (tester) async {
    await conferirAlvos(
      tester,
      TelaResumo(
        estado: EstadoDoInicio.comDados,
        resumo: resumo.retrato,
        aoCobrar: (_) {},
        aoTrocarAba: (_) {},
        aoTentarDeNovo: () {},
      ),
    );
  });

  testWidgets('1l — Ajustes', (tester) async {
    await conferirAlvos(
      tester,
      TelaAjustes(
        versao: '1.0.0',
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
        aoAbrirExclusaoNaWeb: () {},
        aoTrocarAba: (_) {},
        aoTentarDeNovo: () {},
      ),
    );
  });

  testWidgets('2a — plano Pro', (tester) async {
    await conferirAlvos(tester, TelaPlanoPro(aoAssinar: () {}, aoVoltar: () {}));
  });

  testWidgets('3b — conversa com o Téo', (tester) async {
    await conferirAlvos(
      tester,
      TelaDaConversa(
        estado: EstadoDoInicio.comDados,
        pro: true,
        mensagens: [
          daPessoa('Quanto o Carlos ainda me deve?'),
          doTeo(
            r'O Carlos ainda deve R$ 450,00 — e está 12 dias atrasado.',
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
    );
  });

  testWidgets('9a — alterar senha', (tester) async {
    await conferirAlvos(
      tester,
      TelaAlterarSenha(aoSalvar: (_, __) {}, aoVoltar: () {}, aoEsquecerSenha: () {}),
    );
  });

  testWidgets('9c — excluir conta', (tester) async {
    await conferirAlvos(
      tester,
      TelaExcluirConta(aoExcluir: (_) {}, aoCancelar: () {}, aoVoltar: () {}),
    );
  });
}
