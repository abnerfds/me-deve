import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/versao.dart';
import 'package:medeve/design/componentes/ajustes.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/inicio.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/ajustes/tela_ajustes.dart';
import 'package:medeve/telas/ajustes/telas_de_conta.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve_api/api.dart';

import '../apoio/erro_de_campo.dart';
import '../apoio/fontes.dart';

void usarFrameDoDesign(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Perfil perfil({bool pro = false, bool atraso = true, bool diario = false}) => Perfil(
  id: '1',
  nome: 'Marina',
  email: 'marina@gmail.com',
  lembreteAtraso: atraso,
  lembreteDiario: diario,
  pro: pro,
  proAte: null,
  emCarencia: false,
);

Widget ajustes({
  EstadoDoInicio estado = EstadoDoInicio.comDados,
  Perfil? dados,
  void Function(Perfil, bool)? aoMudarAtraso,
  void Function(Perfil, bool)? aoMudarDiario,
  void Function(Perfil)? aoAlterarSenha,
  VoidCallback? aoExportar,
  VoidCallback? aoSair,
  VoidCallback? aoExcluirConta,
  VoidCallback? aoAbrirPro,
  VoidCallback? aoAbrirTermos,
  VoidCallback? aoAbrirPrivacidade,
  VoidCallback? aoAbrirExclusaoNaWeb,
  ValueChanged<Aba>? aoTrocarAba,
  VoidCallback? aoTentarDeNovo,
  int falhasSeguidas = 0,
}) {
  return MaterialApp(
    theme: construirTema(),
    home: TelaAjustes(
      aparencia: ThemeMode.system,
      aoEscolherAparencia: (_) {},
      versao: '1.0.0',
      estado: estado,
      falhasSeguidas: falhasSeguidas,
      perfil: dados ?? (estado == EstadoDoInicio.comDados ? perfil() : null),
      aoMudarLembreteDeAtraso: aoMudarAtraso ?? (_, __) {},
      aoMudarLembreteDiario: aoMudarDiario ?? (_, __) {},
      aoAlterarSenha: aoAlterarSenha ?? (_) {},
      aoExportar: aoExportar ?? () {},
      aoSair: aoSair ?? () {},
      aoExcluirConta: aoExcluirConta ?? () {},
      aoAbrirPro: aoAbrirPro ?? () {},
      aoAbrirTermos: aoAbrirTermos ?? () {},
      aoAbrirPrivacidade: aoAbrirPrivacidade ?? () {},
      aoAbrirExclusaoNaWeb: aoAbrirExclusaoNaWeb ?? () {},
      aoTrocarAba: aoTrocarAba ?? (_) {},
      aoAbrirTeo: () {},
      aoTentarDeNovo: aoTentarDeNovo ?? () {},
    ),
  );
}

void main() {
  group('1l — o rodapé de links', () {
    // Medida de texto só vale com a Figtree: sem ela cada glifo é um quadrado de um `em`.
    setUpAll(carregarFontes);

    /// O topo de cada link e de cada ponto, para saber em que linha cada um caiu.
    Map<String, double> linhas(WidgetTester tester) => {
      for (final rotulo in ['Termos de Uso', 'Política de Privacidade', 'Excluir conta pelo site'])
        rotulo: tester.getTopLeft(find.text(rotulo)).dy,
    };

    Future<void> rolarAteORodape(WidgetTester tester) async {
      await tester.scrollUntilVisible(find.text('Excluir conta pelo site'), 200);
      await tester.pumpAndSettle();
    }

    testWidgets('cabe numa linha no tamanho do desenho, com os dois pontos', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(ajustes());
      await rolarAteORodape(tester);

      expect(linhas(tester).values.toSet(), hasLength(1));
      expect(find.text(' · '), findsNWidgets(2));
    });

    testWidgets('quando não cabe, o link desce inteiro e nenhuma linha acaba em ponto', (
      tester,
    ) async {
      // Prints de 29/10: "Termos de Uso · Política de Privacidade ·" e o terceiro link embaixo.
      tester.view.physicalSize = const Size(360, 880);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(ajustes());
      await rolarAteORodape(tester);

      final topo = linhas(tester);
      expect(topo['Termos de Uso'], topo['Política de Privacidade']);
      expect(topo['Excluir conta pelo site'], greaterThan(topo['Termos de Uso']!));
      // Um ponto só: o que fica entre os dois links da primeira linha.
      expect(find.text(' · '), findsOneWidget);
      final ponto = tester.getCenter(find.text(' · '));
      expect(ponto.dx, greaterThan(tester.getCenter(find.text('Termos de Uso')).dx));
      expect(ponto.dx, lessThan(tester.getCenter(find.text('Política de Privacidade')).dx));
    });
  });

  group('1l — Ajustes', () {
    testWidgets('traz os dois toggles com os padrões do desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(ajustes());

      expect(find.text('Ajustes'), findsNWidgets(2));
      expect(find.text('Lembretes de cobrança'), findsOneWidget);
      expect(find.text('Avisar quando alguém atrasar'), findsOneWidget);
      expect(find.text('Lembrar todo dia'), findsOneWidget);
      expect(find.text('Às 9h, só se houver atraso'), findsOneWidget);
    });

    testWidgets('os toggles avisam quem chamou', (tester) async {
      usarFrameDoDesign(tester);
      bool? atraso;
      bool? diario;
      await tester.pumpWidget(
        ajustes(aoMudarAtraso: (_, v) => atraso = v, aoMudarDiario: (_, v) => diario = v),
      );

      await tester.tap(find.text('Lembretes de cobrança'));
      await tester.tap(find.text('Lembrar todo dia'));

      // Começa ligado e desligado, respectivamente.
      expect(atraso, isFalse);
      expect(diario, isTrue);
    });

    testWidgets('o bloco de conta traz perfil e as três linhas', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(ajustes());

      expect(find.text('Marina'), findsOneWidget);
      expect(find.text('marina@gmail.com · dados na nuvem'), findsOneWidget);
      expect(find.text('Alterar senha'), findsOneWidget);
      expect(find.text('Sair da conta'), findsOneWidget);
      expect(find.text('Excluir conta'), findsOneWidget);

      // Só "Excluir conta" é vermelha.
      expect(tester.widget<Text>(find.text('Excluir conta')).style?.color, paletaClara.erro);
      expect(tester.widget<Text>(find.text('Sair da conta')).style?.color, paletaClara.texto);
    });

    testWidgets('cada linha da conta leva ao seu destino', (tester) async {
      usarFrameDoDesign(tester);
      var senha = false;
      var sair = false;
      var excluir = false;
      await tester.pumpWidget(
        ajustes(
          aoAlterarSenha: (_) => senha = true,
          aoSair: () => sair = true,
          aoExcluirConta: () => excluir = true,
        ),
      );

      await tester.tap(find.text('Alterar senha'));
      await tester.tap(find.text('Sair da conta'));
      await tester.tap(find.text('Excluir conta'));
      expect([senha, sair, excluir], everyElement(isTrue));
    });

    testWidgets('o card do Pro traz a oferta do desenho', (tester) async {
      usarFrameDoDesign(tester);
      var assinou = false;
      await tester.pumpWidget(ajustes(aoAbrirPro: () => assinou = true));
      await tester.scrollUntilVisible(
        find.text('Me Deve Pro'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('Me Deve Pro'), findsOneWidget);
      expect(find.text('1º MÊS GRÁTIS'), findsOneWidget);
      final beneficios = find.text(
        'Sem anúncios · CSV e PDF ilimitados · Téo, o assistente de voz',
      );
      expect(beneficios, findsOneWidget);
      // `1l` — a lista fica a 90% do verde escuro, um degrau atrás do título do card.
      expect(
        tester.widget<Text>(beneficios).style?.color,
        paletaClara.acaoEscura.withValues(alpha: 0.9),
      );
      expect(find.text('Experimentar 1 mês grátis'), findsOneWidget);
      // Sem preço da loja, a linha fala só do que não depende dele.
      expect(find.text('cancele quando quiser pelo Google Play'), findsOneWidget);

      await tester.ensureVisible(find.text('Experimentar 1 mês grátis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Experimentar 1 mês grátis'));
      expect(assinou, isTrue);
    });

    testWidgets('assinante não vê o convite do Pro', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(ajustes(dados: perfil(pro: true)));

      expect(find.byType(CardDoPro), findsNothing);
      expect(find.text('Experimentar 1 mês grátis'), findsNothing);
    });

    testWidgets('o rodapé traz os links exigidos pelo Play e a versão', (tester) async {
      usarFrameDoDesign(tester);
      var termos = false;
      var privacidade = false;
      await tester.pumpWidget(
        ajustes(aoAbrirTermos: () => termos = true, aoAbrirPrivacidade: () => privacidade = true),
      );
      await tester.scrollUntilVisible(
        find.text('Termos de Uso'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      // A versão vem do pacote (`1l` mostra a instalada), então o teste diz qual é — e o app
      // desenha a que recebeu, não uma constante.
      expect(find.text('Me Deve v1.0.0 · dados criptografados na nuvem'), findsOneWidget);
      // Sem `const`: o construtor roda, como roda quando o número vem do pacote.
      // ignore: prefer_const_constructors
      expect(await VersaoFixa('9.9.9').numero(), '9.9.9');
      // O rodapé para embaixo da barra de abas, que come o toque: um empurrão a mais.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -160));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Termos de Uso'));
      await tester.tap(find.text('Política de Privacidade'));
      expect(termos, isTrue);
      expect(privacidade, isTrue);
    });

    testWidgets('não há anúncio em Ajustes', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(ajustes());
      expect(find.byType(BannerDeAnuncio), findsNothing);
    });

    testWidgets('a aba Ajustes fica ativa', (tester) async {
      usarFrameDoDesign(tester);
      Aba? escolhida;
      await tester.pumpWidget(ajustes(aoTrocarAba: (a) => escolhida = a));

      await tester.tap(find.text('Início'));
      expect(escolhida, Aba.inicio);
    });

    testWidgets('RN-163 — carregando mostra skeletons, nunca tela cheia de spinner', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(ajustes(estado: EstadoDoInicio.carregando));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(EsqueletoDeCard), findsWidgets);
      // A segunda metade do nome: nenhuma tela cheia de spinner (`11a`).
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('erro reaproveita 1m', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(ajustes(estado: EstadoDoInicio.erro, falhasSeguidas: 0));
      expect(find.text('Ops, algo deu errado'), findsOneWidget);
    });
  });

  group('9a — alterar senha', () {
    Widget tela({
      String? erro,
      String? campo,
      bool enviando = false,
      void Function(String, String)? aoSalvar,
      VoidCallback? aoVoltar,
      VoidCallback? aoEsquecer,
    }) {
      return MaterialApp(
        theme: construirTema(),
        home: TelaAlterarSenha(
          aoSalvar: aoSalvar ?? (_, __) {},
          aoVoltar: aoVoltar ?? () {},
          aoEsquecerSenha: aoEsquecer ?? () {},
          erroDoServidor: erro,
          campoComErro: campo,
          enviando: enviando,
        ),
      );
    }

    testWidgets('traz os dois campos e a saída para quem esqueceu', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Alterar senha'), findsOneWidget);
      expect(find.text('Esqueci minha senha'), findsOneWidget);
      expect(find.text('Pelo menos 8 caracteres.'), findsOneWidget);
      expect(find.text('Salvar nova senha'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(2));
    });

    testWidgets('senha nova curta é recusada antes da rede', (tester) async {
      usarFrameDoDesign(tester);
      var salvou = false;
      await tester.pumpWidget(tela(aoSalvar: (_, __) => salvou = true));

      await tester.enterText(find.byType(TextField).last, '1234567');
      await tester.tap(find.text('Salvar nova senha'));
      await tester.pump();

      expect(find.text('A senha precisa ter pelo menos 8 caracteres'), findsOneWidget);
      expect(salvou, isFalse);
    });

    testWidgets('a senha nova conta caracteres como o servidor', (tester) async {
      // Sete emojis: catorze unidades UTF-16, sete caracteres — o servidor recusa (RN-004).
      usarFrameDoDesign(tester);
      var salvou = false;
      await tester.pumpWidget(tela(aoSalvar: (_, __) => salvou = true));

      await tester.enterText(find.byType(TextField).last, '😀😀😀😀😀😀😀');
      await tester.tap(find.text('Salvar nova senha'));
      await tester.pump();

      expect(find.text('A senha precisa ter pelo menos 8 caracteres'), findsOneWidget);
      expect(salvou, isFalse);
    });

    testWidgets('senha válida manda atual e nova', (tester) async {
      usarFrameDoDesign(tester);
      String? atual;
      String? nova;
      await tester.pumpWidget(
        tela(
          aoSalvar: (a, n) {
            atual = a;
            nova = n;
          },
        ),
      );

      await tester.enterText(find.byType(TextField).first, 'senha-boa');
      await tester.enterText(find.byType(TextField).last, 'nova-senha');
      await tester.tap(find.text('Salvar nova senha'));

      expect(atual, 'senha-boa');
      expect(nova, 'nova-senha');
    });

    testWidgets('RN-105 — senha atual errada aparece no campo dela', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(erro: 'Senha incorreta', campo: 'senha_atual'));
      conferirErroSobOCampo(
        tester,
        rotulo: 'Senha atual',
        mensagem: 'Senha incorreta',
        outrosCampos: const ['Nova senha'],
      );
    });

    testWidgets('a saída para esquecer e a seta avisam quem chamou', (tester) async {
      usarFrameDoDesign(tester);
      var esqueceu = false;
      var voltou = false;
      await tester.pumpWidget(
        tela(aoEsquecer: () => esqueceu = true, aoVoltar: () => voltou = true),
      );

      await tester.tap(find.text('Esqueci minha senha'));
      await tester.tap(find.bySemanticsLabel('Voltar'));
      expect(esqueceu, isTrue);
      expect(voltou, isTrue);
    });

    testWidgets('o envio mostra spinner', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(enviando: true));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('9b — sair', () {
    testWidgets('a ação pedida é a primária, porque nada se perde', (tester) async {
      usarFrameDoDesign(tester);
      var saiu = false;
      var cancelou = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: SheetDeSair(aoSair: () => saiu = true, aoCancelar: () => cancelou = true),
          ),
        ),
      );

      expect(find.text('Sair da conta?'), findsOneWidget);
      expect(
        find.text('Suas dívidas continuam salvas na nuvem. É só entrar de novo quando quiser.'),
        findsOneWidget,
      );

      // `9b` — os dois botões têm o mesmo corpo de 17/700: o "Cancelar" contornado não é um
      // botão menor, é o mesmo botão sem o verde.
      expect(tester.widget<Text>(find.text('Sair')).style?.fontSize, 17);
      final cancelar = tester.widget<Text>(find.text('Cancelar'));
      expect(cancelar.style?.fontSize, 17);
      expect(cancelar.style?.fontWeight, FontWeight.w700);

      await tester.tap(find.text('Sair'));
      await tester.tap(find.text('Cancelar'));
      expect(saiu, isTrue);
      expect(cancelou, isTrue);
    });

    testWidgets('o envio mostra spinner', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: SheetDeSair(aoSair: () {}, aoCancelar: () {}, enviando: true),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('9c — excluir conta', () {
    Widget tela({
      String? erro,
      bool enviando = false,
      ValueChanged<String>? aoExcluir,
      VoidCallback? aoCancelar,
      VoidCallback? aoVoltar,
      VoidCallback? aoAbrirExclusaoNaWeb,
    }) {
      return MaterialApp(
        theme: construirTema(),
        home: TelaExcluirConta(
          aoExcluir: aoExcluir ?? (_) {},
          aoCancelar: aoCancelar ?? () {},
          aoVoltar: aoVoltar ?? () {},
          erroDoServidor: erro,
          enviando: enviando,
        ),
      );
    }

    testWidgets('nomeia tudo que se perde antes de pedir a senha', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      expect(find.text('Excluir conta'), findsOneWidget);
      expect(find.text('Isso apaga tudo, pra sempre'), findsOneWidget);
      // As três perdas moram no bloco vermelho, cada uma com o marcador do desenho.
      expect(find.text('· Todas as dívidas e pagamentos anotados'), findsOneWidget);
      expect(find.text('· Seu histórico com o Téo'), findsOneWidget);
      expect(find.text('· A assinatura Pro é cancelada no Google Play'), findsOneWidget);
      expect(find.text('Digite sua senha pra confirmar'), findsOneWidget);
      expect(find.text('Excluir minha conta'), findsOneWidget);
    });

    testWidgets('o aviso e as perdas ficam no bloco vermelho de `9c`', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      final bloco =
          tester
                  .widget<Container>(
                    find
                        .ancestor(
                          of: find.text('Isso apaga tudo, pra sempre'),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration;
      expect(bloco.color, paletaClara.containerVermelho);
    });

    testWidgets('a seta e o título ficam na mesma linha', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela());

      // `9a` e `9c` não são telas de onboarding: o desenho põe círculo de 48 e título 22/800
      // lado a lado, não empilhados.
      final seta = tester.getRect(find.bySemanticsLabel('Voltar'));
      final titulo = tester.getRect(find.text('Excluir conta'));
      expect(titulo.center.dy, closeTo(seta.center.dy, 2));
      expect(seta.right, lessThanOrEqualTo(titulo.left));
    });

    testWidgets('RN-092 — a exclusão passa pela confirmação e leva a senha', (tester) async {
      usarFrameDoDesign(tester);
      String? senhaEnviada;
      await tester.pumpWidget(tela(aoExcluir: (s) => senhaEnviada = s));

      await tester.enterText(find.byType(TextField), 'senha-boa');
      await tester.tap(find.text('Excluir minha conta'));
      await tester.pumpAndSettle();

      // O primeiro toque só abre a confirmação padrão; nada foi excluído ainda.
      expect(senhaEnviada, isNull);
      expect(find.text('Tem certeza?'), findsOneWidget);
      expect(
        find.text('Sua conta e tudo que está nela some agora. Não dá pra desfazer.'),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Excluir minha conta').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir minha conta').last);
      expect(senhaEnviada, 'senha-boa');
    });

    testWidgets('dá para desistir na confirmação', (tester) async {
      usarFrameDoDesign(tester);
      var excluiu = false;
      await tester.pumpWidget(tela(aoExcluir: (_) => excluiu = true));

      await tester.tap(find.text('Excluir minha conta'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Cancelar').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar').last);
      await tester.pumpAndSettle();

      expect(find.text('Tem certeza?'), findsNothing);
      expect(excluiu, isFalse);
    });

    testWidgets('senha errada aparece embaixo do campo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(erro: 'Senha incorreta'));
      conferirErroSobOCampo(
        tester,
        rotulo: 'Digite sua senha pra confirmar',
        mensagem: 'Senha incorreta',
        outrosCampos: const ['Isso apaga tudo, pra sempre'],
      );
    });

    testWidgets('cancelar e a seta avisam quem chamou', (tester) async {
      usarFrameDoDesign(tester);
      var cancelou = false;
      var voltou = false;
      await tester.pumpWidget(
        tela(aoCancelar: () => cancelou = true, aoVoltar: () => voltou = true),
      );

      await tester.tap(find.text('Cancelar'));
      await tester.tap(find.bySemanticsLabel('Voltar'));
      expect(cancelou, isTrue);
      expect(voltou, isTrue);
    });

    testWidgets('o envio mostra spinner', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(tela(enviando: true));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });
}
