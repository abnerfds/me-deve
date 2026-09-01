import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/icones.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve/telas/dividas/sheet_compartilhar.dart';
import 'package:medeve/telas/quitados/tela_quitados.dart';
import 'package:medeve_api/api.dart';

import '../apoio/semantica.dart';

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

Widget tela({
  EstadoDoInicio estado = EstadoDoInicio.comDados,
  List<DevedorNaLista>? quitados,
  bool semInternet = false,
  int falhasSeguidas = 0,
  ValueChanged<DevedorNaLista>? aoAbrirDevedor,
  VoidCallback? aoVoltar,
  VoidCallback? aoTentarDeNovo,
}) {
  return MaterialApp(
    theme: construirTema(),
    home: TelaQuitados(
      estado: estado,
      quitados: quitados ?? (estado == EstadoDoInicio.comDados ? [rafael] : const []),
      semInternet: semInternet,
      falhasSeguidas: falhasSeguidas,
      aoAbrirDevedor: aoAbrirDevedor ?? (_) {},
      aoVoltar: aoVoltar ?? () {},
      aoTentarDeNovo: aoTentarDeNovo ?? () {},
    ),
  );
}

void main() {
  group('11c — Quitados', () {
    testWidgets('traz o título, a explicação e o card do desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Quitados'), findsOneWidget);
      expect(
        find.text(
          'Todo mundo que já acertou com você fica guardado aqui, '
          'fora da lista principal.',
        ),
        findsOneWidget,
      );

      expect(find.text('Rafael Costa'), findsOneWidget);
      expect(find.text('Ingresso do show · quitado em 20/08'), findsOneWidget);
      expect(find.text(r'R$ 200,00'), findsWidgets);
      expect(find.text('quitado'), findsOneWidget);
      expect(find.byIcon(Icones.confirmado.desenho), findsOneWidget);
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
      expect(find.text('quitado em 05/07'), findsOneWidget);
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

      expect(find.byType(CardDeDevedor), findsNWidgets(2));
      expect(find.text('Uber · quitado em 12/03'), findsOneWidget);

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
      expect(find.byType(CardDeDevedor), findsNothing);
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

  group('11f — compartilhar histórico', () {
    Widget sheet({
      bool gerando = false,
      String formato = 'PDF',
      VoidCallback? aoMandar,
      VoidCallback? aoSalvar,
      ValueChanged<String>? aoTrocar,
    }) {
      return MaterialApp(
        theme: construirTema(),
        home: Scaffold(
          body: SheetDeCompartilhar(
            nomeDoArquivo: 'Carlos-Silva-historico.pdf',
            resumo: '2 dívidas · 3 pagamentos · gerado agora',
            formato: formato,
            gerando: gerando,
            aoTrocarFormato: aoTrocar,
            aoMandarNoWhatsApp: aoMandar ?? () {},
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
      expect(find.text('Mandar no WhatsApp'), findsOneWidget);
      expect(find.text('Salvar no celular'), findsOneWidget);
    });

    testWidgets('as duas saídas chamam quem deve', (tester) async {
      usarFrameDoDesign(tester);
      var mandou = false;
      var salvou = false;
      await tester.pumpWidget(sheet(aoMandar: () => mandou = true, aoSalvar: () => salvou = true));

      await tester.tap(find.text('Mandar no WhatsApp'));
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
        lessThan(tester.getTopLeft(find.text('Mandar no WhatsApp')).dx),
      );

      await tester.tap(find.text('Mandar no WhatsApp'));
      await tester.tap(find.text('Salvar no celular'));
      expect(mandou, isFalse);
      expect(salvou, isFalse);
    });

    testWidgets('o selo troca de formato pelo duplo-toque do leitor de tela', (tester) async {
      usarFrameDoDesign(tester);
      String? escolhido;
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(sheet(aoTrocar: (f) => escolhido = f));

      // Pelo **nó**, não pelo widget: `tester.tap` passaria mesmo com o `Semantics` sem ação, que
      // é o defeito que deixa o TalkBack anunciando um botão que não faz nada.
      await tocarPelaSemantica(tester, 'Formato PDF. Trocar para CSV');

      expect(escolhido, 'CSV');
      semantica.dispose();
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
}
