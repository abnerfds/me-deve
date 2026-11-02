import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/anuncios.dart';
import 'package:medeve/dados/sessao.dart';
import 'package:medeve/design/componentes/pro.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/icones.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/pro/tela_assinatura_ativa.dart';
import 'package:medeve/telas/pro/tela_plano_pro.dart';

void usarFrameDoDesign(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  group('2a — plano Pro', () {
    Widget tela({
      VoidCallback? aoAssinar,
      VoidCallback? aoVoltar,
      String preco = r'R$ 7,99',
      bool comprando = false,
      bool mesGratis = true,
      String? erro,
    }) {
      return MaterialApp(
        theme: construirTema(),
        home: TelaPlanoPro(
          aoAssinar: aoAssinar ?? () {},
          aoVoltar: aoVoltar ?? () {},
          preco: preco,
          comprando: comprando,
          mesGratis: mesGratis,
          erro: erro,
        ),
      );
    }

    testWidgets('traz a manchete e o selo do desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('ME DEVE PRO'), findsOneWidget);
      expect(
        find.text('Sem anúncios, sem limites e com um assistente que ouve você'),
        findsOneWidget,
      );
    });

    testWidgets('sem o mês grátis, a faixa e o botão não o prometem', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(mesGratis: false));

      expect(find.text('1º MÊS GRÁTIS'), findsNothing);
      expect(find.text('Assinar o Pro'), findsOneWidget);
      // E o leitor de tela também não: o rótulo da faixa nasce sem a oferta.
      expect(find.bySemanticsLabel(r'cancele quando quiser, R$ 7,99/mês'), findsOneWidget);
    });

    testWidgets('os três benefícios, com o Téo em destaque', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Téo, o assistente de voz'), findsOneWidget);
      expect(find.text('Zero anúncios'), findsOneWidget);
      expect(find.text('CSV e PDF ilimitados'), findsOneWidget);
      expect(find.text('Banner e intersticial somem na hora'), findsOneWidget);
      expect(find.text('Exporte e compartilhe relatórios sem limite'), findsOneWidget);
      expect(
        find.text(
          '"Téo, anota que o Carlos pagou 100" — fale e o app faz. '
          'Incluso na mensalidade.',
        ),
        findsOneWidget,
      );

      final cards = tester.widgetList<CardDeBeneficio>(find.byType(CardDeBeneficio));
      expect(cards.map((c) => c.destaque), [true, false, false]);

      // `2a` — o bloco de benefícios abre 18 abaixo do título.
      final titulo = tester.getBottomLeft(
        find.text('Sem anúncios, sem limites e com um assistente que ouve você'),
      );
      final primeiro = tester.getTopLeft(find.byType(CardDeBeneficio).first);
      expect(primeiro.dy - titulo.dy, 18);
    });

    testWidgets('2a — o microfone do benefício tem a cápsula e o arco', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      // O arco é o que faz a forma virar microfone em vez de comprimido. Ele é pintado, não é
      // asset: o que dá para afirmar é que existe um pintor ali e que ele não repinta à toa.
      final pintor = tester
          .widgetList<CustomPaint>(
            find.descendant(
              of: find.byType(CardDeBeneficio).first,
              matching: find.byType(CustomPaint),
            ),
          )
          .map((c) => c.painter)
          .whereType<CustomPainter>()
          .single;
      expect(pintor.shouldRepaint(pintor), isFalse);
    });

    testWidgets('2a — o card em destaque tem a descrição a 85% do verde escuro', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      final descricao = tester.widget<Text>(
        find.text(
          '"Téo, anota que o Carlos pagou 100" — fale e o app faz. Incluso na mensalidade.',
        ),
      );
      expect(descricao.style?.color, paletaClara.acaoEscura.withValues(alpha: 0.85));

      // Nos cards sem destaque, o cinza de sempre: o recuo só existe dentro do bloco verde.
      final semDestaque = tester.widget<Text>(find.text('Banner e intersticial somem na hora'));
      expect(semDestaque.style?.color, isNot(paletaClara.acaoEscura.withValues(alpha: 0.85)));
    });

    testWidgets('a faixa de preço traz oferta, valor e período', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('1º MÊS GRÁTIS'), findsOneWidget);
      expect(find.text('cancele quando quiser'), findsOneWidget);
      expect(
        find.bySemanticsLabel(r'1º MÊS GRÁTIS, cancele quando quiser, R$ 7,99/mês'),
        findsOneWidget,
      );
    });

    testWidgets('o preço vem do Play, não do app', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(preco: r'R$ 9,99'));
      expect(find.textContaining(r'R$ 9,99'), findsOneWidget);
    });

    testWidgets('exigência do Play: renovação e cancelamento ditos na tela', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      // O texto mora no fim da área que rola — saiu do rodapé fixo porque, com a fonte grande do
      // sistema, as três linhas empurravam a coluna para fora da tela. Continua na tela e
      // alcançável, que é o que o Play exige.
      await tester.scrollUntilVisible(
        find.textContaining('Renovação automática mensal'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(
        find.text(
          'Renovação automática mensal, cobrada na sua conta do Google Play. '
          'Cancele a qualquer momento pelo Google Play.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('o botão abre a compra e a seta volta', (tester) async {
      usarFrameDoDesign(tester);
      var assinou = false;
      var voltou = false;
      await tester.pumpWidget(tela(aoAssinar: () => assinou = true, aoVoltar: () => voltou = true));

      await tester.tap(find.text('Experimentar 1 mês grátis'));
      await tester.tap(find.bySemanticsLabel('Voltar'));
      expect(assinou, isTrue);
      expect(voltou, isTrue);
    });

    testWidgets('enquanto a compra está aberta, o botão espera', (tester) async {
      usarFrameDoDesign(tester);
      var assinou = false;
      await tester.pumpWidget(tela(comprando: true, aoAssinar: () => assinou = true));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      expect(assinou, isFalse);
    });

    testWidgets('compra recusada não derruba a tela', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(erro: 'Não foi possível concluir a compra'));

      expect(find.text('Não foi possível concluir a compra'), findsOneWidget);
      expect(find.text('Experimentar 1 mês grátis'), findsOneWidget);
    });
  });

  group('12b — assinatura ativa', () {
    Widget tela({
      bool emCarencia = false,
      bool cancelada = false,
      int relatorios = 4,
      VoidCallback? aoGerenciar,
      VoidCallback? aoVoltar,
    }) {
      return MaterialApp(
        theme: construirTema(),
        home: TelaAssinaturaAtiva(
          nome: 'Marina',
          assinanteDesde: '27/08',
          proximaCobranca: '27/09',
          relatoriosNoMes: relatorios,
          emCarencia: emCarencia,
          cancelada: cancelada,
          aoGerenciarNoPlay: aoGerenciar ?? () {},
          aoVoltar: aoVoltar ?? () {},
        ),
      );
    }

    testWidgets('o topo é o de `2a`, com o chip e a manchete da confirmação', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      // A marca do topo é o selo do produto, e não o Téo — ele aparece no card de benefício.
      expect(find.byType(SeloDoProduto), findsOneWidget);
      expect(find.text('ME DEVE PRO · ATIVA'), findsOneWidget);
      // A data entra **na manchete**, e não numa linha de detalhe embaixo do título.
      expect(find.text('Você é Pro, Marina — tudo liberado desde 27/08'), findsOneWidget);
      expect(find.text('Me Deve Pro'), findsNothing);
    });

    testWidgets('os três cards de benefício, com dado real e o ✓', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(relatorios: 4));

      final cards = tester.widgetList<CardDeBeneficio>(find.byType(CardDeBeneficio)).toList();
      expect(cards.map((c) => c.titulo), [
        'Téo, o assistente de voz',
        'Zero anúncios',
        'CSV e PDF ilimitados',
      ]);
      // `12b` não põe ✓ no card do Téo: ali o benefício é o próprio orbe.
      expect(cards.map((c) => c.confirmado), [false, true, true]);
      expect(cards.first.destaque, isTrue);
      expect(find.byIcon(Icones.confirmado.desenho), findsNWidgets(2));

      // O que separa `12b` de `2a` é o conteúdo: cada card fala da conta, não da oferta.
      expect(find.text('Banner e intersticial desligados nesta conta'), findsOneWidget);
      expect(find.text('4 relatórios gerados este mês'), findsOneWidget);
      expect(find.textContaining('Ativo na barra do Início'), findsOneWidget);
    });

    testWidgets('RN-145 — um relatório só não vira "1 relatórios"', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(relatorios: 1));
      expect(find.text('1 relatório gerado este mês'), findsOneWidget);

      await tester.pumpWidget(tela(relatorios: 0));
      expect(find.text('0 relatórios gerados este mês'), findsOneWidget);
    });

    testWidgets('a faixa de preço traz a próxima cobrança', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      final faixa = tester.widget<FaixaDePreco>(find.byType(FaixaDePreco));
      expect(faixa.oferta, 'PRÓXIMA COBRANÇA 27/09');
      expect(faixa.condicao, 'cancele quando quiser');
      expect(faixa.valor, r'R$ 7,99');
      expect(faixa.periodo, '/mês');
    });

    testWidgets('RN-142 — cancelada, a faixa diz até quando vale e que não renova', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(cancelada: true));

      final faixa = tester.widget<FaixaDePreco>(find.byType(FaixaDePreco));
      expect(faixa.oferta, 'PRO ATÉ 27/09');
      expect(faixa.condicao, 'não renova');
      // Continua Pro até lá: o chip e os benefícios não mudam.
      expect(find.text('ME DEVE PRO · ATIVA'), findsOneWidget);
    });

    testWidgets('RN-142 — cancelar e pausar acontecem no Play', (tester) async {
      usarFrameDoDesign(tester);
      var gerenciou = false;
      await tester.pumpWidget(tela(aoGerenciar: () => gerenciou = true));

      expect(
        find.text(
          'Pausar ou cancelar acontece no Play. Cancelou? '
          'O Pro segue até o fim do período já pago.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Gerenciar no Google Play'));
      expect(gerenciou, isTrue);
    });

    testWidgets('RN-143 — carência mostra a faixa âmbar e mantém os benefícios', (tester) async {
      usarFrameDoDesign(tester);
      var gerenciou = false;
      await tester.pumpWidget(tela(emCarencia: true, aoGerenciar: () => gerenciou = true));

      expect(find.byType(FaixaDeCarencia), findsOneWidget);
      // O chip continua "ATIVA": os benefícios seguem por até 7 dias, e quem avisa é a faixa.
      expect(find.text('ME DEVE PRO · ATIVA'), findsOneWidget);
      expect(find.text('EM CARÊNCIA'), findsNothing);
      expect(find.byType(CardDeBeneficio), findsNWidgets(3));
      // E não há "próxima cobrança" a prometer: a que havia falhou.
      final faixa = tester.widget<FaixaDePreco>(find.byType(FaixaDePreco));
      expect(faixa.oferta, 'TENTAREMOS COBRAR DE NOVO');

      // A faixa é o atalho para consertar o pagamento.
      await tester.tap(find.text('Não conseguimos cobrar — atualize o pagamento no Play'));
      expect(gerenciou, isTrue);
    });

    testWidgets('fora da carência não há faixa', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());
      expect(find.byType(FaixaDeCarencia), findsNothing);
    });

    testWidgets('a seta volta', (tester) async {
      usarFrameDoDesign(tester);
      var voltou = false;
      await tester.pumpWidget(tela(aoVoltar: () => voltou = true));

      await tester.tap(find.bySemanticsLabel('Voltar'));
      expect(voltou, isTrue);
    });
  });

  group('RN-151 — frequência do intersticial', () {
    late CofreEmMemoria cofre;
    late PoliticaDeIntersticial politica;

    setUp(() {
      cofre = CofreEmMemoria();
      politica = PoliticaDeIntersticial(cofre: cofre);
    });

    Future<List<bool>> registrar(int quantos, {bool pro = false}) async {
      final saida = <bool>[];
      for (var i = 0; i < quantos; i++) {
        saida.add(await politica.registrouPagamento(pro: pro));
      }
      return saida;
    }

    test('o primeiro pagamento do aparelho nunca vira anúncio', () async {
      expect(await politica.registrouPagamento(pro: false), isFalse);
    });

    test('aparece no 3º pagamento e só a cada 3', () async {
      expect(await registrar(9), [
        false, false, true, //
        false, false, true, //
        false, false, true,
      ]);
    });

    test('RN-152 — assinante não vê nada e volta a zero', () async {
      expect(await registrar(2), [false, false]);
      // Virou Pro no meio: o contador reinicia.
      expect(await politica.registrouPagamento(pro: true), isFalse);
      expect(await registrar(2), [false, false]);
      expect(await politica.registrouPagamento(pro: false), isTrue);
    });

    test('o contador sobrevive ao fechar do app', () async {
      await registrar(2);
      final outraExecucao = PoliticaDeIntersticial(cofre: cofre);
      expect(await outraExecucao.registrouPagamento(pro: false), isTrue);
    });

    test('valor corrompido no armazenamento vale zero', () async {
      await cofre.gravar('pagamentos_registrados', 'não é número');
      await cofre.gravar('pagamentos_desde_o_anuncio', 'nem isso');

      expect(await politica.registrouPagamento(pro: false), isFalse);
      expect(await cofre.ler('pagamentos_registrados'), '1');
    });

    test('a cada quantos pagamentos é ajustável', () async {
      politica = PoliticaDeIntersticial(cofre: cofre, aCada: 2);
      expect(await registrar(4), [false, true, false, true]);
    });
  });
}
