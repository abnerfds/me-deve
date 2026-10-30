import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/orbe_do_teo.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/inicio.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve_api/api.dart';

Widget montar(Widget tela) => MaterialApp(theme: construirTema(), home: tela);

/// Fixa a janela no tamanho do frame do design (412×880). Sem isso, a superfície padrão de
/// 800×600 corta a lista e os cards de baixo nem chegam a ser construídos — o teste passaria a
/// medir o tamanho da janela, não a tela.
void usarFrameDoDesign(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

DevedorNaLista devedor({
  required String nome,
  required String inicial,
  required String descricao,
  required DateTime referencia,
  required String saldo,
  required String pago,
  required int percentual,
  required String status,
  int diasDeAtraso = 0,
  int pagoCentavos = 15000,
  String emprestado = r'R$ 600,00',
  int? diasParaVencer,
  int pagamentos = 1,
  int dividas = 1,
}) {
  return DevedorNaLista(
    id: nome,
    nome: nome,
    inicial: inicial,
    descricao: descricao,
    dataDeReferencia: referencia,
    saldoCentavos: 0,
    saldoFormatado: saldo,
    totalPagoCentavos: pagoCentavos,
    totalPagoFormatado: pago,
    totalEmprestadoCentavos: 0,
    totalEmprestadoFormatado: emprestado,
    percentualPago: percentual,
    status: status,
    diasDeAtraso: diasDeAtraso,
    diasParaVencer: diasParaVencer,
    quantidadeDeDividas: dividas,
    quantidadeAtrasadas: status == 'atrasada' ? 1 : 0,
    quantidadeDePagamentos: pagamentos,
  );
}

/// O retrato canônico de `5a`, com os mesmos números do design.
PaginaDeDevedores get retrato => PaginaDeDevedores(
  devedores: [
    devedor(
      nome: 'Carlos Silva',
      inicial: 'C',
      descricao: 'Conserto do carro',
      referencia: DateTime(2026, 6, 2),
      saldo: r'R$ 450,00',
      pago: r'R$ 150,00',
      percentual: 25,
      status: 'atrasada',
      diasDeAtraso: 12,
    ),
    devedor(
      nome: 'Ana Beatriz',
      inicial: 'A',
      descricao: 'Pix da viagem',
      referencia: DateTime(2026, 7, 14),
      saldo: r'R$ 380,00',
      pago: r'R$ 20,00',
      percentual: 5,
      status: 'em_dia',
    ),
    devedor(
      nome: 'João Pedro',
      inicial: 'J',
      descricao: 'Parcela do celular',
      referencia: DateTime(2026, 7, 20),
      saldo: r'R$ 250,00',
      pago: r'R$ 250,00',
      percentual: 50,
      status: 'em_dia',
    ),
    devedor(
      nome: 'Mariana Lopes',
      inicial: 'M',
      descricao: 'Mercado do mês',
      referencia: DateTime(2026, 8, 10),
      saldo: r'R$ 160,00',
      pago: r'R$ 140,00',
      percentual: 47,
      status: 'em_dia',
    ),
  ],
  proximoCursor: null,
  totalAbertoCentavos: 124000,
  totalAbertoFormatado: r'R$ 1.240,00',
  totalRecebidoCentavos: 76000,
  totalRecebidoFormatado: r'R$ 760,00',
  quantidadeQuitados: 1,
  // 760 de 2.000 — os 38% do retrato canônico do design, calculados pela API (RN-042).
  percentualRecebido: 38,
  quantidadeAtrasados: 1,
  quantidadeEmDia: 3,
  totalAtrasadoCentavos: 45000,
  totalAtrasadoFormatado: r'R$ 450,00',
  totalEmDiaCentavos: 79000,
  totalEmDiaFormatado: r'R$ 790,00',
);

/// `36b` — o retrato do Início verde, com os números do desenho. O "hoje" é uma quarta-feira
/// ([hojeDoRetratoVerde]), para o "sexta" do Rafa sair do mesmo lugar que no artboard.
final hojeDoRetratoVerde = DateTime(2026, 10, 28);

DevedorNaLista _pessoa(
  String nome,
  String saldo, {
  int atraso = 0,
  int? vence,
  int percentual = 0,
  String? inicial,
}) => devedor(
  nome: nome,
  inicial: inicial ?? nome[0],
  descricao: '',
  referencia: DateTime(2026, 6, 1),
  saldo: saldo,
  pago: percentual > 0 ? r'R$ 260,00' : r'R$ 0,00',
  pagoCentavos: percentual > 0 ? 26000 : 0,
  percentual: percentual,
  status: atraso > 0 ? 'atrasada' : 'em_dia',
  diasDeAtraso: atraso,
  diasParaVencer: vence,
);

PaginaDeDevedores retratoVerde({
  bool comAtraso = true,
  String filtro = '',
  bool comHojeEAmanha = false,
}) {
  final atrasados = [
    _pessoa('Construtora Horizonte', r'R$ 982.654,32', atraso: 122),
    _pessoa('Dona Lúcia', r'R$ 1.200,00', atraso: 8, inicial: 'L'),
    _pessoa('Bruno Sales', r'R$ 2.076,93', atraso: comHojeEAmanha ? 1 : 3),
  ];
  final emDia = [
    _pessoa('Rafa Moura', r'R$ 650,00', vence: comHojeEAmanha ? 0 : 2),
    _pessoa('Marcos Vinícius', r'R$ 890,00', vence: comHojeEAmanha ? 1 : 12),
    _pessoa('Pedro Alencar', r'R$ 1.200,00', vence: comHojeEAmanha ? 2 : 30),
    if (comHojeEAmanha) _pessoa('Ana Paula', r'R$ 480,00', vence: 12),
    _pessoa('Tia Joelma', r'R$ 398,97'),
    _pessoa('Ti Clemilton', r'R$ 238,82', percentual: 52),
  ];
  final devedores = switch (filtro) {
    'atrasados' => atrasados,
    'em_dia' => emDia,
    _ => [if (comAtraso) ...atrasados, ...emDia],
  };
  return PaginaDeDevedores(
    devedores: devedores,
    proximoCursor: null,
    totalAbertoCentavos: comAtraso ? 98930904 : 337779,
    totalAbertoFormatado: comAtraso ? r'R$ 989.309,04' : r'R$ 3.857,79',
    totalRecebidoCentavos: comAtraso ? 1949887 : 126047,
    totalRecebidoFormatado: comAtraso ? r'R$ 19.498,87' : r'R$ 1.260,47',
    percentualRecebido: 2,
    quantidadeQuitados: comAtraso ? 12 : 4,
    quantidadeAtrasados: comAtraso ? 3 : 0,
    // As contagens do desenho: 3 atrasados e 5 em dia, mesmo quando a lista mostra uma pessoa a
    // mais para caber "vence hoje" e "amanhã" (`39a`).
    quantidadeEmDia: 5,
    totalAtrasadoCentavos: comAtraso ? 98593125 : 0,
    totalAtrasadoFormatado: comAtraso ? r'R$ 985.931,25' : r'R$ 0,00',
    totalEmDiaCentavos: 337779,
    totalEmDiaFormatado: r'R$ 3.377,79',
    proximoVencimentoDias: 2,
    proximoVencimentoFormatado: r'R$ 650,00',
  );
}

Widget inicio({
  EstadoDoInicio estado = EstadoDoInicio.comDados,
  PaginaDeDevedores? pagina,
  bool mostrarAnuncio = true,
  bool semInternet = false,
  int falhasSeguidas = 0,
  ValueChanged<DevedorNaLista>? aoAbrirDevedor,
  VoidCallback? aoNovaDivida,
  VoidCallback? aoAbrirQuitados,
  VoidCallback? aoAbrirTeo,
  ValueChanged<Aba>? aoTrocarAba,
  VoidCallback? aoTentarDeNovo,
  VoidCallback? aoFalarComSuporte,
}) {
  return montar(
    TelaInicio(
      hoje: DateTime(2026, 8, 27),
      estado: estado,
      nome: 'Marina',
      pagina: pagina ?? (estado == EstadoDoInicio.comDados ? retrato : null),
      mostrarAnuncio: mostrarAnuncio,
      semInternet: semInternet,
      falhasSeguidas: falhasSeguidas,
      aoAbrirDevedor: aoAbrirDevedor ?? (_) {},
      aoNovaDivida: aoNovaDivida ?? () {},
      aoAbrirQuitados: aoAbrirQuitados ?? () {},
      aoAbrirTeo: aoAbrirTeo ?? () {},
      aoTrocarAba: aoTrocarAba ?? (_) {},
      aoTentarDeNovo: aoTentarDeNovo ?? () {},
      aoFalarComSuporte: aoFalarComSuporte,
    ),
  );
}

void main() {
  Widget verde({
    PaginaDeDevedores? pagina,
    String filtro = '',
    ValueChanged<String>? aoFiltrar,
    VoidCallback? aoAbrirQuitados,
    bool anuncio = false,
  }) => montar(
    TelaInicio(
      hoje: hojeDoRetratoVerde,
      estado: EstadoDoInicio.comDados,
      nome: 'Marina',
      pagina: pagina ?? retratoVerde(),
      filtro: filtro,
      aoFiltrar: aoFiltrar ?? (_) {},
      mostrarAnuncio: anuncio,
      aoBuscar: () {},
      aoAbrirDevedor: (_) {},
      aoNovaDivida: () {},
      aoAbrirQuitados: aoAbrirQuitados ?? () {},
      aoTrocarAba: (_) {},
      aoAbrirTeo: () {},
      aoTentarDeNovo: () {},
    ),
  );

  group('36b — o topo verde', () {
    testWidgets('a marca, o total, o par e a lupa', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(verde());

      expect(find.text('Me Deve'), findsOneWidget);
      expect(find.text('Ainda tenho a receber'), findsWidgets);
      expect(find.textContaining(r'R$ 989.309', findRichText: true), findsWidgets);
      expect(find.text('Recebido'), findsOneWidget);
      expect(find.text(r'R$ 19.498,87'), findsOneWidget);
      expect(find.text('Atrasado · 3 pessoas'), findsOneWidget);
      expect(find.text(r'R$ 985.931,25'), findsOneWidget);
      expect(find.bySemanticsLabel('Buscar'), findsOneWidget);
    });

    testWidgets('`38c` — sem ninguém atrasado, o par diz o que vence primeiro', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(verde(pagina: retratoVerde(comAtraso: false)));

      // RN-061 — "sexta" sai do `hoje` injetado (uma quarta), e não do relógio do aparelho.
      expect(find.text('Vence primeiro · sexta'), findsOneWidget);
      // Na célula e na linha do Rafa: é ele quem vence primeiro.
      expect(find.text(r'R$ 650,00'), findsNWidgets(2));
      expect(find.textContaining('Atrasado'), findsNothing);
      // E o Téo volta ao repouso: o ritmo apressado é só para quando ele tem algo a dizer.
      expect(tester.widget<OrbeDoTeo>(find.byType(OrbeDoTeo)).apressado, isFalse);
    });

    testWidgets('`38c` — sem vencimento nenhum, a célula vira "Sem prazo"', (tester) async {
      usarFrameDoDesign(tester);
      final pagina = retratoVerde(comAtraso: false)..proximoVencimentoDias = null;
      await tester.pumpWidget(verde(pagina: pagina));

      expect(find.text('Sem prazo · 5 pessoas'), findsOneWidget);
      expect(find.text(r'R$ 3.377,79'), findsOneWidget);
    });

    testWidgets('`39e` — rolada, o total encolhe para a linha do selo e a lupa fica', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(verde());
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();

      // O nome da marca sai, e o total entra no lugar dele: os dois não se leem juntos.
      final nome = find.ancestor(of: find.text('Me Deve'), matching: find.byType(Opacity));
      expect(tester.widget<Opacity>(nome.first).opacity, 0);
      final semantica = tester.ensureSemantics();
      expect(find.semantics.byLabel('Me Deve'), findsNothing);
      expect(find.semantics.byLabel('Buscar'), findsOne);
      semantica.dispose();
      expect(find.bySemanticsLabel('Buscar'), findsOneWidget);
      // O cabeçalho da folha fica preso: "Quem me deve" continua à vista.
      expect(find.text('Quem me deve'), findsOneWidget);
      final topoDaFolha = tester.getTopLeft(find.text('Quem me deve')).dy;
      expect(topoDaFolha, lessThan(140));
    });
  });

  group('36b — a lista na folha', () {
    testWidgets('as pessoas na ordem da API, com valor e prazo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(verde());

      expect(
        find.bySemanticsLabel(RegExp(r'^Construtora Horizonte, R\$ 982.654,32, há 122 dias$')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp(r'^Rafa Moura, R\$ 650,00, sexta$')), findsOneWidget);
      final y = [
        for (final nome in ['Construtora Horizonte', 'Dona Lúcia', 'Bruno Sales', 'Rafa Moura'])
          tester.getTopLeft(find.text(nome)).dy,
      ];
      expect(y, orderedEquals([...y]..sort()));
    });

    testWidgets('`t39` — vence hoje é âmbar, e atraso é vermelho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(verde(pagina: retratoVerde(comHojeEAmanha: true)));

      expect(tester.widget<Text>(find.text('vence hoje')).style?.color, paletaClara.venceHoje);
      expect(tester.widget<Text>(find.text('ontem')).style?.color, paletaClara.erro);
      expect(tester.widget<Text>(find.text('amanhã')).style?.color, paletaClara.textoSecundario);
    });

    testWidgets('tocar numa pessoa abre o devedor', (tester) async {
      usarFrameDoDesign(tester);
      DevedorNaLista? aberto;
      await tester.pumpWidget(inicio(aoAbrirDevedor: (d) => aberto = d));

      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      expect(aberto?.nome, 'Carlos Silva');
    });

    testWidgets('"Quitados · N →" leva aos quitados, e a seta não é lida', (tester) async {
      usarFrameDoDesign(tester);
      var abriu = false;
      await tester.pumpWidget(verde(aoAbrirQuitados: () => abriu = true));

      expect(find.text('Quitados · 12 →'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Quitados, 12'));
      expect(abriu, isTrue);
    });
  });

  group('39a — os chips filtram', () {
    testWidgets('Todos, Atrasados e Em dia, com o Todos ligado', (tester) async {
      usarFrameDoDesign(tester);
      String? pedido;
      await tester.pumpWidget(verde(aoFiltrar: (f) => pedido = f));

      expect(find.text('Todos · 8'), findsOneWidget);
      expect(find.text('Em dia · 5'), findsOneWidget);
      await tester.tap(find.text('Atrasados · 3'));
      expect(pedido, 'atrasados');
    });

    testWidgets('sem ninguém atrasado não há o que separar, e os chips somem', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(verde(pagina: retratoVerde(comAtraso: false)));

      expect(find.textContaining('Todos ·'), findsNothing);
    });

    testWidgets('`39c` — com o filtro, a soma do recorte e o caminho de volta', (tester) async {
      usarFrameDoDesign(tester);
      String? pedido;
      await tester.pumpWidget(
        verde(
          filtro: 'atrasados',
          pagina: retratoVerde(filtro: 'atrasados'),
          aoFiltrar: (f) => pedido = f,
        ),
      );

      expect(find.text('3 pessoas'), findsOneWidget);
      expect(find.text(r'R$ 985.931,25 em atraso'), findsOneWidget);
      // O total do topo não muda: ele é sempre o total geral.
      expect(find.textContaining(r'R$ 989.309', findRichText: true), findsWidgets);

      await tester.tap(find.bySemanticsLabel('3 de 8 pessoas, ver todas'));
      expect(pedido, '');

      // O "Todos" também é caminho de volta.
      pedido = null;
      await tester.tap(find.text('Todos · 8'));
      expect(pedido, '');
    });
  });

  group('5a — a moldura', () {
    testWidgets('o FAB cria uma dívida nova', (tester) async {
      usarFrameDoDesign(tester);
      var criou = false;
      await tester.pumpWidget(inicio(aoNovaDivida: () => criou = true));

      await tester.tap(find.bySemanticsLabel('Nova dívida'));
      expect(criou, isTrue);
    });

    testWidgets('`22a` — o Téo é o disco do meio da barra de abas', (tester) async {
      usarFrameDoDesign(tester);
      var abriu = false;
      await tester.pumpWidget(inicio(aoAbrirTeo: () => abriu = true));

      await tester.tap(find.bySemanticsLabel(RegExp('^Falar com o Téo')));
      expect(abriu, isTrue);
    });

    testWidgets('`22b` — com alguém atrasado, o Téo respira mais rápido', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio());

      // O cenário canônico tem o Carlos com 12 dias de atraso.
      expect(tester.widget<OrbeDoTeo>(find.byType(OrbeDoTeo)).apressado, isTrue);
    });

    testWidgets('as três abas ficam na base, com Início ativa', (tester) async {
      usarFrameDoDesign(tester);
      Aba? escolhida;
      await tester.pumpWidget(inicio(aoTrocarAba: (a) => escolhida = a));

      // Toca no rótulo visível de cada aba — é o que o dedo faz.
      await tester.tap(find.text('Resumo'));
      expect(escolhida, Aba.resumo);

      await tester.tap(find.text('Ajustes'));
      expect(escolhida, Aba.ajustes);

      // Tocar na aba já ativa também avisa — quem chama decide se rola a lista para o topo.
      await tester.tap(find.text('Início'));
      expect(escolhida, Aba.inicio);
    });

    testWidgets('cada aba é um botão anunciado, com a ativa marcada', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio());

      for (final rotulo in ['Início', 'Resumo', 'Ajustes']) {
        expect(find.bySemanticsLabel(rotulo), findsOneWidget, reason: rotulo);
      }
    });

    testWidgets('o anúncio vem acima da barra, e a barra não sai do lugar', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(mostrarAnuncio: false));
      final barraDoPro = tester.getTopLeft(find.byType(BarraDeAbas)).dy;

      await tester.pumpWidget(inicio());

      // RN-150 — o banner aparece, e em cima da barra, como no Resumo: a barra fica colada na
      // borda para quem é Pro e para quem não é.
      final faixa = tester.getTopLeft(find.byType(BannerDeAnuncio)).dy;
      final barra = tester.getTopLeft(find.byType(BarraDeAbas)).dy;
      expect(faixa, lessThan(barra));
      expect(barra, barraDoPro);
    });

    testWidgets('RN-150 — nem no vazio, nem no erro, nem no carregando', (tester) async {
      usarFrameDoDesign(tester);
      for (final estado in [EstadoDoInicio.vazio, EstadoDoInicio.erro, EstadoDoInicio.carregando]) {
        await tester.pumpWidget(inicio(estado: estado));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(BannerDeAnuncio), findsNothing, reason: '$estado');
      }
    });
  });

  group('12a — Início Pro', () {
    testWidgets('sem a faixa de anúncio', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(mostrarAnuncio: false));

      // RN-152 — assinante Pro não vê nenhum anúncio; o resto da tela é idêntico.
      expect(find.byType(BannerDeAnuncio), findsNothing);
      expect(find.text('Carlos Silva'), findsOneWidget);
    });
  });

  group('38a — conta nova', () {
    testWidgets('o convite do desenho, sem lista, sem lupa e sem FAB', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.vazio));

      expect(find.text('Ninguém te deve nada — ainda.'), findsOneWidget);
      expect(find.text('Quando alguém te dever, o total aparece aqui.'), findsOneWidget);
      expect(find.textContaining(r'R$ 0', findRichText: true), findsWidgets);
      expect(find.text('Recebido'), findsNothing);
      expect(find.bySemanticsLabel('Buscar'), findsNothing);
      // O botão grande já anota: o "+" seria a mesma ação duas vezes.
      expect(find.bySemanticsLabel('Nova dívida'), findsNothing);
    });

    testWidgets('"Anotar empréstimo" anota, e o link chama o Téo', (tester) async {
      usarFrameDoDesign(tester);
      var anotou = false;
      var teo = false;
      await tester.pumpWidget(
        inicio(
          estado: EstadoDoInicio.vazio,
          aoNovaDivida: () => anotou = true,
          aoAbrirTeo: () => teo = true,
        ),
      );

      await tester.tap(find.text('Anotar empréstimo'));
      await tester.tap(find.bySemanticsLabel('ou conte pro Téo, por voz'));
      expect(anotou, isTrue);
      expect(teo, isTrue);
    });

    testWidgets('`22a` — o Téo já vive na barra, mesmo sem ninguém na lista', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.vazio));

      expect(find.bySemanticsLabel(RegExp('^Falar com o Téo')), findsOneWidget);
      expect(tester.widget<OrbeDoTeo>(find.byType(OrbeDoTeo)).apressado, isFalse);
    });
  });

  group('11a — carregando', () {
    testWidgets('mostra a folha pulsando, sem FAB e sem o Téo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.carregando));
      await tester.pump(const Duration(milliseconds: 300));

      // Nenhum spinner de tela cheia (RN-163): o esqueleto ocupa o lugar das pessoas.
      expect(find.byType(FaixaDoEsqueleto), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.bySemanticsLabel('Nova dívida'), findsNothing);
      // Nada de total inventado enquanto a lista não chegou.
      expect(find.textContaining(r'R$'), findsNothing);
      // A barra de abas continua: o esqueleto substitui o conteúdo, não a moldura.
      expect(find.text('Início'), findsOneWidget);
      // `11a` — sem lista não há sobre o que perguntar ao Téo, e o disco não aparece.
      expect(find.bySemanticsLabel(RegExp('^Falar com o Téo')), findsNothing);
    });
  });

  group('1m — erro', () {
    testWidgets('servidor fora mostra o texto exato do desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.erro));

      expect(find.text('Ops, algo deu errado'), findsOneWidget);
      expect(
        find.text(
          'Não conseguimos falar com a nuvem agora. Suas anotações estão salvas lá — '
          'nada se perdeu.',
        ),
        findsOneWidget,
      );
      expect(find.text('Tentar de novo'), findsOneWidget);
    });

    testWidgets('RN-161 — sem internet tem texto próprio', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.erro, semInternet: true));

      expect(find.text('Você está sem internet'), findsOneWidget);
      expect(
        find.text('Suas anotações continuam salvas — a gente sincroniza quando voltar.'),
        findsOneWidget,
      );
      expect(find.text('Ops, algo deu errado'), findsNothing);
    });

    testWidgets('o suporte só aparece a partir da segunda falha seguida', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.erro, falhasSeguidas: 1));
      expect(find.text('Falar com o suporte'), findsNothing);

      await tester.pumpWidget(
        inicio(estado: EstadoDoInicio.erro, falhasSeguidas: 2, aoFalarComSuporte: () {}),
      );
      expect(find.text('Falar com o suporte'), findsOneWidget);
    });

    testWidgets('tentar de novo chama a recarga', (tester) async {
      usarFrameDoDesign(tester);
      var tentou = false;
      await tester.pumpWidget(
        inicio(estado: EstadoDoInicio.erro, aoTentarDeNovo: () => tentou = true),
      );

      await tester.tap(find.text('Tentar de novo'));
      expect(tentou, isTrue);
    });

    testWidgets('o erro toma a tela inteira — sem abas e sem o Téo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.erro));
      expect(find.byType(BarraDeAbas), findsNothing);
      expect(find.byType(OrbeDoTeo), findsNothing);
    });
  });
}
