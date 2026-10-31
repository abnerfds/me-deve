import 'package:flutter/material.dart';
import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/botoes.dart';
import 'package:medeve/design/componentes/formulario.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/inicio.dart';
import 'package:medeve/design/componentes/teo.dart';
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
import 'package:medeve/telas/ajustes/sheet_escolher_pessoas.dart';
import 'package:medeve/telas/ajustes/sheet_exportar.dart';
import 'package:medeve/telas/resumo/tela_resumo.dart';
import 'package:medeve/telas/teo/tela_conversa.dart';
import 'package:medeve_api/api.dart';

import '../telas/ajustes_test.dart' show perfil;
import '../telas/detalhe_test.dart' show carlosComDuasDividas, carlosComUmaDivida;
import '../telas/inicio_test.dart' as inicio show retrato;
import '../telas/quitados_test.dart' show bianca, rafael;
import '../telas/resumo_test.dart' as resumo show retrato, hojeDoExtrato, retratoDoExtrato;
import '../telas/teo_test.dart' show daPessoa, doTeo;

/// Uma geometria de aparelho: o que o `MediaQuery` entrega antes de o app desenhar.
class _Aparelho {
  const _Aparelho(this.nome, this.tamanho, this.areasDoSistema, this.escala);

  final String nome;
  final Size tamanho;
  final EdgeInsets areasDoSistema;
  final double escala;

  @override
  String toString() =>
      '$nome (${tamanho.width.toInt()}×${tamanho.height.toInt()}, '
      'sistema ${areasDoSistema.top.toInt()}/${areasDoSistema.bottom.toInt()}, fonte $escala×)';
}

/// As geometrias que a varredura percorre.
///
/// O A25 é o aparelho em que o app foi testado de verdade; o de 360 é a largura mais comum do
/// Android; e o pequeno de 640 é o piso que ainda se encontra. A escala 1,3 é o teto que
/// `app/lib/app.dart` declara suportar.
const _aparelhos = [
  _Aparelho('A25', Size(393, 851), EdgeInsets.only(top: 32, bottom: 48), 1.0),
  _Aparelho('A25 com fonte grande', Size(393, 851), EdgeInsets.only(top: 32, bottom: 48), 1.3),
  _Aparelho('comum', Size(360, 800), EdgeInsets.only(top: 24, bottom: 48), 1.3),
  _Aparelho('pequeno', Size(360, 640), EdgeInsets.only(top: 24, bottom: 48), 1.0),
  // A fonte "Pequeno" do Android. O clamp de `app.dart` só tem teto, então esta escala chega
  // inteira à tela: alvo montado como "conteúdo mais folga fixa" encolhe com ela e cai abaixo
  // dos 48. A malha rodava só de 1,0 para cima e não via nada disso.
  _Aparelho('A25 com fonte pequena', Size(393, 851), EdgeInsets.only(top: 32, bottom: 48), 0.85),
];

