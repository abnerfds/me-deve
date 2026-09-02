import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/dinheiro.dart';
import 'package:medeve/design/componentes/detalhe.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/dividas/tela_detalhe.dart';
import 'package:medeve_api/api.dart';

final hoje = DateTime(2026, 8, 27);

void usarFrameDoDesign(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

/// Um pagamento como a API o devolve: os centavos mandam, e o texto sai deles.
///
/// Escrever o valor formatado à mão deixava a fixture contar uma história que o servidor nunca
/// contaria — R$ 150 de "pago" ao lado de zero centavo pagos —, e o teste passava porque só
/// olhava o texto.
PagamentoLido pagamento({
  required String id,
  required int centavos,
  required DateTime pagoEm,
  required int saldoAposCentavos,
  bool desfeito = false,
  String origem = 'manual',
}) {
  return PagamentoLido(
    id: id,
    valorCentavos: centavos,
    valorFormatado: formatarDinheiro(centavos),
    pagoEm: pagoEm,
    saldoAposCentavos: saldoAposCentavos,
    saldoAposFormatado: formatarDinheiro(saldoAposCentavos),
    desfeito: desfeito,
    origem: origem,
  );
}

/// Uma dívida como a API a devolve: saldo, texto e percentual saem do valor e do que foi pago.
///
/// O percentual é o mesmo arredondamento do servidor (RN-052), e o saldo é o que sobra — assim a
/// fixture não consegue afirmar "25% pagos" numa dívida sem pagamento nenhum.
DividaLida divida({
  required String id,
  required String descricao,
  required int centavos,
  int pagoCentavos = 0,
  required DateTime emprestadoEm,
  DateTime? venceEm,
  DateTime? quitadaEm,
  String status = 'em_dia',
  int diasDeAtraso = 0,
  List<PagamentoLido> pagamentos = const [],
}) {
  final saldo = centavos - pagoCentavos;
  return DividaLida(
    id: id,
    valorCentavos: centavos,
    valorFormatado: formatarDinheiro(centavos),
    saldoCentavos: saldo,
    saldoFormatado: formatarDinheiro(saldo),
    totalPagoCentavos: pagoCentavos,
    totalPagoFormatado: formatarDinheiro(pagoCentavos),
    percentualPago: centavos == 0 ? 0 : (pagoCentavos * 100 / centavos).round(),
    descricao: descricao,
    emprestadoEm: emprestadoEm,
    venceEm: venceEm,
    quitadaEm: quitadaEm,
    status: status,
    diasDeAtraso: diasDeAtraso,
    pagamentos: pagamentos,
  );
}

/// `1h` — o Carlos do retrato canônico, com uma dívida só.
DetalheDoDevedor get carlosComUmaDivida => DetalheDoDevedor(
  id: '1',
  nome: 'Carlos Silva',
  inicial: 'C',
  status: 'atrasada',
  diasDeAtraso: 12,
  totalAbertoCentavos: 45000,
  totalAbertoFormatado: r'R$ 450,00',
  totalPagoCentavos: 15000,
  totalPagoFormatado: r'R$ 150,00',
  totalEmprestadoCentavos: 60000,
  totalEmprestadoFormatado: r'R$ 600,00',
  percentualPago: 25,
  dividas: [
    divida(
      id: 'd1',
      descricao: 'emprestei pro conserto do carro.',
      centavos: 60000,
      pagoCentavos: 15000,
      emprestadoEm: DateTime(2026, 6, 2),
      venceEm: DateTime(2026, 8, 15),
      status: 'atrasada',
      diasDeAtraso: 12,
      pagamentos: [
        pagamento(
          id: 'p1',
          centavos: 10000,
          pagoEm: DateTime(2026, 7, 10),
          saldoAposCentavos: 45000,
        ),
        pagamento(
          id: 'p2',
          centavos: 5000,
          pagoEm: DateTime(2026, 6, 20),
          saldoAposCentavos: 55000,
        ),
      ],
    ),
  ],
  mensagemDeCobranca:
      'Oi Carlos! Passando pra lembrar dos R\$ 450 que ficaram do '
      'dia 02/06. Consegue acertar essa semana?',
);

/// `7b` — o Carlos depois de pedir mais R$ 30 do lanche.
DetalheDoDevedor get carlosComDuasDividas => DetalheDoDevedor(
  id: '1',
  nome: 'Carlos Silva',
  inicial: 'C',
  status: 'atrasada',
  diasDeAtraso: 12,
  totalAbertoCentavos: 48000,
  totalAbertoFormatado: r'R$ 480,00',
  totalPagoCentavos: 15000,
  totalPagoFormatado: r'R$ 150,00',
  totalEmprestadoCentavos: 63000,
  totalEmprestadoFormatado: r'R$ 630,00',
  percentualPago: 24,
  dividas: [
    divida(
      id: 'd1',
      descricao: 'Conserto do carro',
      centavos: 60000,
      pagoCentavos: 15000,
      emprestadoEm: DateTime(2026, 6, 2),
      venceEm: DateTime(2026, 8, 15),
      status: 'atrasada',
      diasDeAtraso: 12,
    ),
    divida(id: 'd2', descricao: 'Lanche', centavos: 3000, emprestadoEm: hoje),
  ],
  mensagemDeCobranca:
      'Oi Carlos! Passando pra lembrar dos R\$ 480 '
      '(conserto do carro + lanche) que ficaram do dia 02/06. '
      'Consegue acertar essa semana?',
);

Widget tela(
  DetalheDoDevedor devedor, {
  VoidCallback? aoVoltar,
  VoidCallback? aoAbrirMenu,
  VoidCallback? aoRegistrarPagamento,
  VoidCallback? aoCobrarNoWhatsApp,
  VoidCallback? aoQuitar,
}) {
  return MaterialApp(
    theme: construirTema(),
    home: TelaDetalhe(
      devedor: devedor,
      hoje: hoje,
      aoVoltar: aoVoltar ?? () {},
      aoAbrirMenu: aoAbrirMenu ?? () {},
      aoRegistrarPagamento: aoRegistrarPagamento ?? () {},
      aoCobrarNoWhatsApp: aoCobrarNoWhatsApp ?? () {},
      aoQuitar: aoQuitar ?? () {},
    ),
  );
}

void main() {
  group('1h — detalhe com uma dívida', () {
    testWidgets('cabeçalho traz nome, inicial e o resumo do atraso', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text('C'), findsOneWidget);
      expect(find.text('Atrasado · era pra 15/08'), findsOneWidget);
      expect(find.bySemanticsLabel('Mais opções'), findsOneWidget);
    });

    testWidgets('o cartão de saldo bate com o desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      expect(find.text('Falta receber'), findsOneWidget);
      expect(find.textContaining(r'R$ 450', findRichText: true), findsWidgets);
      expect(find.text('12 dias de atraso'), findsOneWidget);
      expect(find.text(r'pagou R$ 150 (25%)'), findsOneWidget);
      expect(find.text(r'de R$ 600'), findsOneWidget);
    });

    testWidgets('a régua traz empréstimo, combinado e último pagamento', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      expect(find.text('EMPRESTADO'), findsOneWidget);
      expect(find.text('COMBINADO'), findsOneWidget);
      expect(find.text('ÚLTIMO PGTO.'), findsOneWidget);
      expect(find.text('02/06'), findsOneWidget);
      expect(find.text('15/08'), findsOneWidget);
      expect(find.text('10/07'), findsOneWidget);

      // A data combinada fica vermelha quando já passou.
      expect(tester.widget<Text>(find.text('15/08')).style?.color, paletaClara.erro);
    });

    testWidgets('o histórico mostra os pagamentos do mais recente ao mais antigo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      expect(find.text('Pagamentos'), findsOneWidget);
      expect(find.text(r'+ R$ 100,00'), findsOneWidget);
      expect(find.text(r'+ R$ 50,00'), findsOneWidget);

      // A ordem é a promessa do teste, então é ela que se verifica: o de 10/07 fica **acima** do
      // de 20/06. Só achar os dois na tela passaria com a lista invertida.
      expect(
        tester.getTopLeft(find.text(r'+ R$ 100,00')).dy,
        lessThan(tester.getTopLeft(find.text(r'+ R$ 50,00')).dy),
      );
    });

    testWidgets('a observação aparece no pé do histórico', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      expect(find.text('Obs.: emprestei pro conserto do carro.'), findsOneWidget);
    });

    testWidgets('as três ações ficam na zona do polegar', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      expect(find.text('Registrar pagamento'), findsOneWidget);
      expect(find.text('Cobrar pelo WhatsApp'), findsOneWidget);
      expect(find.text('Marcar como quitado'), findsOneWidget);
    });

    testWidgets('cada ação chama quem deve', (tester) async {
      usarFrameDoDesign(tester);
      var pagou = false;
      var cobrou = false;
      var quitou = false;
      var voltou = false;
      var abriuMenu = false;

      await tester.pumpWidget(
        tela(
          carlosComUmaDivida,
          aoRegistrarPagamento: () => pagou = true,
          aoCobrarNoWhatsApp: () => cobrou = true,
          aoQuitar: () => quitou = true,
          aoVoltar: () => voltou = true,
          aoAbrirMenu: () => abriuMenu = true,
        ),
      );

      await tester.tap(find.text('Registrar pagamento'));
      await tester.tap(find.text('Cobrar pelo WhatsApp'));
      await tester.tap(find.text('Marcar como quitado'));
      await tester.tap(find.bySemanticsLabel('Voltar'));
      await tester.tap(find.bySemanticsLabel('Mais opções'));

      expect([pagou, cobrou, quitou, voltou, abriuMenu], everyElement(isTrue));
    });

    testWidgets('sem pagamento nenhum, o histórico avisa', (tester) async {
      usarFrameDoDesign(tester);
      final semPagamento = DetalheDoDevedor(
        id: '2',
        nome: 'Ana Beatriz',
        inicial: 'A',
        status: 'em_dia',
        diasDeAtraso: 0,
        totalAbertoCentavos: 40000,
        totalAbertoFormatado: r'R$ 400,00',
        totalPagoCentavos: 0,
        totalPagoFormatado: r'R$ 0,00',
        totalEmprestadoCentavos: 40000,
        totalEmprestadoFormatado: r'R$ 400,00',
        percentualPago: 0,
        dividas: [
          divida(id: 'd9', descricao: '', centavos: 40000, emprestadoEm: DateTime(2026, 7, 14)),
        ],
        mensagemDeCobranca: 'Oi Ana!',
      );

      await tester.pumpWidget(tela(semPagamento));

      expect(find.text('Nenhum pagamento ainda.'), findsOneWidget);
      // Sem observação, a caixa não aparece.
      expect(find.textContaining('Obs.:'), findsNothing);
      // Sem data combinada, a régua mostra travessão.
      expect(find.text('—'), findsNWidgets(2));
      expect(find.text('Em dia · sem data combinada'), findsOneWidget);
    });

    testWidgets('dívida em dia com prazo mostra o prazo no resumo', (tester) async {
      usarFrameDoDesign(tester);
      final comPrazo = DetalheDoDevedor(
        id: '3',
        nome: 'João Pedro',
        inicial: 'J',
        status: 'em_dia',
        diasDeAtraso: 0,
        totalAbertoCentavos: 25000,
        totalAbertoFormatado: r'R$ 250,00',
        totalPagoCentavos: 25000,
        totalPagoFormatado: r'R$ 250,00',
        totalEmprestadoCentavos: 50000,
        totalEmprestadoFormatado: r'R$ 500,00',
        percentualPago: 50,
        dividas: [
          divida(
            id: 'd3',
            descricao: 'Parcela do celular',
            centavos: 50000,
            pagoCentavos: 25000,
            emprestadoEm: DateTime(2026, 7, 20),
            venceEm: DateTime(2026, 9, 20),
          ),
        ],
        mensagemDeCobranca: 'Oi João!',
      );

      await tester.pumpWidget(tela(comPrazo));
      expect(find.text('Em dia · até 20/09'), findsOneWidget);
      // Sem atraso, não há pílula.
      expect(find.textContaining('dias de atraso'), findsNothing);
    });
  });

  group('7b — detalhe com duas dívidas', () {
    testWidgets('o topo soma as duas e o resumo conta as atrasadas', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComDuasDividas));

      expect(find.text('2 dívidas · 1 atrasada'), findsOneWidget);
      expect(find.text('Falta receber no total'), findsOneWidget);
      expect(find.textContaining(r'R$ 480', findRichText: true), findsWidgets);
      expect(find.text(r'pagou R$ 150'), findsOneWidget);
      expect(find.text(r'de R$ 630 emprestados'), findsOneWidget);
    });

    testWidgets('a lista de dívidas toma o lugar do histórico', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComDuasDividas));

      expect(find.text('Dívidas (2)'), findsOneWidget);
      expect(find.text('Pagamentos'), findsNothing);
      expect(find.text('Conserto do carro'), findsOneWidget);
      expect(find.text('Lanche'), findsOneWidget);
      expect(find.text('Toque numa dívida para ver os pagamentos dela'), findsOneWidget);
    });

    testWidgets('cada dívida mostra valor, datas e status', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComDuasDividas));

      expect(find.text('02/06 · era pra 15/08'), findsOneWidget);
      expect(find.text('12 dias de atraso'), findsOneWidget);
      // Emprestada hoje, o texto diz "hoje".
      expect(find.text('hoje, 27/08'), findsOneWidget);
      expect(find.text('em dia'), findsOneWidget);
    });

    testWidgets('o rodapé troca para "Marcar tudo como quitado"', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComDuasDividas));

      expect(find.text('Marcar tudo como quitado'), findsOneWidget);
      expect(find.text('Marcar como quitado'), findsNothing);
    });

    testWidgets('a régua de datas some — cada dívida tem as suas', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComDuasDividas));

      expect(find.text('EMPRESTADO'), findsNothing);
      expect(find.byType(CaixaDeObservacao), findsNothing);
    });

    testWidgets('tocar numa dívida abre e fecha os pagamentos dela', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComDuasDividas));

      expect(find.text('Nenhum pagamento nesta dívida.'), findsNothing);

      // `7b` — "Toque numa dívida para ver os pagamentos dela". Esta não teve nenhum.
      await tester.tap(find.bySemanticsLabel(RegExp('^Lanche,')));
      await tester.pumpAndSettle();
      expect(find.text('Nenhum pagamento nesta dívida.'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel(RegExp('^Lanche,')));
      await tester.pumpAndSettle();
      expect(find.text('Nenhum pagamento nesta dívida.'), findsNothing);
    });

    testWidgets('a dívida com pagamento mostra a linha de cada um', (tester) async {
      usarFrameDoDesign(tester);
      final comPagamento = DetalheDoDevedor(
        id: carlosComDuasDividas.id,
        nome: carlosComDuasDividas.nome,
        inicial: carlosComDuasDividas.inicial,
        status: carlosComDuasDividas.status,
        diasDeAtraso: carlosComDuasDividas.diasDeAtraso,
        totalAbertoCentavos: carlosComDuasDividas.totalAbertoCentavos,
        totalAbertoFormatado: carlosComDuasDividas.totalAbertoFormatado,
        totalPagoCentavos: carlosComDuasDividas.totalPagoCentavos,
        totalPagoFormatado: carlosComDuasDividas.totalPagoFormatado,
        totalEmprestadoCentavos: carlosComDuasDividas.totalEmprestadoCentavos,
        totalEmprestadoFormatado: carlosComDuasDividas.totalEmprestadoFormatado,
        percentualPago: carlosComDuasDividas.percentualPago,
        mensagemDeCobranca: carlosComDuasDividas.mensagemDeCobranca,
        dividas: [
          divida(
            id: 'd1',
            descricao: 'Conserto do carro',
            centavos: 60000,
            pagoCentavos: 15000,
            emprestadoEm: DateTime(2026, 6, 2),
            venceEm: DateTime(2026, 8, 15),
            status: 'atrasada',
            diasDeAtraso: 12,
            pagamentos: [
              PagamentoLido(
                id: 'p1',
                valorCentavos: 15000,
                valorFormatado: r'R$ 150,00',
                pagoEm: DateTime(2026, 7, 10),
                saldoAposCentavos: 45000,
                saldoAposFormatado: r'R$ 450,00',
                desfeito: false,
                origem: 'manual',
              ),
            ],
          ),
          carlosComDuasDividas.dividas.last,
        ],
      );

      await tester.pumpWidget(tela(comPagamento));
      await tester.tap(find.bySemanticsLabel(RegExp('^Conserto do carro,')));
      await tester.pumpAndSettle();

      expect(find.textContaining('ficou faltando'), findsOneWidget);
    });

    testWidgets('dívida sem observação aparece como "Sem observação"', (tester) async {
      usarFrameDoDesign(tester);
      final semObs = DetalheDoDevedor(
        id: '4',
        nome: 'Rafael',
        inicial: 'R',
        status: 'em_dia',
        diasDeAtraso: 0,
        totalAbertoCentavos: 3000,
        totalAbertoFormatado: r'R$ 30,00',
        totalPagoCentavos: 0,
        totalPagoFormatado: r'R$ 0,00',
        totalEmprestadoCentavos: 3000,
        totalEmprestadoFormatado: r'R$ 30,00',
        percentualPago: 0,
        dividas: [
          divida(id: 'a', descricao: '', centavos: 2000, emprestadoEm: DateTime(2026, 8, 1)),
          divida(id: 'b', descricao: '', centavos: 1000, emprestadoEm: DateTime(2026, 8, 2)),
        ],
        mensagemDeCobranca: 'Oi Rafael!',
      );

      await tester.pumpWidget(tela(semObs));

      expect(find.text('Sem observação'), findsNWidgets(2));
      // Nenhuma atrasada: o resumo não inventa contagem.
      expect(find.text('2 dívidas'), findsOneWidget);
    });
  });

  group('devedor quitado', () {
    testWidgets('não oferece registrar pagamento nem quitar de novo', (tester) async {
      usarFrameDoDesign(tester);
      final quitado = DetalheDoDevedor(
        id: '5',
        nome: 'Rafael Costa',
        inicial: 'C',
        status: 'quitada',
        diasDeAtraso: 0,
        totalAbertoCentavos: 0,
        totalAbertoFormatado: r'R$ 0,00',
        totalPagoCentavos: 20000,
        totalPagoFormatado: r'R$ 200,00',
        totalEmprestadoCentavos: 20000,
        totalEmprestadoFormatado: r'R$ 200,00',
        percentualPago: 100,
        dividas: [
          divida(
            id: 'd5',
            descricao: 'Ingresso do show',
            centavos: 20000,
            pagoCentavos: 20000,
            emprestadoEm: DateTime(2026, 5, 20),
            quitadaEm: DateTime(2026, 8, 20),
            status: 'quitada',
            pagamentos: [
              pagamento(
                id: 'p5',
                centavos: 20000,
                pagoEm: DateTime(2026, 8, 20),
                saldoAposCentavos: 0,
              ),
            ],
          ),
        ],
        mensagemDeCobranca: 'Oi Rafael! Tudo certo entre a gente — obrigado por acertar. 🙌',
      );

      await tester.pumpWidget(tela(quitado));

      expect(find.text('Quitado · 20/08'), findsOneWidget);
      expect(find.text('Marcar como quitado'), findsNothing);
      // Cobrar continua disponível — vira agradecimento (`1t`).
      expect(find.text('Cobrar pelo WhatsApp'), findsOneWidget);
    });
  });

  group('pagamento desfeito', () {
    testWidgets('some do histórico e da régua', (tester) async {
      usarFrameDoDesign(tester);
      final comDesfeito = DetalheDoDevedor(
        id: '6',
        nome: 'Ana',
        inicial: 'A',
        status: 'em_dia',
        diasDeAtraso: 0,
        totalAbertoCentavos: 40000,
        totalAbertoFormatado: r'R$ 400,00',
        totalPagoCentavos: 0,
        totalPagoFormatado: r'R$ 0,00',
        totalEmprestadoCentavos: 40000,
        totalEmprestadoFormatado: r'R$ 400,00',
        percentualPago: 0,
        dividas: [
          divida(
            id: 'd6',
            descricao: 'Pix',
            centavos: 40000,
            emprestadoEm: DateTime(2026, 7, 14),
            pagamentos: [
              pagamento(
                id: 'p6',
                centavos: 2000,
                pagoEm: DateTime(2026, 8, 3),
                saldoAposCentavos: 38000,
                desfeito: true,
                origem: 'manual',
              ),
            ],
          ),
        ],
        mensagemDeCobranca: 'Oi Ana!',
      );

      await tester.pumpWidget(tela(comDesfeito));

      // RN-032 — desfeito sai dos cálculos e da tela.
      expect(find.text(r'+ R$ 20,00'), findsNothing);
      expect(find.text('Nenhum pagamento ainda.'), findsOneWidget);
    });
  });

  group('1h — a observação segue o último pagamento', () {
    testWidgets('a caixa não é jogada para a base da tela', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      // O desenho põe a caixa `margin-top:10px` abaixo do último pagamento. Com ela fora da
      // lista, o `Expanded` comia a folga e sobravam ~200dp de vazio no meio.
      final ultimoPagamento = tester.getRect(find.byType(LinhaDePagamento).last);
      final observacao = tester.getRect(find.byType(CaixaDeObservacao));
      expect(observacao.top - ultimoPagamento.bottom, closeTo(10, 1));
    });
  });
}
