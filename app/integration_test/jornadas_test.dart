// As quatro jornadas de `docs/estrategia-de-testes.html`, em emulador, contra uma API de
// verdade com banco descartável.
//
// São poucas e lentas de propósito: cobrem só o que, quebrando, torna o app inútil. Tudo que dá
// para verificar em teste de widget está lá, não aqui.
//
// Como rodar (a API precisa estar de pé e o banco, vazio):
//
//   cd api && docker compose up -d && uv run alembic upgrade head
//   cd app && flutter test integration_test \
//     --dart-define=MEDEVE_API=http://10.0.2.2:8000
//
// `10.0.2.2` é como o emulador do Android enxerga a máquina de quem roda.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:medeve/app.dart';
import 'package:medeve/dados/agenda.dart';
import 'package:medeve/dados/escuta.dart';
import 'package:medeve/dados/links.dart';
import 'package:medeve/dados/loja.dart';
import 'package:medeve/dados/sessao.dart';
import 'package:medeve/estado/provedores.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Um e-mail diferente por execução: a jornada roda contra um banco que pode já ter rodado
/// antes, e cadastro repetido responde 409 (RN-001).
String emailNovo() => 'jornada-${DateTime.now().microsecondsSinceEpoch}@medeve.atoslogos.com';

const senha = 'senha-da-jornada';

/// O app inteiro, com as fronteiras de plataforma trocadas pelas de teste.
///
/// A cobrança pelo WhatsApp é conferida pela URL montada, sem abrir o app externo — como manda
/// a estratégia.
({Widget arvore, SaidasAnotadas saidas, CofreEmMemoria cofre}) montarApp() {
  final saidas = SaidasAnotadas();
  final cofre = CofreEmMemoria();
  return (
    arvore: ProviderScope(
      overrides: [
        cofreProvider.overrideWithValue(cofre),
        saidasProvider.overrideWithValue(saidas),
        agendaProvider.overrideWithValue(const AgendaVazia()),
        lojaProvider.overrideWithValue(const LojaIndisponivel()),
        escutaProvider.overrideWithValue(const EscutaIndisponivel()),
      ],
      child: const AppMeDeve(),
    ),
    saidas: saidas,
    cofre: cofre,
  );
}

