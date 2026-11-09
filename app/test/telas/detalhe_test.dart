import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/dinheiro.dart';
import 'package:medeve/design/componentes/acompanhamento.dart';
import 'package:medeve/design/componentes/detalhe.dart';
import 'package:medeve/design/componentes/valor.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/medidas.dart';
import 'package:medeve/design/tipografia.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/estado/avisos.dart';
import 'package:medeve/telas/dividas/tela_detalhe.dart';
import 'package:medeve_api/api.dart';

import '../apoio/fixtures.dart' show acompanhamento;
import '../apoio/fontes.dart';
import '../apoio/semantica.dart';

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

/// `52h`/`52i` — Carlos depois de quitar: as [quitadas] (ids `d1`, `d2`) viram pagamento de
/// quitação, e o cartão traz a quitação que ainda dá para desfazer.
DetalheDoDevedor carlosQuitado({required Set<String> quitadas}) {
  final devedor = carlosComDuasDividas;
  devedor.dividas = [
    for (final d in devedor.dividas)
      if (quitadas.contains(d.id))
        divida(
          id: d.id,
          descricao: d.descricao!,
          centavos: d.valorCentavos,
          pagoCentavos: d.valorCentavos,
          emprestadoEm: d.emprestadoEm,
          quitadaEm: hoje,
          status: 'quitada',
          pagamentos: [
            pagamento(
              id: 'q-${d.id}',
              centavos: d.saldoCentavos,
              pagoEm: hoje,
              saldoAposCentavos: 0,
            )..quitacao = true,
          ],
        )
      else
        d,
  ];
  final aberto = devedor.dividas.fold<int>(0, (soma, d) => soma + d.saldoCentavos);
  devedor
    ..totalAbertoCentavos = aberto
    ..totalAbertoFormatado = formatarDinheiro(aberto)
    ..totalPagoCentavos = devedor.totalEmprestadoCentavos - aberto
    ..totalPagoFormatado = formatarDinheiro(devedor.totalEmprestadoCentavos - aberto)
    ..percentualPago = 100 - (aberto * 100 / devedor.totalEmprestadoCentavos).round()
    ..status = aberto == 0 ? 'quitada' : 'em_dia'
    ..diasDeAtraso = 0;
  devedor.quitacaoRecente = QuitacaoDesfazivel(
    journalId: 'j-q',
    expiraEm: DateTime.utc(2026, 8, 27, 13, 35),
    valorFormatado: quitadas.length == 2 ? r'R$ 480,00' : r'R$ 450,00',
    dividas: quitadas.toList(),
  );
  return devedor;
}

/// `27b` — o retrato do artboard: nome longo, sete dígitos e 122 dias de atraso.
///
/// Sem `const`: em contexto const o construtor é avaliado em tempo de compilação e some da
/// medição de cobertura.
DetalheDoDevedor get construtoraHorizonte => DetalheDoDevedor(
  id: '7',
  nome: 'Construtora Horizonte',
  inicial: 'C',
  status: 'atrasada',
  diasDeAtraso: 122,
  totalAbertoCentavos: 98265432,
  totalAbertoFormatado: r'R$ 982.654,32',
  totalPagoCentavos: 1734567,
  totalPagoFormatado: r'R$ 17.345,67',
  totalEmprestadoCentavos: 99999999,
  totalEmprestadoFormatado: r'R$ 999.999,99',
  percentualPago: 2,
  dividas: [
    divida(
      id: 'd7',
      descricao: 'reforma inteira da casa, material e mão de obra',
      centavos: 99999999,
      pagoCentavos: 1734567,
      emprestadoEm: DateTime(2025, 7, 29),
      venceEm: DateTime(2026, 5, 5),
      status: 'atrasada',
      diasDeAtraso: 122,
    ),
  ],
  mensagemDeCobranca: 'Oi!',
);

Widget tela(
  DetalheDoDevedor devedor, {
  VoidCallback? aoVoltar,
  VoidCallback? aoAbrirMenu,
  VoidCallback? aoRegistrarPagamento,
  VoidCallback? aoCobrarNoWhatsApp,
  VoidCallback? aoQuitar,
  EstadoDoAcompanhamento? acompanhamento,
  VoidCallback? aoTocarAcompanhamento,
  ValueChanged<String>? aoDesfazerPagamento,
  ValueChanged<String>? aoDesfazerQuitacao,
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
      acompanhamento: acompanhamento,
      aoTocarAcompanhamento: aoTocarAcompanhamento,
      aoDesfazerPagamento: aoDesfazerPagamento,
      aoDesfazerQuitacao: aoDesfazerQuitacao,
    ),
  );
}

/// O valor grande está **inteiro** na tela, e dentro do cartão que o guarda.
///
/// Medir só o retângulo do widget não prova nada: com `softWrap: false` o `RenderParagraph`
/// encolhe a si mesmo até o limite da caixa e pinta o resto para fora — sem quebra, sem
/// reticências e sem erro de layout. Quem denuncia isso é a largura que o texto **pede**: se
/// ela passou do que o parágrafo ocupa, tem número sendo pintado na borda.
void conferirValorInteiro(WidgetTester tester, String onde) {
  final paragrafo = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.byType(ValorGrande), matching: find.byType(RichText)).first,
  );
  expect(
    paragrafo.size.width,
    greaterThanOrEqualTo(paragrafo.getMaxIntrinsicWidth(double.infinity) - 0.5),
    reason: '$onde está sendo pintado para fora da caixa',
  );
  expect(
    tester.getRect(find.byType(ValorGrande)).right,
    lessThanOrEqualTo(tester.getRect(find.byType(CartaoDeSaldo)).right),
    reason: '$onde passou da borda do cartão',
  );
}

EstadoDoAcompanhamento estadoDe(Map<String, dynamic> json) =>
    EstadoDoAcompanhamento.fromJson(json)!;

