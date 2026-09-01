import 'package:flutter/material.dart';
import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/botoes.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/inicio.dart';
import 'package:medeve/design/componentes/menus.dart';
import 'package:medeve/design/icones.dart';
import 'package:medeve/telas/dividas/sheet_compartilhar.dart';
import 'package:medeve/telas/dividas/tela_editar_divida.dart';
import 'package:medeve/telas/teo/sheet_de_escuta.dart';
import 'package:medeve/telas/teo/tela_convite.dart';
import 'package:medeve/design/medidas.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/ajustes/tela_ajustes.dart';
import 'package:medeve/telas/ajustes/telas_de_conta.dart';
import 'package:medeve/telas/dividas/tela_detalhe.dart';
import 'package:medeve/telas/dividas/tela_nova_divida.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve/telas/onboarding/entrar.dart';
import 'package:medeve/telas/onboarding/boas_vindas.dart';
import 'package:medeve/telas/onboarding/passos.dart';
import 'package:medeve/telas/pro/tela_assinatura_ativa.dart';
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
Future<void> conferirAlvos(WidgetTester tester, Widget tela, {bool assentar = true}) async {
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
  // O estado de carregamento anima sem parar (`11a`), e aí `pumpAndSettle` nunca volta: nesses
  // casos um quadro basta — a auditoria é sobre o que está na tela, não sobre a animação.
  if (assentar) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 300));
  }

  await _auditar(tester);
  await _percorrerComTab(tester, assentar: assentar);

  // `find` anda na árvore de elementos, e uma lista não monta o que está fora da viewport: sem
  // rolar, a auditoria só cobre a primeira dobra. Toda tela com lista longa passaria por ela
  // sem que os alvos de baixo fossem olhados uma vez.
  final rolavel = find.byType(Scrollable);
  if (rolavel.evaluate().isNotEmpty) {
    final posicao = tester.widget<Scrollable>(rolavel.first).controller?.position;
    var restante = posicao?.maxScrollExtent ?? 0;
    while (restante > 0) {
      await tester.drag(rolavel.first, const Offset(0, -400));
      if (assentar) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump(const Duration(milliseconds: 300));
      }
      await _auditar(tester);
      restante -= 400;
    }
  }

  handle.dispose();

  // E a mesma tela com a maior fonte que o Android oferece nos ajustes do sistema (1,3×). Quem
  // precisa dela não pode perder botão: em `1h`, "Marcar como quitado" ficava inteiro abaixo da
  // borda da tela, e sem rolagem que o alcançasse.
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: Size(412, 880), textScaler: TextScaler.linear(1.3)),
      child: MaterialApp(theme: construirTema(), debugShowCheckedModeBanner: false, home: tela),
    ),
  );
  if (assentar) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 300));
  }
  expect(
    tester.takeException(),
    isNull,
    reason: 'a tela estourou com a fonte grande do sistema (1,3×)',
  );

  // E a mesma tela num aparelho com barra de navegação do sistema. O Android desenha os botões
  // (ou a faixa de gestos) **por cima** do app, e as telas com abas usam `SafeArea(bottom:
  // false)` para o fundo chegar até a borda: sem cuidado, a barra de abas ia parar debaixo dela
  // e os rótulos "Início", "Resumo" e "Ajustes" apareciam cortados no aparelho. A janela dos
  // goldens não tem áreas do sistema, então nada disso aparecia em teste.
  const doSistema = 48.0;
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(
        size: Size(412, 880),
        viewPadding: EdgeInsets.only(bottom: doSistema),
        padding: EdgeInsets.only(bottom: doSistema),
      ),
      child: MaterialApp(theme: construirTema(), debugShowCheckedModeBanner: false, home: tela),
    ),
  );
  if (assentar) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 300));
  }

  // A conta é sobre o que é **fixo** na base: um item de lista pode passar por baixo da barra do
  // sistema, porque basta rolar para alcançá-lo. Quem não pode é a barra de abas, que é o rodapé
  // permanente das quatro telas com navegação.
  final abas = find.byType(BarraDeAbas);
  if (abas.evaluate().isNotEmpty) {
    final debaixoDoSistema = <String>[];
    for (final elemento
        in find
            .descendant(
              of: abas,
              matching: find.byWidgetPredicate((w) => w is InkResponse && w.onTap != null),
            )
            .evaluate()) {
      final caixa = tester.getRect(find.byWidget(elemento.widget));
      if (caixa.bottom > 880 - doSistema) {
        debaixoDoSistema.add('${elemento.widget.runtimeType} termina em ${caixa.bottom.toInt()}');
      }
    }
    expect(
      debaixoDoSistema,
      isEmpty,
      reason: 'a barra de abas ficou debaixo da navegação do sistema: $debaixoDoSistema',
    );
  }
}

