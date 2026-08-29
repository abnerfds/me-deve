import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/anuncios.dart';
import 'package:medeve/dados/sessao.dart';
import 'package:medeve/design/componentes/pro.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/pro/tela_assinatura_ativa.dart';
import 'package:medeve/telas/pro/tela_intersticial.dart';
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
      String? erro,
    }) {
      return MaterialApp(
        theme: construirTema(),
        home: TelaPlanoPro(
          aoAssinar: aoAssinar ?? () {},
          aoVoltar: aoVoltar ?? () {},
          preco: preco,
          comprando: comprando,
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
    Widget tela({bool emCarencia = false, VoidCallback? aoGerenciar, VoidCallback? aoVoltar}) {
      return MaterialApp(
        theme: construirTema(),
        home: TelaAssinaturaAtiva(
          nome: 'Marina',
          assinanteDesde: '27/08',
          proximaCobranca: '27/09',
          emCarencia: emCarencia,
          aoGerenciarNoPlay: aoGerenciar ?? () {},
          aoVoltar: aoVoltar ?? () {},
        ),
      );
    }

    testWidgets('mostra a assinatura ativa com datas e valor', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Me Deve Pro'), findsOneWidget);
      expect(find.text('ATIVA'), findsOneWidget);
      expect(find.text('Você é Pro, Marina'), findsOneWidget);
      expect(
        find.text(r'Assinante desde 27/08 · próxima cobrança 27/09 · R$ 7,99'),
        findsOneWidget,
      );
    });

    testWidgets('lista os três benefícios já inclusos', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.byType(LinhaDeBeneficioAtivo), findsNWidgets(3));
      expect(find.bySemanticsLabel('Zero anúncios, incluído'), findsOneWidget);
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
      expect(find.text('EM CARÊNCIA'), findsOneWidget);
      expect(find.text('Você é Pro, Marina'), findsOneWidget);
      expect(find.byType(LinhaDeBeneficioAtivo), findsNWidgets(3));
      expect(
        find.text(r'Assinante desde 27/08 · tentaremos cobrar de novo · R$ 7,99'),
        findsOneWidget,
      );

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

  group('1j — intersticial', () {
    testWidgets('o ✕ está lá desde o primeiro segundo', (tester) async {
      usarFrameDoDesign(tester);
      var fechou = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: TelaIntersticial(aoFechar: () => fechou = true),
        ),
      );

      expect(find.text('Anúncio · fecha em 5s'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Fechar anúncio'));
      expect(fechou, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('o contador anda e o anúncio se fecha sozinho', (tester) async {
      usarFrameDoDesign(tester);
      var fechou = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: TelaIntersticial(segundos: 3, aoFechar: () => fechou++),
        ),
      );

      expect(find.text('Anúncio · fecha em 3s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Anúncio · fecha em 2s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Anúncio · fecha em 1s'), findsOneWidget);
      expect(fechou, 0);

      await tester.pump(const Duration(seconds: 1));
      expect(fechou, 1);

      // Fechado uma vez só: o relógio para junto.
      await tester.pump(const Duration(seconds: 3));
      expect(fechou, 1);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('o criativo da rede toma o lugar do exemplo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: TelaIntersticial(aoFechar: () {}, criativo: const Text('criativo da rede')),
        ),
      );

      expect(find.text('criativo da rede'), findsOneWidget);
      expect(find.text('anúncio'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('o fundo é escuro, como manda o desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: TelaIntersticial(aoFechar: () {}),
        ),
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, Cores.texto);
      await tester.pumpWidget(const SizedBox.shrink());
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
