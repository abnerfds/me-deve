import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/inicio.dart';
import 'package:medeve/dados/datas.dart';
import 'package:medeve/design/componentes/erro.dart';
import 'package:medeve/design/componentes/extrato.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve/telas/resumo/tela_resumo.dart';

import '../apoio/fixtures.dart' as fixtures;
import 'package:medeve_api/api.dart' as api;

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

/// `45a` — o extrato do retrato, tipado como a tela o recebe.
api.Extrato get retratoDoExtrato => api.Extrato.fromJson(fixtures.extrato)!;

/// O mês [mes] (1 a 12) do retrato.
api.MesDoExtrato mesDoRetrato(int mes) => retratoDoExtrato.meses.firstWhere((m) => m.mes == mes);

/// O "hoje" do retrato t45.
final hojeDoExtrato = DateTime(2026, 10, 30);

Widget tela({
  EstadoDoInicio estado = EstadoDoInicio.comDados,
  api.Extrato? extrato,
  api.MesDoExtrato? mesEscolhido,
  bool mostrarAnuncio = true,
  bool semInternet = false,
  int falhasSeguidas = 0,
  List<String>? idas,
}) {
  return MaterialApp(
    theme: construirTema(),
    home: TelaResumo(
      estado: estado,
      hoje: hojeDoExtrato,
      extrato: extrato ?? (estado == EstadoDoInicio.comDados ? retratoDoExtrato : null),
      mesEscolhido: mesEscolhido,
      mostrarAnuncio: mostrarAnuncio,
      semInternet: semInternet,
      falhasSeguidas: falhasSeguidas,
      aoEscolherMes: (mes) => idas?.add('mês ${mes.rotulo}'),
      aoAbrirDevedor: (id) => idas?.add('devedor $id'),
      aoVerAtrasados: () => idas?.add('atrasados'),
      aoTrocarAba: (aba) => idas?.add('aba ${aba.name}'),
      aoAbrirTeo: () {},
      aoTentarDeNovo: () => idas?.add('tentar de novo'),
      aoFalarComSuporte: () => idas?.add('suporte'),
    ),
  );
}

