import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/formulario.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/dividas/tela_nova_divida.dart';

import '../apoio/erro_de_campo.dart';

final hoje = DateTime(2026, 8, 27);

void usarFrameDoDesign(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

/// Sem `const`: em contexto const o construtor é avaliado em tempo de compilação e some da
/// medição de cobertura.
final carlos = DevedorReconhecido(
  id: '1',
  nome: 'Carlos Silva',
  inicial: 'C',
  status: StatusVisual.atrasada,
  aviso:
      'Carlos já te deve R\$ 450 (conserto do carro, atrasada). '
      'A nova entra na mesma lista.',
  destaqueDoAviso: r'R$ 450',
);

Widget tela({
  DevedorReconhecido? reconhecido,
  String nomeInicial = '',
  String? descricaoInicial,
  String? erroDoServidor,
  String? campoComErro,
  bool enviando = false,
  ValueChanged<DadosDaNovaDivida>? aoSalvar,
  VoidCallback? aoVoltar,
  VoidCallback? aoEscolherContato,
  Future<DateTime?> Function(DateTime?, DateTime, DateTime)? aoEscolherData,
}) {
  return MaterialApp(
    theme: construirTema(),
    home: TelaNovaDivida(
      hoje: hoje,
      reconhecido: reconhecido,
      // No app, reconhecer vem de digitar: o nome está no campo.
      nomeInicial: reconhecido?.nome ?? nomeInicial,
      descricaoInicial: descricaoInicial,
      erroDoServidor: erroDoServidor,
      campoComErro: campoComErro,
      enviando: enviando,
      aoSalvar: aoSalvar ?? (_) {},
      aoVoltar: aoVoltar ?? () {},
      aoEscolherContato: aoEscolherContato ?? () {},
      aoEscolherData: aoEscolherData ?? (_, __, ___) async => null,
    ),
  );
}

void main() {
  group('1g — nova dívida', () {
    testWidgets('`1g` — os cinco campos aparecem juntos, a observação inclusive', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Quem pegou emprestado?'), findsOneWidget);
      expect(find.text('Quanto emprestei?'), findsOneWidget);
      expect(find.text('Quando emprestei'), findsOneWidget);
      expect(find.text('Vai pagar até'), findsOneWidget);
      // Era um link "+ Adicionar observação" que expandia: escondida, quase ninguém contava
      // para que o dinheiro tinha ido.
      expect(find.text('Observação'), findsOneWidget);
      expect(find.textContaining('Adicionar observação'), findsNothing);
    });

    testWidgets('a seta volta', (tester) async {
      usarFrameDoDesign(tester);
      var voltou = false;
      await tester.pumpWidget(tela(aoVoltar: () => voltou = true));

      await tester.tap(find.bySemanticsLabel('Voltar'));
      expect(voltou, isTrue);
    });
  });

  group('1g — validação', () {
    testWidgets('nome vazio e valor zero só reclamam no envio', (tester) async {
      usarFrameDoDesign(tester);
      var salvou = false;
      await tester.pumpWidget(tela(aoSalvar: (_) => salvou = true));

      // `11b` — nada de erro enquanto digita.
      await tester.enterText(find.byType(TextField).first, ' ');
      await tester.pump();
      expect(find.text('Digite o nome de quem pegou emprestado'), findsNothing);

      await tester.tap(find.text('Salvar dívida'));
      await tester.pump();

      expect(find.text('Digite o nome de quem pegou emprestado'), findsOneWidget);
      expect(find.text('Digite um valor maior que zero'), findsOneWidget);
      expect(salvou, isFalse);
    });

    testWidgets('com nome e valor, salva os dados certos', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaNovaDivida? enviados;
      await tester.pumpWidget(tela(aoSalvar: (d) => enviados = d));

      await tester.enterText(find.byType(TextField).first, '  Carlos Silva ');
      await tester.enterText(find.byType(TextField).at(1), '60000');
      await tester.tap(find.text('Salvar dívida'));
      await tester.pump();

      expect(enviados?.nome, 'Carlos Silva');
      expect(enviados?.valorCentavos, 60000);
      expect(enviados?.emprestadoEm, hoje);
      expect(enviados?.venceEm, isNull);
      expect(enviados?.descricao, isNull);
    });

    testWidgets('observação em branco vira nula', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaNovaDivida? enviados;
      await tester.pumpWidget(tela(descricaoInicial: '   ', aoSalvar: (d) => enviados = d));

      await tester.enterText(find.byType(TextField).first, 'Ana');
      await tester.enterText(find.byType(TextField).at(1), '1000');
      await tester.tap(find.text('Salvar dívida'));
      await tester.pump();

      expect(enviados?.descricao, isNull);
    });

    testWidgets('vencimento antes do empréstimo é recusado', (tester) async {
      usarFrameDoDesign(tester);
      var salvou = false;
      await tester.pumpWidget(
        tela(
          aoSalvar: (_) => salvou = true,
          aoEscolherData: (atual, primeira, ultima) async => DateTime(2026, 1, 1),
        ),
      );

      await tester.enterText(find.byType(TextField).first, 'Ana');
      await tester.enterText(find.byType(TextField).at(1), '1000');
      await tester.tap(find.bySemanticsLabel(RegExp('^Vai pagar até')).last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Salvar dívida'));
      await tester.pump();

      expect(find.text('A data de pagamento não pode ser antes do empréstimo'), findsOneWidget);
      expect(salvou, isFalse);
    });

    testWidgets('erro do servidor aparece embaixo do campo indicado', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        tela(erroDoServidor: 'A data não pode estar no futuro', campoComErro: 'emprestado_em'),
      );

      conferirErroSobOCampo(
        tester,
        rotulo: 'Quando emprestei',
        mensagem: 'A data não pode estar no futuro',
        // A observação de `1g` começa fechada, atrás de "Adicionar observação".
        outrosCampos: const ['Quem pegou emprestado?', 'Quanto emprestei?'],
      );
    });

    testWidgets('o envio mostra o spinner no botão', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(enviando: true));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Salvar dívida'), findsOneWidget);
    });
  });

  group('27d — a régua do `t27` no formulário', () {
    /// Digita nome e valor, que é o que faz a prévia nascer.
    Future<void> preencher(
      WidgetTester tester, {
      String nome = 'Construtora Horizonte',
      String centavos = '99999999',
    }) async {
      await tester.enterText(find.byType(TextField).first, nome);
      await tester.enterText(find.byType(TextField).at(1), centavos);
      await tester.pumpAndSettle();
    }

    testWidgets('"VAI FICAR ASSIM" resume o que vai ser salvo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      // Com o formulário em branco não há o que resumir.
      expect(find.text('VAI FICAR ASSIM'), findsNothing);

      await preencher(tester);

      expect(find.text('VAI FICAR ASSIM'), findsOneWidget);
      final previa = tester.widget<PreviaDaDivida>(find.byType(PreviaDaDivida));
      expect(previa.antes, 'Construtora Horizonte te deve ');
      // RN-179 — o dinheiro de uma pessoa sai com o centavo, aqui inclusive.
      expect(previa.valor, r'R$ 999.999,99');
      expect(previa.depois, ', emprestados hoje, sem prazo pra pagar.');
    });

    testWidgets('com prazo escolhido, a frase troca de final', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(aoEscolherData: (_, __, ___) async => DateTime(2026, 5, 5)));
      await preencher(tester);

      await tester.tap(find.bySemanticsLabel(RegExp('^Vai pagar até:')).last);
      await tester.pumpAndSettle();

      final previa = tester.widget<PreviaDaDivida>(find.byType(PreviaDaDivida));
      expect(previa.depois, ', emprestados hoje, pra pagar até 05/05/2026.');
    });

    testWidgets('só o valor vai em negrito, e a frase inteira é anunciada', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());
      await preencher(tester);

      final rich = tester.widget<RichText>(
        find.descendant(of: find.byType(PreviaDaDivida), matching: find.byType(RichText)).last,
      );
      // `Text.rich` embrulha o span que recebeu: o estilo da tela fica na casca, e os três
      // pedaços da frase são filhos dele.
      final partes = ((rich.text as TextSpan).children!.first as TextSpan).children!;
      expect(partes.map((p) => p.toPlainText()).join(), contains(r'R$ 999.999,99'));
      expect((partes[1] as TextSpan).style?.fontWeight, FontWeight.w700);
      expect((partes.first as TextSpan).style?.fontWeight, isNot(FontWeight.w700));
      expect(
        find.bySemanticsLabel(
          'Vai ficar assim: Construtora Horizonte te deve R\$ 999.999,99, '
          'emprestados hoje, sem prazo pra pagar.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('RN-181 — o dinheiro sai em 26 com os centavos a 60%, sem quebrar', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());
      await preencher(tester);

      final rich = tester.widget<RichText>(
        find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText().startsWith(r'R$ 999.999'),
        ),
      );
      final partes = ((rich.text as TextSpan).children!.first as TextSpan).children!;
      expect(partes.first.style?.fontSize, 26);
      expect(partes.last.toPlainText(), ',99');
      // 60% do valor, como em toda parte: `27d` escreve 17 (65%), e uma proporção que muda de
      // tela em tela deixa de ser regra.
      expect(partes.last.style?.fontSize, closeTo(26 * 0.6, 0.01));
      // Uma linha só: "R\$ 999.999,99" partido em duas vira dois números.
      expect(rich.maxLines, 1);
      expect(rich.softWrap, isFalse);
    });

    testWidgets('RN-180 — o nome tem a linha menos os 72dp do botão Contatos', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      final contatos = tester.getRect(find.byType(BotaoDeContatos));
      expect(contatos.width, 72);
      // E fecha com o campo ao lado: os dois têm raio 16 e ficam encostados, então um degrau de
      // um ponto na base aparece.
      expect(
        contatos.height,
        closeTo(tester.getRect(find.byType(MolduraDeCampo).first).height, 0.5),
      );

      final campo = tester.getRect(find.byType(TextField).first);
      // O que sobra da linha, tirando o botão e o respiro entre os dois.
      expect(campo.right, lessThanOrEqualTo(contatos.left));
      expect(contatos.left - campo.right, lessThan(40));
    });

    testWidgets('a observação nasce com três linhas', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      final observacao = tester.widget<TextField>(find.byType(TextField).last);
      // Uma linha só entregava "reforma inteira da casa, material e mão de…" ao banco: a pessoa
      // parava de escrever quando o texto sumia da vista.
      expect(observacao.minLines, 3);
      expect(observacao.maxLines, 3);
    });
  });

  group('1g — datas', () {
    testWidgets('escolher a data de empréstimo troca o texto', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(aoEscolherData: (_, __, ___) async => DateTime(2026, 6, 2)));

      await tester.tap(find.bySemanticsLabel(RegExp('^Quando emprestei')).last);
      await tester.pumpAndSettle();

      expect(find.text('02/06/2026'), findsOneWidget);
      expect(find.text('Hoje, 27/08'), findsNothing);
    });

    testWidgets('desistir do seletor mantém a data que já estava escolhida', (tester) async {
      usarFrameDoDesign(tester);
      DateTime? aDevolver = DateTime(2026, 8, 20);
      await tester.pumpWidget(tela(aoEscolherData: (_, __, ___) async => aDevolver));

      // Primeiro escolhe uma data diferente de hoje — sem isso, "não mudou nada" seria só o
      // estado inicial de volta, e o teste passaria com o cancelamento zerando tudo.
      await tester.tap(find.bySemanticsLabel(RegExp('^Quando emprestei')).last);
      await tester.pumpAndSettle();
      expect(find.text('20/08/2026'), findsOneWidget);

      // Agora abre e desiste: a data escolhida continua lá.
      aDevolver = null;
      await tester.tap(find.bySemanticsLabel(RegExp('^Quando emprestei')).last);
      await tester.pumpAndSettle();
      expect(find.text('20/08/2026'), findsOneWidget);
      expect(find.text('Hoje, 27/08'), findsNothing);
    });

    testWidgets('escolher o vencimento tira o convite cinza', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaNovaDivida? enviados;
      await tester.pumpWidget(
        tela(
          aoSalvar: (d) => enviados = d,
          aoEscolherData: (_, __, ___) async => DateTime(2026, 9, 15),
        ),
      );

      await tester.tap(find.bySemanticsLabel(RegExp('^Vai pagar até')).last);
      await tester.pumpAndSettle();
      expect(find.text('15/09/2026'), findsOneWidget);
      expect(find.text('Sem prazo'), findsNothing);

      await tester.enterText(find.byType(TextField).first, 'Ana');
      await tester.enterText(find.byType(TextField).at(1), '1000');
      await tester.tap(find.text('Salvar dívida'));
      await tester.pump();
      expect(enviados?.venceEm, DateTime(2026, 9, 15));
    });
  });

  group('7a — o app reconhece quem já deve', () {
    testWidgets('mostra a pessoa, o aviso âmbar e o botão com o nome dela', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(reconhecido: carlos));

      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text('C'), findsOneWidget);
      expect(find.textContaining('já te deve', findRichText: true), findsOneWidget);
      expect(find.text('Adicionar às dívidas de Carlos'), findsOneWidget);
      expect(find.text('Salvar dívida'), findsNothing);
    });

    testWidgets('o nome continua editável; só os contatos saem', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(reconhecido: carlos));

      expect(find.bySemanticsLabel('Escolher dos contatos'), findsNothing);
      final nome = find.widgetWithText(TextField, 'Carlos Silva');
      expect(nome, findsOneWidget);
      expect(tester.widget<TextField>(nome).style?.fontWeight, FontWeight.w600);
    });

    testWidgets('a observação já vem preenchida quando o Téo ouviu para que era', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(reconhecido: carlos, descricaoInicial: 'Lanche'));

      expect(find.text('Observação'), findsOneWidget);
      expect(find.text('Lanche'), findsOneWidget);
    });

    testWidgets('salva usando o nome do reconhecido, sem exigir digitação', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaNovaDivida? enviados;
      await tester.pumpWidget(
        tela(reconhecido: carlos, descricaoInicial: 'Lanche', aoSalvar: (d) => enviados = d),
      );

      await tester.enterText(find.byType(TextField).at(1), '3000');
      await tester.tap(find.text('Adicionar às dívidas de Carlos'));
      await tester.pump();

      expect(enviados?.nome, 'Carlos Silva');
      expect(enviados?.valorCentavos, 3000);
      expect(enviados?.descricao, 'Lanche');
    });

    testWidgets('o aviso âmbar destaca o valor em negrito', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(reconhecido: carlos));

      final aviso = tester.widget<AvisoAmbar>(find.byType(AvisoAmbar));
      expect(aviso.destaque, r'R$ 450');
    });

    testWidgets('a inicial do avatar de 32 é 14, e não a proporção do card', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(reconhecido: carlos));

      final avatar = tester.widget<Avatar>(find.byType(Avatar));
      expect(avatar.lado, 32);
      expect(tester.widget<Text>(find.text('C')).style?.fontSize, 14);
    });

    testWidgets('7a aperta o respiro do container para 12', (tester) async {
      usarFrameDoDesign(tester);

      // `27d` — 18 entre o cabeçalho e o primeiro campo.
      await tester.pumpWidget(tela());
      final semReconhecido =
          tester.getTopLeft(find.text('Quem pegou emprestado?')).dy -
          tester.getBottomLeft(find.text('Nova dívida')).dy;

      // `7a` — o cartão da pessoa e o aviso âmbar entram, e o container fecha para 12.
      await tester.pumpWidget(tela(reconhecido: carlos));
      final comReconhecido =
          tester.getTopLeft(find.text('Quem pegou emprestado?')).dy -
          tester.getBottomLeft(find.text('Nova dívida')).dy;

      expect(semReconhecido - comReconhecido, 6);
    });

    testWidgets('o prazo escolhido por engano tem volta', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(aoEscolherData: (_, __, ___) async => DateTime(2026, 5, 5)));

      // Sem prazo não há o que tirar, e o "×" não existe.
      expect(find.bySemanticsLabel('Tirar a data'), findsNothing);

      await tester.tap(find.bySemanticsLabel(RegExp('^Vai pagar até:')).last);
      await tester.pumpAndSettle();
      expect(find.text('05/05/2026'), findsOneWidget);

      // Cancelar o seletor mantém a data que está, então sem isto o campo não tinha volta.
      await tester.tap(find.bySemanticsLabel('Tirar a data'));
      await tester.pumpAndSettle();
      expect(find.text('Sem prazo'), findsOneWidget);
    });

    testWidgets('a observação aberta é 15/1,5 com o padding de `27d`', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(reconhecido: carlos, descricaoInicial: 'Lanche'));

      // Em `7a` os campos de texto são o nome e a observação, nessa ordem.
      final campo = find.byType(CampoDeTexto).last;
      expect(
        tester
            .widget<TextField>(find.descendant(of: campo, matching: find.byType(TextField)))
            .style
            ?.fontSize,
        15,
      );
      expect(
        tester
            .widget<MolduraDeCampo>(
              find.descendant(of: campo, matching: find.byType(MolduraDeCampo)),
            )
            .padding,
        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      );
    });
  });

  group('controlador de dinheiro', () {
    test('guarda centavos inteiros e formata em pt-BR', () {
      final controlador = ControladorDeDinheiro();
      addTearDown(controlador.dispose);

      expect(controlador.centavos, 0);
      expect(controlador.formatado, r'R$ 0,00');

      controlador.centavos = 45000;
      expect(controlador.text, '45000');
      expect(controlador.formatado, r'R$ 450,00');

      controlador.centavos = 124000;
      expect(controlador.formatado, r'R$ 1.240,00');

      controlador.centavos = 799;
      expect(controlador.formatado, r'R$ 7,99');

      controlador.centavos = 0;
      expect(controlador.text, '');
    });

    test('texto inválido não estoura — vira zero', () {
      final controlador = ControladorDeDinheiro();
      addTearDown(controlador.dispose);

      controlador.text = 'abc';
      expect(controlador.centavos, 0);

      // Dígitos demais para um `int` de 64 bits: o campo não pode zerar em silêncio enquanto a
      // pessoa digita. Vira o teto de RN-021, e a recusa vem do servidor, com mensagem.
      controlador.text = '9' * 25;
      expect(controlador.centavos, 99999999);
    });

    test('nasce com o valor inicial', () {
      final controlador = ControladorDeDinheiro(centavos: 3000);
      addTearDown(controlador.dispose);
      expect(controlador.formatado, r'R$ 30,00');
    });
  });
}
