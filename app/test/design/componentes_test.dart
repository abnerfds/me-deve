import 'dart:ui' show ImageByteFormat, Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/icones.dart';
import 'package:medeve/design/componentes/ajustes.dart';
import 'package:medeve/design/componentes/botoes.dart';
import 'package:medeve/design/componentes/campos.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/erro.dart';
import 'package:medeve/design/componentes/formulario.dart';
import 'package:medeve/design/componentes/inicio.dart';
import 'package:medeve/design/componentes/marcas.dart';
import 'package:medeve/design/componentes/pro.dart';
import 'package:medeve/design/componentes/sheet.dart';
import 'package:medeve/telas/pagamento/sheet_pagamento.dart';
import 'package:medeve/design/componentes/teo.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/medidas.dart';
import 'package:medeve/design/tema.dart';

import '../apoio/fontes.dart';
import '../apoio/semantica.dart';
import '../telas/detalhe_test.dart' show carlosComDuasDividas;

Widget montar(Widget filho) => MaterialApp(
  theme: construirTema(),
  home: Scaffold(body: Center(child: filho)),
);

/// Todo componente da régua de `1u` tem os quatro estados de `12d`: repouso, foco, desabilitado
/// e erro. Estes testes cobrem cada um.
void main() {
  group('chip de `1i` e `7c`', () {
    testWidgets('num Wrap os chips ficam lado a lado, com a largura do texto', (tester) async {
      await tester.pumpWidget(
        montar(
          Wrap(
            spacing: Medidas.espaco8,
            children: [
              ChipMeDeve(rotulo: 'Pagou tudo · R\$ 450', selecionado: false, aoTocar: () {}),
              ChipMeDeve(rotulo: 'Metade · R\$ 225', selecionado: false, aoTocar: () {}),
            ],
          ),
        ),
      );

      final primeiro = tester.getRect(find.byType(ChipMeDeve).first);
      final segundo = tester.getRect(find.byType(ChipMeDeve).last);

      // Mesma linha, e nenhum ocupa a largura toda: um `Container` com `alignment` os fazia
      // empilhar em largura total.
      expect(primeiro.top, segundo.top);
      expect(primeiro.right, lessThan(segundo.left));
      expect(segundo.width, lessThan(300));
      // O maior rótulo é o primeiro, então ele é o mais largo.
      expect(primeiro.width, greaterThan(segundo.width));
    });

    testWidgets('ênfase é verde permanente; escolha é a borda', (tester) async {
      BoxDecoration decoracaoDe(Finder chip) =>
          tester
                  .widget<Container>(find.descendant(of: chip, matching: find.byType(Container)))
                  .decoration!
              as BoxDecoration;

      await tester.pumpWidget(
        montar(
          Column(
            children: [
              ChipMeDeve(
                key: const Key('enfase'),
                rotulo: 'Pagou tudo',
                enfase: true,
                selecionado: false,
                aoTocar: () {},
              ),
              ChipMeDeve(
                key: const Key('repouso'),
                rotulo: 'Metade',
                selecionado: false,
                aoTocar: () {},
              ),
              ChipMeDeve(
                key: const Key('escolhido'),
                rotulo: 'Mais antiga',
                selecionado: true,
                aoTocar: () {},
              ),
            ],
          ),
        ),
      );

      // Ênfase: fundo verde, sem borda — no desenho de `1i` ele já está assim com o campo
      // zerado, ou seja, sem nada escolhido.
      final enfase = decoracaoDe(find.byKey(const Key('enfase')));
      expect(enfase.color, paletaClara.containerVerde);
      expect(enfase.border!.top.color, Colors.transparent);

      final repouso = decoracaoDe(find.byKey(const Key('repouso')));
      expect(repouso.color, paletaClara.superficieApoio);

      // Escolha: a borda verde, que é o que `1u` usa para marcar seleção.
      final escolhido = decoracaoDe(find.byKey(const Key('escolhido')));
      expect(escolhido.color, paletaClara.containerVerde);
      expect(escolhido.border!.top.color, paletaClara.acao);
    });
  });

  group('`12f` — como todo sheet abre', () {
    testWidgets('véu de `12f`, subida de 240ms e alça', (tester) async {
      Duration? subida;

      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => abrirSheet<void>(context, (contexto) {
                    subida = ModalRoute.of(contexto)!.transitionDuration;
                    return const SheetMeDeve(children: [Text('conteúdo')]);
                  }),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      // 240ms, não os 250 padrão do Material.
      expect(subida, Tempos.sheet);
      expect(find.byType(SheetMeDeve), findsOneWidget);
      expect(find.byType(AlcaDoSheet), findsOneWidget);

      // O véu é o `#202124` a 55% do desenho, não o preto padrão.
      final veus = tester
          .widgetList<ModalBarrier>(find.byType(ModalBarrier))
          .where((b) => b.color != null)
          .toList();
      expect(veus.single.color, paletaClara.veuDoSheet);
    });

    testWidgets('7c — com o teclado aberto, o botão de confirmar continua alcançável', (
      tester,
    ) async {
      // O gate ao lado usa um sheet de duas linhas, que nunca chega no limite. `7c` com duas
      // dívidas mede 616dp: com um teclado de 320 — a altura comum num aparelho de 412 — a
      // `Column` estourava e metade do "Confirmar pagamento" ficava atrás do teclado, sem como
      // alcançá-lo. O campo de valor abre com `autofocus`, então o teclado sobe sempre.
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(412, 880),
              viewInsets: EdgeInsets.only(bottom: 320),
            ),
            child: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: SheetDePagamento(
                  devedor: carlosComDuasDividas,
                  hoje: DateTime(2026, 8, 27),
                  aoConfirmar: (_) {},
                  aoEscolherData: (a, b, c) async => null,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull, reason: 'o sheet estourou com o teclado aberto');

      // E dá para chegar ao botão: ou ele já está visível, ou a rolagem o traz. Há mais de um
      // `Scrollable` na árvore (cada campo de texto tem o seu), então a rolagem é feita no do
      // sheet — o de fora.
      await tester.scrollUntilVisible(
        find.text('Confirmar pagamento'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      final botao = tester.getRect(find.text('Confirmar pagamento'));
      expect(
        botao.bottom,
        lessThanOrEqualTo(880 - 320),
        reason: 'o rótulo do botão ficou atrás do teclado',
      );
    });

    testWidgets('o teclado sobe e o sheet recua junto', (tester) async {
      // Ancorado embaixo, como o modal o coloca: é aí que o recuo aparece.
      Widget arvore(double teclado) => MaterialApp(
        theme: construirTema(),
        home: MediaQuery(
          data: MediaQueryData(viewInsets: EdgeInsets.only(bottom: teclado)),
          child: const Align(
            alignment: Alignment.bottomCenter,
            child: SheetMeDeve(children: [Text('conteúdo')]),
          ),
        ),
      );

      await tester.pumpWidget(arvore(0));
      final semTeclado = tester.getBottomLeft(find.text('conteúdo')).dy;

      await tester.pumpWidget(arvore(300));
      final comTeclado = tester.getBottomLeft(find.text('conteúdo')).dy;

      // O conteúdo sobe os 300 do teclado: sem isso ele ficaria embaixo dele, e o sheet tem a
      // altura do conteúdo — não há para onde rolar.
      expect(semTeclado - comTeclado, 300);
    });
  });

  group('marcas que a Figtree não desenha', () {
    testWidgets('o ▲ é triângulo pintado, e repinta quando a cor muda', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: MarcaDeAlta(cor: paletaClara.acao)),
        ),
      );
      expect(find.byType(MarcaDeAlta), findsOneWidget);
      expect(tester.getSize(find.byType(CustomPaint).first).width, 9);

      CustomPainter pintorAtual() => tester
          .widget<CustomPaint>(
            find.descendant(of: find.byType(MarcaDeAlta), matching: find.byType(CustomPaint)).first,
          )
          .painter!;

      final verde = pintorAtual();

      // Trocar a cor tem de repintar; trocar por igual, não. Quem responde isso é
      // `shouldRepaint`, e é ele que precisa ser perguntado: repintar sempre gastaria quadro à
      // toa em cada card da lista, e nunca repintar deixaria o ▲ verde numa dívida atrasada.
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: MarcaDeAlta(cor: paletaClara.erro)),
        ),
      );
      final vermelho = pintorAtual();
      expect(vermelho.shouldRepaint(verde), isTrue);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: MarcaDeAlta(cor: paletaClara.erro)),
        ),
      );
      expect(pintorAtual().shouldRepaint(vermelho), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('o ● é cheio e o ○ é vazado', (tester) async {
      // Sem `const` de propósito: assim o construtor roda de verdade, como rodaria se a cor
      // viesse de uma variável.
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PontoDaLegenda(cor: paletaClara.acao),
                PontoDaLegenda(cor: paletaClara.textoSecundario, cheio: false),
              ],
            ),
          ),
        ),
      );

      final pontos = tester
          .widgetList<Container>(
            find.descendant(of: find.byType(PontoDaLegenda), matching: find.byType(Container)),
          )
          .toList();
      final cheio = pontos.first.decoration! as BoxDecoration;
      final vazado = pontos.last.decoration! as BoxDecoration;

      expect(cheio.color, paletaClara.acao);
      expect(cheio.border, isNull);
      expect(vazado.color, isNull);
      expect(vazado.border, isNotNull);
    });
  });

  group('botões — 1u', () {
    testWidgets('primário tem 56dp e chama a ação', (tester) async {
      var tocou = false;
      await tester.pumpWidget(
        montar(BotaoMeDeve.primario(rotulo: 'Continuar', aoTocar: () => tocou = true)),
      );

      final caixa = tester.getSize(find.byType(InkWell).first);
      expect(caixa.height, Medidas.alturaBotaoPrimario);

      await tester.tap(find.text('Continuar'));
      expect(tocou, isTrue);
    });

    testWidgets('secundário tem 48dp e borda', (tester) async {
      await tester.pumpWidget(montar(BotaoMeDeve.secundario(rotulo: 'Cancelar', aoTocar: () {})));
      expect(tester.getSize(find.byType(InkWell).first).height, Medidas.alturaBotaoSecundario);
    });

    testWidgets('destrutivo usa o vermelho e o rótulo leva o verbo', (tester) async {
      await tester.pumpWidget(
        montar(BotaoMeDeve.destrutivo(rotulo: 'Apagar dívida', aoTocar: () {})),
      );

      final material = tester.widget<Material>(
        find.ancestor(of: find.byType(InkWell), matching: find.byType(Material)).first,
      );
      expect(material.color, paletaClara.destrutiva);
      expect(find.text('Apagar dívida'), findsOneWidget);
    });

    testWidgets('12d — desabilitado fica cinza chapado e não chama a ação', (tester) async {
      await tester.pumpWidget(
        montar(const BotaoMeDeve.primario(rotulo: 'Continuar', aoTocar: null)),
      );
      // Sem exceção e sem callback: o estado de `12d` "até o campo obrigatório ser preenchido".
      await tester.tap(find.text('Continuar'));

      final material = tester.widget<Material>(
        find.ancestor(of: find.byType(InkWell), matching: find.byType(Material)).first,
      );
      expect(material.color, paletaClara.divisor);
      expect(tester.widget<Text>(find.text('Continuar')).style?.color, paletaClara.dica);
    });

    testWidgets('11b — enviando, o botão continua no verde cheio', (tester) async {
      await tester.pumpWidget(
        montar(BotaoMeDeve.primario(rotulo: 'Criar conta', aoTocar: () {}, carregando: true)),
      );

      final material = tester.widget<Material>(
        find.ancestor(of: find.byType(InkWell), matching: find.byType(Material)).first,
      );
      // Continua sendo o botão verde, sem recuo: a 85% de alfa o verde clareia e o rótulo cai
      // para 4,1:1 — abaixo de AA, justamente enquanto "Salvando…" é o único texto da tela.
      expect(material.color, paletaClara.acao);
      expect(tester.widget<Text>(find.text('Criar conta')).style?.color, paletaClara.sobreAcao);
    });

    testWidgets('11b — o rótulo do envio troca quando a tela pede', (tester) async {
      await tester.pumpWidget(
        montar(
          BotaoMeDeve.primario(
            rotulo: 'Entrar',
            rotuloNoEnvio: 'Entrando…',
            aoTocar: () {},
            carregando: true,
          ),
        ),
      );

      expect(find.text('Entrando…'), findsOneWidget);
      expect(find.text('Entrar'), findsNothing);
    });

    testWidgets('12d — o contornado desabilitado perde a borda forte', (tester) async {
      await tester.pumpWidget(
        montar(const BotaoMeDeve.contornado(rotulo: 'Gerenciar', aoTocar: null)),
      );

      expect(tester.widget<Text>(find.text('Gerenciar')).style?.color, paletaClara.dica);
    });

    testWidgets('carregando mostra spinner e bloqueia o toque', (tester) async {
      var tocou = false;
      await tester.pumpWidget(
        montar(
          BotaoMeDeve.primario(
            rotulo: 'Criar conta',
            aoTocar: () => tocou = true,
            carregando: true,
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Criar conta'));
      expect(tocou, isFalse);
    });

    testWidgets('com ícone desenha o ícone antes do rótulo', (tester) async {
      await tester.pumpWidget(
        montar(BotaoMeDeve.primario(rotulo: 'Nova dívida', aoTocar: () {}, icone: Icons.add)),
      );
      expect(find.byIcon(Icons.add), findsOneWidget);
    });

    testWidgets('o foco desenha o anel duplo de 12d, e por fora do componente', (tester) async {
      // Este teste lê pixels porque a versão que lia `BoxShadow` deixou passar o pior defeito
      // que o anel já teve: as sombras ficam **atrás** do filho, e dentro de um `Material`
      // colorido — que é onde a maioria destes anéis mora — o filho é transparente. O branco de
      // 3dp cobria o botão inteiro, e o primário focado ficava branco vazio, sem rótulo. Só a
      // imagem final acusa isso.
      const lado = 120.0;
      const margem = 20.0;
      // A raiz recebe as medidas da janela, não as do `SizedBox`: sem fixar a view aqui, a
      // imagem sai do tamanho da tela padrão e as coordenadas lidas caem noutro lugar.
      tester.view.physicalSize = const Size(lado, lado);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            child: ColoredBox(
              color: const Color(0xFF000000),
              child: Center(
                child: AnelDeFoco(
                  focado: true,
                  raio: 0,
                  child: ColoredBox(
                    color: paletaClara.acao,
                    child: SizedBox(width: lado - margem * 2, height: lado - margem * 2),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final limite =
          find.byType(RepaintBoundary).evaluate().first.renderObject! as RenderRepaintBoundary;
      final pixels = (await tester.runAsync(() async {
        final imagem = await limite.toImage();
        return imagem.toByteData(format: ImageByteFormat.rawRgba);
      }))!;
      Color cor(int x, int y) => Color(
        (pixels.getUint8((y * lado.toInt() + x) * 4 + 3) << 24) |
            (pixels.getUint8((y * lado.toInt() + x) * 4) << 16) |
            (pixels.getUint8((y * lado.toInt() + x) * 4 + 1) << 8) |
            pixels.getUint8((y * lado.toInt() + x) * 4 + 2),
      );

      const meio = lado ~/ 2;
      // O miolo continua sendo o componente: o anel não pinta um pixel dentro dele.
      expect(cor(meio, meio), paletaClara.acao, reason: 'o anel cobriu o componente');
      // `0 0 0 3px #fff, 0 0 0 6px #197A34`: branco colado na borda, verde nos 3dp seguintes.
      expect(cor(margem.toInt() - 2, meio), paletaClara.branco);
      expect(cor(margem.toInt() - 5, meio), paletaClara.acao);
      // E nada além de 6dp: o vizinho não é invadido.
      expect(cor(margem.toInt() - 8, meio), const Color(0xFF000000));
    });

    testWidgets('mudar o raio redesenha o anel', (tester) async {
      // O pintor só repinta quando o raio muda — é o que o `shouldRepaint` diz. Sem este teste,
      // trocar a condição por `false` passaria despercebido e o anel ficaria com a forma do
      // componente anterior: o de um botão redondo em volta de um retângulo, por exemplo.
      Widget comRaio(double raio) => Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: AnelDeFoco(focado: true, raio: raio, child: const SizedBox(width: 80, height: 48)),
        ),
      );

      await tester.pumpWidget(comRaio(8));
      final antes = tester.widget<CustomPaint>(
        find.descendant(of: find.byType(AnelDeFoco), matching: find.byType(CustomPaint)),
      );
      await tester.pumpWidget(comRaio(24));
      final depois = tester.widget<CustomPaint>(
        find.descendant(of: find.byType(AnelDeFoco), matching: find.byType(CustomPaint)),
      );

      expect(depois.foregroundPainter!.shouldRepaint(antes.foregroundPainter!), isTrue);
      expect(depois.foregroundPainter!.shouldRepaint(depois.foregroundPainter!), isFalse);
    });

    testWidgets('tirar o foco da tela apaga o anel', (tester) async {
      // O anel escuta o foco primário; quando não há nenhum, ninguém é o dono. Sem isto o anel
      // ficava aceso depois de o teclado sair do componente — foi assim que os anéis
      // acumulavam, três acesos ao mesmo tempo em `8c`.
      await tester.pumpWidget(montar(BotaoMeDeve.primario(rotulo: 'Continuar', aoTocar: () {})));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(tester.widget<AnelDeFoco>(find.byType(AnelDeFoco)).focado, isTrue);

      tester.binding.focusManager.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(tester.widget<AnelDeFoco>(find.byType(AnelDeFoco)).focado, isFalse);
    });

    testWidgets('enviando, o botão continua com o foco e com o anel', (tester) async {
      // `11b` — enviando é "o mesmo botão, com um spinner ao lado", não um botão que some da
      // travessia. Com `onTap: null` o `InkWell` deixava de ser focável no meio da ação: o anel
      // apagava, o foco caía no escopo da rota e não voltava quando o envio terminava — o
      // próximo TAB recomeçava do topo da tela.
      Widget botao({required bool carregando}) => montar(
        BotaoMeDeve.primario(
          rotulo: 'Entrar',
          rotuloNoEnvio: 'Entrando…',
          carregando: carregando,
          aoTocar: () {},
        ),
      );

      await tester.pumpWidget(botao(carregando: false));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(tester.widget<AnelDeFoco>(find.byType(AnelDeFoco)).focado, isTrue);

      // O spinner gira para sempre: aqui um quadro basta.
      await tester.pumpWidget(botao(carregando: true));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<AnelDeFoco>(find.byType(AnelDeFoco)).focado, isTrue);

      await tester.pumpWidget(botao(carregando: false));
      await tester.pumpAndSettle();
      expect(tester.widget<AnelDeFoco>(find.byType(AnelDeFoco)).focado, isTrue);
    });

    testWidgets('enviando, o segundo toque não reenvia', (tester) async {
      // O botão segue focável, mas continua sem responder: `11b` diz que ninguém espera um
      // segundo envio.
      var toques = 0;
      await tester.pumpWidget(
        montar(BotaoMeDeve.primario(rotulo: 'Entrar', carregando: true, aoTocar: () => toques++)),
      );

      await tester.tap(find.byType(BotaoMeDeve));
      await tester.pump();
      expect(toques, 0);
    });

    testWidgets('12d — desabilitado fica fora da travessia', (tester) async {
      // O outro lado: sem ação, o botão é cinza e não recebe foco.
      await tester.pumpWidget(montar(BotaoMeDeve.primario(rotulo: 'Continuar', aoTocar: null)));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();

      expect(tester.widget<AnelDeFoco>(find.byType(AnelDeFoco)).focado, isFalse);
    });

    testWidgets('o anel não empurra o layout quando o foco chega', (tester) async {
      Widget comFoco(bool focado) => montar(
        AnelDeFoco(
          focado: focado,
          raio: Medidas.raioPill,
          child: const SizedBox(width: 100, height: 56),
        ),
      );

      await tester.pumpWidget(comFoco(false));
      final semAnel = tester.getSize(find.byType(AnelDeFoco));

      await tester.pumpWidget(comFoco(true));
      // Sombra não ocupa espaço: com bordas aninhadas o botão cresceria 12dp e os vizinhos
      // pulariam a cada troca de foco.
      expect(tester.getSize(find.byType(AnelDeFoco)), semAnel);
    });

    testWidgets('o botão ganha o anel quando recebe foco de teclado', (tester) async {
      await tester.pumpWidget(montar(BotaoMeDeve.primario(rotulo: 'Continuar', aoTocar: () {})));

      // O `Focus` do botão vive dentro dele; chegamos ao nó a partir de um descendente.
      Focus.of(tester.element(find.text('Continuar'))).requestFocus();
      await tester.pump();

      // Há mais de um anel na árvore (o `InkWell` interno também ganha o seu); o que importa é
      // que o foco acenda algum — nenhum aceso seria o botão sem estado de foco.
      final aneis = tester.widgetList<AnelDeFoco>(find.byType(AnelDeFoco));
      expect(aneis.where((a) => a.focado), isNotEmpty);
    });

    testWidgets('botão de texto respeita o alvo de 48dp', (tester) async {
      var tocou = false;
      await tester.pumpWidget(montar(BotaoDeTexto(rotulo: 'Pular', aoTocar: () => tocou = true)));

      expect(
        tester.getSize(find.byType(TextButton)).height,
        greaterThanOrEqualTo(Medidas.alvoMinimo),
      );
      await tester.tap(find.text('Pular'));
      expect(tocou, isTrue);
    });

    testWidgets('WhatsApp é contornado, com o verde próprio e o ícone só dentro dele', (
      tester,
    ) async {
      var tocou = false;
      await tester.pumpWidget(montar(BotaoWhatsApp(aoTocar: () => tocou = true)));

      // `1h` — branco com borda verde-WhatsApp, 54dp; não é um botão sólido.
      final caixa = tester.widget<Container>(
        find.descendant(of: find.byType(BotaoWhatsApp), matching: find.byType(Container)).first,
      );
      final decoracao = caixa.decoration! as BoxDecoration;
      expect(decoracao.border!.top.color, paletaClara.whatsapp);
      expect(tester.getSize(find.byType(InkWell).first).height, 54);
      expect(
        tester.widget<Text>(find.text('Cobrar pelo WhatsApp')).style?.color,
        paletaClara.whatsapp,
      );

      await tester.tap(find.text('Cobrar pelo WhatsApp'));
      expect(tocou, isTrue);
    });

    testWidgets('alvo de toque garante 48dp para desenho menor', (tester) async {
      var tocou = false;
      await tester.pumpWidget(
        montar(
          AlvoDeToque(
            rotuloSemantico: 'Mais opções',
            aoTocar: () => tocou = true,
            child: const Icon(Icons.more_horiz, size: 20),
          ),
        ),
      );

      expect(tester.getSize(find.byType(SizedBox).first).height, Medidas.alvoMinimo);
      await tester.tap(find.bySemanticsLabel('Mais opções'));
      expect(tocou, isTrue);
    });

    testWidgets('sem foco o anel não é desenhado', (tester) async {
      await tester.pumpWidget(
        montar(const AnelDeFoco(focado: false, raio: 16, child: SizedBox(width: 10, height: 10))),
      );
      expect(find.byType(Container), findsNothing);
    });
  });

  group('erro — 1m', () {
    testWidgets('o "Tentar de novo" abraça o texto em vez de esticar', (tester) async {
      // O desenho não põe `width:100%` neste botão: a pílula tem 40 de padding de cada lado, no
      // meio da tela vazia — uns 191dp. A primeira correção envolveu num `Center(widthFactor: 1)`
      // e **não mudou um pixel**: `Center` afrouxa a restrição, mas o `Container` alinhado do
      // botão continua se esticando até o máximo dela. Medido, é isto que reprova.
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        montar(TelaDeErro(semInternet: false, aoTentarDeNovo: () {}, aoFalarComSuporte: () {})),
      );

      // A conta é contra a **coluna**, e não contra um número absoluto: a fonte do teste tem
      // outra métrica que a Figtree, e o que se guarda aqui é a forma — pílula que abraça o
      // texto, não faixa da largura toda.
      final botao = tester.getSize(find.byType(BotaoMeDeve));
      final rotulo = tester.getSize(find.text('Tentar de novo'));
      expect(
        botao.width,
        lessThan(412 - 48.0),
        reason: 'o botão ocupou a coluna inteira: ${botao.width}dp',
      );
      expect(botao.width, closeTo(rotulo.width + 80, 2), reason: 'o desenho é o texto mais 40+40');
    });
  });

  group('campo de valor — 1g, 11d, 1i, 7c', () {
    testWidgets('o campo de dinheiro não pinta cursor sobre o número', (tester) async {
      // O campo guarda os dígitos crus e quem aparece é o texto formatado, de outra largura: o
      // caret pousava no meio do valor. `1g` e `11d` desenham este campo sem caret — o traço
      // verde é dos campos de texto comuns (`8a`, `8b`, `8c`, `11e`, `1c`).
      final controlador = ControladorDeDinheiro(centavos: 45000);
      addTearDown(controlador.dispose);
      await tester.pumpWidget(montar(CampoDeDinheiro(controlador: controlador, rotulo: 'Quanto?')));

      expect(tester.widget<TextField>(find.byType(TextField)).showCursor, isFalse);
    });

    testWidgets('o campo de valor do sheet também não', (tester) async {
      final controlador = TextEditingController(text: '50000');
      addTearDown(controlador.dispose);
      await tester.pumpWidget(
        montar(ValorDoSheet(controlador: controlador, formatar: () => r'R$ 500,00')),
      );

      expect(tester.widget<TextField>(find.byType(TextField)).showCursor, isFalse);
    });
  });

  group('alvo × desenho — 1u', () {
    // "O desenho pode ser menor; a área de toque não." As duas pílulas abaixo tinham o
    // `minHeight: 48` no mesmo widget que pinta o fundo, e aí o desenho crescia junto: a do
    // microfone ia a 53dp e encostava na borda da barra de 56, e o selo "Assinar Pro" ia a 48.
    double alturaPintadaDe(WidgetTester tester, String rotulo) => tester
        .getSize(find.ancestor(of: find.text(rotulo), matching: find.byType(Container)).first)
        .height;

    testWidgets('4f — o selo "Assinar Pro" tem 48 de alvo e o desenho de 36', (tester) async {
      await tester.pumpWidget(
        montar(
          CabecalhoDoTeo(situacao: '2 de 3 comandos grátis', aoVoltar: () {}, aoAssinar: () {}),
        ),
      );

      final alvo = tester.getSize(
        find.ancestor(of: find.text('Assinar Pro'), matching: find.byType(InkWell)).first,
      );
      expect(alvo.height, Medidas.alvoMinimo);
      expect(alturaPintadaDe(tester, 'Assinar Pro'), lessThan(40));
    });
  });

  group('cabeçalho do Téo — 12c', () {
    // Medida de texto só vale com a Figtree: sem ela cada glifo é um quadrado de um `em`.
    setUpAll(carregarFontes);

    bool cortou(WidgetTester tester) {
      final paragrafo = tester.renderObject<RenderParagraph>(
        find.text('2 de 3 comandos grátis hoje'),
      );
      return paragrafo.didExceedMaxLines || paragrafo.overflow != TextOverflow.clip;
    }

    Widget cabecalho(double largura, double escala) => montar(
      MediaQuery(
        data: MediaQueryData(size: Size(largura, 800), textScaler: TextScaler.linear(escala)),
        child: SizedBox(
          width: largura,
          child: CabecalhoDoTeo(
            situacao: '2 de 3 comandos grátis hoje',
            aoVoltar: () {},
            aoAssinar: () {},
          ),
        ),
      ),
    );

    testWidgets('no tamanho do desenho, o contador cabe numa linha', (tester) async {
      await tester.pumpWidget(cabecalho(412, 1));
      expect(cortou(tester), isFalse);
      expect(tester.getSize(find.text('2 de 3 comandos grátis hoje')).height, lessThan(20));
    });

    testWidgets('com a fonte grande, o contador desce de linha em vez de cortar', (tester) async {
      // Prints de 29/10: "2 de 3 comandos gráti…" num aparelho estreito com a fonte grande.
      await tester.pumpWidget(cabecalho(360, 1.3));
      expect(cortou(tester), isFalse);
    });
  });

  group('campo — 1u', () {
    testWidgets('repouso, foco e erro mudam a borda', (tester) async {
      final controlador = TextEditingController();
      addTearDown(controlador.dispose);

      // A borda é o estado: `1u` dá 1.5 cinza em repouso, 2 verde no foco e 2 vermelha no erro.
      // Sem olhar a cor e a espessura, o teste passaria com os três estados pintados igual.
      Border bordaDoCampo() {
        final caixa = tester.widget<Container>(
          find.descendant(of: find.byType(CampoMeDeve), matching: find.byType(Container)).first,
        );
        return ((caixa.decoration! as BoxDecoration).border! as Border);
      }

      await tester.pumpWidget(montar(CampoMeDeve(rotulo: 'Quanto?', controlador: controlador)));
      expect(find.text('Quanto?'), findsOneWidget);
      expect(bordaDoCampo().top.color, paletaClara.borda);
      expect(bordaDoCampo().top.width, Medidas.bordaCampoRepouso);

      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(bordaDoCampo().top.color, paletaClara.acao);
      expect(bordaDoCampo().top.width, Medidas.bordaCampoFoco);

      await tester.pumpWidget(
        montar(
          CampoMeDeve(
            rotulo: 'Quanto?',
            controlador: controlador,
            erro: 'Digite um valor maior que zero',
          ),
        ),
      );
      expect(find.text('Digite um valor maior que zero'), findsOneWidget);
      // Com foco **e** erro, quem manda é o erro.
      expect(bordaDoCampo().top.color, paletaClara.erro);
      expect(bordaDoCampo().top.width, Medidas.bordaCampoFoco);
    });

    testWidgets('sufixo aparece e o olho alterna a visibilidade', (tester) async {
      final controlador = TextEditingController();
      addTearDown(controlador.dispose);
      var oculto = true;

      await tester.pumpWidget(
        montar(
          StatefulBuilder(
            builder: (context, refazer) => CampoMeDeve(
              rotulo: 'Senha',
              controlador: controlador,
              oculto: oculto,
              sufixo: BotaoDeVisibilidade(
                oculto: oculto,
                aoTocar: () => refazer(() => oculto = !oculto),
              ),
            ),
          ),
        ),
      );

      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
      await tester.tap(find.bySemanticsLabel('Mostrar senha'));
      await tester.pump();
      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isFalse);
    });

    testWidgets('envia ao confirmar no teclado', (tester) async {
      final controlador = TextEditingController();
      addTearDown(controlador.dispose);
      String? enviado;

      await tester.pumpWidget(
        montar(
          CampoMeDeve(
            rotulo: 'Nome',
            controlador: controlador,
            dica: 'Marina',
            autoFoco: true,
            aoEnviar: (v) => enviado = v,
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'Marina');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      expect(enviado, 'Marina');
    });
  });

  group('chip — 1u', () {
    testWidgets('selecionado e em repouso têm a mesma altura', (tester) async {
      await tester.pumpWidget(
        montar(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChipMeDeve(rotulo: 'Mais antiga primeiro', selecionado: true, aoTocar: () {}),
              ChipMeDeve(rotulo: 'Conserto · R\$ 450', selecionado: false, aoTocar: () {}),
            ],
          ),
        ),
      );

      // A borda transparente no repouso existe justamente para o texto não pular 2px quando o
      // chip é selecionado — então as duas alturas têm de ser a mesma, medida na tela.
      final selecionado = tester.getSize(find.text('Mais antiga primeiro')).height;
      final repouso = tester.getSize(find.text(r'Conserto · R$ 450')).height;
      expect(selecionado, repouso);

      final caixaSelecionada = tester.getSize(
        find.ancestor(of: find.text('Mais antiga primeiro'), matching: find.byType(ChipMeDeve)),
      );
      final caixaEmRepouso = tester.getSize(
        find.ancestor(of: find.text(r'Conserto · R$ 450'), matching: find.byType(ChipMeDeve)),
      );
      expect(caixaSelecionada.height, caixaEmRepouso.height);
    });

    testWidgets('o alvo do chip é 48dp mesmo com 40dp de desenho', (tester) async {
      await tester.pumpWidget(
        montar(ChipMeDeve(rotulo: 'Metade', selecionado: false, aoTocar: () {})),
      );
      expect(tester.getSize(find.byType(SizedBox).first).height, Medidas.alvoMinimo);
    });

    testWidgets('tocar seleciona', (tester) async {
      var tocou = false;
      await tester.pumpWidget(
        montar(ChipMeDeve(rotulo: 'Lanche', selecionado: false, aoTocar: () => tocou = true)),
      );
      await tester.tap(find.text('Lanche'));
      expect(tocou, isTrue);
    });
  });

  group('toggle — 1l e 1u', () {
    testWidgets('a linha inteira é o alvo', (tester) async {
      var valor = false;
      await tester.pumpWidget(
        montar(
          LinhaComToggle(
            titulo: 'Lembretes de cobrança',
            descricao: 'Avisar quando alguém atrasar',
            ligado: valor,
            aoMudar: (novo) => valor = novo,
          ),
        ),
      );

      // Toca no texto, não no trilho — a linha inteira responde.
      await tester.tap(find.text('Lembretes de cobrança'));
      expect(valor, isTrue);
    });

    testWidgets('o duplo-toque do leitor de tela também vira o interruptor', (tester) async {
      var valor = false;
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(
        montar(
          LinhaComToggle(
            titulo: 'Lembretes de cobrança',
            descricao: 'Avisar quando alguém atrasar',
            ligado: valor,
            aoMudar: (novo) => valor = novo,
          ),
        ),
      );

      // Pelo **nó**: `tester.tap` acerta o widget e passaria mesmo com o `Semantics` sem ação.
      await tocarPelaSemantica(tester, 'Lembretes de cobrança. Avisar quando alguém atrasar');

      expect(valor, isTrue);
      semantica.dispose();
    });

    testWidgets('desabilitado não responde', (tester) async {
      await tester.pumpWidget(
        montar(
          const LinhaComToggle(
            titulo: 'Lembrar todo dia',
            descricao: 'Às 9h, só se houver atraso',
            ligado: false,
            aoMudar: null,
          ),
        ),
      );
      await tester.tap(find.text('Lembrar todo dia'));
      expect(find.text('Às 9h, só se houver atraso'), findsOneWidget);
    });
  });

  group('card de devedor — 5b', () {
    Widget card(StatusVisual status, {String valor = 'R\$ 450,00'}) => montar(
      CardDeDevedor(
        nome: 'Carlos Silva',
        inicial: 'C',
        linhaDeContexto: 'Conserto do carro · 02/06',
        valorFormatado: valor,
        textoDeStatus: switch (status) {
          StatusVisual.atrasada => '12 dias de atraso',
          StatusVisual.quitada => 'quitado',
          StatusVisual.emDia => 'em dia',
        },
        pagoFormatado: 'Pago: R\$ 150,00 (25%)',
        percentual: 25,
        status: status,
        aoTocar: () {},
      ),
    );

    /// O valor virou um parágrafo com duas partes — inteiro e centavos a 60% (`t27`) —, então
    /// a cor se lê no `TextSpan` de fora, e não num `Text` simples.
    Color? corDoValor(WidgetTester tester) {
      final rich = tester.widget<RichText>(
        find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().startsWith(r'R$')),
      );
      return (rich.text as TextSpan).style?.color;
    }

    testWidgets('em dia — valor em preto', (tester) async {
      await tester.pumpWidget(card(StatusVisual.emDia));
      expect(corDoValor(tester), paletaClara.texto);
      expect(find.text('em dia'), findsOneWidget);
    });

    testWidgets('atrasado — valor em vermelho', (tester) async {
      await tester.pumpWidget(card(StatusVisual.atrasada));
      expect(corDoValor(tester), paletaClara.erro);
      expect(find.text('12 dias de atraso'), findsOneWidget);
    });

    testWidgets('quitado — valor em verde e ✓ desenhado no avatar', (tester) async {
      await tester.pumpWidget(card(StatusVisual.quitada));
      expect(corDoValor(tester), paletaClara.acao);
      // O ✓ é ícone, não texto: a Figtree não tem o glifo (ver `marcas.dart`).
      expect(find.text('C'), findsNothing);
      expect(find.byIcon(Icones.confirmado.desenho), findsOneWidget);
    });

    testWidgets('RN-180 — o nome tem a linha inteira, e o valor vem embaixo', (tester) async {
      // Lado a lado os dois disputavam 372dp: "Construtora Horizonte" virava "Douglas do A…" e
      // o valor perdia tamanho junto. Separados, o nome só trunca quando passa da largura toda.
      await tester.pumpWidget(card(StatusVisual.emDia));
      final nome = tester.getRect(find.text('Carlos Silva'));
      final valor = tester.getRect(
        find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().startsWith(r'R$')),
      );
      expect(valor.top, greaterThanOrEqualTo(nome.bottom - 1));
      expect(nome.right, greaterThan(valor.left));
    });

    testWidgets('RN-181 — os centavos saem a 60% do valor, na mesma linha', (tester) async {
      // Um valor que quebra vira dois números: foi assim que "R$ 982.654,3" apareceu com o "2"
      // sozinho na linha de baixo.
      await tester.pumpWidget(card(StatusVisual.emDia, valor: r'R$ 120.450,00'));
      final rich = tester.widget<RichText>(
        find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().startsWith(r'R$')),
      );
      final partes = ((rich.text as TextSpan).children!.first as TextSpan).children!;
      expect(partes.first.toPlainText(), r'R$ 120.450');
      expect(partes.last.toPlainText(), ',00');
      expect(partes.last.style?.fontSize, closeTo(23 * 0.6, 0.01));
      expect(rich.maxLines, 1);
      expect(rich.softWrap, isFalse);
    });

    testWidgets('nome e descrição truncam em uma linha', (tester) async {
      await tester.pumpWidget(card(StatusVisual.emDia));
      expect(tester.widget<Text>(find.text('Carlos Silva')).maxLines, 1);
      expect(tester.widget<Text>(find.text('Conserto do carro · 02/06')).maxLines, 1);
    });

    testWidgets('anuncia nome, valor e status para o leitor de tela', (tester) async {
      await tester.pumpWidget(card(StatusVisual.atrasada));
      expect(
        find.bySemanticsLabel(RegExp('Carlos Silva, R\\\$ 450,00, 12 dias de atraso')),
        findsOneWidget,
      );
    });

    testWidgets('tocar abre o detalhe', (tester) async {
      var abriu = false;
      await tester.pumpWidget(
        montar(
          CardDeDevedor(
            nome: 'Ana Beatriz',
            inicial: 'A',
            linhaDeContexto: 'Pix da viagem · 14/07',
            valorFormatado: 'R\$ 380,00',
            textoDeStatus: 'em dia',
            pagoFormatado: 'Pago: R\$ 20,00 (5%)',
            percentual: 5,
            status: StatusVisual.emDia,
            aoTocar: () => abriu = true,
          ),
        ),
      );
      await tester.tap(find.text('Ana Beatriz'));
      expect(abriu, isTrue);
    });
  });

  group('barra de progresso e skeleton', () {
    testWidgets('a barra é sempre verde, e a trilha é sempre o divisor', (tester) async {
      await tester.pumpWidget(
        montar(
          const Column(
            children: [
              BarraDeProgresso(percentual: 25, status: StatusVisual.atrasada),
              BarraDeProgresso(percentual: 100, status: StatusVisual.quitada),
              BarraDeProgresso(percentual: 5, status: StatusVisual.emDia),
            ],
          ),
        ),
      );
      expect(find.bySemanticsLabel('Pago 25 por cento'), findsOneWidget);
      expect(find.bySemanticsLabel('Pago 100 por cento'), findsOneWidget);

      // A parte cheia é verde nos três, e a trilha atrás é o divisor nos três — `27a` e `27b`
      // desenham `#2E3236` inclusive nos cartões atrasados. Vermelha, ela lia como "parte da
      // dívida venceu", que é informação que a barra não tem: ela mede o que foi pago.
      List<Color?> coresDa(int indice) {
        final barra = find.byType(BarraDeProgresso).at(indice);
        return tester
            .widgetList<Container>(find.descendant(of: barra, matching: find.byType(Container)))
            .map((c) => c.color)
            .toList();
      }

      expect(coresDa(0), [paletaClara.divisor, paletaClara.acao]);
      expect(coresDa(1), [paletaClara.divisor, paletaClara.acao]);
      expect(coresDa(2), [paletaClara.divisor, paletaClara.acao]);
    });

    testWidgets('percentual fora da faixa é cortado nas pontas', (tester) async {
      // 140% viria de um saldo negativo por arredondamento no servidor; a barra tem de parar em
      // cheia, não transbordar do card. Não estourar é pouco: o corte é o que se verifica.
      await tester.pumpWidget(
        montar(const BarraDeProgresso(percentual: 140, status: StatusVisual.quitada)),
      );
      expect(tester.widget<FractionallySizedBox>(find.byType(FractionallySizedBox)).widthFactor, 1);

      await tester.pumpWidget(
        montar(const BarraDeProgresso(percentual: -20, status: StatusVisual.emDia)),
      );
      expect(tester.widget<FractionallySizedBox>(find.byType(FractionallySizedBox)).widthFactor, 0);
    });

    testWidgets('skeleton de 11a anima e some do leitor de tela', (tester) async {
      await tester.pumpWidget(montar(EsqueletoDeCard(key: UniqueKey())));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(EsqueletoDeCard), findsOneWidget);
      expect(
        find.descendant(of: find.byType(EsqueletoDeCard), matching: find.byType(ExcludeSemantics)),
        findsWidgets,
      );
    });
  });

  group('11b — a mensagem de erro e a saída dentro dela', () {
    testWidgets('a mensagem é recuada 4 à direita, alinhada com o texto do campo', (tester) async {
      await tester.pumpWidget(montar(const ErroDeCampo('Digite um e-mail válido')));

      final recuo = tester.widget<Padding>(
        find
            .ancestor(of: find.text('Digite um e-mail válido'), matching: find.byType(Padding))
            .first,
      );
      expect(recuo.padding, const EdgeInsets.only(left: Medidas.espaco4));
    });

    testWidgets('sem `·`, a mensagem é texto simples', (tester) async {
      await tester.pumpWidget(montar(const ErroDeCampo('Digite um e-mail válido')));
      expect(find.text('Digite um e-mail válido'), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
    });

    testWidgets('com saída e sem destino, ela é sublinhada mas não toca', (tester) async {
      await tester.pumpWidget(montar(const ErroDeCampo('Senha incorreta · Esqueci minha senha')));

      final texto = tester.widget<Text>(find.text('Senha incorreta · Esqueci minha senha'));
      final saida = (texto.textSpan! as TextSpan).children!.last as TextSpan;
      expect(saida.style?.decoration, TextDecoration.underline);
      // Sem destino não há toque: sublinhar o que não leva a lugar nenhum seria promessa falsa.
      expect(find.byType(InkWell), findsNothing);
    });
  });

  group('12d — o anel de foco vale para todo componente', () {
    testWidgets('o card de devedor ganha o anel quando o teclado chega nele', (tester) async {
      await tester.pumpWidget(
        montar(
          CardDeDevedor(
            nome: 'Carlos Silva',
            inicial: 'C',
            linhaDeContexto: 'Conserto do carro · 02/06',
            valorFormatado: r'R$ 450,00',
            textoDeStatus: '12 dias de atraso',
            pagoFormatado: r'Pago: R$ 150,00 (25%)',
            percentual: 25,
            status: StatusVisual.atrasada,
            aoTocar: () {},
          ),
        ),
      );

      AnelDeFoco anel() => tester.widget<AnelDeFoco>(find.byType(AnelDeFoco));
      expect(anel().focado, isFalse);

      // Tab é como quem navega por teclado ou controle chega ao card. Sem o anel, essa pessoa
      // não tem como saber onde está.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(anel().focado, isTrue);
    });
  });

  group('2a — card de benefício', () {
    testWidgets('o leitor de tela ouve título e descrição num nó só', (tester) async {
      // Sem `const`: o construtor roda de verdade, como rodaria com os textos vindos de dados.
      await tester.pumpWidget(
        montar(
          CardDeBeneficio(
            marca: MarcaDeBeneficio(
              fundo: paletaClara.containerVermelho,
              miolo: SizedBox(width: 14, height: 14),
            ),
            titulo: 'Zero anúncios',
            descricao: 'Banner e intersticial somem na hora',
          ),
        ),
      );

      expect(
        find.bySemanticsLabel('Zero anúncios. Banner e intersticial somem na hora'),
        findsOneWidget,
      );
    });
  });

  group('12b — o ✓ do benefício já cumprido', () {
    testWidgets('só quem tem `confirmado` mostra a marca, e ela entra na semântica', (
      tester,
    ) async {
      // Sem `const`: o construtor roda de verdade, como roda na tela.
      await tester.pumpWidget(
        montar(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CardDeBeneficio(
                marca: MarcaDeBeneficio(fundo: paletaClara.containerVermelho, miolo: SizedBox()),
                titulo: 'Zero anúncios',
                descricao: 'Banner e intersticial desligados nesta conta',
                confirmado: true,
              ),
              CardDeBeneficio(
                marca: MarcaDeBeneficio(fundo: paletaClara.containerVerde, miolo: SizedBox()),
                titulo: 'Téo, o assistente de voz',
                descricao: 'Ativo na barra do Início.',
                destaque: true,
              ),
            ],
          ),
        ),
      );

      expect(find.byIcon(Icones.confirmado.desenho), findsOneWidget);
      // O ✓ não é decoração: quem ouve a tela precisa saber que o benefício já vale.
      expect(
        find.bySemanticsLabel(
          'Zero anúncios. Banner e intersticial desligados nesta conta. Incluído no seu plano',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('Téo, o assistente de voz. Ativo na barra do Início.'),
        findsOneWidget,
      );
    });
  });

  group('barra de abas — 12e', () {
    testWidgets('a aba ativa usa o glifo preenchido; as outras, o contornado', (tester) async {
      await tester.pumpWidget(montar(BarraDeAbas(ativa: Aba.resumo, aoTrocar: (_) {})));

      // `12e` — o mesmo set em toda parte, e o preenchimento é o que diz onde a pessoa está.
      // Dois contornados e um cheio: trocar o par deixaria a aba ativa igual às outras.
      expect(find.byIcon(Icones.inicio.desenho), findsOneWidget);
      expect(find.byIcon(Icones.resumoAtivo.desenho), findsOneWidget);
      expect(find.byIcon(Icones.ajustes.desenho), findsOneWidget);
      expect(find.byIcon(Icones.resumo.desenho), findsNothing);

      await tester.pumpWidget(montar(BarraDeAbas(ativa: Aba.inicio, aoTrocar: (_) {})));
      expect(find.byIcon(Icones.inicioAtivo.desenho), findsOneWidget);
      expect(find.byIcon(Icones.resumo.desenho), findsOneWidget);
    });

    testWidgets('tocar numa aba avisa qual', (tester) async {
      Aba? escolhida;
      await tester.pumpWidget(
        montar(BarraDeAbas(ativa: Aba.inicio, aoTrocar: (aba) => escolhida = aba)),
      );

      await tester.tap(find.text('Ajustes'));
      expect(escolhida, Aba.ajustes);
    });
  });

  group('mapeamento de status', () {
    test('traduz o que a API manda', () {
      expect(statusDoTexto('atrasada'), StatusVisual.atrasada);
      expect(statusDoTexto('quitada'), StatusVisual.quitada);
      expect(statusDoTexto('em_dia'), StatusVisual.emDia);
      // Valor desconhecido cai no estado neutro em vez de quebrar a tela.
      expect(statusDoTexto('qualquer-coisa'), StatusVisual.emDia);
    });
  });

  group('aparência — 16d', () {
    Widget aparencia(
      ThemeMode escolhido,
      ValueChanged<ThemeMode> aoEscolher, {
      bool escuro = false,
    }) {
      return MaterialApp(
        theme: escuro ? construirTemaEscuro() : construirTema(),
        home: Scaffold(
          body: EscolhaDeAparencia(escolhido: escolhido, aoEscolher: aoEscolher),
        ),
      );
    }

    testWidgets('as três opções do desenho, com a escolhida marcada', (tester) async {
      await tester.pumpWidget(aparencia(ThemeMode.system, (_) {}));

      expect(find.text('Claro'), findsOneWidget);
      expect(find.text('Escuro'), findsOneWidget);
      expect(find.text('Sistema'), findsOneWidget);
      final marcada = tester.getSemantics(find.bySemanticsLabel('Sistema'));
      expect(marcada.flagsCollection.isSelected, Tristate.isTrue);
    });

    testWidgets('seguindo o sistema, a linha diz o que está valendo agora', (tester) async {
      // "Sistema" sozinho não responde a dúvida de quem escolheu seguir o sistema e não lembra o
      // que o sistema está fazendo. É por isso que o desenho põe a segunda linha.
      await tester.pumpWidget(aparencia(ThemeMode.system, (_) {}));
      expect(find.text('Seguindo o sistema: claro agora'), findsOneWidget);

      await tester.pumpWidget(aparencia(ThemeMode.system, (_) {}, escuro: true));
      await tester.pumpAndSettle();
      expect(find.text('Seguindo o sistema: escuro agora'), findsOneWidget);
    });

    testWidgets('escolha manual diz que é sempre', (tester) async {
      await tester.pumpWidget(aparencia(ThemeMode.light, (_) {}));
      expect(find.text('Sempre claro'), findsOneWidget);

      await tester.pumpWidget(aparencia(ThemeMode.dark, (_) {}, escuro: true));
      expect(find.text('Sempre escuro'), findsOneWidget);
    });

    testWidgets('tocar numa opção escolhe aquela', (tester) async {
      final escolhidos = <ThemeMode>[];
      await tester.pumpWidget(aparencia(ThemeMode.system, escolhidos.add));

      await tester.tap(find.text('Escuro'));
      await tester.tap(find.text('Claro'));

      expect(escolhidos, [ThemeMode.dark, ThemeMode.light]);
    });

    testWidgets('a opção escolhida tem o verde cheio com texto legível por cima', (tester) async {
      // No escuro o verde vira fundo e o texto fica quase preto: branco sobre `#6FCB80` daria
      // 1,9:1. É a inversão de papel de `16e`, e ela precisa valer aqui também.
      await tester.pumpWidget(aparencia(ThemeMode.dark, (_) {}, escuro: true));

      final texto = tester.widget<Text>(find.text('Escuro'));
      expect(texto.style?.color, paletaEscura.sobreAcao);
    });
  });

  group('Avatar — App 3, "Estilo herdado"', () {
    Future<BoxDecoration> disco(WidgetTester tester, Avatar avatar, {bool escuro = false}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: escuro ? construirTemaEscuro() : construirTema(),
          home: Scaffold(body: Center(child: avatar)),
        ),
      );
      return tester.widget<Container>(find.byType(Container).last).decoration! as BoxDecoration;
    }

    testWidgets('fora das listas, o quitado tem a letra num disco cinza, sem o ✓', (tester) async {
      final decoracao = await disco(
        tester,
        const Avatar(inicial: 'C', status: StatusVisual.quitada, foraDaLista: true),
      );
      expect(decoracao.color, paletaClara.superficieApoio);
      expect(find.text('C'), findsOneWidget);
      expect(find.byIcon(Icones.confirmado.desenho), findsNothing);
    });

    testWidgets('fora das listas, o atrasado segue vermelho', (tester) async {
      final decoracao = await disco(
        tester,
        const Avatar(inicial: 'C', status: StatusVisual.atrasada, foraDaLista: true),
      );
      expect(decoracao.color, paletaClara.containerVermelho);
    });

    testWidgets('na lista, no escuro: o ✓ no disco verde; a letra do "pagando" no container', (
      tester,
    ) async {
      final quitado = await disco(
        tester,
        const Avatar(inicial: 'C', status: StatusVisual.quitada),
        escuro: true,
      );
      expect(quitado.color, paletaEscura.discoVerde);
      final pagando = await disco(
        tester,
        const Avatar(inicial: 'C', status: StatusVisual.emDia, pagando: true),
        escuro: true,
      );
      expect(pagando.color, paletaEscura.containerVerde);
    });
  });
}
