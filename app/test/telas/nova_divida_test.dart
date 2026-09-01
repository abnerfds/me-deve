import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/formulario.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/dividas/tela_nova_divida.dart';

import '../apoio/erro_de_campo.dart';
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

/// Sem `const`: em contexto const o construtor é avaliado em tempo de compilação e some da
/// medição de cobertura.
final carlos = DevedorReconhecido(
  id: '1',
  nome: 'Carlos Silva',
  inicial: 'C',
  status: StatusVisual.atrasada,
  aviso:
      'O Carlos já te deve R\$ 450 (conserto do carro, atrasada). '
      'A nova entra na lista dele.',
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
      nomeInicial: nomeInicial,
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
    testWidgets('mostra os quatro campos visíveis e o link da observação', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Nova dívida'), findsOneWidget);
      expect(find.text('Quem pegou emprestado?'), findsOneWidget);
      expect(find.text('Quanto?'), findsOneWidget);
      expect(find.text('Quando emprestou?'), findsOneWidget);
      expect(find.textContaining('Vai pagar até'), findsOneWidget);
      // O 5º campo começa colapsado: no máximo 4 campos visíveis.
      expect(find.text('+ Adicionar observação'), findsOneWidget);
      expect(find.text('Observação'), findsNothing);
      expect(find.text('Salvar'), findsOneWidget);
    });

    testWidgets('a data de empréstimo começa em hoje e o vencimento vazio', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Hoje, 27/08'), findsOneWidget);
      expect(find.text('Escolher data'), findsOneWidget);
    });

    testWidgets('o campo de valor usa teclado numérico', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      final campos = tester.widgetList<TextField>(find.byType(TextField)).toList();
      final numerico = campos.where((c) => c.keyboardType == TextInputType.number);
      expect(numerico, hasLength(1));
    });

    testWidgets('o valor é digitado em centavos e mostrado formatado', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      // 45000 centavos = R$ 450,00. Nada vira double no caminho (RN-020).
      final campoDeValor = find.byType(TextField).at(1);
      await tester.enterText(campoDeValor, '45000');
      await tester.pump();

      expect(find.textContaining(r'R$ 450', findRichText: true), findsOneWidget);
    });

    testWidgets('abrir a observação troca o link pelo campo', (tester) async {
      usarFrameDoDesign(tester);
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(tela());

      // O toque comum, com o dedo.
      await tester.tap(find.text('+ Adicionar observação'));
      await tester.pump();

      expect(find.text('Observação'), findsOneWidget);
      expect(find.text('+ Adicionar observação'), findsNothing);
      semantica.dispose();
    });

    testWidgets('a observação também abre pelo duplo-toque do leitor de tela', (tester) async {
      usarFrameDoDesign(tester);
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(tela());

      // Pelo **nó** de acessibilidade: `tester.tap` acerta o widget e passaria mesmo se o
      // `Semantics` não declarasse a ação — que é o defeito de `excludeSemantics` sobre `InkWell`.
      await tocarPelaSemantica(tester, 'Adicionar observação');

      expect(find.text('Observação'), findsOneWidget);
      semantica.dispose();
    });

    testWidgets('o botão Contatos avisa quem chamou', (tester) async {
      usarFrameDoDesign(tester);
      var pediu = false;
      await tester.pumpWidget(tela(aoEscolherContato: () => pediu = true));

      await tester.tap(find.bySemanticsLabel('Escolher dos contatos'));
      expect(pediu, isTrue);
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

      await tester.tap(find.text('Salvar'));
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
      await tester.tap(find.text('Salvar'));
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
      await tester.tap(find.text('Salvar'));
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

      await tester.tap(find.text('Salvar'));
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
        rotulo: 'Quando emprestou?',
        mensagem: 'A data não pode estar no futuro',
        // A observação de `1g` começa fechada, atrás de "Adicionar observação".
        outrosCampos: const ['Quem pegou emprestado?', 'Quanto?'],
      );
    });

    testWidgets('o envio mostra o spinner no botão', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(enviando: true));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Salvar'), findsOneWidget);
    });
  });

  group('1g — datas', () {
    testWidgets('escolher a data de empréstimo troca o texto', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(aoEscolherData: (_, __, ___) async => DateTime(2026, 6, 2)));

      await tester.tap(find.bySemanticsLabel(RegExp('^Quando emprestou')).last);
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
      await tester.tap(find.bySemanticsLabel(RegExp('^Quando emprestou')).last);
      await tester.pumpAndSettle();
      expect(find.text('20/08/2026'), findsOneWidget);

      // Agora abre e desiste: a data escolhida continua lá.
      aDevolver = null;
      await tester.tap(find.bySemanticsLabel(RegExp('^Quando emprestou')).last);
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
      expect(find.text('Escolher data'), findsNothing);

      await tester.enterText(find.byType(TextField).first, 'Ana');
      await tester.enterText(find.byType(TextField).at(1), '1000');
      await tester.tap(find.text('Salvar'));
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
      expect(find.text('Adicionar às dívidas do Carlos'), findsOneWidget);
      expect(find.text('Salvar'), findsNothing);
    });

    testWidgets('o campo de nome some — a pessoa já está escolhida', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(reconhecido: carlos));

      expect(find.bySemanticsLabel('Escolher dos contatos'), findsNothing);
      // Restam valor e, se aberta, observação — o nome virou cartão.
      expect(find.text('Nome'), findsNothing);
    });

    testWidgets('a observação chega aberta quando vem preenchida pela fala', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(reconhecido: carlos, descricaoInicial: 'Lanche'));

      expect(find.text('Observação'), findsOneWidget);
      expect(find.text('+ Adicionar observação'), findsNothing);
      expect(find.text('Lanche'), findsOneWidget);
    });

    testWidgets('salva usando o nome do reconhecido, sem exigir digitação', (tester) async {
      usarFrameDoDesign(tester);
      DadosDaNovaDivida? enviados;
      await tester.pumpWidget(
        tela(reconhecido: carlos, descricaoInicial: 'Lanche', aoSalvar: (d) => enviados = d),
      );

      await tester.enterText(find.byType(TextField).first, '3000');
      await tester.tap(find.text('Adicionar às dívidas do Carlos'));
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

      // `1g` — 16 entre o cabeçalho e o primeiro campo.
      await tester.pumpWidget(tela());
      final semReconhecido =
          tester.getTopLeft(find.text('Quem pegou emprestado?')).dy -
          tester.getBottomLeft(find.text('Nova dívida')).dy;

      // `7a` — o cartão da pessoa e o aviso âmbar entram, e o container fecha para 12.
      await tester.pumpWidget(tela(reconhecido: carlos));
      final comReconhecido =
          tester.getTopLeft(find.text('Quem pegou emprestado?')).dy -
          tester.getBottomLeft(find.text('Nova dívida')).dy;

      expect(semReconhecido - comReconhecido, 4);
    });

    testWidgets('a observação aberta é 16 com o padding das datas', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(reconhecido: carlos, descricaoInicial: 'Lanche'));

      // Em `7a` o nome vira cartão, então o único campo de texto na tela é a observação.
      final campo = find.byType(CampoDeTexto);
      expect(campo, findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.descendant(of: campo, matching: find.byType(TextField)))
            .style
            ?.fontSize,
        16,
      );
      expect(
        tester
            .widget<MolduraDeCampo>(
              find.descendant(of: campo, matching: find.byType(MolduraDeCampo)),
            )
            .padding,
        const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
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