/// `12d` — o teclado percorre a tela inteira, e cada parada acende **um** anel.
///
/// Contar nós de foco em repouso não bastava: com o anel trocando a forma da árvore ao acender,
/// o `FocusNode` do tocável era destruído no mesmo quadro em que recebia o foco. O TAB deixava
/// de pousar em qualquer widget e os anéis ficavam acesos, acumulando — três de uma vez em `8c`.
/// A contagem em repouso não via nada disso, porque nada disso existe antes do primeiro TAB.
Future<void> _percorrerComTab(WidgetTester tester, {required bool assentar}) async {
  final acionaveis = find
      .byWidgetPredicate((w) => (w is InkResponse && w.onTap != null) || w is EditableText)
      .evaluate()
      .length;
  if (acionaveis == 0) return;

  // Os nós já visitados: em `acionaveis` TABs o teclado tem que alcançar **todos**. Sem isto o
  // gate aceitava voltar ao mesmo botão três vezes e deixar dois para trás — foi o que a barra
  // de abas fazia em `1l`, intercalada com os links de rodapé pela ordem de leitura.
  final visitados = <FocusNode>{};

  for (var passo = 0; passo < acionaveis; passo++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    if (assentar) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 300));
    }

    // O foco pousou em alguma coisa — e não voltou para o escopo da rota, que é onde ele cai
    // quando o widget focado é destruído embaixo dele.
    final onde = tester.binding.focusManager.primaryFocus;
    expect(
      onde,
      isNot(isA<FocusScopeNode>()),
      reason: 'TAB ${passo + 1}: o foco caiu num escopo em vez de pousar num componente',
    );

    visitados.add(onde!);

    // E acende um anel só: dois acesos ao mesmo tempo querem dizer que um deles não foi avisado
    // de que perdeu o foco.
    final acesos = find.byWidgetPredicate((w) => w is AnelDeFoco && w.focado).evaluate().length;
    expect(acesos, lessThanOrEqualTo(1), reason: 'TAB ${passo + 1}: $acesos anéis acesos');
  }

  expect(
    visitados,
    hasLength(acionaveis),
    reason:
        'em $acionaveis TABs o teclado alcançou ${visitados.length} paradas — o foco voltou '
        'a alguma que já tinha visitado e deixou outra para trás',
  );
}

