@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/telas/acompanhamento/sheets_do_convite.dart';

import '../apoio/fontes.dart';
import 'telas_test.dart' show retratar;

/// A folha sobre o véu, presa embaixo — como `25b`.
Widget _sobreOVeu(Widget folha) => Scaffold(
  backgroundColor: paletaClara.veuDoSheet,
  body: Align(alignment: Alignment.bottomCenter, child: folha),
);

SheetConvidar _convidar({bool esgotados = false, bool cancelaPendente = false}) => SheetConvidar(
  nomeDaPessoa: 'Carlos Silva',
  nomeDaConta: 'Abner Sousa',
  resumoDaPessoa: r'2 dívidas · falta R$ 1.250,00',
  emailsEsgotados: esgotados,
  cancelaPendente: cancelaPendente,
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
}
