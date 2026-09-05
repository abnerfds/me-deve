import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/teo.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve/telas/teo/sheet_de_escuta.dart';
import 'package:medeve/telas/teo/tela_convite.dart';
import 'package:medeve/telas/teo/tela_conversa.dart';
import 'package:medeve_api/api.dart';

import 'inicio_test.dart' show devedor;
import 'resumo_test.dart' show retrato;

void usarFrameDoDesign(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 880);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

MensagemDaConversa daPessoa(String texto) =>
    MensagemDaConversa(id: 'u1', papel: 'usuario', texto: texto, blocos: []);

MensagemDaConversa doTeo(String texto, {List<BlocoDaConversa> blocos = const []}) =>
    MensagemDaConversa(id: 't1', papel: 'teo', texto: texto, blocos: blocos);

/// O Carlos do retrato canônico, como o Téo o devolve em `3b`.
DevedorNaLista get carlos => devedor(
  nome: 'Carlos Silva',
  inicial: 'C',
  descricao: 'Conserto do carro',
  referencia: DateTime(2026, 6, 2),
  saldo: r'R$ 450,00',
  pago: r'R$ 150,00',
  percentual: 25,
  status: 'atrasada',
  diasDeAtraso: 12,
);

class Registro {
  String? desfazer;
  String? confirmada;
  String? cancelada;
  String? enviado;
  DevedorNaLista? cobrado;
  DevedorNaLista? aberto;
  MesExportado? compartilhado;
  bool resumo = false;
  bool falou = false;
  bool voltou = false;
  bool assinou = false;
}

Widget conversa(
  Registro registro, {
  EstadoDoInicio estado = EstadoDoInicio.comDados,
  List<MensagemDaConversa> mensagens = const [],
  bool pro = true,
  int? restantes,
  int porDia = 3,
  bool enviando = false,
  bool semInternet = false,
  int falhasSeguidas = 0,
}) {
  return MaterialApp(
    theme: construirTema(),
    home: TelaDaConversa(
      estado: estado,
      mensagens: mensagens,
      pro: pro,
      comandosGratisRestantes: restantes,
      comandosGratisPorDia: porDia,
      enviando: enviando,
      semInternet: semInternet,
      falhasSeguidas: falhasSeguidas,
      aoEnviar: (texto) => registro.enviado = texto,
      aoFalar: () => registro.falou = true,
      aoVoltar: () => registro.voltou = true,
      aoTentarDeNovo: () {},
      aoDesfazer: (id) => registro.desfazer = id,
      aoConfirmarProposta: (id) => registro.confirmada = id,
      aoCancelarProposta: (id) => registro.cancelada = id,
      aoCobrarNoWhatsApp: (d) => registro.cobrado = d,
      aoVerDetalhe: (d) => registro.aberto = d,
      aoVerResumo: () => registro.resumo = true,
      aoCompartilharMes: (mes) => registro.compartilhado = mes,
      aoAssinar: () => registro.assinou = true,
    ),
  );
}