void main() {
  group('45a — o Resumo numa tela só', () {
    testWidgets('o total, a linha vermelha e o mês corrente escolhido', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Ainda tenho a receber'), findsOneWidget);
      expect(find.text('R\$ 985.931,25 atrasados com 3 pessoas'), findsOneWidget);
      expect(find.text('Recebi em outubro'), findsOneWidget);
      expect(find.text('Emprestei em outubro'), findsOneWidget);
      expect(find.text('1 pagamento · 4 dívidas novas'), findsOneWidget);
      // O chip do mês corrente é o escolhido, e o leitor de tela ouve o mês por extenso.
      expect(
        tester.getSemantics(find.bySemanticsLabel('outubro de 2026')),
        isSemantics(isButton: true, isSelected: true),
      );
    });

    testWidgets('o extrato: fato do dia, e o mês anterior com cabeçalho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('28/10'), findsOneWidget);
      expect(find.text('Emprestei · vence 11/11'), findsOneWidget);
      await rolarAte(tester, find.text('Pagou parte'));
      await rolarAte(tester, find.text('Setembro'));
      expect(find.text('Recebi R\$ 2.490,00 · emprestei R\$ 1.200,00'), findsOneWidget);
      expect(find.text('Pagou tudo'), findsWidgets);
      // O mês escolhido não ganha cabeçalho: quem fala dele são os números de cima.
      expect(find.text('Outubro'), findsNothing);
    });

    testWidgets('RN-136 — tocar numa linha abre a dívida da pessoa', (tester) async {
      usarFrameDoDesign(tester);
      final idas = <String>[];
      await tester.pumpWidget(tela(idas: idas));

      await tester.tap(find.text('Ana Paula'));
      expect(idas, ['devedor dev-ana']);
    });

    testWidgets('RN-136 — a linha vermelha abre o Início nos atrasados', (tester) async {
      usarFrameDoDesign(tester);
      final idas = <String>[];
      await tester.pumpWidget(tela(idas: idas));

      await tester.tap(find.text('R\$ 985.931,25 atrasados com 3 pessoas'));
      expect(idas, ['atrasados']);
    });

    testWidgets('chip e barra escolhem o mês', (tester) async {
      usarFrameDoDesign(tester);
      final idas = <String>[];
      await tester.pumpWidget(tela(idas: idas));

      await tester.tap(find.bySemanticsLabel('setembro de 2026'));
      await tester.tap(find.bySemanticsLabel(r'Recebi em junho: R$ 16.400,00'));
      expect(idas, ['mês set', 'mês jun']);
    });

    testWidgets('sem ninguém atrasado a linha vermelha some; uma pessoa no singular', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final semAtraso = api.Extrato.fromJson({...fixtures.extrato, 'devedores_atrasados': 0})!;
      await tester.pumpWidget(tela(extrato: semAtraso));
      expect(find.textContaining('atrasados com'), findsNothing);

      final umSo = api.Extrato.fromJson({...fixtures.extrato, 'devedores_atrasados': 1})!;
      await tester.pumpWidget(tela(extrato: umSo));
      expect(find.text('R\$ 985.931,25 atrasados com 1 pessoa'), findsOneWidget);
    });

    testWidgets('o anúncio vem para quem não é Pro, acima da barra', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());
      final faixa = tester.getTopLeft(find.byType(BannerDeAnuncio)).dy;
      expect(faixa, lessThan(tester.getTopLeft(find.byType(BarraDeAbas)).dy));

      await tester.pumpWidget(tela(mostrarAnuncio: false));
      expect(find.byType(BannerDeAnuncio), findsNothing);
    });
  });

  group('45m — o mês escolhido sem nada', () {
    testWidgets('julho: zero em branco, "Nada aconteceu" e o extrato segue em junho', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(mesEscolhido: mesDoRetrato(7)));

      expect(find.text('Recebi em julho'), findsOneWidget);
      expect(find.text('Nenhuma movimentação'), findsOneWidget);
      expect(find.text('Nada aconteceu em julho'), findsOneWidget);
      await rolarAte(tester, find.text('Junho'));
      expect(find.text('Recebi R\$ 16.400,00 · nada emprestado'), findsOneWidget);
      // O que veio depois de julho não aparece abaixo dele.
      expect(find.text('Setembro'), findsNothing);
    });

    testWidgets('mês pedido que saiu do extrato volta para o mais novo', (tester) async {
      usarFrameDoDesign(tester);
      final antigo = api.MesDoExtrato.fromJson(fixtures.mesDoExtrato(2025, 1, []))!;
      await tester.pumpWidget(tela(mesEscolhido: antigo));
      expect(find.text('Recebi em outubro'), findsOneWidget);
    });
  });

  group('t45 — o ano só em mês de outro ano', () {
    Map<String, dynamic> mes(int ano, int numero, {bool vazio = false}) => fixtures.mesDoExtrato(
      ano,
      numero,
      vazio
          ? []
          : [
              fixtures.movimento(
                '$ano-${numero.toString().padLeft(2, '0')}-10',
                'dev-x',
                'X',
                5000,
                pagamento: true,
              ),
            ],
    );
    api.Extrato virada({bool dezembroVazio = false}) => api.Extrato.fromJson({
      ...fixtures.extrato,
      'meses': [mes(2026, 1), mes(2025, 12, vazio: dezembroVazio), mes(2025, 11)],
    })!;

    testWidgets('chips e eixo: "jan" e "dez 25"; cabeçalho "Dezembro de 2025"', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(extrato: virada()));

      // O chip e o rótulo do eixo.
      expect(find.text('jan'), findsNWidgets(2));
      expect(find.text('dez 25'), findsNWidgets(2));
      expect(find.text('Recebi em janeiro'), findsOneWidget);
      await rolarAte(tester, find.text('Dezembro de 2025'));
      expect(find.text('Novembro de 2025'), findsOneWidget);
    });

    testWidgets('o mês escolhido de outro ano diz o ano no título e no vazio', (tester) async {
      usarFrameDoDesign(tester);
      final extrato = virada(dezembroVazio: true);
      await tester.pumpWidget(tela(extrato: extrato, mesEscolhido: extrato.meses[1]));

      expect(find.text('Recebi em dezembro de 2025'), findsOneWidget);
      expect(find.text('Emprestei em dezembro de 2025'), findsOneWidget);
      expect(find.text('Nada aconteceu em dezembro de 2025'), findsOneWidget);
      expect(find.bySemanticsLabel(r'Recebi em dezembro de 2025: R$ 0,00'), findsOneWidget);
    });
  });

  group('os estados', () {
    testWidgets('45e — carregando mostra o esqueleto, sem anúncio', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(estado: EstadoDoInicio.carregando));
      expect(find.byType(EsqueletoDoResumo), findsOneWidget);
      expect(find.byType(BannerDeAnuncio), findsNothing);
    });

    testWidgets('45g — o erro tranquiliza e deixa tentar de novo', (tester) async {
      usarFrameDoDesign(tester);
      final idas = <String>[];
      await tester.pumpWidget(tela(estado: EstadoDoInicio.erro, idas: idas));

      expect(find.text('Não conseguimos carregar o resumo'), findsOneWidget);
      expect(find.text('Falar com o suporte'), findsNothing);
      await tester.tap(find.text('Tentar de novo'));
      expect(idas, ['tentar de novo']);
    });

    testWidgets('45g — a partir da 2ª falha entra "Falar com o suporte"', (tester) async {
      usarFrameDoDesign(tester);
      final idas = <String>[];
      await tester.pumpWidget(tela(estado: EstadoDoInicio.erro, falhasSeguidas: 2, idas: idas));
      await tester.tap(find.text('Falar com o suporte'));
      expect(idas, ['suporte']);
    });

    testWidgets('sem internet fica a tela de 1m', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(estado: EstadoDoInicio.erro, semInternet: true));
      expect(find.byType(TelaDeErro), findsOneWidget);
      expect(find.text('Você está sem internet'), findsOneWidget);
    });

    testWidgets('45k — conta nova: o total e a frase, sem chips nem anúncio', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(extrato: api.Extrato.fromJson(fixtures.extratoVazio)));

      expect(find.textContaining('Quando você registrar a primeira dívida'), findsOneWidget);
      expect(find.byType(ChipsDeMes), findsNothing);
      expect(find.byType(BannerDeAnuncio), findsNothing);
    });
  });

  group('o gráfico', () {
    double alturaDaBarra(WidgetTester tester, String mes) {
      final coluna = find.ancestor(of: find.text(mes).last, matching: find.byType(Column)).first;
      final barras = find.descendant(
        of: coluna,
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.decoration is BoxDecoration && w.constraints?.maxWidth == 38,
        ),
      );
      return barras.evaluate().isEmpty ? 0 : tester.getSize(barras.first).height;
    }

    testWidgets('mês zerado não tem barra; o menor valor tem 4; o maior, 96', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(alturaDaBarra(tester, 'jul'), 0);
      expect(alturaDaBarra(tester, 'mai'), 4);
      expect(alturaDaBarra(tester, 'jun'), 96);
    });

    testWidgets('a maior, quando escolhida, encolhe para o valor caber em cima', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(mesEscolhido: mesDoRetrato(6)));
      // 96 menos o valor (14) e o respiro (6).
      expect(alturaDaBarra(tester, 'jun'), 76);
    });

    testWidgets('quando a escolhida encolhe, todas encolhem junto: a ordem não muda', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      Map<String, dynamic> mes(int numero, int centavos) => fixtures.mesDoExtrato(2026, numero, [
        fixtures.movimento(
          '2026-${numero.toString().padLeft(2, '0')}-10',
          'x',
          'X',
          centavos,
          pagamento: true,
        ),
      ]);
      final extrato = api.Extrato.fromJson({
        ...fixtures.extrato,
        'meses': [mes(10, 90000), mes(9, 80000), mes(8, 100000)],
      })!;
      await tester.pumpWidget(tela(extrato: extrato));

      final outubro = alturaDaBarra(tester, 'out');
      expect(outubro, lessThan(alturaDaBarra(tester, 'ago')));
      expect(outubro, greaterThan(alturaDaBarra(tester, 'set')));
    });

    testWidgets('valor grande a 1,3× em 360dp encolhe, sem cortar nem estourar', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final extrato = api.Extrato.fromJson({
        ...fixtures.extrato,
        'meses': [
          fixtures.mesDoExtrato(2026, 10, [
            fixtures.movimento('2026-10-10', 'x', 'X', 1234567, pagamento: true),
            fixtures.movimento('2025-12-28', 'y', 'Y', 1000),
          ]),
        ],
      })!;
      await tester.pumpWidget(tela(extrato: extrato));

      expect(tester.takeException(), isNull);
      final valor = find.text(r'R$ 12.345,67');
      expect(tester.getRect(valor.first).right, lessThanOrEqualTo(360));
      // A data de outro ano fica numa linha só.
      await rolarAte(tester, find.text('28/12/25'));
      expect(tester.getSize(find.text('28/12/25')).height, lessThan(20));
    });

    testWidgets('a linha vermelha em duas linhas é tocável de cima a baixo', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });
      final idas = <String>[];
      final extrato = api.Extrato.fromJson({
        ...fixtures.extrato,
        'total_atrasado_formatado': r'R$ 1.985.931,25',
        'devedores_atrasados': 12,
      })!;
      await tester.pumpWidget(tela(extrato: extrato, idas: idas));

      final texto = find.text(r'R$ 1.985.931,25 atrasados com 12 pessoas');
      final caixa = tester.getRect(texto);
      expect(caixa.height, greaterThan(30));
      await tester.tapAt(caixa.topLeft + const Offset(10, 3));
      await tester.tapAt(caixa.bottomLeft + const Offset(10, -3));
      expect(idas, ['atrasados', 'atrasados']);
    });
  });

  group('os textos do extrato', () {
    test('a contagem do mês concorda no número', () {
      api.MesDoExtrato mes(int pagamentos, int dividas) => api.MesDoExtrato.fromJson({
        ...fixtures.mesDoExtrato(2026, 10, []),
        'pagamentos': pagamentos,
        'dividas_novas': dividas,
      })!;
      expect(contagemDoMes(mes(2, 1)), '2 pagamentos · 1 dívida nova');
      expect(contagemDoMes(mes(0, 3)), '3 dívidas novas');
      expect(contagemDoMes(mes(0, 0)), 'Nenhuma movimentação');
    });

    test('o cabeçalho diz o que não houve', () {
      expect(somaDoMes(mesDoRetrato(6)), 'Recebi R\$ 16.400,00 · nada emprestado');
      final soEmprestei = api.MesDoExtrato.fromJson(
        fixtures.mesDoExtrato(2026, 4, [fixtures.movimento('2026-04-02', 'x', 'X', 1000)]),
      )!;
      expect(somaDoMes(soEmprestei), 'Nada recebido · emprestei R\$ 10,00');
    });

    test('data absoluta em dd/mm, com o ano só quando é outro', () {
      expect(dataCurta(DateTime(2026, 9, 2), hojeDoExtrato), '02/09');
      expect(dataCurta(DateTime(2025, 12, 3), hojeDoExtrato), '03/12/25');
    });

    test('o tipo da linha é fato: sem data de vencimento, só "Emprestei"', () {
      final semData = api.MovimentoDoExtrato.fromJson(
        fixtures.movimento('2026-08-20', 'dev-juliana', 'Juliana Reis', 15779),
      )!;
      expect(tipoDoMovimento(semData, hojeDoExtrato), 'Emprestei');
    });
  });
}
