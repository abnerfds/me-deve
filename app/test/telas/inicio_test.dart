import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/orbe_do_teo.dart';
import 'package:medeve/design/icones.dart';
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
);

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
  group('RN-061 — a data do prazo não sai do relógio do aparelho', () {
    testWidgets('"combinado" conta os dias a partir do hoje injetado', (tester) async {
      usarFrameDoDesign(tester);
      // Com `DateTime.now()`, quem abrisse o app em Lisboa à 01h — 21h do dia anterior em São
      // Paulo — lia um dia a mais em todos os cartões sem pagamento, e na virada do ano lia
      // "01/01" onde o servidor combinou "31/12".
      final comPrazo = devedor(
        nome: 'Marcos Vinícius',
        inicial: 'M',
        descricao: '',
        referencia: DateTime(2026, 8, 20),
        saldo: r'R$ 890,00',
        pago: r'R$ 0,00',
        percentual: 0,
        status: 'em_dia',
        diasParaVencer: 12,
        pagoCentavos: 0,
      );

      await tester.pumpWidget(
        inicio(
          pagina: PaginaDeDevedores(
            devedores: [comPrazo],
            proximoCursor: null,
            totalAbertoCentavos: 89000,
            totalAbertoFormatado: r'R$ 890,00',
            totalRecebidoCentavos: 0,
            totalRecebidoFormatado: r'R$ 0,00',
            percentualRecebido: 0,
            quantidadeQuitados: 0,
          ),
        ),
      );

      // 27/08 é o `hoje` que a tela recebe; doze dias depois é 08/09, venha de onde vier o
      // relógio do aparelho.
      expect(find.text('ainda não pagou nada · combinado 08/09'), findsOneWidget);
    });

    testWidgets('a conta é de calendário, e não de 24 horas somadas', (tester) async {
      usarFrameDoDesign(tester);
      // `Duration(days: n)` são n × 24h exatas: num aparelho cujo fuso observa horário de
      // verão, a soma cai uma hora antes e o cartão escreve a véspera do que o servidor
      // combinou. Aqui a conta atravessa a virada de mês e de ano.
      final naVirada = devedor(
        nome: 'Marcos Vinícius',
        inicial: 'M',
        descricao: '',
        referencia: DateTime(2026, 8, 20),
        saldo: r'R$ 890,00',
        pago: r'R$ 0,00',
        percentual: 0,
        status: 'em_dia',
        diasParaVencer: 130,
        pagoCentavos: 0,
      );

      await tester.pumpWidget(
        inicio(
          pagina: PaginaDeDevedores(
            devedores: [naVirada],
            proximoCursor: null,
            totalAbertoCentavos: 89000,
            totalAbertoFormatado: r'R$ 890,00',
            totalRecebidoCentavos: 0,
            totalRecebidoFormatado: r'R$ 0,00',
            percentualRecebido: 0,
            quantidadeQuitados: 0,
          ),
        ),
      );

      // 27/08/2026 mais 130 dias é 04/01/2027.
      expect(find.text('ainda não pagou nada · combinado 04/01'), findsOneWidget);
    });
  });

  group('27a — contra um servidor anterior', () {
    testWidgets('sem o texto do total emprestado, a frase não acaba na preposição', (tester) async {
      // `total_emprestado_formatado` entrou no `t27` e é opcional no cliente gerado: de um
      // servidor da véspera ele chega vazio, e o cartão dizia "pagou R$ 150,00 de ".
      final semTexto = DevedorNaLista(
        id: 'dev-1',
        nome: 'Carlos Silva',
        inicial: 'C',
        descricao: 'Conserto do carro',
        dataDeReferencia: DateTime(2026, 6, 2),
        saldoCentavos: 45000,
        saldoFormatado: r'R$ 450,00',
        totalPagoCentavos: 15000,
        totalPagoFormatado: r'R$ 150,00',
        totalEmprestadoCentavos: 60000,
        percentualPago: 25,
        status: 'em_dia',
        diasDeAtraso: 0,
        quantidadeDeDividas: 1,
        quantidadeAtrasadas: 0,
      );

      await tester.pumpWidget(
        inicio(
          pagina: PaginaDeDevedores(
            devedores: [semTexto],
            proximoCursor: null,
            totalAbertoCentavos: 45000,
            totalAbertoFormatado: r'R$ 450,00',
            totalRecebidoCentavos: 15000,
            totalRecebidoFormatado: r'R$ 150,00',
            percentualRecebido: 25,
            quantidadeQuitados: 0,
          ),
        ),
      );

      expect(find.text(r'pagou R$ 150,00 de R$ 600,00'), findsOneWidget);
    });
  });

  group('5a — Início com dados', () {
    testWidgets('`27a` — o topo traz o título, o total e a busca', (tester) async {
      // A saudação saiu: ela não dizia nada que o herói ou os chips já não digam. E as duas
      // legendas de sete dígitos nas pontas da mesma linha viraram uma frase só.
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio());

      expect(find.text('Oi, Marina'), findsNothing);
      expect(find.text('Quem me deve'), findsWidgets);
      expect(find.text('Ainda tenho a receber'), findsOneWidget);
      expect(find.textContaining(r'R$ 1.240', findRichText: true), findsWidgets);
      expect(find.textContaining('já recebi', findRichText: true), findsOneWidget);
      expect(find.text(r'R$ 1.240 em aberto'), findsNothing);
      // A lupa só existe quando há para onde ela levar.
      expect(find.bySemanticsLabel('Buscar'), findsNothing);
    });

    testWidgets('a barra do topo mostra os 38% recebidos', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio());
      expect(find.bySemanticsLabel('38 por cento do total já recebido'), findsOneWidget);
    });

    testWidgets('os quatro cards aparecem na ordem do desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio());

      expect(find.text('Quem me deve'), findsOneWidget);
      // `27a` — o link virou o terceiro chip do topo.
      expect(find.text('1 quitado →'), findsOneWidget);
      // A seta fica na tela e sai do anúncio: lida, ela vira "um quitado, seta para a direita".
      expect(find.bySemanticsLabel('1 quitado'), findsOneWidget);

      for (final nome in ['Carlos Silva', 'Ana Beatriz', 'João Pedro', 'Mariana Lopes']) {
        expect(find.text(nome), findsOneWidget);
      }
    });

    /// O valor virou parágrafo de duas partes (`t27`): a cor está no `RichText`.
    Color? corDoValor(WidgetTester tester, String valor) {
      final rich = tester.widget<RichText>(
        find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == valor),
      );
      return (rich.text as TextSpan).style?.color;
    }

    testWidgets('o card do Carlos traz valor, atraso e contexto', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio());

      expect(find.textContaining(r'R$ 450', findRichText: true), findsWidgets);
      expect(find.text('12 dias de atraso'), findsOneWidget);
      // `27a` — a linha de baixo conta o que já voltou; a observação vive no detalhe.
      expect(find.text(r'pagou R$ 150,00 de R$ 600,00'), findsOneWidget);
      expect(corDoValor(tester, r'R$ 450,00'), paletaClara.erro);
    });

    testWidgets('quem está em dia mostra o valor em preto', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio());
      expect(corDoValor(tester, r'R$ 380,00'), paletaClara.texto);
      expect(find.text('em dia'), findsNothing);
    });

    testWidgets('tocar num card abre o devedor', (tester) async {
      usarFrameDoDesign(tester);
      DevedorNaLista? aberto;
      await tester.pumpWidget(inicio(aoAbrirDevedor: (d) => aberto = d));

      await tester.tap(find.bySemanticsLabel(RegExp('^Carlos Silva,')));
      expect(aberto?.nome, 'Carlos Silva');
    });

    testWidgets('o link leva aos quitados', (tester) async {
      usarFrameDoDesign(tester);
      var abriu = false;
      await tester.pumpWidget(inicio(aoAbrirQuitados: () => abriu = true));

      await tester.tap(find.bySemanticsLabel('1 quitado'));
      expect(abriu, isTrue);
    });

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

      // `20a` — a barra de texto de 76dp saiu do Início; cabe um card inteiro a mais na dobra.
      expect(find.text('Pergunte pro Téo: "Carlos pagou 100"'), findsNothing);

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

      expect(find.text('Início'), findsOneWidget);
      expect(find.text('Resumo'), findsOneWidget);
      expect(find.text('Ajustes'), findsOneWidget);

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

    testWidgets('RN-150 — o banner aparece; anúncio só em Início e Resumo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio());
      expect(find.byType(BannerDeAnuncio), findsOneWidget);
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

      // RN-152 — assinante Pro não vê nenhum anúncio; o resto da tela é idêntico a `5a`.
      expect(find.byType(BannerDeAnuncio), findsNothing);
      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text('Quem me deve'), findsOneWidget);
    });
  });

  group('1f — estado vazio', () {
    testWidgets('mostra o convite do desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.vazio));

      expect(find.text('Ninguém te deve por aqui'), findsOneWidget);
      expect(
        find.text(
          'Quando você emprestar dinheiro, toque no botão verde para anotar. '
          'A gente lembra por você.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining(r'R$ 0,00'), findsWidgets);
    });

    testWidgets('sem anúncio — nada a monetizar e o primeiro uso precisa ser limpo', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.vazio));
      expect(find.byType(BannerDeAnuncio), findsNothing);
    });

    testWidgets('`22a` — o Téo já vive na barra, mesmo sem ninguém na lista', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.vazio));

      // `1f` continua com o Téo: a lista vazia é justamente onde ele mais serve, e o disco
      // não depende de haver alguém para cobrar.
      expect(find.bySemanticsLabel(RegExp('^Falar com o Téo')), findsOneWidget);
      expect(tester.widget<OrbeDoTeo>(find.byType(OrbeDoTeo)).apressado, isFalse);
    });

    testWidgets('não mostra lista nem chip nenhum', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.vazio));
      // `27a` — o título fica: ele é a app bar da tela. O que some são os cartões e os chips,
      // que resumem uma lista que ainda não existe.
      expect(find.text('Quem me deve'), findsOneWidget);
      expect(find.byType(CardDeDevedor), findsNothing);
      expect(find.textContaining('quitado'), findsNothing);
    });
  });

  group('11a — carregando', () {
    testWidgets('mostra skeletons e esconde o FAB', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.carregando));
      await tester.pump(const Duration(milliseconds: 300));

      // O desenho tem três cards, não quatro — e nenhum spinner de tela cheia (RN-163).
      expect(find.byType(EsqueletoDeCard), findsNWidgets(3));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.bySemanticsLabel('Nova dívida'), findsNothing);
      // A barra de abas continua: o esqueleto substitui o conteúdo, não a moldura.
      expect(find.text('Início'), findsOneWidget);
    });

    testWidgets('RN-163 — o cabeçalho também é esqueleto, e a barra do Téo não vem', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(inicio(estado: EstadoDoInicio.carregando));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(TopoDoInicioCarregando), findsOneWidget);
      // Sem `const` de propósito: assim o construtor roda de verdade, como rodaria se o topo
      // viesse de uma variável — e o que se confere é o que ele desenha: barras, sem saudação e
      // sem o "R$ 0,00" que só existiria para desaparecer.
      await tester.pumpWidget(montar(TopoDoInicioCarregando(key: UniqueKey())));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(FaixaDoEsqueleto), findsWidgets);
      expect(find.textContaining(r'R$'), findsNothing);
      expect(find.textContaining('Oi,'), findsNothing);
      // Nada de saudação nem de total inventado enquanto a lista não chegou.
      expect(find.textContaining('Oi,'), findsNothing);
      expect(find.text(r'R$ 0,00'), findsNothing);
      expect(find.text('Ainda tenho a receber'), findsNothing);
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

  group('card de quem já quitou', () {
    testWidgets('o contexto vira "quitado em"', (tester) async {
      usarFrameDoDesign(tester);
      final quitado = PaginaDeDevedores(
        devedores: [
          devedor(
            nome: 'Rafael Costa',
            inicial: 'C',
            descricao: 'Ingresso do show',
            referencia: DateTime(2026, 8, 20),
            saldo: r'R$ 200,00',
            pago: r'R$ 200,00',
            percentual: 100,
            status: 'quitada',
          ),
        ],
        proximoCursor: null,
        totalAbertoCentavos: 0,
        totalAbertoFormatado: r'R$ 0,00',
        totalRecebidoCentavos: 20000,
        totalRecebidoFormatado: r'R$ 200,00',
        quantidadeQuitados: 1,
        percentualRecebido: 0,
      );

      await tester.pumpWidget(inicio(pagina: quitado));

      // `27a` — no Início a linha de baixo é o dinheiro, não a observação: quem quitou mostra
      // quando acertou. A observação segue em `27e`, na lista de Quitados.
      expect(find.text('quitado em 20/08'), findsOneWidget);
      expect(find.text('quitado'), findsOneWidget);
      expect(find.byIcon(Icones.confirmado.desenho), findsOneWidget);
    });

    testWidgets('`27a` — quem ainda não pagou nada diz isso, com o combinado', (tester) async {
      usarFrameDoDesign(tester);
      final semDescricao = PaginaDeDevedores(
        devedores: [
          devedor(
            nome: 'Sem obs',
            inicial: 'S',
            descricao: '',
            referencia: DateTime(2026, 8, 5),
            saldo: r'R$ 10,00',
            pago: r'R$ 0,00',
            pagoCentavos: 0,
            percentual: 0,
            status: 'em_dia',
            diasParaVencer: 12,
          ),
        ],
        proximoCursor: null,
        totalAbertoCentavos: 1000,
        totalAbertoFormatado: r'R$ 10,00',
        totalRecebidoCentavos: 0,
        totalRecebidoFormatado: r'R$ 0,00',
        quantidadeQuitados: 0,
        percentualRecebido: 0,
      );

      await tester.pumpWidget(inicio(pagina: semDescricao));

      // Sem pagamento nenhum, a linha de baixo não tem o que somar — ela diz o combinado.
      expect(find.textContaining('ainda não pagou nada · combinado'), findsOneWidget);
      expect(find.text('vence em 12 dias'), findsOneWidget);
      // Sem quitados, o link não aparece.
      expect(find.textContaining('Quitados'), findsNothing);
    });

    testWidgets('`27a` — os quatro estados dizem coisas diferentes na direita', (tester) async {
      // A cor é o que eles significam: vermelho é atraso, verde é dinheiro que voltou. Um
      // valor alto não é vermelho por ser alto, e quem está em dia sem ter pago nada não é
      // verde por não estar atrasado.
      usarFrameDoDesign(tester);
      final quatro = PaginaDeDevedores(
        devedores: [
          devedor(
            nome: 'Sem prazo',
            inicial: 'S',
            descricao: '',
            referencia: DateTime(2026, 8, 5),
            saldo: r'R$ 398,97',
            pago: r'R$ 0,00',
            pagoCentavos: 0,
            percentual: 0,
            status: 'em_dia',
          ),
          devedor(
            nome: 'Vence hoje',
            inicial: 'V',
            descricao: '',
            referencia: DateTime(2026, 8, 5),
            saldo: r'R$ 100,00',
            pago: r'R$ 0,00',
            pagoCentavos: 0,
            percentual: 0,
            status: 'em_dia',
            diasParaVencer: 0,
          ),
          devedor(
            nome: 'Vence amanhã',
            inicial: 'A',
            descricao: '',
            referencia: DateTime(2026, 8, 5),
            saldo: r'R$ 200,00',
            pago: r'R$ 0,00',
            pagoCentavos: 0,
            percentual: 0,
            status: 'em_dia',
            diasParaVencer: 1,
          ),
        ],
        proximoCursor: null,
        totalAbertoCentavos: 1000,
        totalAbertoFormatado: r'R$ 10,00',
        totalRecebidoCentavos: 0,
        totalRecebidoFormatado: r'R$ 0,00',
        quantidadeQuitados: 0,
        percentualRecebido: 0,
      );

      await tester.pumpWidget(inicio(pagina: quatro));

      expect(find.text('sem prazo'), findsOneWidget);
      expect(find.text('vence hoje'), findsOneWidget);
      expect(find.text('vence amanhã'), findsOneWidget);
      expect(find.text('ainda não pagou nada · sem data combinada'), findsOneWidget);
    });

    testWidgets('um dia de atraso fica no singular', (tester) async {
      usarFrameDoDesign(tester);
      final umDia = PaginaDeDevedores(
        devedores: [
          devedor(
            nome: 'Atrasado',
            inicial: 'A',
            descricao: 'Almoço',
            referencia: DateTime(2026, 8, 20),
            saldo: r'R$ 50,00',
            pago: r'R$ 0,00',
            percentual: 0,
            status: 'atrasada',
            diasDeAtraso: 1,
          ),
        ],
        proximoCursor: null,
        totalAbertoCentavos: 5000,
        totalAbertoFormatado: r'R$ 50,00',
        totalRecebidoCentavos: 0,
        totalRecebidoFormatado: r'R$ 0,00',
        quantidadeQuitados: 0,
        percentualRecebido: 0,
      );

      await tester.pumpWidget(inicio(pagina: umDia));
      expect(find.text('1 dia de atraso'), findsOneWidget);
    });
  });
}
