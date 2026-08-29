import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/agenda.dart';
import 'package:medeve/dados/anuncios_do_dispositivo.dart';
import 'package:medeve/dados/erros.dart';
import 'package:medeve/dados/escuta.dart';
import 'package:medeve/dados/lembretes.dart';
import 'package:medeve/dados/links.dart';
import 'package:medeve/dados/loja.dart';
import 'package:medeve/estado/chamada.dart';
import 'package:timezone/data/latest_all.dart' as fusos;
import 'package:timezone/timezone.dart' as tz;

/// As implementações "não tem" de cada fronteira. Elas são o padrão em aparelho sem o recurso,
/// e o que o app faz com elas é o caminho de `12c` e de `2a` sem loja.
void main() {
  test('agenda vazia não devolve ninguém', () async {
    expect(await const AgendaVazia().escolher(), isNull);
    expect(const ContatoEscolhido(nome: 'Marina').nome, 'Marina');
  });

  test('aparelho que não ouve responde não a tudo', () async {
    const escuta = EscutaIndisponivel();
    expect(await escuta.preparar(), isFalse);
    expect(await escuta.disponivel(), isFalse);

    var ouviu = false;
    await escuta.ouvir((_, __) => ouviu = true);
    await escuta.parar();
    await escuta.cancelar();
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
  group('lembretes de cobrança', () {
    setUpAll(() {
      fusos.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
    });

    test('sem ninguém atrasado, não há o que lembrar', () {
      expect(textoDoLembrete(const LembreteDeHoje(atrasados: 0, primeiroNome: null)), isNull);
    });

    test('uma pessoa atrasada vira um lembrete com o primeiro nome', () {
      expect(
        textoDoLembrete(const LembreteDeHoje(atrasados: 1, primeiroNome: 'Carlos')),
        'Carlos está te devendo — que tal lembrar hoje?',
      );
    });

    test('mais de uma vira contagem, sem expor nome de ninguém na tela de bloqueio', () {
      expect(
        textoDoLembrete(const LembreteDeHoje(atrasados: 3, primeiroNome: 'Carlos')),
        '3 pessoas estão atrasadas com você.',
      );
    });

    test('sem nome conhecido, o texto cai na contagem', () {
      expect(
        textoDoLembrete(const LembreteDeHoje(atrasados: 1, primeiroNome: null)),
        '1 pessoas estão atrasadas com você.',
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

    test('aparelho sem notificação não agenda nada', () async {
      const lembretes = SemLembretes();

      expect(await lembretes.preparar(), isFalse);
      await lembretes.sincronizar(
        avisarAtraso: true,
        todoDia: true,
        hoje: const LembreteDeHoje(atrasados: 2, primeiroNome: 'Ana'),
      );
    });
  });
}
