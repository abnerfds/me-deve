import 'dart:math' as math;
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/inicio.dart';
import 'package:medeve/design/componentes/marcas.dart';
import 'package:medeve/design/componentes/resumo.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve/telas/resumo/tela_resumo.dart';

import '../apoio/fontes.dart';
import 'package:medeve_api/api.dart' as api;
import '../flutter_test_config.dart';

/// O Resumo é mais alto que a tela. Rola até o alvo aparecer — o `ListView` só constrói o que
/// está visível, então sem isto o teste mediria a dobra, não o conteúdo.
Future<void> rolarAte(WidgetTester tester, Finder alvo) async {
  await tester.scrollUntilVisible(alvo, 200, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
}

void usarFrameDoDesign(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

api.MesDoGrafico mes(String rotulo, int centavos, String formatado) => api.MesDoGrafico(
  ano: 2026,
  mes: 1,
  rotulo: rotulo,
  recebidoCentavos: centavos,
  recebidoFormatado: formatado,
);

/// `1k` — o Resumo do retrato canônico, com os números do design.
api.Resumo get retrato => api.Resumo(
  recebidoNoMesCentavos: 32000,
  recebidoNoMesFormatado: r'R$ 320',
  mesCorrente: 'ago',
  melhorMes: true,
  devedoresAtivos: 4,
  devedoresAtrasados: 1,
  totalEmprestadoCentavos: 200000,
  totalEmprestadoFormatado: r'R$ 2.000',
  totalRecebidoCentavos: 76000,
  totalRecebidoFormatado: r'R$ 760',
  totalAbertoCentavos: 124000,
  totalAbertoFormatado: r'R$ 1.240',
  percentualRecebido: 38,
  grafico: [
    mes('mar', 0, r'R$ 0'),
    mes('abr', 0, r'R$ 0'),
    mes('mai', 0, r'R$ 0'),
    mes('jun', 14000, r'R$ 140'),
    mes('jul', 30000, r'R$ 300'),
    mes('ago', 32000, r'R$ 320'),
  ],
  atrasados: [
    api.DevedorAtrasado(
      id: '1',
      nome: 'Carlos Silva',
      inicial: 'C',
      saldoCentavos: 45000,
      saldoFormatado: r'R$ 450',
      diasDeAtraso: 12,
    ),
  ],
  totalAtrasadoCentavos: 45000,
  percentualAtrasadoDoAberto: 36,
);

Widget tela({
  EstadoDoInicio estado = EstadoDoInicio.comDados,
  api.Resumo? resumo,
  bool mostrarAnuncio = true,
  bool semInternet = false,
  int falhasSeguidas = 0,
  ValueChanged<api.DevedorAtrasado>? aoCobrar,
  ValueChanged<Aba>? aoTrocarAba,
  VoidCallback? aoTentarDeNovo,
  List<String>? idas,
}) {
  return MaterialApp(
    theme: construirTema(),
    home: TelaResumo(
      // Um callback por destino: o teste precisa distinguir **qual** bloco chamou qual, senão
      // trocar a fiação entre eles passaria despercebido.
      aoVerEmAberto: () => idas?.add('em aberto'),
      aoVerDevedoresAtivos: () => idas?.add('devedores ativos'),
      aoVerAtrasados: () => idas?.add('atrasados'),
      estado: estado,
      resumo: resumo ?? (estado == EstadoDoInicio.comDados ? retrato : null),
      mostrarAnuncio: mostrarAnuncio,
      semInternet: semInternet,
      falhasSeguidas: falhasSeguidas,
      aoCobrar: aoCobrar ?? (_) {},
      aoTrocarAba: aoTrocarAba ?? (_) {},
      aoAbrirTeo: () {},
      aoTentarDeNovo: aoTentarDeNovo ?? () {},
    ),
  );
}

void main() {
  group('1k — Resumo', () {
    testWidgets('os dois cartões do topo trazem os números do desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      // "Resumo" aparece duas vezes: o título da tela e o rótulo da aba ativa.
      expect(find.text('Resumo'), findsNWidgets(2));
      expect(find.text('Recebi em agosto'), findsOneWidget);
      // Uma vez, e não "pelo menos uma": no gráfico o mesmo valor aparece sem o "R$" ("320").
      expect(find.text(r'R$ 320'), findsOneWidget);
      // O `▲` é forma desenhada, não texto: a Figtree não tem o glifo, e ele vive dentro do
      // parágrafo do rodapé.
      expect(find.textContaining('melhor mês', findRichText: true), findsOneWidget);
      expect(find.byType(MarcaDeAlta), findsOneWidget);
      expect(find.text('Devedores ativos'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.textContaining('1 atrasado', findRichText: true), findsOneWidget);
    });

    testWidgets('a rosca mostra 38% e as três linhas', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());
      await rolarAte(tester, find.text('38%'));

      expect(find.text('38%'), findsOneWidget);
      expect(find.text('recebido'), findsOneWidget);
      expect(find.text('Emprestei'), findsOneWidget);
      expect(find.text(r'R$ 2.000'), findsOneWidget);
      expect(find.text('Recebi'), findsOneWidget);
      expect(find.text(r'R$ 760'), findsOneWidget);
      expect(find.text('Em aberto'), findsOneWidget);
      // Um ponto cheio para "Recebi" e um vazado para "Em aberto" (`1k`).
      expect(find.byType(PontoDaLegenda), findsNWidgets(2));
      expect(find.text(r'R$ 1.240'), findsOneWidget);
    });

    testWidgets('a rosca é anunciada ao leitor de tela', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());
      await rolarAte(tester, find.text('38%'));

      expect(find.bySemanticsLabel('38 por cento do emprestado já recebido'), findsOneWidget);
    });

    testWidgets('o gráfico tem seis meses, com o corrente destacado', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());
      await rolarAte(tester, find.text('Recebi por mês'));

      expect(find.text('Recebi por mês'), findsOneWidget);
      for (final rotulo in ['mar', 'abr', 'mai', 'jun', 'jul', 'ago']) {
        expect(find.text(rotulo), findsOneWidget, reason: rotulo);
      }
      // `26a` — o valor fica sobre **todas** as barras, sem o "R$": ali o cifrão seis vezes
      // seria ruído, e o leitor de tela recebe o valor cheio pelo rótulo do nó.
      expect(find.bySemanticsLabel(r'ago: R$ 320'), findsOneWidget);
      expect(find.bySemanticsLabel(r'mai: R$ 0'), findsOneWidget);
      expect(find.text('320'), findsOneWidget);
      // Três meses zerados na amostra, e os três escrevem o zero: a barra mínima de RN-134
      // sozinha não diz se o mês foi fraco ou vazio.
      expect(find.text('0'), findsNWidgets(3));
    });

    testWidgets('quem está atrasado aparece com o atalho de cobrança', (tester) async {
      usarFrameDoDesign(tester);
      api.DevedorAtrasado? cobrado;
      await tester.pumpWidget(tela(aoCobrar: (d) => cobrado = d));
      await rolarAte(tester, find.text('Quem está atrasado'));

      expect(find.text('Quem está atrasado'), findsOneWidget);
      // `26a` — o cabeçalho conta gente, não dinheiro: o total já está no bloco de cima.
      expect(find.text('1 pessoa'), findsOneWidget);
      expect(find.text('Carlos Silva'), findsOneWidget);
      // E o valor virou a linha do meio, sozinho e em negrito.
      expect(find.text(r'R$ 450'), findsOneWidget);
      expect(find.text('12 dias de atraso'), findsOneWidget);

      await tester.tap(find.text('Cobrar'));
      expect(cobrado?.nome, 'Carlos Silva');
    });

    testWidgets('o bloco tocável diz o conteúdo antes da ação', (tester) async {
      // Sem isto o TalkBack anunciava "Ver quem me deve, botão" e o número só aparecia na
      // parada seguinte, que não faz nada. A correção anterior nasceu sem gate: apagá-la
      // deixava a suíte inteira verde.
      usarFrameDoDesign(tester);
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(tela());

      expect(
        find.bySemanticsLabel('Devedores ativos: 4, 1 atrasado. Ver quem me deve'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(r'Em aberto: R$ 1.240. Ver quem me deve'), findsOneWidget);
      // E o conteúdo não é anunciado duas vezes, uma delas sem ação.
      expect(find.bySemanticsLabel('Devedores ativos: 4, 1 atrasado'), findsNothing);

      semantica.dispose();
    });

    testWidgets('o rodapé do cartão não é cortado no meio da palavra', (tester) async {
      // Com as fontes de verdade: a fonte do teste desenha cada glifo como um quadrado de um
      // `em`, e "melhor mês" pediria 169dp onde a Figtree pede 99 — o teste reprovaria a tela
      // certa e passaria a medir a fonte falsa.
      await carregarFontes();
      // 360dp com a fonte do sistema em 1,3× — a largura mais comum do Android com a fonte
      // "Grande". O rodapé já morou dentro de um `WidgetSpan`, que é medido com a largura
      // dividida pela escala enquanto o texto lá dentro escala junto: "12 atrasados" virava
      // "12", dois números nus, e sem `ellipsis` nada dizia que faltava palavra.
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MediaQuery(
          // Sem desligar o movimento, o orbe do Téo respira para sempre e `pumpAndSettle` não
          // volta — este `MediaQuery` substitui o da suíte, que já o desligava.
          data: const MediaQueryData(textScaler: TextScaler.linear(1.3), disableAnimations: true),
          child: tela(),
        ),
      );
      await tester.pumpAndSettle();

      for (final trecho in ['melhor mês', '1 atrasado']) {
        // O parágrafo já montado na árvore, e não um `TextPainter` novo: com `WidgetSpan` a
        // medida de fora não sabe o tamanho do que está dentro dele.
        final paragrafo = tester.renderObject<RenderParagraph>(
          find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains(trecho)),
        );
        expect(paragrafo.didExceedMaxLines, isFalse, reason: '"$trecho" foi cortado');
      }
    });

    testWidgets('RN-136 — só os três blocos com destino abrem a lista', (tester) async {
      // E cada um chama o **seu** destino: contar toques deixaria passar a fiação trocada.
      usarFrameDoDesign(tester);
      final idas = <String>[];
      await tester.pumpWidget(tela(idas: idas));

      await rolarAte(tester, find.text('Em aberto'));
      await tester.tap(find.text('Em aberto'));
      await tester.pumpAndSettle();
      expect(idas, ['em aberto']);

      await rolarAte(tester, find.text('Devedores ativos'));
      await tester.tap(find.text('Devedores ativos'));
      await tester.pumpAndSettle();
      expect(idas, ['em aberto', 'devedores ativos']);

      await rolarAte(tester, find.text('Carlos Silva'));
      await tester.tap(find.text('Carlos Silva'));
      await tester.pumpAndSettle();
      expect(idas, ['em aberto', 'devedores ativos', 'atrasados']);
    });

    testWidgets('RN-136 — o que não tem lista não vira botão', (tester) async {
      // "Emprestei", "Recebi", "Recebi em {mês}" e as barras ficam parados até as telas que
      // eles pediriam existirem. O teste anterior tocava em "Emprestei" e afirmava que
      // navegava — carimbava a violação em vez de pegá-la.
      //
      // A conferência é sobre a **semântica**, e não sobre o toque: um bloco novo ligado a um
      // callback novo passaria pelo contador de idas, mas não passa por aqui.
      usarFrameDoDesign(tester);
      final idas = <String>[];
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(tela(idas: idas));

      for (final parado in ['Emprestei', 'Recebi', 'Recebi em agosto', 'jul']) {
        await rolarAte(tester, find.text(parado));
        await tester.tap(find.text(parado));
        await tester.pumpAndSettle();
        expect(idas, isEmpty, reason: '"$parado" não devia levar a lugar nenhum');

        // E nenhum deles se anuncia como botão para quem usa leitor de tela.
        expect(
          find.ancestor(of: find.text(parado), matching: find.byType(Semantics)).evaluate().any((
            e,
          ) {
            final w = e.widget as Semantics;
            return w.properties.button ?? false;
          }),
          isFalse,
          reason: '"$parado" está anunciado como botão',
        );
      }

      semantica.dispose();
    });

    testWidgets('a aba Resumo fica ativa e o banner aparece', (tester) async {
      usarFrameDoDesign(tester);
      Aba? escolhida;
      await tester.pumpWidget(tela(aoTrocarAba: (a) => escolhida = a));

      expect(find.byType(BannerDeAnuncio), findsOneWidget);
      await tester.tap(find.text('Início'));
      expect(escolhida, Aba.inicio);
    });

    testWidgets('assinante Pro não vê a faixa de anúncio', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(mostrarAnuncio: false));
      expect(find.byType(BannerDeAnuncio), findsNothing);
    });
  });

  group('1k — variações', () {
    testWidgets('mês que não é o melhor não ganha o selo', (tester) async {
      usarFrameDoDesign(tester);
      final caindo = api.Resumo(
        recebidoNoMesCentavos: 1000,
        recebidoNoMesFormatado: r'R$ 10',
        mesCorrente: 'ago',
        melhorMes: false,
        devedoresAtivos: 2,
        devedoresAtrasados: 0,
        totalEmprestadoCentavos: 50000,
        totalEmprestadoFormatado: r'R$ 500',
        totalRecebidoCentavos: 1000,
        totalRecebidoFormatado: r'R$ 10',
        totalAbertoCentavos: 49000,
        totalAbertoFormatado: r'R$ 490',
        percentualRecebido: 2,
        grafico: [mes('ago', 1000, r'R$ 10')],
        atrasados: const [],
        totalAtrasadoCentavos: 0,
        percentualAtrasadoDoAberto: 0,
      );

      await tester.pumpWidget(tela(resumo: caindo));

      expect(find.textContaining('melhor mês', findRichText: true), findsNothing);
      expect(find.byType(MarcaDeAlta), findsNothing);
      // Sem ninguém atrasado, o cartão de atrasados some inteiro.
      expect(find.text('Quem está atrasado'), findsNothing);
      expect(find.text('1 atrasado'), findsNothing);
    });

    testWidgets('vários atrasados usam o plural e o total em centavos', (tester) async {
      usarFrameDoDesign(tester);
      final varios = api.Resumo(
        recebidoNoMesCentavos: 0,
        recebidoNoMesFormatado: r'R$ 0',
        mesCorrente: 'jan',
        melhorMes: false,
        devedoresAtivos: 3,
        devedoresAtrasados: 2,
        // As contas fecham: R$ 1.450 + R$ 55 = R$ 1.505 de atraso, metade dos R$ 3.010 em
        // aberto. Um total que não bate com a lista deixa a tela ser conferida contra uma
        // aritmética que o servidor nunca produziria.
        totalEmprestadoCentavos: 301000,
        totalEmprestadoFormatado: r'R$ 3.010',
        totalRecebidoCentavos: 0,
        totalRecebidoFormatado: r'R$ 0',
        totalAbertoCentavos: 301000,
        totalAbertoFormatado: r'R$ 3.010',
        percentualRecebido: 0,
        grafico: [mes('jan', 0, r'R$ 0')],
        atrasados: [
          api.DevedorAtrasado(
            id: '1',
            nome: 'Carlos',
            inicial: 'C',
            saldoCentavos: 145000,
            saldoFormatado: r'R$ 1.450',
            diasDeAtraso: 12,
          ),
          api.DevedorAtrasado(
            id: '2',
            nome: 'Ana',
            inicial: 'A',
            saldoCentavos: 5500,
            saldoFormatado: r'R$ 55',
            diasDeAtraso: 1,
          ),
        ],
        totalAtrasadoCentavos: 150500,
        percentualAtrasadoDoAberto: 50,
      );

      await tester.pumpWidget(tela(resumo: varios));
      await rolarAte(tester, find.text('Quem está atrasado'));

      expect(find.textContaining('2 atrasados', findRichText: true), findsOneWidget);
      expect(find.text('Recebi em janeiro'), findsOneWidget);
      expect(find.text('2 pessoas'), findsOneWidget);
      // Um dia de atraso fica no singular.
      expect(find.text('1 dia de atraso'), findsOneWidget);
    });

    testWidgets('sem nada emprestado, mostra o estado vazio', (tester) async {
      usarFrameDoDesign(tester);
      final vazio = api.Resumo(
        recebidoNoMesCentavos: 0,
        recebidoNoMesFormatado: r'R$ 0',
        mesCorrente: 'ago',
        melhorMes: false,
        devedoresAtivos: 0,
        devedoresAtrasados: 0,
        totalEmprestadoCentavos: 0,
        totalEmprestadoFormatado: r'R$ 0',
        totalRecebidoCentavos: 0,
        totalRecebidoFormatado: r'R$ 0',
        totalAbertoCentavos: 0,
        totalAbertoFormatado: r'R$ 0',
        percentualRecebido: 0,
        grafico: const [],
        atrasados: const [],
        totalAtrasadoCentavos: 0,
        percentualAtrasadoDoAberto: 0,
      );

      await tester.pumpWidget(tela(resumo: vazio));

      expect(find.text('Ainda não há números'), findsOneWidget);
      expect(find.text('Recebi por mês'), findsNothing);
      // Sem dados não há o que monetizar.
      expect(find.byType(BannerDeAnuncio), findsNothing);
    });

    testWidgets('RN-163 — carregando mostra skeletons, nunca tela cheia de spinner', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(estado: EstadoDoInicio.carregando));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(EsqueletoDeCard), findsWidgets);
      // A segunda metade do nome: nenhuma tela cheia de spinner (`11a`).
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Resumo'), findsNWidgets(2));
    });

    testWidgets('erro reaproveita 1m, com as abas por baixo', (tester) async {
      usarFrameDoDesign(tester);
      var tentou = false;
      await tester.pumpWidget(
        tela(estado: EstadoDoInicio.erro, aoTentarDeNovo: () => tentou = true),
      );

      expect(find.text('Ops, algo deu errado'), findsOneWidget);
      await tester.tap(find.text('Tentar de novo'));
      expect(tentou, isTrue);
    });

    testWidgets('sem internet tem o texto próprio', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        tela(estado: EstadoDoInicio.erro, semInternet: true, falhasSeguidas: 2),
      );

      expect(find.text('Você está sem internet'), findsOneWidget);
      expect(find.text('Falar com o suporte'), findsOneWidget);
    });
  });

  group('rosca', () {
    testWidgets('repinta quando o percentual muda', (tester) async {
      usarFrameDoDesign(tester);
      // A rosca só é repintada porque o arco caminha até o valor novo. Com o movimento desligado
      // ela salta direto, e o repintar — que é o que este teste afirma — nunca acontece.
      comMovimento(tester);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: RoscaDoResumo(percentual: 10))),
      );
      expect(find.text('10%'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: RoscaDoResumo(percentual: 55))),
      );
      await tester.pump();
      expect(find.text('55%'), findsOneWidget);
    });

    testWidgets('repinta quando só a pele muda', (tester) async {
      usarFrameDoDesign(tester);
      for (final tema in [construirTema(), construirTemaEscuro()]) {
        // O mesmo número nas duas peles: se a rosca só olhasse o percentual, ela ficaria com as
        // cores do tema anterior ao trocar para o escuro.
        await tester.pumpWidget(
          MaterialApp(
            theme: tema,
            home: const Scaffold(body: RoscaDoResumo(percentual: 38)),
          ),
        );
        await tester.pump();
        expect(find.text('38%'), findsOneWidget);
      }
    });

    testWidgets('0% não desenha arco, 100% desenha inteiro', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: const Scaffold(
            body: Column(
              children: [
                RoscaDoResumo(percentual: 0),
                RoscaDoResumo(percentual: 100),
                // Valor fora da faixa não estoura o desenho.
                RoscaDoResumo(percentual: 140),
              ],
            ),
          ),
        ),
      );

      expect(find.text('0%'), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('140%'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // O que o pintor decide, medido em radianos: sem arco no zero, volta inteira nos 100, e
      // nada além disso por mais alto que venha o número.
      expect(varreduraDoArco(0), 0);
      expect(varreduraDoArco(-5), 0);
      expect(varreduraDoArco(50), closeTo(math.pi, 0.0001));
      expect(varreduraDoArco(100), closeTo(2 * math.pi, 0.0001));
      expect(varreduraDoArco(140), closeTo(2 * math.pi, 0.0001));
    });
  });
}
