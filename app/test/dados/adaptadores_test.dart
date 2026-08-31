import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/agenda.dart';
import 'package:medeve/dados/anuncios_do_dispositivo.dart';
import 'package:medeve/dados/erros.dart';
import 'package:medeve/dados/escuta.dart';
import 'package:medeve/dados/lembretes.dart';
import 'package:medeve/dados/links.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:medeve/dados/loja.dart';
import 'package:medeve/estado/chamada.dart';
import 'package:timezone/data/latest_all.dart' as fusos;
import 'package:timezone/timezone.dart' as tz;

/// As implementações "não tem" de cada fronteira. Elas são o padrão em aparelho sem o recurso,
/// e o que o app faz com elas é o caminho de `12c` e de `2a` sem loja.
void main() {
  test('agenda vazia não devolve ninguém', () async {
    // `1g` — sem permissão de contatos, o botão volta sem nome e o campo continua como estava.
    expect(await const AgendaVazia().escolher(), isNull);
  });

  test('aparelho que não ouve responde não a tudo', () async {
    const escuta = EscutaIndisponivel();
    expect(await escuta.preparar(), isFalse);
    expect(await escuta.disponivel(), isFalse);

    var ouviu = false;
    await escuta.ouvir((_, __) => ouviu = true);
    await escuta.parar();
    await escuta.cancelar();
    // Sem microfone não há o que ajustar: abrir os Ajustes é um nada que não quebra a tela.
    await escuta.abrirAjustes();
    expect(ouviu, isFalse);
  });

  test('sem anúncio, nada carrega e nada aparece', () async {
    final anuncios = SemAnuncios();

    await anuncios.preparar();
    await anuncios.prepararIntersticial();
    await anuncios.descartar();

    expect(anuncios.faixa(), isNull);
    expect(await anuncios.mostrarIntersticial(), isFalse);
  });

  group('RN-140 — a leitura do evento da loja', () {
    PurchaseDetails evento(String produto, PurchaseStatus status) => PurchaseDetails(
      productID: produto,
      verificationData: PurchaseVerificationData(
        localVerificationData: 'local',
        serverVerificationData: 'token-do-play',
        source: 'google_play',
      ),
      transactionDate: '1756000000000',
      status: status,
    )..pendingCompletePurchase = status == PurchaseStatus.purchased;

    test('compra aprovada do produto certo é a que vira token', () {
      final leitura = lerCompra(evento('pro_mensal', PurchaseStatus.purchased), 'pro_mensal');
      expect(leitura.minha, isTrue);
      expect(leitura.encerra, isTrue);
      expect(leitura.aprovada, isTrue);
    });

    test('compra restaurada também é assinatura válida', () {
      expect(lerCompra(evento('pro_mensal', PurchaseStatus.restored), 'pro_mensal').aprovada, true);
    });

    test('pendente não encerra: a folha do Play ainda está aberta', () {
      final leitura = lerCompra(evento('pro_mensal', PurchaseStatus.pending), 'pro_mensal');
      expect(leitura.encerra, isFalse);
      expect(leitura.aprovada, isFalse);
    });

    test('cancelada e com erro encerram sem aprovar', () {
      for (final status in [PurchaseStatus.canceled, PurchaseStatus.error]) {
        final leitura = lerCompra(evento('pro_mensal', status), 'pro_mensal');
        expect(leitura.encerra, isTrue, reason: '$status');
        expect(leitura.aprovada, isFalse, reason: '$status');
      }
    });

    test('RN-140 — o primeiro evento que encerra decide, e a inscrição morre no fim', () async {
      final concluidas = <String>[];
      final controle = StreamController<List<PurchaseDetails>>();

      final compra = acompanharCompra(
        oferta: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
        eventos: controle.stream,
        concluir: (c) async => concluidas.add(c.productID),
        abrirAFolha: () async {
          // O Play manda o pendente antes do resultado, e repete o aprovado na restauração.
          controle.add([evento('pro_mensal', PurchaseStatus.pending)]);
          controle.add([evento('pro_mensal', PurchaseStatus.purchased)]);
          controle.add([evento('pro_mensal', PurchaseStatus.purchased)]);
        },
      );

      final feita = await compra;
      expect(feita?.token, 'token-do-play');
      // O pendente não conclui; os dois aprovados sim — o Play precisa saber que entregamos.
      expect(concluidas, ['pro_mensal', 'pro_mensal']);
      expect(controle.hasListener, isFalse, reason: 'a inscrição ficou viva depois da compra');
      await controle.close();
    });

    test('a folha que nem abre não deixa inscrição viva', () async {
      final controle = StreamController<List<PurchaseDetails>>();

      await expectLater(
        acompanharCompra(
          oferta: const OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99'),
          eventos: controle.stream,
          concluir: (_) async {},
          abrirAFolha: () async => throw StateError('o Play recusou abrir a folha'),
        ),
        throwsA(isA<StateError>()),
      );

      // Sem o `finally`, a inscrição vivia para sempre e o `await` nunca voltava.
      expect(controle.hasListener, isFalse);
      await controle.close();
    });

    test('evento de outro produto é ignorado', () {
      final leitura = lerCompra(evento('outra_coisa', PurchaseStatus.purchased), 'pro_mensal');
      expect(leitura.minha, isFalse);
      expect(leitura.encerra, isFalse);
      expect(leitura.aprovada, isFalse);
    });
  });

  test('aparelho sem loja não vende', () async {
    const loja = LojaIndisponivel();
    const oferta = OfertaDoPro(id: 'pro_mensal', preco: r'R$ 7,99');

    expect(await loja.disponivel(), isFalse);
    expect(await loja.oferta(), isNull);
    expect(await loja.comprar(oferta), isNull);
    expect(const CompraFeita(produto: 'pro_mensal', token: 't').token, 't');
  });

  test('1h — a URL do WhatsApp leva a mensagem codificada, sem número', () {
    // A estratégia manda verificar a URL montada em vez de abrir o aplicativo de verdade.
    final url = urlDoWhatsApp('Oi Carlos! Passando pra lembrar dos R\$ 450 & do lanche.');

    expect(url.host, 'wa.me');
    expect(url.path, '/');
    expect(url.queryParameters['text'], 'Oi Carlos! Passando pra lembrar dos R\$ 450 & do lanche.');
    // Sem número: a pessoa escolhe o contato na própria folha do WhatsApp.
    expect(url.toString(), startsWith('https://wa.me/?text='));
    expect(url.toString(), contains('%26'));
  });

  test('as saídas anotadas guardam o que teria sido aberto', () async {
    final saidas = SaidasAnotadas();
    await saidas.abrirWhatsApp('Oi Carlos!');
    await saidas.abrirEndereco(Enderecos.privacidade);

    expect(saidas.mensagens, ['Oi Carlos!']);
    expect(saidas.enderecos, [Enderecos.privacidade]);
  });

  test('RN-161 — falha de rede vira mensagem de tela, sem campo culpado', () {
    final falha = FalhaNaTela.de(const ErroDeRede(semInternet: true));

    expect(falha.semInternet, isTrue);
    expect(falha.campo, isNull);
    expect(falha.mensagem, contains('sem internet'));
  });

  _lembretes();

  test('erro da API leva o campo, a regra e os atalhos de plano e prazo', () {
    final falha = FalhaNaTela.de(
      const ErroDaApiLocal(status: 402, mensagem: 'Isso faz parte do Pro.', regra: 'RN-145'),
    );

    expect(falha.precisaSerPro, isTrue);
    expect(falha.foraDoPrazo, isFalse);
    expect(falha.mensagem, 'Isso faz parte do Pro.');
  });
}