/// `1u` e a auditoria de `t11`: **todo** alvo de toque tem 48dp de lado.
///
/// A regra estava escrita nos componentes um a um, e cada tela nova podia esquecê-la sem que
/// nada acusasse. `androidTapTargetGuideline` varre a árvore inteira e reprova o primeiro alvo
/// menor que 48 — inclusive os que nascem pequenos por causa do texto, como os links de rodapé.
Future<void> conferirAlvos(
  WidgetTester tester,
  Widget tela, {
  bool assentar = true,
  Future<void> Function(WidgetTester)? antes,
}) async {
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

  // Estados que só existem depois de um toque — a linha de pagamento aberta de `11d`, por
  // exemplo. Sem isto a varredura mede sempre a primeira cara da tela, e um alvo que só nasce
  // depois de um toque nunca é auditado.
  if (antes != null) {
    await antes(tester);
    await tester.pumpAndSettle();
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

  // E a mesma tela nas geometrias que os aparelhos de verdade têm. A malha inteira rodava numa
  // janela só — 412×880, sem áreas do sistema —, e foi essa cegueira que deixou a barra de abas
  // ir parar debaixo da navegação do Android e o "Experimentar 1 mês grátis" de `2a` sair da
  // tela num Galaxy A25. 393×851 é o A25; 360 é a largura mais comum do Android (Galaxy A, Moto
  // G, Redmi); e a escala 1,3 é o maior passo que os ajustes do sistema oferecem.
  for (final aparelho in _aparelhos) {
    // A janela do teste acompanha a geometria: sem isso, a árvore recebe o tamanho do
    // `MediaQuery` injetado mas a view continua a de antes, e as duas contas discordam.
    tester.view.physicalSize = aparelho.tamanho;
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(
          size: aparelho.tamanho,
          viewPadding: aparelho.areasDoSistema,
          padding: aparelho.areasDoSistema,
          textScaler: TextScaler.linear(aparelho.escala),
          // Este `MediaQuery` substitui o da suíte inteira, e com ele iria embora o desligamento
          // de movimento — aí o respirar do Téo (`15a`) deixaria `pumpAndSettle` esperando para
          // sempre. A varredura mede geometria, não animação.
          disableAnimations: true,
        ),
        child: MaterialApp(theme: construirTema(), debugShowCheckedModeBanner: false, home: tela),
      ),
    );
    if (assentar) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(tester.takeException(), isNull, reason: 'a tela estourou em $aparelho');

    // E os alvos, em cada geometria: a auditoria acontecia só na janela de 412×880 a 1,0, e um
    // alvo que só encolhe com a fonte do sistema passava por ela inteiro.
    await _auditar(tester, onde: '$aparelho');

    // O que é **fixo** na base não pode cair debaixo da navegação do sistema. Um item de lista
    // pode: basta rolar para alcançá-lo. A barra de abas, não — ela é o rodapé permanente das
    // quatro telas com navegação, e foi assim que os rótulos "Início", "Resumo" e "Ajustes"
    // apareceram cortados pelos botões do Android num aparelho de verdade.
    final limite = aparelho.tamanho.height - aparelho.areasDoSistema.bottom;
    for (final elemento
        in find
            .descendant(
              of: find.byType(BarraDeAbas),
              matching: find.byWidgetPredicate((w) => w is InkResponse && w.onTap != null),
            )
            .evaluate()) {
      expect(
        tester.getRect(find.byWidget(elemento.widget)).bottom,
        lessThanOrEqualTo(limite),
        reason: 'a barra de abas ficou debaixo da navegação do sistema em $aparelho',
      );
    }

    // Nem o toast: ele é fixo na base e leva o "Desfazer" de RN-120 — 24 dos 48dp do alvo
    // caíam sobre os botões do Android, e em `1l` ele ainda cobria 36dp das abas.
    for (final elemento
        in find
            .descendant(
              of: find.byType(ToastDoTeo),
              matching: find.byWidgetPredicate((w) => w is InkResponse && w.onTap != null),
            )
            .evaluate()) {
      expect(
        tester.getRect(find.byWidget(elemento.widget)).bottom,
        lessThanOrEqualTo(limite),
        reason: 'o toast ficou debaixo da navegação do sistema em $aparelho',
      );
    }

    // E o toast não pode cobrir as abas: ele é posicionado a partir da borda física, e a barra
    // de abas passou a somar a área do sistema à própria altura — sem a mesma soma no toast, ele
    // entrava 36dp por cima dela.
    final toast = find.byType(ToastDoTeo);
    if (toast.evaluate().isNotEmpty && find.byType(BarraDeAbas).evaluate().isNotEmpty) {
      expect(
        tester.getRect(toast).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(BarraDeAbas)).top),
        reason: 'o toast cobriu a barra de abas em $aparelho',
      );
    }

    // E o FAB não pode cair em cima da barra do Téo: a posição dele é contada a partir da borda
    // física, e sem somar a área do sistema ele descia 48dp — em cima do "Permitir" de `12c`,
    // que fica exatamente embaixo dele. Este era o segundo defeito do aparelho, e ficou sem
    // gate na primeira correção.
    final fab = find.byType(BotaoNovaDivida);
    final teo = find.bySemanticsLabel(RegExp('^Falar com o Téo'));
    if (fab.evaluate().isNotEmpty && teo.evaluate().isNotEmpty) {
      // `22a` — o disco sobe para fora da barra de abas, e o FAB fica acima dele. Sem isto o
      // "+" pousava em cima do Téo, que é o botão mais alto da tela.
      expect(
        tester.getRect(fab).bottom,
        lessThanOrEqualTo(tester.getRect(teo).top),
        reason: 'o FAB entrou no disco do Téo em $aparelho',
      );
    }
  }

  handle.dispose();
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
Future<void> _auditar(WidgetTester tester, {String onde = '412x880 a 1,0'}) async {
  await expectLater(
    tester,
    meetsGuideline(androidTapTargetGuideline),
    reason: 'alvo pequeno demais em $onde',
  );

  // Todo nó anunciado como botão precisa **fazer** alguma coisa. `Semantics(excludeSemantics:
  // true)` sobre um `InkWell` apaga a ação de toque do nó: o TalkBack lê "botão", o duplo-toque
  // não chama nada, e o alvo vira decoração para quem depende dele.
  final semAcao = <String>[];
  //: o papel que cada rótulo anunciado carrega, para conferir os botões logo abaixo.
  final papelPorRotulo = <String, bool>{};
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
    if (dados.label.isNotEmpty) papelPorRotulo[dados.label] = ehBotao;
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

  // E a direção contrária, que faltava: todo `BotaoMeDeve` da tela precisa **declarar** o papel
  // no mesmo nó que leva o rótulo. Com o `Semantics` sem `container`/`excludeSemantics`, o papel
  // ficava num nó vazio e o `InkWell` publicava outro, com o rótulo e sem o papel — o TalkBack
  // pousava no de dentro e lia "Apagar dívida" sem dizer que é botão, justamente onde o papel é
  // o aviso.
  final semPapel = <String>[];
  for (final elemento in find.byType(BotaoMeDeve).evaluate()) {
    final botao = elemento.widget as BotaoMeDeve;
    final rotulo = botao.carregando ? (botao.rotuloNoEnvio ?? botao.rotulo) : botao.rotulo;
    if (papelPorRotulo[rotulo] != true) semPapel.add('"$rotulo"');
  }
  expect(semPapel, isEmpty, reason: 'botões que não se anunciam como botão: $semPapel');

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
  hoje: DateTime(2026, 8, 27),
  estado: estado,
  nome: 'Marina',
  pagina: estado == EstadoDoInicio.comDados ? inicio.retrato : null,
  aoAbrirDevedor: (_) {},
  aoNovaDivida: () {},
  aoAbrirQuitados: () {},
  aoTrocarAba: (_) {},
  aoAbrirTeo: () {},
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
        hoje: DateTime(2026, 8, 27),
        estado: EstadoDoInicio.comDados,
        nome: 'Marina',
        pagina: inicio.retrato,
        aoAbrirDevedor: (_) {},
        aoNovaDivida: () {},
        aoAbrirQuitados: () {},
        aoTrocarAba: (_) {},
        aoAbrirTeo: () {},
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
        hoje: DateTime(2026, 9, 5),
        quitados: [bianca, rafael],
        totalPagoFormatado: r'R$ 1.400,00',
        totalPagoCentavos: 140000,
        quantidadeDeDividas: 2,
        desde: DateTime(2026, 8, 20),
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

  testWidgets('45a — Resumo', (tester) async {
    await conferirAlvos(
      tester,
      TelaResumo(
        estado: EstadoDoInicio.comDados,
        hoje: resumo.hojeDoExtrato,
        extrato: resumo.retratoDoExtrato,
        aoEscolherMes: (_) {},
        aoAbrirDevedor: (_) {},
        aoVerAtrasados: () {},
        aoTrocarAba: (_) {},
        aoAbrirTeo: () {},
        aoTentarDeNovo: () {},
      ),
    );
  });

  testWidgets('1l — Ajustes', (tester) async {
    await conferirAlvos(
      tester,
      TelaAjustes(
        aparencia: ThemeMode.system,
        aoEscolherAparencia: (_) {},
        versao: '1.0.0',
        estado: EstadoDoInicio.comDados,
        perfil: perfil(),
        aoMudarLembreteDeAtraso: (_, __) {},
        aoMudarLembreteDiario: (_, __) {},
        aoAlterarSenha: (_) {},
        aoExportar: () {},
        aoSair: () {},
        aoExcluirConta: () {},
        aoAbrirPro: () {},
        aoAbrirTermos: () {},
        aoAbrirPrivacidade: () {},
        aoAbrirExclusaoNaWeb: () {},
        aoTrocarAba: (_) {},
        aoAbrirTeo: () {},
        aoTentarDeNovo: () {},
      ),
    );
  });

  testWidgets('1l — Ajustes com o toast de falha', (tester) async {
    // O toast é fixo na base e leva o "Desfazer" de RN-120; nenhuma tela da varredura o
    // mostrava, e ele ficava debaixo da navegação do sistema sem que nada acusasse.
    await conferirAlvos(
      tester,
      TelaAjustes(
        aparencia: ThemeMode.system,
        aoEscolherAparencia: (_) {},
        versao: '1.0.0',
        estado: EstadoDoInicio.comDados,
        perfil: perfil(),
        avisoDeFalha: (mensagem: 'Não deu para sincronizar agora', aoFechar: () {}),
        aoMudarLembreteDeAtraso: (_, __) {},
        aoMudarLembreteDiario: (_, __) {},
        aoAlterarSenha: (_) {},
        aoExportar: () {},
        aoSair: () {},
        aoExcluirConta: () {},
        aoAbrirPro: () {},
        aoAbrirTermos: () {},
        aoAbrirPrivacidade: () {},
        aoAbrirExclusaoNaWeb: () {},
        aoTrocarAba: (_) {},
        aoAbrirTeo: () {},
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
        aoTrocarPessoa: () {},
        aoRegistrarPagamento: () {},
        aoRemoverPagamento: (_) {},
      ),
      // Com a linha de pagamento **aberta**: os campos de dentro dela só existem depois deste
      // toque, e o alvo de um deles já esteve em 45dp sem que a varredura visse.
      antes: (tester) async => tester.tap(find.bySemanticsLabel('Editar').first),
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
          aoCompartilhar: () {},
          aoSalvarNoCelular: () {},
        ),
      ),
    );
  });

  testWidgets('25b — a folha de exportação', (tester) async {
    await conferirAlvos(
      tester,
      Scaffold(
        body: SheetDeExportar(
          hoje: DateTime(2026, 9, 4),
          recorte: const RecorteDaExportacao(),
          previa: (dividas: 38, pagamentos: 51, pessoas: 4, titulo: 'Tudo'),
          pro: true,
          aoMudar: (_) {},
          aoGerar: () {},
          aoEscolherPessoas: () {},
          aoEscolherDatas: () {},
        ),
      ),
    );
  });

  testWidgets('25b — a lista de pessoas', (tester) async {
    // Duas paradas de teclado por linha era o defeito: o `Checkbox` trazia um `Focus` próprio,
    // e a semântica dele vinha apagada pelo nó de cima.
    await conferirAlvos(
      tester,
      Scaffold(
        body: SheetDeEscolherPessoas(
          pessoas: const [(id: 'dev-1', nome: 'Carlos Silva'), (id: 'dev-2', nome: 'Bianca Ramos')],
          escolhidos: const ['dev-2'],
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
        relatoriosNoMes: 4,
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

  group('o alvo anunciado é o alvo que responde', () {
    // A varredura acima mede o retângulo que o nó de semântica **declara**. Um alvo montado com
    // `OverflowBox` declarava 48 e respondia em 20: o toque para no que o pai mede, e o gate
    // ficava verde com o dedo errando. Aqui o dedo é o que decide — o toque vai na borda do
    // que foi anunciado, e não no centro.
    Future<void> tocarNaBordaDe(WidgetTester tester, Finder alvo) async {
      final caixa = tester.getRect(alvo);
      await tester.tapAt(Offset(caixa.center.dx, caixa.top + 3));
      await tester.pumpAndSettle();
    }

    testWidgets('a ação de linha de `11d` responde na borda de cima', (tester) async {
      var tocou = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            // Numa `Row`, como em `11d`: fora de um flex, o `Flexible` de dentro não tem onde
            // se apoiar.
            body: Row(
              children: [AcaoDeLinha(rotulo: 'Editar', aoTocar: () => tocou = true)],
            ),
          ),
        ),
      );

      await tocarNaBordaDe(tester, find.bySemanticsLabel('Editar'));
      expect(tocou, isTrue);
    });

    testWidgets('o "×" que tira a data responde na borda de cima', (tester) async {
      var limpou = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: Center(
              child: CampoDeData(
                rotulo: 'Vai pagar até',
                texto: '15/08/2026',
                aoTocar: () {},
                aoLimpar: () => limpou = true,
              ),
            ),
          ),
        ),
      );

      await tocarNaBordaDe(tester, find.bySemanticsLabel('Tirar a data'));
      expect(limpou, isTrue);
    });
  });
}