/// "10/07 · sobrou R$ 450,00", com o "sobrou R$ …" inteiro, sem quebra (`52e`).
String linhaDoPagamento(String data, String saldo) =>
    '$data · ${'sobrou $saldo'.replaceAll(' ', '\u00A0')}';

/// `52h` — o texto do cartão prende as duas últimas palavras (`text-wrap:pretty`).
String semViuva(String texto) => texto.replaceFirst(RegExp(r' (?=\S+$)'), '\u00A0');

void main() {
  group('52c — o "Desfazer" na própria linha do pagamento', () {
    // As medidas de `52e` dependem da fonte: com a de quadrados do teste, a decisão de quebrar
    // passaria com qualquer limiar.
    setUpAll(carregarFontes);

    final janela = AcaoDesfazivel(journalId: 'j-9', expiraEm: DateTime.utc(2026, 8, 27, 13, 35));

    testWidgets('o pagamento recente traz a faixa "Anotado agora · Desfazer"; todos, a data', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final devedor = carlosComUmaDivida;
      devedor.dividas.first.pagamentos.first.desfazer = janela;
      final desfeitos = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: TelaDetalhe(
            devedor: devedor,
            hoje: hoje,
            aoVoltar: () {},
            aoAbrirMenu: () {},
            aoRegistrarPagamento: () {},
            aoCobrarNoWhatsApp: () {},
            aoQuitar: () {},
            aoDesfazerPagamento: desfeitos.add,
          ),
        ),
      );

      // `52f` — a data real, nunca "agora"; o "agora" é só da faixa, sobre quando foi anotado.
      expect(find.text(linhaDoPagamento('10/07', r'R$ 450,00')), findsOneWidget);
      expect(find.text(linhaDoPagamento('20/06', r'R$ 550,00')), findsOneWidget);
      expect(find.text('Anotado agora'), findsOneWidget);
      expect(find.byType(DesfazerDaFaixa), findsOneWidget);

      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 100,00');
      expect(desfeitos, ['j-9']);
    });

    testWidgets('o dedo acerta os 48 do alvo, não só os 35 do desenho', (tester) async {
      usarFrameDoDesign(tester);
      final devedor = carlosComUmaDivida;
      devedor.dividas.first.pagamentos.first.desfazer = janela;
      final desfeitos = <String>[];
      await tester.pumpWidget(tela(devedor, aoDesfazerPagamento: desfeitos.add));

      // `12d` — o desenho tem 35; o toque, 48. Medir a caixa não basta: o que conta é onde o
      // dedo cai.
      final centro = tester.getCenter(find.byType(DesfazerDaFaixa));
      await tester.tapAt(centro + const Offset(0, 22));
      await tester.tapAt(centro - const Offset(0, 22));
      expect(desfeitos, ['j-9', 'j-9']);
    });

    testWidgets('`52e` — sem lugar para os dois, o "Desfazer" desce, à direita', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final devedor = carlosComUmaDivida;
      devedor.dividas.first.pagamentos.first.desfazer = janela;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(360, 800), textScaler: TextScaler.linear(2)),
          child: tela(devedor, aoDesfazerPagamento: (_) {}),
        ),
      );

      final anotado = tester.getRect(find.text('Anotado agora'));
      final botao = tester.getRect(find.byType(DesfazerDaFaixa));
      final bloco = tester.getRect(find.byType(LinhaDePagamento).first);
      expect(botao.top, greaterThanOrEqualTo(anotado.bottom));
      // O texto fica no respiro de 14; o alvo avança 6 sobre ele (`margin-right:-6px`).
      expect(botao.right, closeTo(bloco.right - 14 + 6, 0.01));
      expect(anotado.left, lessThan(botao.left));
    });

    testWidgets('`52f` — o realce é de quem é novo e não ficou em primeiro', (tester) async {
      usarFrameDoDesign(tester);
      bool realce(int i) =>
          tester.widget<LinhaDePagamento>(find.byType(LinhaDePagamento).at(i)).realce;

      // No topo (`52c`): faixa, sem realce.
      final noTopo = carlosComUmaDivida;
      noTopo.dividas.first.pagamentos.first.desfazer = janela;
      await tester.pumpWidget(tela(noTopo, aoDesfazerPagamento: (_) {}));
      expect([realce(0), realce(1)], [false, false]);

      // A data o pôs no meio (`52f`): realce.
      final noMeio = carlosComUmaDivida;
      noMeio.dividas.first.pagamentos.last.desfazer = janela;
      await tester.pumpWidget(tela(noMeio, aoDesfazerPagamento: (_) {}));
      expect([realce(0), realce(1)], [false, true]);
      // O contorno é por dentro: realçado, o bloco com a faixa tem a altura do que está no topo
      // com a faixa e sem realce.
      final comRealce = tester.getSize(find.byType(LinhaDePagamento).at(1)).height;
      await tester.pumpWidget(tela(noTopo, aoDesfazerPagamento: (_) {}));
      final semRealce = tester.getSize(find.byType(LinhaDePagamento).at(0)).height;
      expect(comRealce, semRealce);
    });

    testWidgets('`52f` — em `7b`, o realce vale dentro da dívida aberta', (tester) async {
      usarFrameDoDesign(tester);
      final devedor = carlosComDuasDividas;
      devedor.dividas.last.pagamentos = [
        pagamento(id: 'p1', centavos: 500, pagoEm: hoje, saldoAposCentavos: 2500),
        pagamento(id: 'p9', centavos: 1000, pagoEm: DateTime(2026, 8, 20), saldoAposCentavos: 2000)
          ..desfazer = janela,
      ];
      await tester.pumpWidget(tela(devedor, aoDesfazerPagamento: (_) {}));
      await tester.pumpAndSettle();
      final linhas = tester.widgetList<LinhaDePagamento>(find.byType(LinhaDePagamento));
      expect([for (final l in linhas) l.realce], [false, true]);
    });

    testWidgets('`52f` — com dois retroativos seguidos, a rolagem vai ao novo', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      DetalheDoDevedor com(Map<String, AcaoDesfazivel> desfaziveis) {
        final devedor = carlosComUmaDivida;
        devedor.dividas.first.pagamentos = [
          for (var i = 0; i < 10; i++)
            pagamento(
              id: 'p$i',
              centavos: 100,
              pagoEm: DateTime(2026, 8, 20 - i),
              saldoAposCentavos: 45000 + i * 100,
            )..desfazer = desfaziveis['p$i'],
        ];
        return devedor;
      }

      await tester.pumpWidget(tela(com({}), aoDesfazerPagamento: (_) {}));
      await tester.pumpWidget(tela(com({'p2': janela}), aoDesfazerPagamento: (_) {}));
      await tester.pumpAndSettle();
      await tester.pumpWidget(tela(com({'p2': janela, 'p8': janela}), aoDesfazerPagamento: (_) {}));
      await tester.pumpAndSettle();

      final lista = tester.getRect(find.byType(ListView));
      final novo = tester.getRect(find.byType(LinhaDePagamento).at(8));
      expect(novo.bottom, lessThanOrEqualTo(lista.bottom));
    });

    testWidgets('`52f` — de volta do formulário, a tela rola até o pagamento realçado', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 560);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(tela(carlosComUmaDivida, aoDesfazerPagamento: (_) {}));
      final lista = tester.getRect(find.byType(ListView));
      expect(tester.getRect(find.byType(LinhaDePagamento).last).bottom, greaterThan(lista.bottom));

      final depois = carlosComUmaDivida;
      depois.dividas.first.pagamentos.last.desfazer = janela;
      await tester.pumpWidget(tela(depois, aoDesfazerPagamento: (_) {}));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(LinhaDePagamento).last).bottom,
        lessThanOrEqualTo(lista.bottom),
      );
    });

    testWidgets('`52e` — no aperto, o valor encolhe e o "sobrou" quebra nos espaços', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final devedor = construtoraHorizonte;
      devedor.dividas.first.pagamentos = [
        pagamento(id: 'p9', centavos: 99999999, pagoEm: hoje, saldoAposCentavos: 98265432)
          ..desfazer = janela,
      ];
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(320, 800), textScaler: TextScaler.linear(2.4)),
          child: tela(devedor, aoDesfazerPagamento: (_) {}),
        ),
      );

      final bloco = tester.getRect(find.byType(LinhaDePagamento));
      // Cortado, o último dígito sumia sem aviso; encolhido, fica inteiro dentro do bloco.
      final valor = find.descendant(
        of: find.byType(LinhaDePagamento),
        matching: find.text(r'R$ 999.999,99'),
      );
      expect(tester.getRect(valor).right, lessThanOrEqualTo(bloco.right - 14 + 0.01));
      // Nem sozinho o "sobrou R$ 982.654,32" cabe: sem os espaços inseparáveis, a quebra cai
      // entre as palavras, e não no meio do número.
      expect(find.text(r'27/08 · sobrou R$ 982.654,32'), findsOneWidget);
    });

    testWidgets('sem quem desfaça, a linha não oferece o botão', (tester) async {
      usarFrameDoDesign(tester);
      final devedor = carlosComUmaDivida;
      devedor.dividas.first.pagamentos.first.desfazer = janela;
      await tester.pumpWidget(tela(devedor));
      expect(find.byType(DesfazerDaFaixa), findsNothing);
    });

    testWidgets('em `7b`, a dívida que recebeu o pagamento abre sozinha', (tester) async {
      usarFrameDoDesign(tester);
      final antes = carlosComDuasDividas;
      await tester.pumpWidget(tela(antes, aoDesfazerPagamento: (_) {}));
      expect(find.byType(LinhaDePagamento), findsNothing);

      final depois = carlosComDuasDividas;
      depois.dividas.last.pagamentos = [
        pagamento(id: 'p9', centavos: 1000, pagoEm: hoje, saldoAposCentavos: 2000)
          ..desfazer = janela,
      ];
      await tester.pumpWidget(tela(depois, aoDesfazerPagamento: (_) {}));
      await tester.pumpAndSettle();
      expect(find.text(linhaDoPagamento('27/08', r'R$ 20,00')), findsOneWidget);
      expect(find.byType(DesfazerDaFaixa), findsOneWidget);
    });

    DetalheDoDevedor comPagamentoNovoNaSegunda() {
      final devedor = carlosComDuasDividas;
      devedor.dividas.last.pagamentos = [
        pagamento(id: 'p9', centavos: 1000, pagoEm: hoje, saldoAposCentavos: 2000)
          ..desfazer = janela,
      ];
      return devedor;
    }

    testWidgets('em `7b`, o TalkBack e o dedo alcançam o Desfazer dentro da dívida aberta', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final desfeitos = <String>[];
      await tester.pumpWidget(tela(carlosComDuasDividas, aoDesfazerPagamento: desfeitos.add));
      await tester.pumpWidget(
        tela(comPagamentoNovoNaSegunda(), aoDesfazerPagamento: desfeitos.add),
      );
      await tester.pumpAndSettle();

      await tocarPelaSemantica(tester, r'Desfazer o pagamento de R$ 10,00');
      expect(desfeitos, ['j-9']);
      // Logo abaixo do desenho ainda é a pílula — não a dívida, que fechava e levava o botão.
      await tester.tapAt(tester.getCenter(find.byType(DesfazerDaFaixa)) + const Offset(0, 22));
      await tester.pumpAndSettle();
      expect(desfeitos, ['j-9', 'j-9']);
      expect(find.byType(DesfazerDaFaixa), findsOneWidget);
    });

    testWidgets('em `7b`, o dedo na faixa em volta da pílula não acende a dívida', (tester) async {
      usarFrameDoDesign(tester);
      final desfeitos = <String>[];
      await tester.pumpWidget(tela(carlosComDuasDividas, aoDesfazerPagamento: desfeitos.add));
      await tester.pumpWidget(
        tela(comPagamentoNovoNaSegunda(), aoDesfazerPagamento: desfeitos.add),
      );
      await tester.pumpAndSettle();

      final dedo = await tester.startGesture(
        tester.getCenter(find.byType(DesfazerDaFaixa)) + const Offset(0, 20),
      );
      await tester.pump(const Duration(milliseconds: 250));
      // ignore: avoid_dynamic_calls
      final tintas = (Material.of(tester.element(find.text('Lanche'))) as dynamic).debugInkFeatures;
      expect(
        tintas ?? const <Object>[],
        isEmpty,
        reason: 'o cartão acendia, e quem disparava era a pílula',
      );
      await dedo.up();
      await tester.pumpAndSettle();
      expect(desfeitos, ['j-9']);
    });

    testWidgets('a dívida é um nó só, do tamanho do cartão, e o TalkBack a abre', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(comPagamentoNovoNaSegunda(), aoDesfazerPagamento: (_) {}));
      await tester.pumpAndSettle();

      final cartao = find.byType(LinhaDeDivida).first;
      expect(tester.getSemantics(cartao).rect.size, tester.getSize(cartao));
      await tocarPelaSemantica(tester, r'Conserto do carro, R$ 450,00, 12 dias de atraso');
      await tester.pumpAndSettle();
      expect(find.text('Nenhum pagamento nesta dívida.'), findsOneWidget);
    });

    testWidgets('em `7b`, uma releitura não reabre a dívida que a pessoa fechou', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComDuasDividas, aoDesfazerPagamento: (_) {}));
      await tester.pumpWidget(tela(comPagamentoNovoNaSegunda(), aoDesfazerPagamento: (_) {}));
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getTopLeft(find.byType(LinhaDeDivida).last) + const Offset(30, 20));
      await tester.pumpAndSettle();
      expect(find.byType(LinhaDePagamento), findsNothing);

      // O fim da janela tira o desfazer do objeto na tela; uma leitura que chega logo depois
      // ainda o traz (o servidor respondeu um instante antes) — não é pagamento novo.
      final vencido = comPagamentoNovoNaSegunda();
      vencido.dividas.last.pagamentos.first.desfazer = null;
      await tester.pumpWidget(tela(vencido, aoDesfazerPagamento: (_) {}));
      await tester.pumpWidget(tela(comPagamentoNovoNaSegunda(), aoDesfazerPagamento: (_) {}));
      await tester.pumpAndSettle();
      expect(find.byType(LinhaDePagamento), findsNothing);
    });
  });

  group('52h — o cartão "Desfazer quitação"', () {
    testWidgets('quitação de tudo: o plural, e o toque desfaz a ação inteira', (tester) async {
      usarFrameDoDesign(tester);
      final desfeitos = <String>[];
      await tester.pumpWidget(
        tela(carlosQuitado(quitadas: {'d1', 'd2'}), aoDesfazerQuitacao: desfeitos.add),
      );

      expect(find.text('Você marcou as 2 dívidas como quitadas'), findsOneWidget);
      expect(
        find.text(
          semViuva(
            r'Os R$ 480,00 que faltavam viraram um pagamento de quitação em cada uma. '
            'Carlos Silva não te deve mais nada.',
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('Quitado agora'), findsOneWidget);
      await tocarPelaSemantica(tester, 'Desfazer quitação');
      expect(desfeitos, ['j-q']);
    });

    testWidgets('`52i` — uma de várias: diz qual foi, e que as outras seguem em aberto', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosQuitado(quitadas: {'d1'}), aoDesfazerQuitacao: (_) {}));

      expect(find.text("Você marcou 'Conserto do carro' como quitada"), findsOneWidget);
      expect(
        find.text(
          semViuva(
            r'Os R$ 450,00 que faltavam viraram um pagamento de quitação nessa dívida. '
            '1 dívida continua em aberto.',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('`52l` — não sobrou nenhuma, e esta quitou uma: diz qual, e que acabou', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final devedor = carlosQuitado(quitadas: {'d1'});
      devedor.dividas = [devedor.dividas.first];
      await tester.pumpWidget(tela(devedor, aoDesfazerQuitacao: (_) {}));

      expect(find.text("Você marcou 'Conserto do carro' como quitada"), findsOneWidget);
      expect(
        find.text(
          semViuva(
            r'Os R$ 450,00 que faltavam viraram um pagamento de quitação. '
            'Carlos Silva não te deve mais nada.',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('`52l` — sem observação, o valor e a data; com duas em aberto, o plural', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final devedor = carlosQuitado(quitadas: {'d1'});
      devedor.dividas = [
        for (final d in devedor.dividas) d..descricao = d.id == 'd1' ? null : d.descricao,
        divida(id: 'd3', descricao: 'Uber', centavos: 2000, emprestadoEm: hoje),
      ];
      await tester.pumpWidget(tela(devedor, aoDesfazerQuitacao: (_) {}));

      expect(
        find.text(r'Você marcou a dívida de R$ 600,00, de 02/06 como quitada'),
        findsOneWidget,
      );
      expect(find.textContaining('2 dívidas continuam em'), findsOneWidget);
    });

    testWidgets('`52l` — vale o que a quitação deixou em aberto, não o que há agora', (
      tester,
    ) async {
      // Quitou tudo e, dentro da janela, anotou uma dívida nova: a ação não deixou nada aberto.
      usarFrameDoDesign(tester);
      final devedor = carlosQuitado(quitadas: {'d1'})..quitacaoRecente!.abertasDepois = 0;
      await tester.pumpWidget(tela(devedor, aoDesfazerQuitacao: (_) {}));

      expect(find.textContaining('Carlos Silva não te deve mais'), findsOneWidget);
      expect(find.textContaining('continua em'), findsNothing);
    });

    testWidgets('`52l` — e a que ficou em aberto, paga depois, não segue "continuando"', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      // A quitação deixou o Lanche em aberto; ele foi pago depois, dentro da janela.
      final devedor = carlosQuitado(quitadas: {'d1', 'd2'})..quitacaoRecente!.abertasDepois = 1;
      await tester.pumpWidget(tela(devedor, aoDesfazerQuitacao: (_) {}));

      expect(find.textContaining('Carlos Silva não te deve mais'), findsOneWidget);
      expect(find.textContaining('continua em'), findsNothing);
    });

    testWidgets('sem quitação recente, ou sem quem desfaça, não há cartão', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosQuitado(quitadas: {'d1', 'd2'})));
      expect(find.byType(CartaoDaQuitacao), findsNothing);

      final semAsDividas = carlosQuitado(quitadas: {'d1'})..quitacaoRecente!.dividas = ['outra'];
      await tester.pumpWidget(tela(semAsDividas, aoDesfazerQuitacao: (_) {}));
      expect(find.byType(CartaoDaQuitacao), findsNothing);
    });

    testWidgets('o bloco de quitação diz "quitação" e não ganha a faixa', (tester) async {
      usarFrameDoDesign(tester);
      final devedor = carlosQuitado(quitadas: {'d1'});
      devedor.dividas = [devedor.dividas.first];
      await tester.pumpWidget(
        tela(devedor, aoDesfazerQuitacao: (_) {}, aoDesfazerPagamento: (_) {}),
      );

      expect(find.text(linhaDoPagamento('27/08 · quitação', r'R$ 0,00')), findsOneWidget);
      expect(find.byType(DesfazerDaFaixa), findsOneWidget, reason: 'só a do cartão');
    });
  });

  group('47j — o que fica fixo e o que rola', () {
    Future<void> montarEm(WidgetTester tester, Size tamanho, {double escala = 1}) async {
      tester.view.physicalSize = tamanho;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: tamanho, textScaler: TextScaler.linear(escala)),
          child: tela(carlosComDuasDividas),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder degrade() => find.byWidgetPredicate(
      (w) => w is DecoratedBox && (w.decoration as BoxDecoration?)?.gradient != null,
    );

    testWidgets('o rodapé tem o fio em cima, de ponta a ponta', (tester) async {
      await montarEm(tester, const Size(412, 880));
      final fio = find.ancestor(
        of: find.byType(ReservaDoAviso),
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              (w.decoration as BoxDecoration?)?.border ==
                  Border(top: BorderSide(color: paletaClara.divisor)),
        ),
      );
      expect(fio, findsOneWidget);
      expect(tester.getRect(fio).left, 0);
      expect(tester.getRect(fio).right, 412);
    });

    testWidgets('o degradê aparece quando há mais embaixo, e some no fim', (tester) async {
      // Com tudo cabendo, nada a avisar.
      await montarEm(tester, const Size(412, 880));
      expect(degrade(), findsNothing);

      // Com a fonte em 1,3, a lista passa da área que rola.
      await montarEm(tester, const Size(360, 640), escala: 1.3);
      expect(degrade(), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(degrade(), findsNothing);
    });

    testWidgets('com o rodapé passando da metade da tela, ele também rola', (tester) async {
      Future<double> topoDoRodapeDepoisDeRolar() async {
        final antes = tester.getTopLeft(find.text('Registrar pagamento')).dy;
        await tester.drag(find.byType(ListView), const Offset(0, -100));
        await tester.pumpAndSettle();
        return antes - tester.getTopLeft(find.text('Registrar pagamento')).dy;
      }

      // Em pé, o rodapé fica parado enquanto a lista rola.
      await montarEm(tester, const Size(360, 640), escala: 1.3);
      expect(await topoDoRodapeDepoisDeRolar(), 0);

      // Deitado, ele ocuparia mais da metade da tela: entra na rolagem, no fim da lista.
      await montarEm(tester, const Size(800, 360));
      expect(find.text('Registrar pagamento'), findsNothing);
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.text('Registrar pagamento'), findsOneWidget);
      expect(await topoDoRodapeDepoisDeRolar(), 0, reason: 'no fim, não há mais o que rolar');
    });
  });

  group('47b — a linha de acompanhamento', () {
    Future<void> mostrar(
      WidgetTester tester,
      Map<String, dynamic> json, {
      VoidCallback? aoTocar,
    }) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        tela(
          carlosComDuasDividas,
          acompanhamento: estadoDe(json),
          aoTocarAcompanhamento: aoTocar ?? () {},
        ),
      );
    }

    testWidgets('sem o estado carregado a linha não aparece — a tela não inventa', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComDuasDividas));
      expect(find.byType(LinhaDeAcompanhamento), findsNothing);

      // Estado sem o toque também não desenha: uma linha que não abre nada não entra.
      await tester.pumpWidget(
        tela(carlosComDuasDividas, acompanhamento: estadoDe(acompanhamento())),
      );
      expect(find.byType(LinhaDeAcompanhamento), findsNothing);
    });

    testWidgets('ninguém vinculado é um botão, e o toque abre a folha', (tester) async {
      var tocou = 0;
      await mostrar(tester, acompanhamento(), aoTocar: () => tocou++);

      expect(find.text('Convidar pra acompanhar'), findsOneWidget);
      expect(find.text('A pessoa passa a ver estas dívidas no app, sem mexer'), findsOneWidget);
      // O nome da lista não vira frase sobre a pessoa: não há conta ligada a ela.
      expect(find.textContaining('ainda não acompanha'), findsNothing);

      await tester.tap(find.byType(LinhaDeAcompanhamento));
      expect(tocou, 1);
    });

    testWidgets('fica entre o nome e o cartão de saldo, 12 acima dele', (tester) async {
      await mostrar(tester, acompanhamento());
      final linha = tester.getRect(find.byType(LinhaDeAcompanhamento));
      final cartao = tester.getRect(find.byType(CartaoDeSaldo));
      expect(cartao.top - linha.bottom, 12);
    });

    testWidgets('convite pendente diz só o tipo e até quando vale', (tester) async {
      await mostrar(
        tester,
        acompanhamento(
          estado: 'convidado',
          convitePor: 'email',
          conviteValeAte: '2026-11-16T13:30:00Z',
        ),
      );
      expect(find.text('Convite pendente · vale até 16/11'), findsOneWidget);
      expect(find.text('Por e-mail · ninguém aceitou ainda'), findsOneWidget);

      await mostrar(
        tester,
        acompanhamento(
          estado: 'convidado',
          convitePor: 'link',
          conviteValeAte: '2026-11-16T13:30:00Z',
        ),
      );
      expect(find.text('Por link · ninguém aceitou ainda'), findsOneWidget);
    });

    testWidgets('a data é a de São Paulo, não a do fuso de quem roda', (tester) async {
      // 02h de 17/11 em UTC ainda é 16/11 em São Paulo.
      await mostrar(
        tester,
        acompanhamento(
          estado: 'convidado',
          convitePor: 'link',
          conviteValeAte: '2026-11-17T02:00:00Z',
        ),
      );
      expect(find.text('Convite pendente · vale até 16/11'), findsOneWidget);
    });

    testWidgets('vinculado mostra o nome da conta, nunca o apelido da lista', (tester) async {
      await mostrar(
        tester,
        acompanhamento(
          estado: 'ativo',
          nomeDaConta: 'Carlos Henrique Souza',
          desde: '2026-11-09T13:30:00Z',
        ),
      );
      expect(find.text('Acompanhado por Carlos Henrique Souza'), findsOneWidget);
      expect(find.text('Conta no Me Deve · desde 09/11 · só vê'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          'Acompanhado por Carlos Henrique Souza, Conta no Me Deve · desde 09/11 · só vê',
        ),
        findsOneWidget,
      );
    });

    testWidgets('depois de um vínculo, o botão volta lembrando quem saiu', (tester) async {
      await mostrar(
        tester,
        acompanhamento(encerradoNome: 'Carlos Henrique Souza', encerradoEm: '2026-11-12T15:00:00Z'),
      );
      expect(find.text('Convidar pra acompanhar'), findsOneWidget);
      expect(find.text('Carlos Henrique Souza não acompanha mais desde 12/11'), findsOneWidget);
    });

    testWidgets('o TalkBack toca pela semântica, não só pelo dedo', (tester) async {
      var tocou = 0;
      await mostrar(tester, acompanhamento(), aoTocar: () => tocou++);
      await tocarPelaSemantica(
        tester,
        'Convidar pra acompanhar, A pessoa passa a ver estas dívidas no app, sem mexer',
      );
      expect(tocou, 1);
    });

    testWidgets('resposta que não fecha esconde a linha em vez de chutar um estado', (
      tester,
    ) async {
      // Um servidor mais novo, com um estado que este app não conhece: mostrar "Convidar" aqui
      // abriria um convite novo por cima de um vínculo.
      for (final json in [
        acompanhamento(estado: 'suspenso'),
        acompanhamento(estado: 'ativo', nomeDaConta: 'Carlos'),
        acompanhamento(estado: 'ativo', desde: '2026-11-09T13:30:00Z'),
        acompanhamento(estado: 'convidado', convitePor: 'email'),
        acompanhamento(estado: 'convidado', conviteValeAte: '2026-11-16T13:30:00Z'),
        acompanhamento(
          estado: 'convidado',
          convitePor: 'whatsapp',
          conviteValeAte: '2026-11-16T13:30:00Z',
        ),
      ]) {
        await mostrar(tester, json);
        expect(find.byType(LinhaDeAcompanhamento), findsNothing, reason: '$json');
        expect(find.byType(CartaoDeSaldo), findsOneWidget, reason: 'a pessoa continua ali');
      }
    });

    testWidgets('convite que expirou deixa a lembrança até o próximo', (tester) async {
      await mostrar(tester, acompanhamento(ultimoConviteExpirouEm: '2026-11-16T13:30:00Z'));
      expect(find.text('O último convite expirou em 16/11'), findsOneWidget);
    });
  });

  group('27b — detalhe com uma dívida', () {
    testWidgets('cabeçalho traz nome, inicial e o resumo do atraso', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text('C'), findsOneWidget);
      expect(find.text('Atrasado · era pra 15/08'), findsOneWidget);
      expect(find.bySemanticsLabel('Mais opções'), findsOneWidget);
    });

    testWidgets('RN-180 — o nome sai da barra e tem a linha inteira', (tester) async {
      usarFrameDoDesign(tester);
      final nomeLongo = construtoraHorizonte;

      await tester.pumpWidget(tela(nomeLongo));

      // Inteiro, e não "Construtora Ho…": é a promessa da regra.
      expect(find.text('Construtora Horizonte'), findsOneWidget);
      final nome = tester.getRect(find.text('Construtora Horizonte'));
      final voltar = tester.getRect(find.bySemanticsLabel('Voltar'));
      final menu = tester.getRect(find.bySemanticsLabel('Mais opções'));
      // Abaixo dos dois botões redondos, e não entre eles.
      expect(nome.top, greaterThanOrEqualTo(voltar.bottom));
      expect(nome.top, greaterThanOrEqualTo(menu.bottom));
      // E o texto pintado cabe na largura que tem: nome truncado é dado perdido.
      final pintado = tester.renderObject<RenderParagraph>(find.text('Construtora Horizonte'));
      expect(pintado.didExceedMaxLines, isFalse);
    });

    testWidgets('RN-181 — o valor herói desce de tamanho em vez de quebrar', (tester) async {
      usarFrameDoDesign(tester);
      final milionario = DetalheDoDevedor(
        id: '8',
        nome: 'Construtora Horizonte',
        inicial: 'C',
        status: 'atrasada',
        diasDeAtraso: 122,
        totalAbertoCentavos: 982654321,
        totalAbertoFormatado: r'R$ 9.826.543,21',
        totalPagoCentavos: 1734567,
        totalPagoFormatado: r'R$ 17.345,67',
        totalEmprestadoCentavos: 984388888,
        totalEmprestadoFormatado: r'R$ 9.843.888,88',
        percentualPago: 2,
        dividas: [
          divida(
            id: 'd8',
            descricao: 'reforma',
            centavos: 984388888,
            pagoCentavos: 1734567,
            emprestadoEm: DateTime(2025, 7, 29),
            venceEm: DateTime(2026, 5, 5),
            status: 'atrasada',
            diasDeAtraso: 122,
          ),
        ],
        mensagemDeCobranca: 'Oi!',
      );

      await tester.pumpWidget(tela(milionario));

      // Sete dígitos: 34, com os centavos a 60% na mesma linha.
      final valor = tester.widget<ValorGrande>(find.byType(ValorGrande));
      expect(valor.tamanho, 34);

      final pintado = tester.renderObject<RenderParagraph>(
        find.textContaining(r'R$ 9.826.543', findRichText: true).first,
      );
      // Uma linha só — foi a quebra que deixou o "2" do centavo sozinho embaixo.
      expect(pintado.size.height, lessThan(34 * 1.6));
      conferirValorInteiro(tester, 'o valor herói de sete dígitos');
    });

    testWidgets('o cartão de saldo bate com o desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      expect(find.text('Falta receber'), findsOneWidget);
      expect(find.textContaining(r'R$ 450', findRichText: true), findsWidgets);
      expect(find.text('12 dias de atraso'), findsOneWidget);
      // `27b` — par rótulo→valor, e o centavo fica (RN-179).
      expect(find.text('Já pagou (25%)'), findsOneWidget);
      expect(find.text(r'R$ 150,00'), findsOneWidget);
      expect(find.text('Emprestei'), findsOneWidget);
      expect(find.text(r'R$ 600,00'), findsOneWidget);
    });

    testWidgets('a pílula de atraso fica abaixo do valor, não ao lado', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      final valor = tester.getRect(find.byType(ValorGrande));
      final pilula = tester.getRect(
        find.ancestor(of: find.text('12 dias de atraso'), matching: find.byType(Container)).first,
      );
      expect(pilula.top, greaterThanOrEqualTo(valor.bottom));
      // Alinhada à esquerda, sob o número — e do tamanho do texto, não esticada pela largura
      // do cartão: `display:inline-block` no desenho.
      expect(pilula.left, closeTo(valor.left, 1));
      final texto = tester.getRect(find.text('12 dias de atraso'));
      expect(pilula.width, closeTo(texto.width + 2 * Medidas.espaco12, 1));
    });

    testWidgets('a régua traz empréstimo, combinado e último pagamento', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      expect(find.text('EMPRESTADO'), findsOneWidget);
      expect(find.text('COMBINADO'), findsOneWidget);
      expect(find.text('ÚLTIMO PGTO.'), findsOneWidget);
      // `27b` — ano de dois dígitos, para as três colunas caberem.
      expect(find.text('02/06/26'), findsOneWidget);
      expect(find.text('15/08/26'), findsOneWidget);
      expect(find.text('10/07/26'), findsOneWidget);

      // A data combinada fica vermelha quando já passou.
      expect(tester.widget<Text>(find.text('15/08/26')).style?.color, paletaClara.erro);
    });

    testWidgets('o histórico mostra os pagamentos do mais recente ao mais antigo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      expect(find.text('PAGAMENTOS'), findsOneWidget);
      // O rótulo carrega a contagem e a soma do que já entrou.
      expect(find.text(r'2 · R$ 150,00'), findsOneWidget);
      expect(find.text(r'R$ 100,00'), findsOneWidget);
      expect(find.text(r'R$ 50,00'), findsOneWidget);
      // "sobrou", e com o centavo — o valor de uma pessoa nunca é arredondado (RN-179).
      expect(find.text(linhaDoPagamento('10/07', r'R$ 450,00')), findsOneWidget);

      // A ordem é a promessa do teste, então é ela que se verifica: o de 10/07 fica **acima** do
      // de 20/06. Só achar os dois na tela passaria com a lista invertida.
      expect(
        tester.getTopLeft(find.text(r'R$ 100,00')).dy,
        lessThan(tester.getTopLeft(find.text(r'R$ 50,00')).dy),
      );
    });

    testWidgets('a observação tem rótulo e bloco próprios', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      expect(find.text('OBSERVAÇÃO'), findsOneWidget);
      expect(find.text('emprestei pro conserto do carro.'), findsOneWidget);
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
      // Sem pagamento, o rótulo não inventa contagem ao lado.
      expect(find.textContaining(' · R\$'), findsNothing);
      // Sem observação, o bloco não aparece.
      expect(find.text('OBSERVAÇÃO'), findsNothing);
      // Sem data combinada, a régua mostra travessão.
      expect(find.text('—'), findsNWidgets(2));
      expect(find.text('Sem prazo'), findsOneWidget);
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
      expect(find.text('Já pagou (24%)'), findsOneWidget);
      expect(find.text(r'R$ 150,00'), findsOneWidget);
      expect(find.text('Emprestei no total'), findsOneWidget);
      expect(find.text(r'R$ 630,00'), findsOneWidget);
    });

    testWidgets('a lista de dívidas toma o lugar do histórico', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComDuasDividas));

      expect(find.text('Dívidas (2)'), findsOneWidget);
      expect(find.text('PAGAMENTOS'), findsNothing);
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
      // O Lanche não tem data combinada: "sem prazo", e não "em dia".
      expect(find.text('sem prazo'), findsOneWidget);
      expect(find.text('em dia'), findsNothing);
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

      expect(find.text(linhaDoPagamento('10/07', r'R$ 450,00')), findsOneWidget);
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

  group('27b — num aparelho estreito com a fonte grande do sistema', () {
    // Sem as fontes reais cada glifo é um quadrado de um `em`, e toda medida de largura vira
    // ficção — o dobro do que a Figtree pede. Quem afirma que algo cabe mede com a fonte que
    // vai para o aparelho.
    setUpAll(carregarFontes);

    /// 360×800 com a escala 1,3, que é o teto que `app.dart` declara suportar.
    Future<void> montarApertado(
      WidgetTester tester,
      DetalheDoDevedor devedor, {
      double largura = 360,
    }) async {
      tester.view.physicalSize = Size(largura, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: Size(largura, 800), textScaler: const TextScaler.linear(1.3)),
          child: MaterialApp(
            theme: construirTema(),
            home: TelaDetalhe(
              devedor: devedor,
              hoje: hoje,
              aoVoltar: () {},
              aoAbrirMenu: () {},
              aoRegistrarPagamento: () {},
              aoCobrarNoWhatsApp: () {},
              aoQuitar: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('RN-179 — o centavo do valor herói não é comido pela borda', (tester) async {
      // A escada escolhe o tamanho pelos dígitos e não sabe da largura: em 360dp a 1,3× o
      // número pedia 328 numa caixa de 284 e saía "R$ 982.654,3", com o centavo cortado.
      await montarApertado(tester, construtoraHorizonte);

      expect(tester.takeException(), isNull);
      conferirValorInteiro(tester, 'o valor herói a 360dp na fonte grande');
    });

    testWidgets('RN-180 — os rótulos da régua não são cortados no meio da palavra', (tester) async {
      // "EMPRESTADO" não tem onde quebrar: não cabendo, ele saía "EMPRESTAD".
      await montarApertado(tester, construtoraHorizonte);

      for (final rotulo in ['EMPRESTADO', 'COMBINADO', 'ÚLTIMO PGTO.']) {
        final paragrafo = tester.renderObject<RenderParagraph>(find.text(rotulo));
        expect(
          paragrafo.size.width,
          greaterThanOrEqualTo(paragrafo.getMaxIntrinsicWidth(double.infinity) - 0.5),
          reason: '"$rotulo" está sendo pintado para fora da coluna',
        );
      }

      // E os três com o **mesmo** corpo, em cima e embaixo: uma régua com três tamanhos de
      // texto deixa de ser régua.
      double corpoDe(String texto) =>
          tester.renderObject<RenderParagraph>(find.text(texto)).text.style!.fontSize!;
      expect({corpoDe('EMPRESTADO'), corpoDe('COMBINADO'), corpoDe('ÚLTIMO PGTO.')}, hasLength(1));
      expect({corpoDe('29/07/25'), corpoDe('05/05/26'), corpoDe('—')}, hasLength(1));
    });

    testWidgets('RN-180 — na tela mais estreita, a régua encolhe inteira', (tester) async {
      // 320dp é o piso que ainda se encontra, e é onde a régua precisa mesmo ceder: aqui o
      // fator sai de 1, e é onde um `FittedBox` por coluna dava a cada texto um tamanho.
      await montarApertado(tester, construtoraHorizonte, largura: 320);

      double corpoDe(String texto) =>
          tester.renderObject<RenderParagraph>(find.text(texto)).text.style!.fontSize!;
      // Encolheu, e não sumiu: numa coluna de 74dp "ÚLTIMO PGTO." não cabe em 12, e a escolha
      // é entre um rótulo menor e uma palavra cortada. O piso de 12 da escala cede aqui, com o
      // motivo escrito em `docs/decisoes.md`.
      expect(corpoDe('ÚLTIMO PGTO.'), lessThan(Tipos.rotuloDaRegua.fontSize!));
      // E o piso é medido na mesma grandeza em que o 12 foi declarado — o tamanho guardado, sem
      // a escala do sistema. Multiplicado por ela, o piso viraria um número que passa sozinho.
      expect(corpoDe('ÚLTIMO PGTO.'), greaterThanOrEqualTo(7.5));
      expect({corpoDe('EMPRESTADO'), corpoDe('COMBINADO'), corpoDe('ÚLTIMO PGTO.')}, hasLength(1));
      expect({corpoDe('29/07/25'), corpoDe('05/05/26'), corpoDe('—')}, hasLength(1));
    });
  });

  group('27b — a observação vem antes dos pagamentos', () {
    testWidgets('o bloco fica entre o cartão de saldo e a lista', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(carlosComUmaDivida));

      // É o texto que explica a dívida: no pé da lista, ficava depois de um histórico que pode
      // ter dezenas de linhas — e só aparecia depois de rolar tudo.
      final cartao = tester.getRect(find.byType(CartaoDeSaldo));
      final observacao = tester.getRect(find.byType(CaixaDeObservacao));
      final primeiroPagamento = tester.getRect(find.byType(LinhaDePagamento).first);
      expect(observacao.top, greaterThanOrEqualTo(cartao.bottom));
      expect(observacao.bottom, lessThanOrEqualTo(primeiroPagamento.top));
    });

    testWidgets('o texto inteiro cabe no bloco, em quantas linhas precisar', (tester) async {
      usarFrameDoDesign(tester);
      const longa =
          'reforma inteira da casa, material e mão de obra, combinado em setembro na mesa da '
          'cozinha com a Dona Marli de testemunha';
      final comObsLonga = DetalheDoDevedor(
        id: '9',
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
          divida(id: 'd9', descricao: longa, centavos: 40000, emprestadoEm: DateTime(2026, 7, 14)),
        ],
        mensagemDeCobranca: 'Oi Ana!',
      );

      await tester.pumpWidget(tela(comObsLonga));

      // Era um campo de uma linha, cortado no meio da palavra — "reforma inteira da…" não
      // informa nada (RN-180).
      final pintado = tester.renderObject<RenderParagraph>(find.text(longa));
      expect(pintado.didExceedMaxLines, isFalse);
    });
  });
}
