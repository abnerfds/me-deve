import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/dados/convite.dart';
import 'package:medeve/dados/sessao.dart';
import 'package:medeve/estado/convite.dart';

const _token = 'AAAAAAAAAAAAAAAAAAAA-_bbbbbbbbbb';

void main() {
  group('`49a` — o convite que o link traz', () {
    for (final (link, esperado) in [
      ('https://medeve.atoslogos.com/convite#$_token', _token),
      ('https://medeve.atoslogos.com/convite#e.$_token', 'e.$_token'),
      // O botão da página: o `#` é da URL de intent, e o token vai no caminho.
      ('https://medeve.atoslogos.com/convite/e.$_token', 'e.$_token'),
      ('https://outro.com/convite#$_token', null),
      ('https://medeve.atoslogos.com/suporte#$_token', null),
      ('https://medeve.atoslogos.com/convite/a/b', null),
      ('https://medeve.atoslogos.com/convite#curto', null),
      ('https://medeve.atoslogos.com/convite#x.$_token', null),
      ('https://medeve.atoslogos.com/convite', null),
      ('::não é link', null),
      (null, null),
    ]) {
      test('$link', () => expect(conviteDoLink(link)?.token, esperado));
    }

    test('o referrer da loja, e o de quem instalou por outro caminho', () {
      expect(conviteDoReferrer('convite=e.$_token')?.token, 'e.$_token');
      expect(conviteDoReferrer('utm_source=google-play&utm_medium=organic'), isNull);
      expect(conviteDoReferrer(null), isNull);
    });

    test('a marca do e-mail', () {
      expect(const ConviteAberto('e.$_token').porEmail, isTrue);
      expect(const ConviteAberto(_token).porEmail, isFalse);
      expect(const ConviteAberto(_token), const ConviteAberto(_token));
      expect(const ConviteAberto(_token).hashCode, _token.hashCode);
    });
  });

  group('`49a` — o convite guardado', () {
    test('o mais novo vence, e o referrer só é lido na primeira abertura', () async {
      final cofre = CofreEmMemoria();
      await cofre.gravar('convite_aberto', 'guardado$_token');
      final daLoja = EntradaAnotada(daLoja: 'convite=$_token');
      final guarda = GuardaDoConvite(cofre: cofre, entrada: daLoja);
      await guarda.carregar();
      expect(guarda.state, const ConviteAberto(_token));
      expect(await cofre.ler('convite_aberto'), _token);

      // Segunda abertura: o referrer não é lido de novo, e o link que abriu o app vence.
      final comLink = EntradaAnotada(
        daLoja: 'convite=$_token',
        inicial: 'https://medeve.atoslogos.com/convite#e.$_token',
      );
      final outra = GuardaDoConvite(cofre: cofre, entrada: comLink);
      await outra.carregar();
      expect(comLink.referrersLidos, 0);
      expect(outra.state, const ConviteAberto('e.$_token'));
      outra.dispose();
      guarda.dispose();
    });

    test('o link que chega com o app aberto entra; o que não é convite, não', () async {
      final cofre = CofreEmMemoria();
      final entrada = EntradaAnotada();
      final guarda = GuardaDoConvite(cofre: cofre, entrada: entrada);
      await guarda.carregar();
      expect(guarda.state, isNull);

      entrada.abrir('https://medeve.atoslogos.com/suporte');
      await Future<void>.delayed(Duration.zero);
      expect(guarda.state, isNull);

      entrada.abrir('https://medeve.atoslogos.com/convite#$_token');
      await Future<void>.delayed(Duration.zero);
      expect(guarda.state, const ConviteAberto(_token));

      await guarda.esquecer();
      expect(guarda.state, isNull);
      expect(await cofre.ler('convite_aberto'), isNull);
      guarda.dispose();
    });
  });
}