void main() {
  group('3b — conversa com o Téo', () {
    testWidgets('assinante vê "incluído no Pro" e nenhum convite', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro));

      expect(find.text('Téo'), findsOneWidget);
      expect(find.text('incluído no Pro'), findsOneWidget);
      expect(find.text('Assinar Pro'), findsNothing);
    });

    testWidgets('a conversa vazia ensina o primeiro comando', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(conversa(Registro()));

      expect(
        find.text('Oi! Diga o que aconteceu — por exemplo: "Anota que o Carlos pagou 100".'),
        findsOneWidget,
      );
    });

    testWidgets('sem lista na tela, ancorar embaixo não faz nada', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro, mensagens: [daPessoa('oi')]));
      await tester.pumpAndSettle();

      // A conversa some da tela — `1m` toma o lugar dela — e a mensagem nova chega junto.
      await tester.pumpWidget(
        conversa(registro, estado: EstadoDoInicio.erro, mensagens: [daPessoa('oi'), doTeo('e aí')]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ops, algo deu errado'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('3b — a conversa fica ancorada embaixo quando chega resposta', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      final muitas = [for (var i = 0; i < 12; i++) daPessoa('mensagem número $i')];

      await tester.pumpWidget(conversa(registro, mensagens: muitas));
      await tester.pumpAndSettle();

      // Mais mensagens do que cabem na tela: a última só aparece se a lista rolar sozinha.
      await tester.pumpWidget(
        conversa(registro, mensagens: [...muitas, doTeo('a última palavra')]),
      );
      await tester.pumpAndSettle();

      expect(find.text('a última palavra'), findsOneWidget);
      final posicao = tester.widget<Scrollable>(find.byType(Scrollable).first).controller!.position;
      expect(posicao.pixels, posicao.maxScrollExtent);
    });

    testWidgets('pergunta e resposta ficam em balões de lados diferentes', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        conversa(
          Registro(),
          mensagens: [
            daPessoa('Quanto o Carlos ainda me deve?'),
            doTeo('O Carlos ainda deve R\$ 450,00 — e está 12 dias atrasado.'),
          ],
        ),
      );

      expect(find.byType(BalaoDaPessoa), findsOneWidget);
      expect(find.byType(BalaoDoTeo), findsOneWidget);
      final pessoa = tester.getTopLeft(find.text('Quanto o Carlos ainda me deve?'));
      final teo = tester.getTopLeft(
        find.text('O Carlos ainda deve R\$ 450,00 — e está 12 dias atrasado.'),
      );
      expect(pessoa.dx, greaterThan(teo.dx));
    });

    testWidgets('4d — o valor da resposta do mês sai em negrito verde', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        conversa(
          Registro(),
          mensagens: [
            doTeo(r'Você recebeu R$ 320 em agosto.', blocos: [BlocoDaConversa(tipo: 'resumo')]),
          ],
        ),
      );

      final texto = tester.widget<Text>(
        find.descendant(of: find.byType(BalaoDoTeo), matching: find.byType(Text)),
      );
      final pedacos = (texto.textSpan! as TextSpan).children!.cast<TextSpan>();
      final valor = pedacos.firstWhere((p) => p.text == r'R$ 320');
      final resto = pedacos.firstWhere((p) => p.text != r'R$ 320');

      expect(valor.style?.fontWeight, FontWeight.w700);
      expect(valor.style?.color, paletaClara.acao);
      // E o resto da frase continua preto: verde em tudo seria só barulho.
      expect(resto.style?.color, isNot(paletaClara.acao));
    });

    testWidgets('3b — fora do resumo do mês, o valor é negrito preto', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        conversa(Registro(), mensagens: [doTeo(r'O Carlos ainda deve R$ 450,00.')]),
      );

      final texto = tester.widget<Text>(
        find.descendant(of: find.byType(BalaoDoTeo), matching: find.byType(Text)),
      );
      final valor = (texto.textSpan! as TextSpan).children!.cast<TextSpan>().firstWhere(
        (p) => p.text == r'R$ 450,00',
      );
      // `3b` marca o valor em negrito e mantém a cor da frase: o verde é de `4d`, onde o número
      // é a resposta inteira.
      expect(valor.style?.fontWeight, FontWeight.w700);
      // O span não pinta cor própria: ele herda a da frase. Antes o estilo trazia a cor dentro,
      // e agora ela vem do tema — o que este teste guarda é que o valor **não** ganha o verde de
      // `4d`, onde o número é a resposta inteira.
      expect(valor.style?.color, isNot(paletaClara.acao));
      expect(texto.style?.color, isNot(paletaClara.acao));
    });

    testWidgets('o card do devedor traz saldo e as duas saídas', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(
        conversa(
          registro,
          mensagens: [
            doTeo(
              'O Carlos ainda deve R\$ 450,00.',
              blocos: [BlocoDaConversa(tipo: 'devedor', devedor: carlos)],
            ),
          ],
        ),
      );

      expect(find.text('Carlos Silva'), findsOneWidget);
      expect(find.text(r'R$ 450,00'), findsOneWidget);

      await tester.tap(find.text('Cobrar no WhatsApp'));
      await tester.tap(find.text('Ver detalhe'));
      expect(registro.cobrado?.nome, 'Carlos Silva');
      expect(registro.aberto?.nome, 'Carlos Silva');
    });

    testWidgets('devedor em dia troca o vermelho pelo verde', (tester) async {
      usarFrameDoDesign(tester);
      final emDia = devedor(
        nome: 'Ana Beatriz',
        inicial: 'A',
        descricao: 'Aluguel',
        referencia: DateTime(2026, 7, 14),
        saldo: r'R$ 380,00',
        pago: r'R$ 20,00',
        percentual: 5,
        status: 'em_dia',
      );

      await tester.pumpWidget(
        conversa(
          Registro(),
          mensagens: [
            doTeo(
              'A Ana deve R\$ 380,00.',
              blocos: [BlocoDaConversa(tipo: 'devedor', devedor: emDia)],
            ),
          ],
        ),
      );

      expect(tester.widget<Text>(find.text(r'R$ 380,00')).style?.color, paletaClara.acao);
    });

    testWidgets('RN-173 — o card verde traz "Desfazer"', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(
        conversa(
          registro,
          mensagens: [
            doTeo(
              'Anotado! Ficou assim:',
              blocos: [
                BlocoDaConversa(
                  tipo: 'feito',
                  titulo: r'+ R$ 100,00 · hoje, 27/08',
                  detalhe: r'Carlos agora deve R$ 350',
                  journalId: 'j-1',
                ),
              ],
            ),
          ],
        ),
      );

      expect(find.text(r'+ R$ 100,00 · hoje, 27/08'), findsOneWidget);
      expect(find.text(r'Carlos agora deve R$ 350'), findsOneWidget);

      await tester.tap(find.text('Desfazer'));
      expect(registro.desfazer, 'j-1');
    });

    testWidgets('sem journal não há "Desfazer" — não tem o que desfazer', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        conversa(
          Registro(),
          mensagens: [
            doTeo(
              'Apaguei a dívida.',
              blocos: [
                BlocoDaConversa(
                  tipo: 'feito',
                  titulo: 'Dívida apagada',
                  detalhe: 'não dá pra desfazer',
                ),
              ],
            ),
          ],
        ),
      );

      expect(find.text('Dívida apagada'), findsOneWidget);
      expect(find.text('Desfazer'), findsNothing);
    });

    testWidgets('digitar troca o microfone por enviar', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro));

      expect(find.bySemanticsLabel('Falar com o Téo'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Carlos pagou 100');
      await tester.pump();

      expect(find.bySemanticsLabel('Enviar'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Enviar'));
      expect(registro.enviado, 'Carlos pagou 100');

      // O campo esvazia: a mensagem já foi.
      expect(tester.widget<TextField>(find.byType(TextField)).controller?.text, '');
    });

    testWidgets('mensagem só de espaços não é enviada', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro));

      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.send);
      expect(registro.enviado, isNull);
    });

    testWidgets('com o campo vazio o botão fala', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro));

      await tester.tap(find.bySemanticsLabel('Falar com o Téo'));
      expect(registro.falou, isTrue);
    });

    testWidgets('o disco verde é sempre o microfone', (tester) async {
      // No desenho ele nunca vira teclado: o Téo é agente de voz, e quem quiser digitar toca no
      // campo de texto ao lado, que já diz "Fale ou digite…". Sem permissão, o toque abre o
      // pedido de microfone — que é o que precisa aparecer, e some quando o botão troca de cara.
      usarFrameDoDesign(tester);
      await tester.pumpWidget(conversa(Registro()));

      expect(find.bySemanticsLabel('Digitar'), findsNothing);
      expect(find.bySemanticsLabel('Falar com o Téo'), findsOneWidget);
    });

    testWidgets('enquanto o Téo responde, o botão espera', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro, enviando: true));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(CircularProgressIndicator));
      expect(registro.falou, isFalse);
    });

    testWidgets('a seta volta', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro));

      await tester.tap(find.bySemanticsLabel('Voltar'));
      expect(registro.voltou, isTrue);
    });

    testWidgets('RN-163 — carregando mostra skeletons, nunca tela cheia de spinner', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(conversa(Registro(), estado: EstadoDoInicio.carregando));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(EsqueletoDeCard), findsWidgets);
      // A segunda metade do nome: nenhuma tela cheia de spinner (`11a`).
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('erro reaproveita 1m', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(conversa(Registro(), estado: EstadoDoInicio.erro, semInternet: true));

      expect(find.text('Você está sem internet'), findsOneWidget);
    });

    testWidgets('bloco de texto solto vira balão', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        conversa(
          Registro(),
          mensagens: [
            MensagemDaConversa(
              id: 't2',
              papel: 'teo',
              texto: '',
              blocos: [BlocoDaConversa(tipo: 'texto', texto: 'Pronto!')],
            ),
          ],
        ),
      );

      expect(find.text('Pronto!'), findsOneWidget);
    });

    testWidgets('bloco desconhecido não desenha nada', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        conversa(
          Registro(),
          mensagens: [
            doTeo('Olha só:', blocos: [BlocoDaConversa(tipo: 'grafico_novo')]),
          ],
        ),
      );

      expect(find.text('Olha só:'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('bloco sem o dado que ele promete é ignorado', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        conversa(
          Registro(),
          mensagens: [
            doTeo(
              'Olha só:',
              blocos: [
                BlocoDaConversa(tipo: 'devedor'),
                BlocoDaConversa(tipo: 'resumo'),
                BlocoDaConversa(tipo: 'proposta'),
                BlocoDaConversa(tipo: 'confirmacao'),
              ],
            ),
          ],
        ),
      );

      expect(find.byType(DevedorNaConversa), findsNothing);
      expect(find.byType(PropostaNaConversa), findsNothing);
      expect(find.byType(ConfirmacaoNaConversa), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('4b — criar dívida por voz', () {
    MensagemDaConversa proposta() => doTeo(
      'Entendi assim — confere?',
      blocos: [
        BlocoDaConversa(
          tipo: 'proposta',
          titulo: 'Entendi assim — confere?',
          detalhe: 'Bianca Ramos',
          propostaId: 'p-1',
          rotuloDaAcao: 'Criar dívida',
          campos: [
            CampoDaProposta(rotulo: 'Valor', valor: r'R$ 80,00'),
            CampoDaProposta(rotulo: 'Emprestado em', valor: '26/08', nota: 'ontem'),
            CampoDaProposta(rotulo: 'Pagar até', valor: '15/09'),
          ],
        ),
      ],
    );

    testWidgets('o card mostra o que o Téo entendeu, campo a campo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(conversa(Registro(), mensagens: [proposta()]));

      expect(find.text('Entendi assim — confere?'), findsNWidgets(1));
      expect(find.text('Bianca Ramos'), findsOneWidget);
      expect(find.text('B'), findsOneWidget);
      expect(find.text('Valor'), findsOneWidget);
      expect(find.text(r'R$ 80,00'), findsOneWidget);
      expect(find.text('Emprestado em'), findsOneWidget);
      // `4b` desenha "**ontem, 26/08**": a nota que o servidor manda com a data entra na linha.
      // Sem ela, conferir a proposta virava conta de calendário.
      expect(find.text('ontem, 26/08'), findsOneWidget);
      expect(find.text('Pagar até'), findsOneWidget);
      expect(find.text('15/09'), findsOneWidget);
    });

    testWidgets('RN-171 — só o toque em "Criar dívida" executa', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro, mensagens: [proposta()]));

      expect(registro.confirmada, isNull);
      await tester.tap(find.text('Criar dívida'));
      expect(registro.confirmada, 'p-1');
    });

    testWidgets('o chip preenchido usa o par de contraste do fundo', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(conversa(Registro(), mensagens: [proposta()]));

      // "Criar dívida" é o chip cheio verde: branco em cima dele dá 2:1 no tema escuro, e o
      // mesmo vale para o vermelho do "Apagar dívida" (`16e`).
      expect(tester.widget<Text>(find.text('Criar dívida')).style?.color, paletaClara.sobreAcao);
    });

    testWidgets('"Corrigir" desiste da proposta', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro, mensagens: [proposta()]));

      await tester.tap(find.text('Corrigir'));
      expect(registro.cancelada, 'p-1');
      expect(registro.confirmada, isNull);
    });

    testWidgets('o aviso de quem já está na lista aparece no card', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        conversa(
          Registro(),
          mensagens: [
            doTeo(
              'Confere?',
              blocos: [
                BlocoDaConversa(
                  tipo: 'proposta',
                  detalhe: 'Carlos Silva',
                  propostaId: 'p-2',
                  aviso: 'já está na sua lista',
                  rotuloDaAcao: 'Criar dívida',
                  campos: [CampoDaProposta(rotulo: 'Valor', valor: r'R$ 50,00')],
                ),
              ],
            ),
          ],
        ),
      );

      expect(find.text('já está na sua lista'), findsOneWidget);
    });
  });

  group('4c — apagar com proteção', () {
    MensagemDaConversa confirmacao() => doTeo(
      'Confirma?',
      blocos: [
        BlocoDaConversa(
          tipo: 'confirmacao',
          titulo: 'Tem certeza?',
          aviso:
              'Isso apaga a dívida de R\$ 380,00 de Ana Beatriz e o histórico dela. '
              'Não dá pra desfazer.',
          propostaId: 'p-9',
          rotuloDaAcao: 'Apagar dívida',
        ),
      ],
    );

    testWidgets('a perda é nomeada antes de qualquer botão', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(conversa(Registro(), mensagens: [confirmacao()]));

      expect(find.text('Tem certeza?'), findsOneWidget);
      expect(
        find.text(
          'Isso apaga a dívida de R\$ 380,00 de Ana Beatriz e o histórico dela. '
          'Não dá pra desfazer.',
        ),
        findsOneWidget,
      );
      expect(find.text('Apagar dívida'), findsOneWidget);
      expect(find.text('Cancelar'), findsOneWidget);

      // `4c` — os dois chips da decisão têm 20 de folga lateral, contra os 18 da conversa: aqui
      // eles são a escolha inteira, e o corpo maior é o que os separa de um chip de atalho.
      for (final chip in tester.widgetList<ChipDaConversa>(find.byType(ChipDaConversa))) {
        expect(chip.folgaLateral, 20);
      }
    });

    testWidgets('cancelar não apaga', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro, mensagens: [confirmacao()]));

      await tester.tap(find.text('Cancelar'));
      expect(registro.cancelada, 'p-9');
      expect(registro.confirmada, isNull);
    });

    testWidgets('o botão destrutivo leva o verbo e a cor de perda', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro, mensagens: [confirmacao()]));

      // Sobre o vermelho cheio vale o par de contraste de `16e`, e não o branco: no tema
      // escuro o vermelho clareia até virar salmão, e branco em cima dele dá 2,4:1 — no chip
      // que confirma um apagamento.
      expect(
        tester.widget<Text>(find.text('Apagar dívida')).style?.color,
        paletaClara.sobreDestrutiva,
      );
      await tester.tap(find.text('Apagar dívida'));
      expect(registro.confirmada, 'p-9');
    });
  });

  group('4d — resumo na conversa', () {
    testWidgets('o gráfico entra compacto, com a saída para o Resumo', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(
        conversa(
          registro,
          mensagens: [
            doTeo(
              'Você recebeu R\$ 320 em agosto — seu melhor mês até agora.',
              blocos: [BlocoDaConversa(tipo: 'resumo', resumo: retrato)],
            ),
          ],
        ),
      );

      expect(find.text('jun'), findsOneWidget);
      expect(find.text('jul'), findsOneWidget);
      expect(find.text('ago'), findsOneWidget);
      // Compacto: sem o título da tela de Resumo.
      expect(find.text('Recebi por mês'), findsNothing);

      await tester.tap(find.text('Ver resumo completo'));
      expect(registro.resumo, isTrue);
    });
  });

  group('12c — sem Pro', () {
    testWidgets('o contador substitui "incluído no Pro" e abre o plano', (tester) async {
      usarFrameDoDesign(tester);
      final registro = Registro();
      await tester.pumpWidget(conversa(registro, pro: false, restantes: 1));

      expect(find.text('2 de 3 comandos grátis hoje'), findsOneWidget);
      expect(find.text('incluído no Pro'), findsNothing);

      await tester.tap(find.text('Assinar Pro'));
      expect(registro.assinou, isTrue);
    });

    testWidgets('RN-144 — a cota do dia é a que o servidor mandou, não um 3 escrito aqui', (
      tester,
    ) async {
      usarFrameDoDesign(tester);
      // Quem decide quantos comandos cabem no dia é a API. Com o número escrito no app, o dia em
      // que a configuração mudasse deixaria a tela contando errado sem ninguém perceber.
      await tester.pumpWidget(conversa(Registro(), pro: false, restantes: 2, porDia: 5));

      expect(find.text('3 de 5 comandos grátis hoje'), findsOneWidget);
    });

    testWidgets('sem contador conhecido, mostra a linha do Pro', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(conversa(Registro(), pro: false));
      expect(find.text('incluído no Pro'), findsOneWidget);
    });
  });

  group('3c — ouvindo', () {
    Widget escuta({
      String transcricao = 'Anota que o Carlos me pagou cem reais hoje',
      VoidCallback? aoEnviar,
      VoidCallback? aoCancelar,
      VoidCallback? aoDigitar,
    }) {
      return MaterialApp(
        theme: construirTema(),
        home: Scaffold(
          body: SheetDeEscuta(
            transcricao: transcricao,
            aoEnviar: aoEnviar ?? () {},
            aoCancelar: aoCancelar ?? () {},
            aoDigitar: aoDigitar ?? () {},
          ),
        ),
      );
    }

    testWidgets('mostra a transcrição ao vivo e a instrução', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(escuta());

      expect(find.text('TÉO ESTÁ OUVINDO…'), findsOneWidget);
      expect(find.text('"Anota que o Carlos me pagou cem reais hoje"'), findsOneWidget);
      expect(
        // O `✕` virou ícone no meio da frase, então a busca é por trecho.
        find.textContaining('Toque no verde pra enviar'),
        findsOneWidget,
      );
    });

    testWidgets('sem nada dito ainda, convida a falar', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(escuta(transcricao: ''));

      expect(find.text('Pode falar…'), findsOneWidget);
      expect(find.bySemanticsLabel('Ouvindo'), findsOneWidget);
    });

    testWidgets('WCAG 2.5.1 — toque envia, sem precisar segurar', (tester) async {
      usarFrameDoDesign(tester);
      var enviou = false;
      var cancelou = false;
      var digitou = false;
      await tester.pumpWidget(
        escuta(
          aoEnviar: () => enviou = true,
          aoCancelar: () => cancelou = true,
          aoDigitar: () => digitou = true,
        ),
      );

      await tester.tap(find.bySemanticsLabel('Enviar o que eu falei'));
      await tester.tap(find.bySemanticsLabel('Cancelar'));
      await tester.tap(find.text('Aa'));
      expect([enviou, cancelou, digitou], everyElement(isTrue));
    });
  });

  group('12c — permissão do microfone', () {
    Widget permissao({
      bool negadaDeVez = false,
      VoidCallback? aoPermitir,
      VoidCallback? aoDigitar,
    }) {
      return MaterialApp(
        theme: construirTema(),
        home: Scaffold(
          body: SheetDePermissaoDeMicrofone(
            negadaDeVez: negadaDeVez,
            aoPermitir: aoPermitir ?? () {},
            aoDigitar: aoDigitar ?? () {},
          ),
        ),
      );
    }

    testWidgets('é convite, não bloqueio', (tester) async {
      usarFrameDoDesign(tester);
      var permitiu = false;
      var digitou = false;
      await tester.pumpWidget(
        permissao(aoPermitir: () => permitiu = true, aoDigitar: () => digitou = true),
      );

      expect(find.text('Deixa o Téo ouvir você?'), findsOneWidget);
      expect(
        find.text('Sem microfone, o Téo continua inteiro por texto — é só digitar.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Permitir'));
      await tester.tap(find.text('Prefiro digitar'));
      expect([permitiu, digitou], everyElement(isTrue));
    });

    testWidgets('negada de vez, o caminho é os Ajustes do Android', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(permissao(negadaDeVez: true));

      expect(find.text('Ative o microfone nos Ajustes do Android'), findsOneWidget);
      expect(find.text('Abrir ajustes'), findsOneWidget);
    });
  });

  group('4f — Téo sem Pro', () {
    Widget convite({int usados = 2, VoidCallback? aoAssinar, VoidCallback? aoUsar}) {
      return MaterialApp(
        theme: construirTema(),
        home: Scaffold(
          body: ConviteDoTeo(
            usados: usados,
            aoAssinar: aoAssinar ?? () {},
            aoUsarComandoGratis: aoUsar ?? () {},
          ),
        ),
      );
    }

    testWidgets('convida, com o contador do desenho', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(convite());

      expect(find.text('Esse é o Téo. Diga: "Anota que o Carlos pagou 100"'), findsOneWidget);
      expect(
        find.text(
          'O Téo registra pagamentos, cria dívidas, responde perguntas e cobra por '
          'você. Experimente 3 comandos grátis — depois, faz parte do Pro.',
        ),
        findsOneWidget,
      );
      expect(find.text('2 de 3 comandos grátis usados'), findsOneWidget);
      expect(find.text('Assinar Pro · 1 mês grátis'), findsOneWidget);
    });

    testWidgets('com comando sobrando, dá para usar sem pagar', (tester) async {
      usarFrameDoDesign(tester);
      var usou = false;
      var assinou = false;
      await tester.pumpWidget(convite(aoUsar: () => usou = true, aoAssinar: () => assinou = true));

      await tester.tap(find.text('Usar comando grátis'));
      await tester.tap(find.text('Assinar Pro · 1 mês grátis'));
      expect([usou, assinou], everyElement(isTrue));
    });

    testWidgets('RN-144 — acabados os três, sobra o convite', (tester) async {
      usarFrameDoDesign(tester);
      var usou = false;
      await tester.pumpWidget(convite(usados: 3, aoUsar: () => usou = true));

      expect(find.text('Seus comandos grátis de hoje acabaram'), findsOneWidget);
      await tester.tap(find.text('Usar comando grátis'));
      expect(usou, isFalse);
    });
  });

  group('1u — toast do Téo', () {
    testWidgets('entra com fade e some sozinho', (tester) async {
      usarFrameDoDesign(tester);
      var fechou = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: ToastDoTeo(
              mensagem: r'Pagamento de R$ 100,00 anotado',
              duracao: const Duration(seconds: 2),
              aoFechar: () => fechou = true,
            ),
          ),
        ),
      );

      // Nasce transparente e sobe: o movimento de 180ms de `12f`.
      final fade = find.descendant(
        of: find.byType(ToastDoTeo),
        matching: find.byType(FadeTransition),
      );
      expect(tester.widget<FadeTransition>(fade.first).opacity.value, 0);
      await tester.pump(const Duration(milliseconds: 180));
      expect(tester.widget<FadeTransition>(fade.first).opacity.value, 1);
      expect(find.text(r'Pagamento de R$ 100,00 anotado'), findsOneWidget);
      expect(fechou, isFalse);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(fechou, isTrue);
    });

    testWidgets('RN-120 — a ação fica à direita, com alvo de 48dp', (tester) async {
      usarFrameDoDesign(tester);
      var desfez = false;
      var fechou = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: ToastDoTeo(
              mensagem: 'Rafael Costa quitado',
              rotuloDaAcao: 'Desfazer',
              aoTocarNaAcao: () => desfez = true,
              aoFechar: () => fechou = true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 180));

      expect(tester.getSize(find.text('Desfazer')).height, lessThan(48));
      final alvo = find.ancestor(of: find.text('Desfazer'), matching: find.byType(InkWell));
      expect(tester.getSize(alvo.first).height, greaterThanOrEqualTo(48));

      await tester.tap(find.text('Desfazer'));
      await tester.pumpAndSettle();
      expect(desfez, isTrue);
      // Usada a ação, o toast sai — não fica um "Desfazer" que já foi usado na tela.
      expect(fechou, isTrue);
    });

    testWidgets('sem ação, é só o aviso', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: ToastDoTeo(mensagem: 'Lembrete diário desligado', aoFechar: () {}),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 180));

      expect(find.text('Lembrete diário desligado'), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
      await tester.pump(const Duration(seconds: 6));
      await tester.pump(const Duration(milliseconds: 180));
    });

    testWidgets('sair da tela antes do tempo não estoura', (tester) async {
      usarFrameDoDesign(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: ToastDoTeo(mensagem: 'Anotado', aoFechar: () {}),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 180));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 8));
      expect(tester.takeException(), isNull);
    });
  });
}