/// Espera a tela chegar ao passo seguinte sem exigir que **toda** animação pare.
///
/// `pumpAndSettle` espera o último quadro animado — e o orbe do Téo, no Início, anima sem fim com
/// o movimento ligado (nos testes de widget ele fica desligado, `flutter_test_config.dart`). Cada
/// jornada esgotava os dez minutos ali. Aqui são quadros por um tempo fixo, que cobre a ida à API.
Future<void> assentar(WidgetTester tester, [Duration por = const Duration(seconds: 1)]) async {
  final fim = DateTime.now().add(por);
  while (DateTime.now().isBefore(fim)) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Espera [alvo] aparecer, quadro a quadro, até [limite] — e não um tempo fixo.
///
/// O emulador do CI (2 núcleos, sem GPU) é várias vezes mais lento que o de quem desenvolve: o
/// sheet de `9b` ainda subia quando um `assentar` de 1 s acabava, e o "Sair" não existia.
Future<void> esperarPor(
  WidgetTester tester,
  Finder alvo, [
  Duration limite = const Duration(seconds: 20),
]) async {
  final fim = DateTime.now().add(limite);
  while (alvo.evaluate().isEmpty) {
    if (DateTime.now().isAfter(fim)) fail('não apareceu em ${limite.inSeconds} s: $alvo');
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Toca em [alvo] assim que ele aparecer — rolando a tela até ele, se preciso.
///
/// A tela do emulador do CI é menor que a de quem desenvolve: em Ajustes, "Sair da conta" fica
/// abaixo da dobra, e o toque fora da tela não acontece (o `tap` só avisa no log).
Future<void> tocar(WidgetTester tester, Finder alvo) async {
  await esperarPor(tester, alvo);
  await tester.ensureVisible(alvo.first);
  // Mais um instante: o widget existe antes de a animação de entrada terminar, e o toque no
  // meio dela pode cair fora do alvo.
  await assentar(tester, const Duration(milliseconds: 500));
  await tester.tap(alvo.first);
}

/// Depois de cada `enterText` vem um `pump`: o botão acende pelo conteúdo do campo (`12d`), e só
/// no quadro seguinte ele aceita o toque — sem isso, cada "Continuar" ficava um passo atrasado.
Future<void> criarConta(WidgetTester tester, String email) async {
  await tester.tap(find.text('Continuar'));
  await assentar(tester);

  await tester.enterText(find.byType(TextField), 'Marina');

  await tester.pump();
  await tester.tap(find.text('Continuar'));
  await assentar(tester);

  await tester.enterText(find.byType(TextField), email);

  await tester.pump();
  await tester.tap(find.text('Continuar'));
  await assentar(tester);

  await tester.enterText(find.byType(TextField), senha);

  await tester.pump();
  await tester.tap(find.text('Criar conta'));
  await assentar(tester, const Duration(seconds: 3));
}

/// Sai da conta por `1l` — o sheet de `9b` confirma.
Future<void> sair(WidgetTester tester) async {
  await tocar(tester, find.text('Ajustes'));
  await tocar(tester, find.text('Sair da conta'));
  await tocar(tester, find.text('Sair'));
  await esperarPor(tester, find.text('Bom te ver de novo'));
}

/// Entra por `8c`. Sair leva direto para lá: quem já esteve dentro tem conta (RN-102).
Future<void> entrar(WidgetTester tester, String email) async {
  expect(find.text('Bom te ver de novo'), findsOneWidget);

  await tester.enterText(find.byType(TextField).first, email);

  await tester.pump();
  await tester.enterText(find.byType(TextField).at(1), senha);
  await tester.pump();
  await tester.tap(find.text('Entrar').last);
  await assentar(tester, const Duration(seconds: 3));
}

Future<void> criarDivida(
  WidgetTester tester, {
  required String nome,
  required String centavos,
}) async {
  await tester.tap(find.bySemanticsLabel('Nova dívida'));
  await assentar(tester);

  await tester.enterText(find.byType(TextField).first, nome);
  await assentar(tester);
  // Reconhecido o nome (`7a`), o campo dá lugar ao cartão da pessoa e o valor passa a ser o
  // primeiro campo — o mesmo que o teste de widget de `7a` faz.
  final reconhecido = find.textContaining('Adicionar às dívidas').evaluate().isNotEmpty;
  await tester.enterText(find.byType(TextField).at(reconhecido ? 0 : 1), centavos);
  await tester.pump();
  // "Salvar" na primeira; "Adicionar às dívidas de …" quando o nome já deve (`7a`, RN-011).
  await tester.tap(find.textContaining(RegExp('^(Salvar|Adicionar às dívidas)')));
  await assentar(tester, const Duration(seconds: 3));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('primeiro uso: conta, lista vazia, primeira dívida', (tester) async {
    final email = emailNovo();
    await tester.pumpWidget(montarApp().arvore);
    await assentar(tester, const Duration(seconds: 3));

    await criarConta(tester, email);
    // `1f` — a lista vazia é o que se vê ao entrar pela primeira vez.
    expect(find.text('Ninguém te deve por aqui'), findsOneWidget);

    await criarDivida(tester, nome: 'Carlos Silva', centavos: '60000');

    // Voltando do detalhe, a pessoa está na lista com o valor emprestado.
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await assentar(tester, const Duration(seconds: 3));
    expect(find.text('Carlos Silva'), findsOneWidget);
    expect(find.textContaining('600,00'), findsWidgets);
  });

  testWidgets('recebimento: entrar por 8c, pagar, cobrar e quitar', (tester) async {
    final email = emailNovo();
    final montado = montarApp();
    await tester.pumpWidget(montado.arvore);
    await assentar(tester, const Duration(seconds: 3));

    await criarConta(tester, email);
    await criarDivida(tester, nome: 'Ana Beatriz', centavos: '40000');
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await assentar(tester, const Duration(seconds: 3));

    // Sair e voltar por `8c`: é o login de verdade, com a sessão nova vindo do servidor.
    await sair(tester);
    await entrar(tester, email);

    expect(find.text('Ana Beatriz'), findsOneWidget);
    // O topo de `5a` mostra o que ainda falta receber, e nada foi pago ainda.
    expect(find.text(r'R$ 400,00'), findsWidgets);

    await tester.tap(find.text('Ana Beatriz'));
    await assentar(tester, const Duration(seconds: 3));

    // `1i` — registrar pagamento; o saldo cai na hora.
    await tester.tap(find.text('Registrar pagamento'));
    await assentar(tester);
    await tester.enterText(find.byType(TextField).first, '10000');
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Confirmar pagamento'));
    await assentar(tester, const Duration(seconds: 3));

    expect(find.text(r'R$ 300,00'), findsWidgets);
    expect(find.textContaining('Já pagou'), findsWidgets);

    // A cobrança monta a URL do WhatsApp, sem sair do app.
    await tester.tap(find.text('Cobrar pelo WhatsApp'));
    await assentar(tester);
    expect(montado.saidas.mensagens.single, contains('Ana'));
    expect(montado.saidas.mensagens.single, contains('300'));

    // Quitar encerra com o que já foi pago (RN-055): o saldo vai a zero e o botão de quitar
    // some, porque não há mais o que encerrar.
    await tester.tap(find.text('Marcar como quitado'));
    await assentar(tester, const Duration(seconds: 3));
    expect(find.text(r'R$ 0,00'), findsWidgets);
    expect(find.text('Marcar como quitado'), findsNothing);

    // E a pessoa sai da lista principal: quem acertou tudo vive em `11c`.
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await assentar(tester, const Duration(seconds: 3));
    expect(find.text('Ninguém te deve por aqui'), findsOneWidget);
  });

  testWidgets('duas dívidas: conta agregada e pagamento na dívida escolhida', (tester) async {
    final email = emailNovo();
    await tester.pumpWidget(montarApp().arvore);
    await assentar(tester, const Duration(seconds: 3));

    await criarConta(tester, email);
    await criarDivida(tester, nome: 'João Pedro', centavos: '50000');
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await assentar(tester, const Duration(seconds: 3));

    // `7a` — o mesmo nome anexa à conta de quem já deve (RN-011).
    await criarDivida(tester, nome: 'João Pedro', centavos: '30000');

    // `7b` — o detalhe soma as duas, e nenhuma está quitada ainda.
    expect(find.textContaining('800,00'), findsWidgets);
    expect(find.text('quitada'), findsNothing);

    // `7c` — pagar escolhendo de qual dívida abater. Sem escolher, o rateio começaria pela
    // mais antiga (a de R$ 500) e a jornada não provaria nada sobre a escolha.
    await tester.tap(find.text('Registrar pagamento'));
    await assentar(tester);
    expect(find.text('Mais antiga primeiro'), findsOneWidget);
    await tester.tap(find.textContaining(r'Dívida · R$ 300'));
    await tester.pump();

    await tester.enterText(find.byType(TextField).first, '30000');

    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Confirmar pagamento'));
    await assentar(tester, const Duration(seconds: 3));

    // A dívida escolhida — a mais nova — é a que fechou; a mais antiga continua inteira.
    expect(find.text('quitada'), findsOneWidget);
    expect(find.textContaining('500,00'), findsWidgets);
  });

  testWidgets('sessão: token expirado renova sozinho, sem jogar para fora', (tester) async {
    final email = emailNovo();
    final montado = montarApp();
    await tester.pumpWidget(montado.arvore);
    await assentar(tester, const Duration(seconds: 3));

    await criarConta(tester, email);
    await criarDivida(tester, nome: 'Bianca Ramos', centavos: '8000');
    await tester.tap(find.bySemanticsLabel('Voltar'));
    await assentar(tester, const Duration(seconds: 3));

    final tokenInicial = await montado.cofre.ler('token_de_acesso');
    expect(tokenInicial, isNotEmpty);

    // A única espera de verdade da suíte, e ela é o objeto do teste: o token precisa **vencer**
    // no relógio do servidor, que não é injetável de fora do processo. A API de teste sobe com
    // um minuto (MINUTOS_DO_TOKEN_DE_ACESSO=1), e os 70 segundos são a margem mínima; a prova
    // de que a variável chegou é a comparação do token no fim — sem ela, esperar não provaria
    // nada.
    await Future<void>.delayed(const Duration(seconds: 70));
    await assentar(tester);

    // Uma ação qualquer depois do vencimento: renova por baixo e segue (RN-102).
    await tester.tap(find.text('Resumo'));
    await assentar(tester, const Duration(seconds: 6));

    expect(find.text('Entrar'), findsNothing);
    expect(find.textContaining('Recebi em'), findsWidgets);

    // A prova de que houve renovação: o token guardado é outro. Sem isto, a jornada passaria
    // igual se a API tivesse subido sem `MINUTOS_DO_TOKEN_DE_ACESSO=1` — o token ainda valeria
    // e nada teria sido exercitado.
    expect(
      await montado.cofre.ler('token_de_acesso'),
      isNot(tokenInicial),
      reason: 'o token não foi renovado — a API subiu sem MINUTOS_DO_TOKEN_DE_ACESSO=1?',
    );
  });
}
