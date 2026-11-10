@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/onboarding.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/telas/acompanhamento/tela_do_convite.dart';
import 'package:medeve/telas/notificacoes/fluxo_notificacoes.dart';
import 'package:medeve/telas/onboarding/entrar.dart';
import 'package:medeve/telas/onboarding/passos.dart';
import 'package:medeve_api/api.dart' show ConviteRecebido, Notificacoes, PreviaDoConvite;
import 'package:medeve/telas/acompanhamento/sheets_do_convite.dart' hide PreviaDoConvite;

import '../apoio/fontes.dart';
import 'telas_test.dart' show retratar;

/// A folha sobre o véu, presa embaixo — como `25b`.
Widget _sobreOVeu(Widget folha) => Scaffold(
  backgroundColor: paletaClara.veuDoSheet,
  body: Align(alignment: Alignment.bottomCenter, child: folha),
);

SheetConvidar _convidar({bool esgotados = false, String? avisoDePendente}) => SheetConvidar(
  nomeDaPessoa: 'Carlos Silva',
  nomeDaConta: 'Abner Sousa',
  resumoDaPessoa: r'2 dívidas · falta R$ 1.250,00',
  emailsEsgotados: esgotados,
  avisoDePendente: avisoDePendente,
  aoEnviar: (_) async => ResultadoDoEnvio.enviado,
  aoCompartilhar: () async {},
);

