import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/icones.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/detalhe.dart' show FaixaDoDesfazer;
import 'package:medeve/design/componentes/quitados.dart';
import 'package:medeve/design/componentes/valor.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve/telas/dividas/sheet_compartilhar.dart';
import 'package:medeve/telas/quitados/tela_quitados.dart';
import 'package:medeve_api/api.dart';

import '../apoio/fontes.dart';
import 'inicio_test.dart' show devedor;

void usarFrameDoDesign(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

/// O Rafael do retrato canônico: único quitado.
DevedorNaLista get rafael => devedor(
  nome: 'Rafael Costa',
  inicial: 'R',
  descricao: 'Ingresso do show',
  referencia: DateTime(2026, 8, 20),
  saldo: r'R$ 0,00',
  pago: r'R$ 200,00',
  percentual: 100,
  status: 'quitada',
);

final hoje = DateTime(2026, 9, 5);

/// A cor com que o valor de dentro de [dono] é **pintado**.
///
/// `ValorGrande` monta um `Text.rich`, e o que interessa é o estilo que chega ao `RichText`:
/// lido do argumento do construtor, o gate continuava verde com a cor apagada lá dentro.
Color? corPintadaDe(WidgetTester tester, Finder dono) {
  final rich = tester.widget<RichText>(
    find.descendant(
      of: find.descendant(of: dono, matching: find.byType(ValorGrande)),
      matching: find.byType(RichText),
    ),
  );
  return (rich.text as TextSpan).style?.color;
}

/// `27e` — a segunda pessoa do retrato, para a lista ter dois meses e dois grupos.
DevedorNaLista get bianca => devedor(
  nome: 'Bianca Andrade',
  inicial: 'B',
  descricao: 'Peças da bicicleta',
  referencia: DateTime(2026, 9, 1),
  saldo: r'R$ 0,00',
  pago: r'R$ 1.200,00',
  percentual: 100,
  status: 'quitada',
  pagamentos: 3,
);

Widget tela({
  EstadoDoInicio estado = EstadoDoInicio.comDados,
  List<DevedorNaLista>? quitados,
  String totalPagoFormatado = r'R$ 200,00',
  int totalPagoCentavos = 20000,
  int quantidadeDeDividas = 1,
  DateTime? desde,
  bool semInternet = false,
  int falhasSeguidas = 0,
  ValueChanged<DevedorNaLista>? aoAbrirDevedor,
  VoidCallback? aoVoltar,
  VoidCallback? aoTentarDeNovo,
  List<QuitacaoNosQuitados> quitacoes = const [],
  ValueChanged<String>? aoDesfazerQuitacao,
}) {
  return MaterialApp(
    theme: construirTema(),
    home: TelaQuitados(
      estado: estado,
      hoje: hoje,
      quitados: quitados ?? (estado == EstadoDoInicio.comDados ? [rafael] : const []),
      totalPagoFormatado: totalPagoFormatado,
      totalPagoCentavos: totalPagoCentavos,
      quantidadeDeDividas: quantidadeDeDividas,
      desde: desde ?? DateTime(2026, 8, 20),
      semInternet: semInternet,
      falhasSeguidas: falhasSeguidas,
      aoAbrirDevedor: aoAbrirDevedor ?? (_) {},
      aoVoltar: aoVoltar ?? () {},
      aoTentarDeNovo: aoTentarDeNovo ?? () {},
      quitacoes: quitacoes,
      aoDesfazerQuitacao: aoDesfazerQuitacao,
    ),
  );
}

/// `52k` — a quitação de quem tem o [devedorId], que ainda pode ser desfeita.
QuitacaoNosQuitados quitacao(String devedorId) => QuitacaoNosQuitados(
  journalId: 'j-$devedorId',
  expiraEm: DateTime.utc(2026, 8, 27, 13, 35),
  devedorId: devedorId,
);

void main() {
  // Sem as fontes reais toda medida de largura vira ficção: quem afirma que algo cabe mede com
  // a fonte que vai para o aparelho.
  setUpAll(carregarFontes);

  group('27e — Quitados', () {
    testWidgets('traz o título, o topo e o card do desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Quitados'), findsOneWidget);
      expect(find.text('Já voltou pra mim, ao todo'), findsOneWidget);
      expect(
        find.text('1 dívida acertada desde agosto. Ninguém aqui aparece na lista principal.'),
        findsOneWidget,
      );

      expect(find.text('Rafael Costa'), findsOneWidget);
      // A observação ganha a linha inteira embaixo, e a contagem de pagamentos entra nela.
      expect(find.text('Ingresso do show · 1 pagamento · quitado em 20/08'), findsOneWidget);
      expect(find.textContaining(r'R$ 200', findRichText: true), findsWidgets);
      // O ✓ do avatar e o do topo não são o mesmo widget: aqui basta que ele exista no card.
      expect(find.byIcon(Icones.confirmado.desenho), findsOneWidget);
    });

    testWidgets('RN-183 — o total do topo vem do servidor, com centavo e em verde', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        tela(totalPagoFormatado: r'R$ 19.498,87', totalPagoCentavos: 1949887),
      );

      final valor = tester.widget<ValorGrande>(
        find.descendant(of: find.byType(TopoDosQuitados), matching: find.byType(ValorGrande)),
      );
      expect(valor.formatado, r'R$ 19.498,87');
      // Seis dígitos: o topo abre em 30 e só desce a partir do sétimo (RN-181).
      expect(valor.tamanho, 30);
      // A cor **pintada**, e não o argumento: lido do construtor, o gate ficava verde mesmo com
      // o `color:` apagado lá dentro.
      expect(corPintadaDe(tester, find.byType(TopoDosQuitados)), paletaClara.acao);
    });

    testWidgets('RN-184 — o cartão de quitado não tem barra de progresso', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      // Cem por cento em toda linha da lista não informa nada, e o espaço vai para a
      // observação, que aqui tem a linha inteira.
      expect(find.byType(BarraDeProgresso), findsNothing);
      final nome = tester.getRect(find.text('Rafael Costa'));
      final contexto = tester.getRect(
        find.text('Ingresso do show · 1 pagamento · quitado em 20/08'),
      );
      expect(contexto.top, greaterThanOrEqualTo(nome.bottom));
      expect(contexto.left, lessThan(nome.left));
    });

    testWidgets('RN-184 — o valor do quitado é verde, porque é dinheiro que voltou', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(corPintadaDe(tester, find.byType(CardDeQuitado)), paletaClara.acao);
    });

    testWidgets('a lista agrupa por mês, e o ano só aparece quando não é o de hoje', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final deSetembro = devedor(
        nome: 'Bianca Andrade',
        inicial: 'B',
        descricao: 'Peças da bicicleta',
        referencia: DateTime(2026, 9, 1),
        saldo: r'R$ 0,00',
        pago: r'R$ 1.200,00',
        percentual: 100,
        status: 'quitada',
        pagamentos: 3,
      );
      final doAnoPassado = devedor(
        nome: 'Tio Zé do Mercado',
        inicial: 'T',
        descricao: 'Feira da semana',
        referencia: DateTime(2025, 8, 27),
        saldo: r'R$ 0,00',
        pago: r'R$ 80,00',
        percentual: 100,
        status: 'quitada',
      );

      await tester.pumpWidget(tela(quitados: [deSetembro, rafael, doAnoPassado]));

      expect(find.text('SETEMBRO'), findsOneWidget);
      expect(find.text('AGOSTO'), findsOneWidget);
      // Sem o ano, "agosto" e "agosto de 2025" cairiam no mesmo grupo.
      expect(find.text('AGOSTO DE 2025'), findsOneWidget);
      expect(find.text('Peças da bicicleta · 3 pagamentos · quitado em 01/09'), findsOneWidget);

      // Cada rótulo abre o seu grupo, na ordem que a API mandou.
      expect(
        tester.getTopLeft(find.text('SETEMBRO')).dy,
        lessThan(tester.getTopLeft(find.text('Bianca Andrade')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Bianca Andrade')).dy,
        lessThan(tester.getTopLeft(find.text('AGOSTO')).dy),
      );
      expect(
        tester.getTopLeft(find.text('AGOSTO')).dy,
        lessThan(tester.getTopLeft(find.text('AGOSTO DE 2025')).dy),
      );
    });

    testWidgets('RN-180 — nome longo e valor grande cabem na linha do cartão', (tester) async {
      // 360dp com a fonte grande do sistema, com as fontes reais: num `Row`, filho não-flexível
      // recebe largura infinita e o `scaleDown` do valor não encolhe nada — a linha estourava
      // com as listras amarelas e o valor cortado.
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final rico = devedor(
        nome: 'Construtora Horizonte Empreendimentos',
        inicial: 'C',
        descricao: 'Reforma inteira da casa, material e mão de obra',
        referencia: DateTime(2026, 8, 20),
        saldo: r'R$ 0,00',
        pago: r'R$ 982.654,32',
        percentual: 100,
        status: 'quitada',
        pagamentos: 12,
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(360, 800), textScaler: TextScaler.linear(1.3)),
          child: MaterialApp(
            theme: construirTema(),
            // Uma faixa estreita de propósito: é onde se vê se o valor cede ou transborda.
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  // Estreita de propósito: é aqui que se vê se o valor cede antes de esmagar
                  // o nome. Numa faixa larga a asserção passaria sozinha.
                  width: 220,
                  child: CardDeQuitado(
                    nome: rico.nome,
                    valorFormatado: rico.totalPagoFormatado,
                    linhaDeContexto: 'Reforma · 12 pagamentos · quitado em 20/08',
                    aoTocar: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final cartao = tester.getRect(find.byType(CardDeQuitado));
      final noCartao = find.descendant(
        of: find.byType(CardDeQuitado),
        matching: find.byType(ValorGrande),
      );
      expect(tester.getRect(noCartao).right, lessThanOrEqualTo(cartao.right));
      // Quem cede é o nome: o valor só encolhe quando o que sobra da linha já não daria nem
      // para o pedaço mínimo de nome. Com o maior valor que RN-021 permite e a fonte grande do
      // sistema, o dinheiro sai inteiro e o nome trunca.
      final linha = cartao.width - 2 * 16 - 36 - 2 * 12;
      expect(tester.getRect(noCartao).width, lessThanOrEqualTo(linha - 56 + 0.5));
      expect(tester.getRect(find.text(rico.nome)).width, greaterThan(50));
    });

    testWidgets('com duas dívidas acertadas, a linha conta as dívidas em vez da observação', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final duas = devedor(
        nome: 'Ana Paula',
        inicial: 'A',
        descricao: 'Reforma',
        referencia: DateTime(2026, 8, 20),
        saldo: r'R$ 0,00',
        pago: r'R$ 400,00',
        percentual: 100,
        status: 'quitada',
        pagamentos: 2,
        dividas: 2,
      );

      await tester.pumpWidget(tela(quitados: [duas]));

      // "Reforma · 2 pagamentos" dizia que a Reforma teve dois pagamentos, quando o segundo era
      // da outra dívida: a observação é de uma, a contagem é de todas.
      expect(find.text('2 dívidas · 2 pagamentos · quitado em 20/08'), findsOneWidget);
      expect(find.textContaining('Reforma'), findsNothing);
    });

    testWidgets('duas pessoas do mesmo mês ficam sob um rótulo só', (tester) async {
      usarFrameDoDesign(tester);
      final tambemDeAgosto = devedor(
        nome: 'Patrícia Nascimento',
        inicial: 'P',
        descricao: 'Conserto do carro',
        referencia: DateTime(2026, 8, 12),
        saldo: r'R$ 0,00',
        pago: r'R$ 2.340,50',
        percentual: 100,
        status: 'quitada',
        pagamentos: 5,
      );

      await tester.pumpWidget(tela(quitados: [rafael, tambemDeAgosto]));

      // Um rótulo por mês, e não um por cartão: repetido, ele deixaria de agrupar.
      expect(find.text('AGOSTO'), findsOneWidget);
      expect(find.byType(CardDeQuitado), findsNWidgets(2));
      expect(
        tester.getTopLeft(find.text('AGOSTO')).dy,
        lessThan(tester.getTopLeft(find.text('Rafael Costa')).dy),
      );
    });

    testWidgets('com várias dívidas acertadas, a frase do topo conta todas', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(quantidadeDeDividas: 12, desde: DateTime(2026, 4, 2)));

      expect(
        find.text('12 dívidas acertadas desde abril. Ninguém aqui aparece na lista principal.'),
        findsOneWidget,
      );
    });

    testWidgets('o rodapé convida a emprestar de novo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(
        find.text('Emprestou de novo? Toque no nome pra abrir uma nova dívida.'),
        findsOneWidget,
      );
    });

    testWidgets('tocar no card abre a pessoa', (tester) async {
      usarFrameDoDesign(tester);
      DevedorNaLista? aberto;
      await tester.pumpWidget(tela(aoAbrirDevedor: (d) => aberto = d));

      await tester.tap(find.bySemanticsLabel(RegExp('^Rafael Costa,')));
      expect(aberto?.nome, 'Rafael Costa');
    });

    testWidgets('a seta volta', (tester) async {
      usarFrameDoDesign(tester);
      var voltou = false;
      await tester.pumpWidget(tela(aoVoltar: () => voltou = true));

      await tester.tap(find.bySemanticsLabel('Voltar'));
      expect(voltou, isTrue);
    });

    testWidgets('devedor sem observação mostra só a data', (tester) async {
      usarFrameDoDesign(tester);
      final semObs = devedor(
        nome: 'Ana',
        inicial: 'R',
        descricao: '',
        referencia: DateTime(2026, 7, 5),
        saldo: r'R$ 0,00',
        pago: r'R$ 90,00',
        percentual: 100,
        status: 'quitada',
      );

      await tester.pumpWidget(tela(quitados: [semObs]));
      expect(find.text('1 pagamento · quitado em 05/07'), findsOneWidget);
    });

    testWidgets('vários quitados aparecem separados, do mais recente ao mais antigo', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      final antigo = devedor(
        nome: 'Bianca Ramos',
        inicial: 'R',
        descricao: 'Uber',
        referencia: DateTime(2026, 3, 12),
        saldo: r'R$ 0,00',
        pago: r'R$ 40,00',
        percentual: 100,
        status: 'quitada',
      );

      await tester.pumpWidget(tela(quitados: [rafael, antigo]));

      expect(find.byType(CardDeQuitado), findsNWidgets(2));
      expect(find.text('Uber · 1 pagamento · quitado em 12/03'), findsOneWidget);

      // A ordem é a que a API mandou, e a tela desenha nela: o mais recente em cima.
      expect(
        tester.getTopLeft(find.text('Rafael Costa')).dy,
        lessThan(tester.getTopLeft(find.text('Bianca Ramos')).dy),
      );
    });

    testWidgets('lista vazia mostra o convite, sem o rodapé', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(quitados: const []));

      expect(find.text('Ninguém quitou ainda'), findsOneWidget);
      expect(find.textContaining('Emprestou de novo?'), findsNothing);
      expect(find.byType(CardDeQuitado), findsNothing);
      // Sem ninguém na lista, o topo não mostra um total de nada.
      expect(find.byType(TopoDosQuitados), findsNothing);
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
    });

    testWidgets('erro reaproveita 1m', (tester) async {
      usarFrameDoDesign(tester);
      var tentou = false;
      await tester.pumpWidget(
        tela(estado: EstadoDoInicio.erro, falhasSeguidas: 2, aoTentarDeNovo: () => tentou = true),
      );

      expect(find.text('Ops, algo deu errado'), findsOneWidget);
      expect(find.text('Falar com o suporte'), findsOneWidget);
      await tester.tap(find.text('Tentar de novo'));
      expect(tentou, isTrue);
    });

    testWidgets('sem internet tem o texto próprio', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(estado: EstadoDoInicio.erro, semInternet: true));
      expect(find.text('Você está sem internet'), findsOneWidget);
    });
  });

  group('25c — o arquivo pronto', () {
    Widget sheet({
      bool gerando = false,
      String formato = 'PDF',
      VoidCallback? aoMandar,
      VoidCallback? aoSalvar,
    }) {
      return MaterialApp(
        theme: construirTema(),
        home: Scaffold(
          body: SheetDeCompartilhar(
            nomeDoArquivo: 'Carlos-Silva-historico.pdf',
            resumo: '2 dívidas · 3 pagamentos · gerado agora',
            formato: formato,
            gerando: gerando,
            aoCompartilhar: aoMandar ?? () {},
            aoSalvarNoCelular: aoSalvar ?? () {},
          ),
        ),
      );
    }

    testWidgets('mostra o arquivo e as duas saídas', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(sheet());

      expect(find.text('Compartilhar histórico'), findsOneWidget);
      expect(find.text('Carlos-Silva-historico.pdf'), findsOneWidget);
      expect(find.text('2 dívidas · 3 pagamentos · gerado agora'), findsOneWidget);
      expect(find.text('PDF'), findsOneWidget);
      expect(find.text('Compartilhar'), findsOneWidget);
      expect(find.text('Salvar no celular'), findsOneWidget);
    });

    testWidgets('as duas saídas chamam quem deve', (tester) async {
      usarFrameDoDesign(tester);
      var mandou = false;
      var salvou = false;
      await tester.pumpWidget(sheet(aoMandar: () => mandou = true, aoSalvar: () => salvou = true));

      await tester.tap(find.text('Compartilhar'));
      await tester.tap(find.text('Salvar no celular'));
      expect(mandou, isTrue);
      expect(salvou, isTrue);
    });

    testWidgets('enquanto gera, os botões não respondem', (tester) async {
      usarFrameDoDesign(tester);
      var mandou = false;
      var salvou = false;
      await tester.pumpWidget(
        sheet(gerando: true, aoMandar: () => mandou = true, aoSalvar: () => salvou = true),
      );

      // `11b` — o spinner é o mesmo de todo botão do app: 20 de lado, traço 3, e **antes** do
      // rótulo.
      final spinner = find.byType(CircularProgressIndicator);
      expect(spinner, findsOneWidget);
      expect(tester.getSize(spinner), const Size(20, 20));
      expect(tester.widget<CircularProgressIndicator>(spinner).strokeWidth, 3);
      expect(
        tester.getTopLeft(spinner).dx,
        lessThan(tester.getTopLeft(find.text('Compartilhar')).dx),
      );

      await tester.tap(find.text('Compartilhar'));
      await tester.tap(find.text('Salvar no celular'));
      expect(mandou, isFalse);
      expect(salvou, isFalse);
    });

    testWidgets('CSV é o outro formato que o Pro libera', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(sheet(formato: 'CSV'));
      expect(find.text('CSV'), findsOneWidget);
    });

    testWidgets('o arquivo é anunciado inteiro ao leitor de tela', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(sheet());

      expect(
        find.bySemanticsLabel(
          'PDF: Carlos-Silva-historico.pdf. 2 dívidas · 3 pagamentos · gerado agora',
        ),
        findsOneWidget,
      );
    });
  });

  group('52k — o "Desfazer quitação" no cartão da pessoa', () {
    testWidgets('a faixa vai só no cartão de quem acabou de entrar, e desfaz a dela', (
      tester,
    ) async {
      final desfeitos = <String>[];
      await tester.pumpWidget(
        tela(
          quitados: [bianca, rafael],
          quitacoes: [quitacao(bianca.id)],
          aoDesfazerQuitacao: desfeitos.add,
        ),
      );

      final cartoes = tester.widgetList<CardDeQuitado>(find.byType(CardDeQuitado)).toList();
      expect([for (final c in cartoes) c.aoDesfazerQuitacao != null], [true, false]);
      expect(find.text('Quitado agora'), findsOneWidget);
      await tester.tap(find.text('Desfazer quitação'));
      expect(desfeitos, ['j-${bianca.id}']);
      // O comando de voz acha o botão pelo que aparece nele.
      expect(find.bySemanticsLabel('Desfazer quitação de Bianca Andrade'), findsOneWidget);
    });

    testWidgets('a faixa é zona sem ação: fora do botão, o toque não abre a pessoa', (
      tester,
    ) async {
      final abertos = <String>[];
      final desfeitos = <String>[];
      await tester.pumpWidget(
        tela(
          quitados: [bianca],
          quitacoes: [quitacao(bianca.id)],
          aoAbrirDevedor: (d) => abertos.add(d.nome),
          aoDesfazerQuitacao: desfeitos.add,
        ),
      );

      await tester.tap(find.text('Quitado agora'));
      await tester.pump();
      expect(abertos, isEmpty);
      expect(desfeitos, isEmpty);

      // Fora da faixa, o cartão abre a pessoa, como sempre.
      await tester.tap(find.text('Bianca Andrade'));
      expect(abertos, ['Bianca Andrade']);
    });

    testWidgets('segurar a faixa não acende o cartão, e ela não é parada do teclado', (
      tester,
    ) async {
      await tester.pumpWidget(
        tela(quitados: [bianca], quitacoes: [quitacao(bianca.id)], aoDesfazerQuitacao: (_) {}),
      );

      final dedo = await tester.startGesture(tester.getCenter(find.text('Quitado agora')));
      await tester.pump(const Duration(milliseconds: 250));
      final material = Material.of(tester.element(find.text('Bianca Andrade')));
      // ignore: avoid_dynamic_calls
      final tintas = ((material as dynamic).debugInkFeatures as List<InkFeature>?) ?? const [];
      for (final tinta in tintas) {
        // ignore: avoid_dynamic_calls
        expect(((tinta as dynamic).color as Color).a, 0, reason: 'o cartão acendeu');
      }
      await dedo.up();

      // Paradas do teclado no cartão: ele e o botão — não a faixa.
      final focaveis = tester
          .widgetList<Focus>(
            find.descendant(of: find.byType(CardDeQuitado), matching: find.byType(Focus)),
          )
          .where((f) => f.canRequestFocus);
      expect(focaveis, hasLength(2));
    });

    testWidgets('sem quem desfaça, nenhum cartão ganha a faixa', (tester) async {
      await tester.pumpWidget(tela(quitados: [bianca], quitacoes: [quitacao(bianca.id)]));
      expect(find.byType(FaixaDoDesfazer), findsNothing);
    });

    testWidgets('`52m` — só a barra é fixa: o total rola, e o degradê avisa que há mais', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(360, 640), textScaler: TextScaler.linear(1.3)),
          child: tela(
            quitados: [bianca, rafael, bianca, rafael],
            quitacoes: [quitacao(bianca.id)],
            aoDesfazerQuitacao: (_) {},
          ),
        ),
      );
      await tester.pump();

      final degrade = find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).gradient != null,
      );
      expect(degrade, findsOneWidget);
      final topo = tester.getTopLeft(find.byType(TopoDosQuitados)).dy;
      await tester.drag(find.byType(ListView), const Offset(0, -60));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(TopoDosQuitados)).dy, lessThan(topo));
      // No fim da lista, não há mais o que avisar.
      await tester.drag(find.byType(ListView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(degrade, findsNothing);
    });
  });
}
