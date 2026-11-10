@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/onboarding.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/telas/acompanhamento/tela_do_convite.dart';
import 'package:medeve/telas/notificacoes/fluxo_notificacoes.dart';
import 'package:medeve/telas/eu_devo/fluxo_eu_devo.dart';
import 'package:medeve/design/componentes/inicio.dart';
import 'package:medeve/design/componentes/inicio_verde.dart' show TrocaDasMetades;
import '../apoio/fixtures.dart';
import 'package:medeve/telas/onboarding/entrar.dart';
import 'package:medeve/telas/onboarding/passos.dart';
import 'package:medeve_api/api.dart'
    show Acompanhamentos, ConviteRecebido, Notificacoes, PreviaDoConvite, QuemEmprestou;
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

  // ---- Fatia 4: "Eu devo" ----
  final hojeDoEuDevo = DateTime(2026, 8, 27);
  final marina = quemEmprestou(
    status: 'atrasada',
    diasDeAtraso: 86,
    dividas: [
      dividaAcompanhada(
        id: 'm-1',
        valor: 45000,
        pago: 15000,
        venceEm: '2026-06-02',
        status: 'atrasada',
        diasDeAtraso: 86,
        pagamentos: [
          pagamentoAcompanhado(5000, '2026-07-28'),
          pagamentoAcompanhado(10000, '2026-07-12'),
        ],
      ),
      dividaAcompanhada(id: 'm-2', valor: 18000, emprestadoEm: '2026-07-27'),
      dividaAcompanhada(
        id: 'm-4',
        valor: 12000,
        pago: 12000,
        emprestadoEm: '2026-07-10',
        status: 'quitada',
        quitadaEm: '2026-08-10',
        pagamentos: [pagamentoAcompanhado(12000, '2026-08-10')],
      ),
    ],
  );
  final bianca = quemEmprestou(
    id: 'u-2',
    nome: 'Bianca Andrade',
    diasParaVencer: 11,
    dividas: [dividaAcompanhada(id: 'b-1', valor: 20000, venceEm: '2026-09-07')],
  );

  /// A moldura de "Eu devo": o verde, a tela, e embaixo a faixa (sem Pro) e as abas.
  Widget euDevo(Map<String, dynamic> lidos, {bool anuncio = false}) => Scaffold(
    backgroundColor: CoresDaMarca.verde,
    body: Column(
      children: [
        Expanded(
          child: SafeArea(
            bottom: false,
            child: TelaEuDevo(
              lidos: Acompanhamentos.fromJson(lidos)!,
              hoje: hojeDoEuDevo,
              troca: TrocaDasMetades(euDevo: true, aoTrocar: (_) {}),
              aoNotificacoes: () {},
              aoAbrirQuemEmprestou: (_) {},
              aoAbrirQuitadas: () {},
              aoDispensarAviso: (_) {},
            ),
          ),
        ),
        if (anuncio) const BannerDeAnuncio(),
        BarraDeAbas(ativa: Aba.inicio, aoTrocar: (_) {}),
      ],
    ),
  );

  testWidgets('50a — Eu devo', (tester) async {
    await retratar(tester, euDevo(acompanhamentos(quem: [marina, bianca])), '50a-eu-devo');
  });

  testWidgets('50j — Eu devo sem Pro, com o anúncio', (tester) async {
    await retratar(
      tester,
      euDevo(acompanhamentos(quem: [marina, bianca]), anuncio: true),
      '50j-eu-devo-com-anuncio',
    );
  });

  testWidgets('50e — Eu devo vazio', (tester) async {
    await retratar(tester, euDevo(acompanhamentos()), '50e-eu-devo-vazio');
  });

  testWidgets('50f — só quitadas', (tester) async {
    final quitada = quemEmprestou(
      nome: 'Bianca Andrade',
      status: 'quitada',
      dividas: [
        dividaAcompanhada(
          valor: 20000,
          pago: 20000,
          emprestadoEm: '2026-07-14',
          status: 'quitada',
          quitadaEm: '2026-08-05',
        ),
      ],
    );
    await retratar(tester, euDevo(acompanhamentos(quem: [quitada])), '50f-so-quitadas');
  });

  testWidgets('50g — o acompanhamento que acabou do outro lado', (tester) async {
    await retratar(
      tester,
      euDevo(
        acompanhamentos(
          quem: [bianca],
          avisos: [
            {'id': 'a-1', 'nome': 'Marina Alves'},
          ],
        ),
      ),
      '50g-fim-do-outro-lado',
    );
  });

  testWidgets('50b — o detalhe só para ver, com a dívida aberta', (tester) async {
    await retratar(
      tester,
      TelaDoAcompanhado(
        quem: QuemEmprestou.fromJson(marina),
        hoje: hojeDoEuDevo,
        aberta: 'm-1',
        aoTocarDivida: (_) {},
        aoVoltar: () {},
        aoAbrirMenu: () {},
      ),
      '50b-detalhe-so-leitura',
    );
  });

  testWidgets('50h — o detalhe quando o acompanhamento acaba', (tester) async {
    await retratar(
      tester,
      TelaDoAcompanhamentoEncerrado(aoVoltar: () {}),
      '50h-acompanhamento-encerrado',
    );
  });

  testWidgets('50i — as quitadas de Eu devo', (tester) async {
    await retratar(
      tester,
      TelaQuitadasDoEuDevo(
        quemEmprestou: [QuemEmprestou.fromJson(marina)!],
        hoje: hojeDoEuDevo,
        aoAbrirQuemEmprestou: (_) {},
        aoVoltar: () {},
      ),
      '50i-quitadas-eu-devo',
    );
  });
}