void main() {
  setUpAll(carregarFontes);

  testWidgets('47c — convidar pra acompanhar', (tester) async {
    await retratar(tester, _sobreOVeu(_convidar()), '47c-convidar');
  });

  testWidgets('47i — o limite de e-mails do dia', (tester) async {
    await retratar(tester, _sobreOVeu(_convidar(esgotados: true)), '47i-limite-de-emails');
  });

  testWidgets('47k — convidar com um convite já pendente: a folha rola, o título fica', (
    tester,
  ) async {
    await retratar(
      tester,
      _sobreOVeu(
        _convidar(
          avisoDePendente:
              'Isso cancela o convite pendente. Ele foi por e-mail e vale até 16/11. Mandar um '
              'novo, por e-mail ou por link, faz o anterior parar de funcionar.',
        ),
      ),
      '47k-convite-ja-pendente',
    );
  });

  testWidgets('47d — o convite enviado', (tester) async {
    await retratar(
      tester,
      _sobreOVeu(SheetConviteEnviado(valeAte: '16/11', aoPronto: () {})),
      '47d-convite-enviado',
    );
  });

  testWidgets('47e — o convite pendente', (tester) async {
    await retratar(
      tester,
      _sobreOVeu(
        SheetConvitePendente(
          porEmail: true,
          enviadoEm: '09/11',
          valeAte: '16/11',
          aoReenviar: () async {},
          aoOutroJeito: () {},
          aoCancelar: () async {},
        ),
      ),
      '47e-convite-pendente',
    );
  });

  testWidgets('47f — quem acompanha', (tester) async {
    await retratar(
      tester,
      _sobreOVeu(
        SheetQuemAcompanha(
          nomeDaConta: 'Carlos Henrique Souza',
          desde: '09/11',
          nomeDaPessoa: 'Carlos Silva',
          tambemAcompanha: const ['Carlinhos'],
          aoParar: () {},
          aoFechar: () {},
        ),
      ),
      '47f-quem-acompanha',
    );
  });

  testWidgets('47m — a linha "também acompanha" com quatro nomes ou mais', (tester) async {
    await retratar(
      tester,
      _sobreOVeu(
        SheetQuemAcompanha(
          nomeDaConta: 'Carlos Henrique Souza',
          desde: '09/11',
          nomeDaPessoa: 'Carlos Silva',
          tambemAcompanha: const ['Carlinhos', 'Carlão', 'C. Souza', 'Cacá', 'Carlito'],
          aoParar: () {},
          aoFechar: () {},
        ),
      ),
      '47m-tambem-acompanha',
    );
  });

  testWidgets('49a — o convite aberto, depois do login', (tester) async {
    await retratar(
      tester,
      TelaDoConvite(
        previa: PreviaDoConvite(
          quemConvidou: 'Marina Alves',
          quantidadeDeDividas: 2,
          jaAcompanha: false,
          valeAte: DateTime.utc(2026, 11, 16, 13),
        ),
        nomeDaConta: 'Carlos Henrique Souza',
        valeAte: '16/11',
        aoAceitar: () {},
        aoRecusar: () {},
        aoFechar: () {},
      ),
      '49a-convite',
    );
  });

  testWidgets('49b — o link aberto sem login: entrar', (tester) async {
    await retratar(
      tester,
      TelaEntrar(
        faixa: const FaixaDoConvite(texto: 'Entre pra abrir o convite.'),
        aoEntrar: (_, _) {},
        aoCriarConta: () {},
        aoEsquecerSenha: () {},
      ),
      '49b-entrar-com-convite',
    );
  });

  testWidgets('49c — sem conta: o cadastro com o convite guardado', (tester) async {
    await retratar(
      tester,
      TelaNome(
        valorInicial: '',
        faixa: const FaixaDoConvite(
          texto: 'Crie a conta e o convite abre em seguida.',
          apoio: 'Use o e-mail em que você recebeu o convite.',
        ),
        aoContinuar: (_) {},
        aoEntrar: () {},
      ),
      '49c-cadastro-com-convite',
    );
  });

  testWidgets('49d — o convite que não funciona', (tester) async {
    await retratar(
      tester,
      TelaDoConviteIndisponivel(
        nomeDaConta: 'Carlos Henrique Souza',
        aoIrProInicio: () {},
        aoTrocarDeConta: () {},
      ),
      '49d-convite-indisponivel',
    );
  });

  final hoje = DateTime(2026, 11, 9);
  String dia(DateTime d) => '${d.toUtc().day.toString().padLeft(2, '0')}/${d.toUtc().month}';
  TelaDasNotificacoes notificacoes(Notificacoes lidas) => TelaDasNotificacoes(
    lidas: lidas,
    email: 'carlos.h@gmail.com',
    hoje: hoje,
    dia: dia,
    aoVoltar: () {},
    aoConfirmarEmail: () {},
    aoVerConvite: (_) {},
  );
  ConviteRecebido recebido(String quem, String estado, DateTime resolvido) => ConviteRecebido(
    id: quem,
    quemConvidou: quem,
    criadoEm: DateTime.utc(2026, 11, 9, 13),
    valeAte: DateTime.utc(2026, 11, 16, 13),
    estado: estado,
    resolvidoEm: resolvido,
  );

  testWidgets('48b — notificações com convite', (tester) async {
    await retratar(
      tester,
      notificacoes(
        Notificacoes(
          emailConfirmado: true,
          novas: 1,
          convites: [
            recebido('Marina Alves', 'pendente', DateTime.utc(2026, 11, 9)),
            recebido('Bianca Andrade', 'aceito', DateTime.utc(2026, 11, 2, 13)),
            recebido('Tio Zé', 'expirou', DateTime.utc(2026, 10, 21, 13)),
          ],
        ),
      ),
      '48b-notificacoes',
    );
  });

  testWidgets('48c — o e-mail ainda não confirmado', (tester) async {
    await retratar(
      tester,
      notificacoes(Notificacoes(emailConfirmado: false, novas: 0, convites: [])),
      '48c-confirmar-email',
    );
  });

  testWidgets('48d — o código', (tester) async {
    await retratar(
      tester,
      TelaDoCodigo(
        email: 'carlos.h@gmail.com',
        aoConfirmar: (_) {},
        aoReenviar: () async => true,
        aoVoltar: () {},
      ),
      '48d-codigo',
      antes: (t) async {
        await t.enterText(find.byType(TextField), '4819');
        await t.pump(const Duration(seconds: 18));
      },
      animado: true,
    );
  });

  testWidgets('48e — notificações vazia', (tester) async {
    await retratar(
      tester,
      notificacoes(Notificacoes(emailConfirmado: true, novas: 0, convites: [])),
      '48e-notificacoes-vazia',
    );
  });
}