/// As três verificações, num quadro qualquer da tela.
Future<void> _auditar(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

  // Todo nó anunciado como botão precisa **fazer** alguma coisa. `Semantics(excludeSemantics:
  // true)` sobre um `InkWell` apaga a ação de toque do nó: o TalkBack lê "botão", o duplo-toque
  // não chama nada, e o alvo vira decoração para quem depende dele.
  final semAcao = <String>[];
  void varrer(SemanticsNode no) {
    final dados = no.getSemanticsData();
    final ehBotao = dados.flagsCollection.isButton;
    final temToque =
        dados.hasAction(SemanticsAction.tap) || dados.hasAction(SemanticsAction.longPress);
    // Botão desabilitado é botão e não tem ação — é o que `12d` desenha, cinza e sem toque. O
    // que não pode existir é o botão **habilitado** anunciado sem nada para acionar.
    // `isEnabled` é tristate: `Tristate.none` quer dizer que o nó não fala de habilitação.
    final desabilitado = dados.flagsCollection.isEnabled == Tristate.isFalse;
    if (ehBotao && !temToque && !desabilitado) semAcao.add('"${dados.label}"');
    no.visitChildren((filho) {
      varrer(filho);
      return true;
    });
  }

  // O dono da semântica fica no `PipelineOwner` da view do teste, e a raiz da árvore é o nó
  // que o próprio `tester` expõe.
  // `pipelineOwner` está marcado como obsoleto, mas é o único caminho que este Flutter oferece
  // para a raiz da semântica no teste — `rootPipelineOwner` não a expõe.
  // ignore: deprecated_member_use
  varrer(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
  expect(semAcao, isEmpty, reason: 'nós anunciados como botão e sem ação de toque: $semAcao');

  // `12d` — "anel de 3dp **em tudo**". Todo `InkWell`/`InkResponse` da tela precisa ter um
  // `AnelDeFoco` acima dele: sem isso, quem navega por teclado ou controle não vê onde está.
  final semAnel = <String>[];
  for (final elemento
      in find.byWidgetPredicate((w) => w is InkWell || w is InkResponse).evaluate()) {
    var tem = false;
    elemento.visitAncestorElements((pai) {
      // A subida para no primeiro tocável acima: o anel de um avô já envolvido — um card com
      // `InkWell` que contém outro botão — não vale como anel deste. Antes valia, e o segundo
      // tocável passava sem anel nenhum.
      if (pai.widget is InkResponse) return false;
      // Tipo, não nome: `contains('AnelDeFoco')` aceitava qualquer classe cujo nome contivesse
      // a string.
      if (pai.widget is AnelDeFoco) {
        tem = true;
        return false;
      }
      return true;
    });
    if (!tem) semAnel.add(elemento.widget.runtimeType.toString());
  }
  expect(semAnel, isEmpty, reason: 'tocáveis sem anel de foco: $semAnel');

  // `12d` — o anel não pode custar uma parada de foco. Cada `AnelDeFoco.aoRedorDe` embrulha o
  // tocável num `Focus` para escutar `hasFocus`; com o padrão `canRequestFocus`, esse `Focus`
  // virava destino de travessia e o teclado passava a gastar três TABs por botão, dois deles em
  // pontos onde o Enter não fazia nada — em `8c`, 14 TABs sem alcançar "Entrar". A prova é a
  // contagem: nenhuma tela pode ter mais paradas de foco do que coisas para acionar.
  final paradas = tester.binding.focusManager.rootScope.traversalDescendants
      // Escopos não são parada: eles agrupam, quem recebe o foco é o nó de dentro.
      .where((no) => no is! FocusScopeNode && no.canRequestFocus && !no.skipTraversal)
      .map((no) => no.context?.widget.runtimeType.toString() ?? 'sem contexto')
      .toList();
  // `skipOffstage: false` porque a conta precisa bater com a dos nós de foco, e as duas listas
  // discordavam: o que está no *cache extent* de uma lista continua montado, com nó de foco
  // vivo, mas `find` o pula por estar fora da tela. A folga que sobrava disso estava sendo
  // perdoada por uma margem — uma margem por `Scrollable`, com a justificativa de que rolar é
  // parada de travessia. Não é: `Scrollable` não cria nó de foco nenhum, e a conta contava ainda
  // o `Scrollable` interno de cada campo de texto. Na prática, toda tela com campo ganhava uma
  // parada morta de graça — e `8c`, três: a mesma classe de defeito que o gate existe para pegar,
  // na tela onde ela foi diagnosticada.
  final acionaveis = find
      .byWidgetPredicate(
        (w) => (w is InkResponse && w.onTap != null) || w is EditableText,
        skipOffstage: false,
      )
      .evaluate()
      .length;
  expect(
    paradas.length,
    lessThanOrEqualTo(acionaveis),
    reason:
        'paradas de foco (${paradas.length}) a mais do que coisas para acionar '
        '($acionaveis): $paradas',
  );

  // O guideline pula o que não declara `tap` — e `Semantics(excludeSemantics: true)` sobre um
  // `InkWell` apaga justamente essa ação, escondendo o alvo pequeno em vez de acusá-lo. Aqui a
  // medida é do widget: todo `InkWell` e `InkResponse` da tela tem 48 de lado.
  for (final elemento
      in find
          .byWidgetPredicate((w) => w is InkWell || w is InkResponse, description: 'tocável')
          .evaluate()) {
    final tamanho = tester.getSize(find.byWidget(elemento.widget));
    // `byType` casa tipo exato, e `InkWell` estende `InkResponse`: medir só o primeiro deixava
    // dez tocáveis crus de fora — inclusive o `AlvoDeToque`, cujo lado vem de quem o usa.
    // Os dois lados: o desenho é explícito ("voltar, mic do chat, chips, 'Desfazer' e ✕ com
    // alvo 48dp", "Chip — pill, 40dp visual (alvo 48)"). Medir só a altura deixava passar o
    // alvo estreito, que é o mais fácil de errar.
    expect(
      tamanho.height,
      greaterThanOrEqualTo(Medidas.alvoMinimo),
      reason: 'alvo de ${tamanho.height}dp de altura em ${elemento.widget.runtimeType}',
    );
    expect(
      tamanho.width,
      greaterThanOrEqualTo(Medidas.alvoMinimo),
      reason: 'alvo de ${tamanho.width}dp de largura em ${elemento.widget.runtimeType}',
    );
  }
}

/// O Início nos estados que não trazem a lista — cada um tem o seu tocável.
Widget _inicio(EstadoDoInicio estado) => TelaInicio(
  estado: estado,
  nome: 'Marina',
  pagina: estado == EstadoDoInicio.comDados ? inicio.retrato : null,
  aoAbrirDevedor: (_) {},
  aoNovaDivida: () {},
  aoAbrirQuitados: () {},
  aoAbrirTeo: () {},
  aoFalarComTeo: () {},
  aoTrocarAba: (_) {},
  aoTentarDeNovo: () {},
);

Widget _conversa(List<MensagemDaConversa> mensagens) => TelaDaConversa(
  estado: EstadoDoInicio.comDados,
  pro: true,
  mensagens: mensagens,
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
);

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

  testWidgets('4e — o menu do detalhe', (tester) async {
    await conferirAlvos(
      tester,
      Scaffold(
        body: MenuDoDevedor(
          nome: 'Carlos Silva',
          inicial: 'C',
          resumo: r'deve R$ 450,00',
          status: StatusVisual.atrasada,
          itens: [
            ItemDeMenu(
              titulo: 'Editar dívida',
              descricao: 'valor, datas e observação',
              icone: Icones.editar.desenho,
              aoTocar: () {},
            ),
            ItemDeMenu(
              titulo: 'Apagar dívida',
              descricao: 'pede confirmação · não tem volta',
              icone: Icones.apagar.desenho,
              destrutivo: true,
              aoTocar: () {},
            ),
          ],
        ),
      ),
    );
  });

  testWidgets('11d — editar dívida', (tester) async {
    await conferirAlvos(
      tester,
      TelaEditarDivida(
        devedor: carlosComUmaDivida,
        divida: carlosComUmaDivida.dividas.first,
        hoje: hoje,
        aoSalvar: (_) {},
        aoApagar: () {},
        aoVoltar: () {},
        aoEscolherData: (a, b, c) async => null,
      ),
    );
  });

  testWidgets('11f — compartilhar histórico', (tester) async {
    await conferirAlvos(
      tester,
      Scaffold(
        body: SheetDeCompartilhar(
          nomeDoArquivo: 'Carlos-Silva-historico.pdf',
          resumo: '2 dívidas · 3 pagamentos · gerado agora',
          formato: 'PDF',
          aoTrocarFormato: (_) {},
          aoMandarNoWhatsApp: () {},
          aoSalvarNoCelular: () {},
        ),
      ),
    );
  });

  testWidgets('1t — a comemoração da quitação', (tester) async {
    await conferirAlvos(
      tester,
      Scaffold(
        body: SheetDeQuitacao(
          nome: 'Carlos Silva',
          valorQuitadoFormatado: r'R$ 450',
          totalRecebidoFormatado: r'R$ 600',
          aoAgradecer: () {},
        ),
      ),
    );
  });

  testWidgets('12c — o pedido de microfone', (tester) async {
    await conferirAlvos(
      tester,
      Scaffold(
        body: SheetDePermissaoDeMicrofone(aoPermitir: () {}, aoDigitar: () {}),
      ),
    );
  });

  testWidgets('4f — o convite do Téo', (tester) async {
    await conferirAlvos(
      tester,
      Scaffold(
        body: ConviteDoTeo(usados: 1, aoAssinar: () {}, aoUsarComandoGratis: () {}),
      ),
    );
  });

  // As telas abaixo entraram na varredura porque cada uma tem tocável que nenhuma das outras
  // renderiza — e a auditoria promete "**todo** alvo de toque", não os das telas que eu lembrei.

  testWidgets('1b — boas-vindas', (tester) async {
    await conferirAlvos(tester, TelaBoasVindas(aoContinuar: () {}));
  });

  testWidgets('8a — e-mail', (tester) async {
    await conferirAlvos(tester, TelaEmail(valorInicial: '', aoContinuar: (_) {}));
  });

  testWidgets('8b — senha', (tester) async {
    await conferirAlvos(tester, TelaSenha(aoCriarConta: (_) {}, aoIrParaEntrar: () {}));
  });

  testWidgets('1f — Início vazio', (tester) async {
    await conferirAlvos(tester, _inicio(EstadoDoInicio.vazio));
  });

  testWidgets('11a — Início carregando', (tester) async {
    await conferirAlvos(tester, _inicio(EstadoDoInicio.carregando), assentar: false);
  });

  testWidgets('1m — Início com erro', (tester) async {
    await conferirAlvos(tester, _inicio(EstadoDoInicio.erro));
  });

  testWidgets('3c — o sheet de escuta', (tester) async {
    await conferirAlvos(
      tester,
      Scaffold(
        body: SheetDeEscuta(
          transcricao: 'o Carlos me pagou cinquenta',
          aoEnviar: () {},
          aoCancelar: () {},
          aoDigitar: () {},
        ),
      ),
    );
  });

  testWidgets('12b — assinatura ativa em carência', (tester) async {
    await conferirAlvos(
      tester,
      TelaAssinaturaAtiva(
        nome: 'Marina',
        assinanteDesde: '27/08',
        proximaCobranca: '27/09',
        // A carência traz a faixa de RN-143, que é tocável e não aparece em nenhuma outra tela.
        emCarencia: true,
        aoGerenciarNoPlay: () {},
        aoVoltar: () {},
      ),
    );
  });

  testWidgets('4b, 4c e 4d — os blocos da conversa', (tester) async {
    await conferirAlvos(
      tester,
      _conversa([
        doTeo(
          'Entendi assim — confere?',
          blocos: [
            BlocoDaConversa(
              tipo: 'proposta',
              titulo: 'Entendi assim — confere?',
              detalhe: 'Bianca Ramos',
              propostaId: 'p-1',
              rotuloDaAcao: 'Criar dívida',
              campos: [
                CampoDaProposta(rotulo: 'Valor', valor: r'R$ 80,00'),
                CampoDaProposta(rotulo: 'Emprestado em', valor: '26/08', nota: 'ontem'),
              ],
            ),
          ],
        ),
        doTeo(
          'Confirma?',
          blocos: [
            BlocoDaConversa(
              tipo: 'confirmacao',
              titulo: 'Tem certeza?',
              aviso: 'Isso apaga a dívida e o histórico dela. Não dá pra desfazer.',
              propostaId: 'p-9',
              rotuloDaAcao: 'Apagar dívida',
            ),
          ],
        ),
        doTeo(
          r'Você recebeu R$ 320 em agosto.',
          blocos: [BlocoDaConversa(tipo: 'resumo', resumo: resumo.retrato)],
        ),
        // O bloco `feito` (RN-120) tem a ação "Desfazer" à direita, e era o único tocável do
        // app que nenhuma das telas varridas renderizava — ficou 46dp por isso.
        doTeo(
          'Anotei o pagamento.',
          blocos: [
            BlocoDaConversa(
              tipo: 'feito',
              titulo: r'R$ 50,00 de Carlos',
              journalId: 'j-1',
              rotuloDaAcao: 'Desfazer',
            ),
          ],
        ),
      ]),
    );
  });

  testWidgets('11e — esqueci minha senha', (tester) async {
    await conferirAlvos(
      tester,
      TelaEsqueciSenha(aoEnviarLink: (_) {}, aoVoltar: () {}, aoAbrirEmail: () {}),
    );
  });
}