/// `1l` — o texto e a hora do lembrete diário, que é onde mora a decisão.
void _lembretes() {
  group('12c — quando o aparelho pode ouvir', () {
    test('sem permissão, não liga o motor nem pede nada', () async {
      var ligou = false;
      final pode = await podeOuvir(
        temPermissao: () async => false,
        motorLigado: false,
        ligarMotor: () async {
          ligou = true;
          return true;
        },
      );

      expect(pode, isFalse);
      // Ligar o motor abriria o diálogo do sistema pelas costas de quem só abriu o app.
      expect(ligou, isFalse);
    });

    test('com permissão e motor desligado, liga em silêncio', () async {
      var ligou = false;
      final pode = await podeOuvir(
        temPermissao: () async => true,
        motorLigado: false,
        ligarMotor: () async {
          ligou = true;
          return true;
        },
      );

      // `isAvailable` é falso enquanto ninguém chamar `initialize` — e era por isso que a barra
      // mostrava o convite de `12c` para quem já tinha dado a permissão.
      expect(pode, isTrue);
      expect(ligou, isTrue);
    });

    test('motor já ligado responde na hora, sem ligar de novo', () async {
      var ligou = false;
      final pode = await podeOuvir(
        temPermissao: () async => true,
        motorLigado: true,
        ligarMotor: () async {
          ligou = true;
          return true;
        },
      );

      expect(pode, isTrue);
      expect(ligou, isFalse);
    });

    test('motor que não liga responde que não dá para ouvir', () async {
      final pode = await podeOuvir(
        temPermissao: () async => true,
        motorLigado: false,
        ligarMotor: () async => false,
      );

      expect(pode, isFalse);
    });
  });

  group('lembretes de cobrança', () {
    setUpAll(() {
      fusos.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
    });

    test('sem ninguém atrasado, não há o que lembrar', () {
      expect(textoDoLembrete(const LembreteDeHoje(atrasados: 0, primeiroNome: null)), isNull);
    });

    test('RN-147 — uma pessoa atrasada vira um lembrete com o primeiro nome', () {
      expect(
        textoDoLembrete(const LembreteDeHoje(atrasados: 1, primeiroNome: 'Carlos')),
        'Carlos está te devendo — que tal lembrar hoje?',
      );
    });

    test('RN-147 — mais de uma vira contagem, sem nome na tela de bloqueio', () {
      expect(
        textoDoLembrete(const LembreteDeHoje(atrasados: 3, primeiroNome: 'Carlos')),
        '3 pessoas estão atrasadas com você.',
      );
    });

    test('sem nome conhecido, o texto cai na contagem — no singular', () {
      expect(
        textoDoLembrete(const LembreteDeHoje(atrasados: 1, primeiroNome: null)),
        '1 pessoa está atrasada com você.',
      );
    });

    test('antes das 9h, o lembrete é de hoje mesmo', () {
      final agora = tz.TZDateTime(tz.local, 2026, 8, 27, 7, 30);
      expect(proximoHorario(agora), tz.TZDateTime(tz.local, 2026, 8, 27, 9));
    });

    test('depois das 9h, fica para amanhã', () {
      final agora = tz.TZDateTime(tz.local, 2026, 8, 27, 10, 30);
      expect(proximoHorario(agora), tz.TZDateTime(tz.local, 2026, 8, 28, 9));
    });

    test('às 9h em ponto já passou: o de hoje seria agora', () {
      final agora = tz.TZDateTime(tz.local, 2026, 8, 27, 9);
      expect(proximoHorario(agora), tz.TZDateTime(tz.local, 2026, 8, 28, 9));
    });

    test('RN-147 — o fuso do lembrete é São Paulo, não o do relógio do aparelho', () {
      // `tz.local` fica em UTC até alguém chamar `setLocalLocation`, e isso só acontecia dentro
      // de `preparar()`. Quem já tinha o interruptor ligado receberia o aviso às 6h.
      //
      // A restauração vai no `addTearDown` porque uma falha no meio do teste pularia a linha do
      // fim e deixaria `tz.local` em UTC para todos os testes seguintes deste arquivo — um
      // vermelho contaminando os vizinhos e escondendo a própria causa.
      addTearDown(() => tz.setLocalLocation(tz.getLocation('America/Sao_Paulo')));
      tz.setLocalLocation(tz.UTC);
      expect(fusoDoLembrete().name, 'America/Sao_Paulo');

      final agora = tz.TZDateTime(fusoDoLembrete(), 2026, 8, 27, 7, 30);
      final agendado = agendamentoDoLembrete(
        avisarAtraso: true,
        todoDia: true,
        hoje: const LembreteDeHoje(atrasados: 1, primeiroNome: 'Carlos'),
        agora: agora,
      );
      expect(agendado!.quando.hour, 9);
      expect(agendado.quando.location.name, 'America/Sao_Paulo');
    });

    test('RN-060 — "hoje" é o dia de São Paulo, não o do relógio do aparelho', () {
      // Duas da manhã em Londres é ainda o dia 26 em São Paulo. Com o instante escrito aqui, o
      // teste diz qual dia é o certo em vez de perguntar de novo ao mesmo relógio que respondeu.
      final instante = DateTime.utc(2026, 8, 27, 2, 30);

      expect(diaEmSaoPaulo(instante), DateTime(2026, 8, 26));
      // Do outro lado da meia-noite de lá: 3h30 UTC já é o dia 27 em São Paulo.
      expect(diaEmSaoPaulo(DateTime.utc(2026, 8, 27, 3, 30)), DateTime(2026, 8, 27));
      // Data pura: a hora não entra, senão "hoje" viraria "agora".
      expect(diaEmSaoPaulo(instante).hour, 0);
      expect(diaEmSaoPaulo(instante).minute, 0);
      // `hojeEmSaoPaulo` é `diaEmSaoPaulo(DateTime.now())`: comparar os dois aqui compararia
      // duas leituras do mesmo relógio, e passaria com qualquer conversão. O que ele tem de
      // devolver é uma data pura — isso, sim, dá para afirmar.
      final hoje = hojeEmSaoPaulo();
      expect(hoje, DateTime(hoje.year, hoje.month, hoje.day));
    });

    test('RN-146 — os dois interruptores de `1l` valem juntos', () {
      final agora = tz.TZDateTime(tz.local, 2026, 8, 27, 7, 30);
      const hoje = LembreteDeHoje(atrasados: 1, primeiroNome: 'Carlos');

      // Sem "avisar quando alguém atrasar", não há lembrete nenhum.
      expect(
        agendamentoDoLembrete(avisarAtraso: false, todoDia: true, hoje: hoje, agora: agora),
        isNull,
      );

      // Sem ninguém atrasado, não há o que dizer.
      expect(
        agendamentoDoLembrete(
          avisarAtraso: true,
          todoDia: true,
          hoje: const LembreteDeHoje(atrasados: 0, primeiroNome: null),
          agora: agora,
        ),
        isNull,
      );

      // Sem "lembrar todo dia", o aviso sai uma vez e não se repete.
      final umaVez = agendamentoDoLembrete(
        avisarAtraso: true,
        todoDia: false,
        hoje: hoje,
        agora: agora,
      );
      expect(umaVez!.repete, isFalse);
      expect(umaVez.texto, 'Carlos está te devendo — que tal lembrar hoje?');

      final todoDia = agendamentoDoLembrete(
        avisarAtraso: true,
        todoDia: true,
        hoje: hoje,
        agora: agora,
      );
      expect(todoDia!.repete, isTrue);
    });

    test('aparelho sem notificação não agenda nada, e sincronizar não estoura', () async {
      const lembretes = SemLembretes();

      expect(await lembretes.preparar(), isFalse);
      // Sincronizar sem permissão é o caminho de quem recusou o aviso: precisa ser silencioso,
      // não uma exceção subindo no meio da abertura do Início.
      await expectLater(
        lembretes.sincronizar(
          avisarAtraso: true,
          todoDia: true,
          hoje: const LembreteDeHoje(atrasados: 2, primeiroNome: 'Ana'),
        ),
        completes,
      );
    });
  });
}
