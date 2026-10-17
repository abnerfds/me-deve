import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/onboarding.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/icones.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/onboarding/boas_vindas.dart';
import 'package:medeve/telas/onboarding/entrar.dart';
import 'package:medeve/telas/onboarding/passos.dart';

/// Envolve a tela no tema real do app — o mesmo que roda em produção.
Widget montar(Widget tela) => MaterialApp(theme: construirTema(), home: tela);

void main() {
  group('1b — Onboarding 1', () {
    testWidgets('mostra o texto exato do desenho', (tester) async {
      await tester.pumpWidget(montar(TelaBoasVindas(aoContinuar: () {})));

      expect(find.text('Lembre quem te deve, sem constrangimento'), findsOneWidget);
      expect(
        find.text(
          'Anote empréstimos para amigos e família, acompanhe os pagamentos '
          'e cobre pelo WhatsApp com uma mensagem pronta.',
        ),
        findsOneWidget,
      );
      expect(find.text('Continuar'), findsOneWidget);
    });

    testWidgets('o botão avança', (tester) async {
      var avancou = false;
      await tester.pumpWidget(montar(TelaBoasVindas(aoContinuar: () => avancou = true)));

      await tester.tap(find.text('Continuar'));
      expect(avancou, isTrue);
    });

    testWidgets('anuncia o passo 1 de 4 para o leitor de tela', (tester) async {
      await tester.pumpWidget(montar(TelaBoasVindas(aoContinuar: () {})));
      expect(find.bySemanticsLabel('Passo 1 de 4'), findsOneWidget);
    });
  });

  group('1c — nome', () {
    testWidgets('mostra título, subtítulo e o link para entrar', (tester) async {
      await tester.pumpWidget(
        montar(TelaNome(valorInicial: '', aoContinuar: (_) {}, aoEntrar: () {})),
      );

      expect(find.text('Como podemos te chamar?'), findsOneWidget);
      expect(find.text('É assim que o app e o Téo vão falar com você.'), findsOneWidget);
      expect(find.bySemanticsLabel('Passo 2 de 4'), findsOneWidget);
      expect(find.bySemanticsLabel('Já tenho conta, entrar'), findsOneWidget);
    });

    testWidgets('sem nome o botão não responde, e nada de erro enquanto digita', (tester) async {
      var continuou = false;
      await tester.pumpWidget(
        montar(TelaNome(valorInicial: '', aoContinuar: (_) => continuou = true, aoEntrar: () {})),
      );

      // `12d` — o botão nasce desabilitado até o campo obrigatório ter conteúdo.
      await tester.tap(find.text('Continuar'));
      await tester.pump();
      expect(continuou, isFalse);
      // `11b` — nada de erro enquanto digita; e com o campo vazio não há erro nenhum, porque não
      // houve envio.
      expect(find.text('Digite seu nome'), findsNothing);

      // Só espaço continua valendo como vazio para a regra, mas já acende o botão: a mensagem de
      // `11b` é o que diz por quê.
      await tester.enterText(find.byType(TextField), ' ');
      await tester.pump();
      expect(find.text('Digite seu nome'), findsNothing);

      await tester.tap(find.text('Continuar'));
      await tester.pump();
      expect(continuou, isFalse);
      expect(find.text('Digite seu nome'), findsOneWidget);
    });

    testWidgets('nome válido segue com os espaços das pontas removidos', (tester) async {
      String? recebido;
      await tester.pumpWidget(
        montar(TelaNome(valorInicial: '', aoContinuar: (n) => recebido = n, aoEntrar: () {})),
      );

      await tester.enterText(find.byType(TextField), '  Marina  ');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      expect(recebido, 'Marina');
    });
  });

  group('12d — o botão obrigatório', () {
    testWidgets('nasce desabilitado e acende quando o campo tem conteúdo', (tester) async {
      await tester.pumpWidget(
        montar(TelaNome(valorInicial: '', aoContinuar: (_) {}, aoEntrar: () {})),
      );

      // `12d` — "BOTÃO DESABILITADO (até o campo obrigatório ser preenchido)": cinza chapado com
      // texto legível, não o verde a meio tom.
      Material caixaDoBotao() => tester.widget<Material>(
        find.ancestor(of: find.text('Continuar'), matching: find.byType(Material)).first,
      );
      expect(caixaDoBotao().color, paletaClara.divisor);

      await tester.enterText(find.byType(TextField), 'M');
      await tester.pump();
      expect(caixaDoBotao().color, paletaClara.acao);
    });
  });

  group('8a — e-mail', () {
    testWidgets('mostra o texto do desenho e o passo 3', (tester) async {
      await tester.pumpWidget(montar(TelaEmail(valorInicial: '', aoContinuar: (_) {})));

      expect(find.text('E o seu e-mail?'), findsOneWidget);
      expect(
        find.text('Suas dívidas ficam salvas na nuvem — trocou de celular, está tudo lá.'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Passo 3 de 4'), findsOneWidget);
    });

    testWidgets('e-mail sem domínio mostra a mensagem de 11b', (tester) async {
      await tester.pumpWidget(montar(TelaEmail(valorInicial: '', aoContinuar: (_) {})));

      await tester.enterText(find.byType(TextField), 'marina@gmail');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      await tester.pump();

      expect(find.text('Digite um e-mail válido'), findsOneWidget);
    });

    testWidgets('e-mail válido segue', (tester) async {
      String? recebido;
      await tester.pumpWidget(
        montar(TelaEmail(valorInicial: '', aoContinuar: (e) => recebido = e)),
      );

      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.pump();
      await tester.tap(find.text('Continuar'));
      expect(recebido, 'marina@gmail.com');
    });
  });

  group('8b — senha', () {
    testWidgets('mostra o texto do desenho, o passo 4 e o aviso de termos', (tester) async {
      await tester.pumpWidget(montar(TelaSenha(aoCriarConta: (_) {}, aoIrParaEntrar: () {})));

      expect(find.text('Crie uma senha'), findsOneWidget);
      expect(find.text('Pelo menos 8 caracteres. Só você acessa suas dívidas.'), findsOneWidget);
      expect(find.text('Criar conta'), findsOneWidget);
      expect(find.bySemanticsLabel('Passo 4 de 4'), findsOneWidget);
      expect(find.textContaining('Termos de Uso'), findsOneWidget);
    });

    testWidgets('senha curta mostra a mensagem de 8b', (tester) async {
      await tester.pumpWidget(montar(TelaSenha(aoCriarConta: (_) {}, aoIrParaEntrar: () {})));

      await tester.enterText(find.byType(TextField), '1234567');
      await tester.pump();
      await tester.tap(find.text('Criar conta'));
      await tester.pump();

      expect(find.text('A senha precisa ter pelo menos 8 caracteres'), findsOneWidget);
    });

    testWidgets('senha conta caracteres como o servidor, e não unidades de texto', (tester) async {
      // Sete emojis são catorze unidades UTF-16 e sete caracteres: o servidor recusa (RN-004),
      // e o app não pode aceitar para ver a recusa voltar da rede.
      String? recebida;
      await tester.pumpWidget(
        montar(TelaSenha(aoCriarConta: (s) => recebida = s, aoIrParaEntrar: () {})),
      );

      await tester.enterText(find.byType(TextField), '😀😀😀😀😀😀😀');
      await tester.pump();
      await tester.tap(find.text('Criar conta'));
      await tester.pump();

      expect(recebida, isNull);
      expect(find.text('A senha precisa ter pelo menos 8 caracteres'), findsOneWidget);
    });

    testWidgets('senha de 8 caracteres é aceita', (tester) async {
      String? recebida;
      await tester.pumpWidget(
        montar(TelaSenha(aoCriarConta: (s) => recebida = s, aoIrParaEntrar: () {})),
      );

      await tester.enterText(find.byType(TextField), '12345678');
      await tester.pump();
      await tester.tap(find.text('Criar conta'));
      expect(recebida, '12345678');
    });

    testWidgets('11b — o erro do servidor traz a saída sublinhada e ela leva a `8c`', (
      tester,
    ) async {
      var foiParaEntrar = false;
      await tester.pumpWidget(
        montar(
          TelaSenha(
            aoCriarConta: (_) {},
            aoIrParaEntrar: () => foiParaEntrar = true,
            erroDoServidor: 'Esse e-mail já tem conta · Entrar',
          ),
        ),
      );

      expect(find.text('Esse e-mail já tem conta · Entrar'), findsOneWidget);

      // A parte depois do `·` é a saída: sublinhada e tocável.
      final texto = tester.widget<Text>(find.text('Esse e-mail já tem conta · Entrar'));
      final saida = (texto.textSpan! as TextSpan).children!.last as TextSpan;
      expect(saida.text, 'Entrar');
      expect(saida.style?.decoration, TextDecoration.underline);

      await tester.tap(find.text('Esse e-mail já tem conta · Entrar'));
      expect(foiParaEntrar, isTrue);
    });

    testWidgets('estado de envio mostra o spinner ao lado do rótulo', (tester) async {
      await tester.pumpWidget(
        montar(TelaSenha(aoCriarConta: (_) {}, aoIrParaEntrar: () {}, enviando: true)),
      );

      // `11a` — spinner no botão, nunca tela cheia de loading.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Criar conta'), findsOneWidget);
    });

    testWidgets('a senha começa oculta e o olho revela', (tester) async {
      await tester.pumpWidget(montar(TelaSenha(aoCriarConta: (_) {}, aoIrParaEntrar: () {})));

      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isTrue);
      await tester.tap(find.bySemanticsLabel('Mostrar senha'));
      await tester.pump();
      expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isFalse);
    });
  });

  group('8c — entrar', () {
    Widget tela({
      String? erro,
      String? campo,
      bool enviando = false,
      void Function(String, String)? aoEntrar,
    }) {
      return montar(
        TelaEntrar(
          aoEntrar: aoEntrar ?? (_, __) {},
          aoCriarConta: () {},
          aoEsquecerSenha: () {},
          erroDoServidor: erro,
          campoComErro: campo,
          enviando: enviando,
        ),
      );
    }

    testWidgets('mostra o texto exato do desenho', (tester) async {
      await tester.pumpWidget(tela());

      expect(find.text('Bom te ver de novo'), findsOneWidget);
      expect(find.text('Entre pra abrir suas dívidas em qualquer aparelho.'), findsOneWidget);
      expect(find.text('Esqueci minha senha'), findsOneWidget);
      expect(find.text('Entrar'), findsOneWidget);
      expect(find.bySemanticsLabel('Primeira vez aqui? Criar conta'), findsOneWidget);
    });

    testWidgets('não mostra indicador de passo — não faz parte do onboarding', (tester) async {
      await tester.pumpWidget(tela());
      expect(find.bySemanticsLabel(RegExp(r'^Passo ')), findsNothing);
    });

    testWidgets('credencial errada aparece embaixo da senha', (tester) async {
      await tester.pumpWidget(tela(erro: 'Senha incorreta · Esqueci minha senha', campo: 'senha'));

      // `8c` não tem rótulo escrito em cima do campo: quem diz de qual campo a mensagem fala é a
      // posição dela, dentro do campo da senha. Só achar o texto na tela deixaria passar a
      // mensagem pendurada no e-mail — e a pessoa corrigiria o campo errado.
      final senha = find.byType(CampoDeOnboarding).at(1);
      final email = find.byType(CampoDeOnboarding).first;
      final mensagem = find.text('Senha incorreta · Esqueci minha senha');
      expect(find.descendant(of: senha, matching: mensagem), findsOneWidget);
      expect(find.descendant(of: email, matching: mensagem), findsNothing);
    });

    testWidgets('envia e-mail e senha', (tester) async {
      String? email;
      String? senha;
      await tester.pumpWidget(
        tela(
          aoEntrar: (e, s) {
            email = e;
            senha = s;
          },
        ),
      );

      await tester.enterText(find.byType(TextField).first, 'marina@gmail.com');
      await tester.enterText(find.byType(TextField).last, 'senha-boa');
      await tester.pump();
      await tester.tap(find.text('Entrar'));

      expect(email, 'marina@gmail.com');
      expect(senha, 'senha-boa');
    });
  });

  group('8c — validação local', () {
    testWidgets('e-mail inválido no login não vai à rede', (tester) async {
      var foi = false;
      await tester.pumpWidget(
        montar(
          TelaEntrar(aoEntrar: (_, __) => foi = true, aoCriarConta: () {}, aoEsquecerSenha: () {}),
        ),
      );

      await tester.enterText(find.byType(TextField).first, 'marina@gmail');
      // `12d` — "Entrar" precisa dos dois campos para acender; o e-mail inválido é recusado
      // depois, no envio (`11b`).
      await tester.enterText(find.byType(TextField).last, 'senha-boa');
      await tester.pump();
      await tester.tap(find.text('Entrar'));
      await tester.pump();

      expect(find.text('Digite um e-mail válido'), findsOneWidget);
      expect(foi, isFalse);
    });

    testWidgets('o campo confirma pelo teclado', (tester) async {
      String? senha;
      await tester.pumpWidget(
        montar(
          TelaEntrar(aoEntrar: (_, s) => senha = s, aoCriarConta: () {}, aoEsquecerSenha: () {}),
        ),
      );

      await tester.enterText(find.byType(TextField).first, 'marina@gmail.com');
      await tester.enterText(find.byType(TextField).last, 'senha-boa');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      expect(senha, 'senha-boa');
    });
  });

  group('11e — esqueci minha senha', () {
    testWidgets('a seta sai da margem e tem 20 dentro do círculo de 48', (tester) async {
      tester.view.physicalSize = const Size(412, 880);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(
        montar(TelaEsqueciSenha(aoEnviarLink: (_) {}, aoVoltar: () {}, aoAbrirEmail: () {})),
      );

      // O círculo encosta no canto: com a margem de 24 e o recuo de -8, ele começa em 16.
      final circulo = tester.getRect(find.byType(BotaoVoltar));
      expect(circulo.left, 16);
      expect(circulo.size, const Size(48, 48));

      // E a seta dentro dele é 20 — 24 encostava nas bordas.
      expect(tester.widget<Icon>(find.byIcon(Icones.voltar.desenho)).size, 20);
    });

    testWidgets('e-mail inválido mostra o erro e não envia', (tester) async {
      var enviou = false;
      await tester.pumpWidget(
        montar(
          TelaEsqueciSenha(
            aoEnviarLink: (_) => enviou = true,
            aoVoltar: () {},
            aoAbrirEmail: () {},
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'marina@');
      await tester.pump();
      await tester.tap(find.text('Enviar link'));
      await tester.pump();

      expect(find.text('Digite um e-mail válido'), findsOneWidget);
      expect(enviou, isFalse);
    });

    testWidgets('e-mail válido envia o link', (tester) async {
      String? recebido;
      await tester.pumpWidget(
        montar(
          TelaEsqueciSenha(aoEnviarLink: (e) => recebido = e, aoVoltar: () {}, aoAbrirEmail: () {}),
        ),
      );

      await tester.enterText(find.byType(TextField), 'marina@gmail.com');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      expect(recebido, 'marina@gmail.com');
    });

    testWidgets('a confirmação leva de volta ao entrar', (tester) async {
      var abriu = false;
      var voltou = false;
      await tester.pumpWidget(
        montar(
          TelaEsqueciSenha(
            aoEnviarLink: (_) {},
            aoVoltar: () => voltou = true,
            aoAbrirEmail: () => abriu = true,
            enviado: true,
          ),
        ),
      );

      await tester.tap(find.text('Abrir e-mail'));
      await tester.tap(find.bySemanticsLabel('Voltar'));
      expect(abriu, isTrue);
      expect(voltou, isTrue);
    });

    testWidgets('mostra o texto do desenho', (tester) async {
      await tester.pumpWidget(
        montar(TelaEsqueciSenha(aoEnviarLink: (_) {}, aoVoltar: () {}, aoAbrirEmail: () {})),
      );

      expect(find.text('Esqueceu a senha?'), findsOneWidget);
      expect(
        find.text('Digite seu e-mail e a gente manda um link pra criar uma nova.'),
        findsOneWidget,
      );
      expect(find.text('Enviar link'), findsOneWidget);
      expect(find.bySemanticsLabel('Voltar'), findsOneWidget);
    });

    testWidgets('depois do envio a mesma tela vira confirmação', (tester) async {
      await tester.pumpWidget(
        montar(
          TelaEsqueciSenha(
            aoEnviarLink: (_) {},
            aoVoltar: () {},
            aoAbrirEmail: () {},
            enviado: true,
          ),
        ),
      );

      expect(find.text('Link enviado'), findsOneWidget);
      expect(find.text('Abrir e-mail'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });
  });

  group('8c — o foco começa no primeiro campo', () {
    testWidgets('quem abre a tela digita o e-mail, não a senha', (tester) async {
      // Estava o contrário: numa tela vazia, o foco nascia no campo de senha e as primeiras
      // teclas de quem chega iam para lá. `9a` sempre fez do jeito certo — o primeiro campo com
      // `autoFoco`, o segundo sem.
      await tester.pumpWidget(
        montar(TelaEntrar(aoEntrar: (_, __) {}, aoCriarConta: () {}, aoEsquecerSenha: () {})),
      );
      await tester.pumpAndSettle();

      final campos = tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(campos, hasLength(2));
      expect(campos[0].obscureText, isFalse, reason: 'o primeiro campo é o e-mail');
      expect(campos[0].focusNode?.hasPrimaryFocus, isTrue);
      expect(campos[1].focusNode?.hasPrimaryFocus, isFalse);
    });
  });
}
