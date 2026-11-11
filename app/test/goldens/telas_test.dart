@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/acompanhamento.dart';
import 'package:medeve/design/componentes/botoes.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/detalhe.dart' show LinhaDePagamento;
import 'package:medeve/design/medidas.dart';
import 'package:medeve/design/componentes/erro.dart';
import 'package:medeve/design/componentes/sheet.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/componentes/orbe_do_teo.dart';
import 'package:medeve/design/tipografia.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/telas/ajustes/tela_ajustes.dart';
import 'package:medeve/telas/ajustes/telas_de_conta.dart';
import 'package:medeve/telas/dividas/tela_detalhe.dart';
import 'package:medeve/telas/dividas/tela_editar_divida.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve/telas/pagamento/sheet_pagamento.dart';
import 'package:medeve/telas/pro/tela_assinatura_ativa.dart';
import 'package:medeve/telas/pro/tela_plano_pro.dart';
import 'package:medeve/telas/dividas/tela_nova_divida.dart';
import 'package:medeve/telas/onboarding/entrar.dart';
import 'package:medeve/telas/onboarding/boas_vindas.dart';
import 'package:medeve/telas/onboarding/passos.dart';
import 'package:medeve/telas/quitados/tela_quitados.dart';
import 'package:medeve/telas/ajustes/sheet_exportar.dart';
import 'package:medeve/telas/dividas/sheet_compartilhar.dart';
import 'package:medeve/telas/teo/tela_conversa.dart';
import 'package:medeve_api/api.dart';
import '../apoio/fixtures.dart' show acompanhamento;
import '../apoio/fontes.dart';

import '../telas/ajustes_test.dart' show perfil;
import '../telas/detalhe_test.dart'
    show carlosComDuasDividas, carlosComUmaDivida, carlosQuitado, construtoraHorizonte;
import '../telas/inicio_test.dart' as inicio show retrato;
import '../telas/resumo_test.dart' as resumo show retrato;
import '../telas/detalhe_test.dart' show carlosComUmaDivida, hoje, pagamento;
import '../telas/editar_divida_test.dart' show conserto;
import '../telas/quitados_test.dart' show bianca, rafael;
import '../telas/teo_test.dart' show daPessoa, doTeo;

/// O frame do desenho: 412×880, densidade 1. Qualquer outro tamanho muda o retrato inteiro.
///
/// `animado` é para as telas que nunca assentam — o esqueleto de `11a` pulsa para sempre, e
/// `pumpAndSettle` ali só devolveria um timeout. Nelas o retrato é tirado num instante fixo da
/// animação, o que mantém o golden determinístico.
Future<void> retratar(
  WidgetTester tester,
  Widget tela,
  String nome, {
  bool animado = false,
  Future<void> Function(WidgetTester)? antes,
  Paleta paleta = paletaClara,
  Size tamanho = const Size(412, 880),
  double escala = 1,
}) async {
  tester.view.physicalSize = tamanho;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      theme: construirTema(paleta: paleta),
      // A faixa de "debug" não faz parte do desenho.
      debugShowCheckedModeBanner: false,
      builder: (context, filho) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(escala)),
        child: filho!,
      ),
      home: tela,
    ),
  );
  if (antes != null) await antes(tester);
  if (animado) {
    await tester.pump(const Duration(milliseconds: 300));
  } else {
    await tester.pumpAndSettle();
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('imagens/$nome.png'));
}

void main() {
  setUpAll(carregarFontes);

  // `36b` a `39f` — o Início verde mora em `inicio_verde_test.dart`; aqui ficam a busca e o
  // carregando, que o desenho novo não redesenhou.
  testWidgets('27a — Início com uma busca ativa', (tester) async {
    // O estado com a linha "Mostrando …/Limpar", que ganhou alvo de toque de verdade e nunca
    // tinha sido retratado: a lista só aparecia sem busca.
    await retratar(
      tester,
      TelaInicio(
        hoje: DateTime(2026, 8, 27),
        estado: EstadoDoInicio.comDados,
        nome: 'Marina',
        pagina: inicio.retrato,
        busca: 'joelma',
        aoBuscar: () {},
        aoLimparBusca: () {},
        aoAbrirDevedor: (_) {},
        aoNovaDivida: () {},
        aoAbrirQuitados: () {},
        aoTrocarAba: (_) {},
        aoAbrirTeo: () {},
        aoTentarDeNovo: () {},
      ),
      '27a-inicio-buscando',
    );
  });

  testWidgets('11a — Início carregando', (tester) async {
    await retratar(
      tester,
      TelaInicio(
        hoje: DateTime(2026, 8, 27),
        estado: EstadoDoInicio.carregando,
        nome: 'Marina',
        aoAbrirDevedor: (_) {},
        aoNovaDivida: () {},
        aoAbrirQuitados: () {},
        aoTrocarAba: (_) {},
        aoAbrirTeo: () {},
        aoTentarDeNovo: () {},
      ),
      '11a-carregando',
      animado: true,
    );
  });

  testWidgets('1m — erro, com o suporte da segunda falha', (tester) async {
    await retratar(
      tester,
      TelaDeErro(aoTentarDeNovo: () {}, falhasSeguidas: 2, aoFalarComSuporte: () {}),
      '1m-erro',
    );
  });

  testWidgets('5b — os três estados do card', (tester) async {
    await retratar(
      tester,
      Scaffold(
        backgroundColor: paletaClara.fundo,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                for (final card in [
                  (
                    nome: 'Ana Beatriz',
                    inicial: 'A',
                    contexto: 'Pix da viagem · 14/07',
                    valor: r'R$ 380,00',
                    status: 'em dia',
                    pago: r'R$ 20,00',
                    percentual: 5,
                    visual: StatusVisual.emDia,
                  ),
                  (
                    nome: 'Carlos Silva',
                    inicial: 'C',
                    contexto: 'Conserto do carro · 02/06',
                    valor: r'R$ 450,00',
                    status: '12 dias de atraso',
                    pago: r'R$ 150,00',
                    percentual: 25,
                    visual: StatusVisual.atrasada,
                  ),
                  (
                    nome: 'Rafael Costa',
                    inicial: 'R',
                    contexto: 'Ingresso do show · quitado em 20/08',
                    valor: r'R$ 200,00',
                    status: 'quitado',
                    pago: r'R$ 200,00',
                    percentual: 100,
                    visual: StatusVisual.quitada,
                  ),
                ]) ...[
                  CardDeDevedor(
                    nome: card.nome,
                    inicial: card.inicial,
                    linhaDeContexto: card.contexto,
                    valorFormatado: card.valor,
                    textoDeStatus: card.status,
                    pagoFormatado: card.pago,
                    percentual: card.percentual,
                    status: card.visual,
                    aoTocar: () {},
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
      '5b-estados-do-card',
    );
  });

  testWidgets('1h — detalhe com uma dívida', (tester) async {
    await retratar(
      tester,
      TelaDetalhe(
        devedor: carlosComUmaDivida,
        hoje: DateTime(2026, 8, 27),
        aoVoltar: () {},
        aoAbrirMenu: () {},
        aoRegistrarPagamento: () {},
        aoCobrarNoWhatsApp: () {},
        aoQuitar: () {},
      ),
      '1h-detalhe',
    );
  });

  testWidgets('1i — sheet de pagamento', (tester) async {
    await retratar(
      tester,
      Scaffold(
        body: SheetDePagamento(
          devedor: carlosComUmaDivida,
          hoje: DateTime(2026, 8, 27),
          aoConfirmar: (_) {},
          aoEscolherData: (a, b, c) async => null,
        ),
      ),
      '1i-pagamento',
    );
  });

  testWidgets('7b — detalhe com duas dívidas', (tester) async {
    await retratar(
      tester,
      TelaDetalhe(
        devedor: carlosComDuasDividas,
        hoje: DateTime(2026, 8, 27),
        aoVoltar: () {},
        aoAbrirMenu: () {},
        aoRegistrarPagamento: () {},
        aoCobrarNoWhatsApp: () {},
        aoQuitar: () {},
      ),
      '7b-detalhe-duas-dividas',
    );
  });

  testWidgets('52c — o "Desfazer" na linha do pagamento recém-anotado', (tester) async {
    final devedor = carlosComUmaDivida;
    devedor.dividas.first.pagamentos.first.desfazer = AcaoDesfazivel(
      journalId: 'j-1',
      expiraEm: DateTime.utc(2026, 8, 27, 13, 35),
    );
    await retratar(
      tester,
      TelaDetalhe(
        devedor: devedor,
        hoje: DateTime(2026, 8, 27),
        aoVoltar: () {},
        aoAbrirMenu: () {},
        aoRegistrarPagamento: () {},
        aoCobrarNoWhatsApp: () {},
        aoQuitar: () {},
        aoDesfazerPagamento: (_) {},
      ),
      '52c-desfazer-na-linha',
    );
    // `52c` — o bloco de sempre (57) mais a faixa: 8 + fio de 1 + 44. O alvo de 48 não
    // empurra nada. Medido aqui porque só o golden tem as fontes de verdade.
    expect(tester.getSize(find.byType(LinhaDePagamento).first).height, 57 + 8 + 1 + 44);
  });

  testWidgets('52c — em `7b`, a dívida do pagamento novo abre sozinha com o "Desfazer"', (
    tester,
  ) async {
    final devedor = carlosComDuasDividas;
    devedor.dividas.first.pagamentos = [
      pagamento(id: 'p9', centavos: 15000, pagoEm: hoje, saldoAposCentavos: 45000)
        ..desfazer = AcaoDesfazivel(journalId: 'j-1', expiraEm: DateTime.utc(2026, 8, 27, 13, 35)),
    ];
    await retratar(
      tester,
      TelaDetalhe(
        devedor: devedor,
        hoje: hoje,
        aoVoltar: () {},
        aoAbrirMenu: () {},
        aoRegistrarPagamento: () {},
        aoCobrarNoWhatsApp: () {},
        aoQuitar: () {},
        aoDesfazerPagamento: (_) {},
      ),
      '52c-desfazer-na-divida-aberta',
    );
  });

  TelaDetalhe comFaixa(DetalheDoDevedor devedor) => TelaDetalhe(
    devedor: devedor,
    hoje: hoje,
    aoVoltar: () {},
    aoAbrirMenu: () {},
    aoRegistrarPagamento: () {},
    aoCobrarNoWhatsApp: () {},
    aoQuitar: () {},
    aoDesfazerPagamento: (_) {},
  );

  AcaoDesfazivel janela() =>
      AcaoDesfazivel(journalId: 'j-1', expiraEm: DateTime.utc(2026, 8, 27, 13, 35));

  testWidgets('52d — no escuro, dentro da dívida aberta de `7b`', (tester) async {
    final devedor = carlosComDuasDividas;
    devedor.dividas.first.pagamentos = [
      pagamento(id: 'p9', centavos: 15000, pagoEm: hoje, saldoAposCentavos: 45000)
        ..desfazer = janela(),
      pagamento(id: 'p1', centavos: 5000, pagoEm: DateTime(2026, 7, 10), saldoAposCentavos: 60000),
    ];
    await retratar(
      tester,
      comFaixa(devedor),
      '52d-desfazer-na-divida-aberta-escuro',
      paleta: paletaEscura,
    );
  });

  testWidgets('52d — a faixa do "Desfazer" no escuro', (tester) async {
    final devedor = carlosComUmaDivida;
    devedor.dividas.first.pagamentos.first.desfazer = janela();
    await retratar(tester, comFaixa(devedor), '52d-desfazer-escuro', paleta: paletaEscura);
  });

  for (final (artboard, paleta) in [('52f', paletaClara), ('52g', paletaEscura)]) {
    testWidgets('$artboard — o pagamento com data passada, realçado no meio do histórico', (
      tester,
    ) async {
      final devedor = carlosComUmaDivida;
      devedor.dividas.first.pagamentos.last.desfazer = janela();
      await retratar(tester, comFaixa(devedor), '$artboard-desfazer-realcado', paleta: paleta);
    });
  }

  for (final (artboard, quitadas, paleta) in [
    ('52h', {'d1', 'd2'}, paletaClara),
    ('52i', {'d1'}, paletaClara),
    ('52j', {'d1', 'd2'}, paletaEscura),
  ]) {
    testWidgets('$artboard — o cartão "Desfazer quitação" no topo do detalhe', (tester) async {
      await retratar(
        tester,
        TelaDetalhe(
          devedor: carlosQuitado(quitadas: quitadas),
          hoje: hoje,
          aoVoltar: () {},
          aoAbrirMenu: () {},
          aoRegistrarPagamento: () {},
          aoCobrarNoWhatsApp: () {},
          aoQuitar: () {},
          aoDesfazerQuitacao: (_) {},
        ),
        '$artboard-desfazer-quitacao',
        paleta: paleta,
      );
    });
  }

  testWidgets('52k — Quitados, com o "Desfazer quitação" no cartão da pessoa', (tester) async {
    await retratar(
      tester,
      TelaQuitados(
        estado: EstadoDoInicio.comDados,
        hoje: hoje,
        quitados: [bianca, rafael],
        totalPagoFormatado: r'R$ 1.400,00',
        totalPagoCentavos: 140000,
        quantidadeDeDividas: 2,
        desde: DateTime(2026, 8, 20),
        aoAbrirDevedor: (_) {},
        aoVoltar: () {},
        aoTentarDeNovo: () {},
        quitacoes: [
          QuitacaoNosQuitados(
            journalId: 'j-q',
            expiraEm: DateTime.utc(2026, 8, 27, 13, 35),
            devedorId: bianca.id,
          ),
        ],
        aoDesfazerQuitacao: (_) {},
      ),
      '52k-desfazer-quitacao-nos-quitados',
    );
  });

  testWidgets('52n — Quitados no escuro, com o cartão realçado', (tester) async {
    await retratar(
      tester,
      TelaQuitados(
        estado: EstadoDoInicio.comDados,
        hoje: hoje,
        quitados: [bianca, rafael],
        totalPagoFormatado: r'R$ 1.400,00',
        totalPagoCentavos: 140000,
        quantidadeDeDividas: 2,
        desde: DateTime(2026, 8, 20),
        aoAbrirDevedor: (_) {},
        aoVoltar: () {},
        aoTentarDeNovo: () {},
        quitacoes: [
          QuitacaoNosQuitados(
            journalId: 'j-q',
            expiraEm: DateTime.utc(2026, 8, 27, 13, 35),
            devedorId: bianca.id,
          ),
        ],
        aoDesfazerQuitacao: (_) {},
      ),
      '52n-desfazer-quitacao-escuro',
      paleta: paletaEscura,
    );
  });

  testWidgets('52e — 360 de largura, fonte 1,3× e R\$ 999.999,99', (tester) async {
    final devedor = construtoraHorizonte;
    devedor.dividas.first.pagamentos = [
      pagamento(id: 'p9', centavos: 99999999, pagoEm: hoje, saldoAposCentavos: 99999999)
        ..desfazer = janela(),
    ];
    await retratar(
      tester,
      comFaixa(devedor),
      '52e-desfazer-estreito',
      tamanho: const Size(360, 880),
      escala: 1.3,
      // O artboard mostra o bloco inteiro: a faixa fica abaixo da dobra, então rola até o fim.
      antes: (t) async {
        await t.pumpAndSettle();
        await t.drag(find.byType(ListView), const Offset(0, -600));
      },
    );
  });

  testWidgets('47a — detalhe com a linha de acompanhamento', (tester) async {
    await retratar(
      tester,
      TelaDetalhe(
        devedor: carlosComDuasDividas,
        hoje: DateTime(2026, 8, 27),
        aoVoltar: () {},
        aoAbrirMenu: () {},
        aoRegistrarPagamento: () {},
        aoCobrarNoWhatsApp: () {},
        aoQuitar: () {},
        acompanhamento: EstadoDoAcompanhamento.fromJson(acompanhamento()),
        aoTocarAcompanhamento: () {},
      ),
      '47a-detalhe-acompanhamento',
    );
  });

  testWidgets('47b — a linha nos três estados, e depois de um vínculo', (tester) async {
    await retratar(
      tester,
      Scaffold(
        backgroundColor: paletaClara.fundo,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                for (final (estado, titulo, apoio) in [
                  (
                    EstadoDaLinha.convidar,
                    'Convidar pra acompanhar',
                    'A pessoa passa a ver estas dívidas no app, sem mexer',
                  ),
                  (
                    EstadoDaLinha.pendente,
                    'Convite pendente · vale até 16/11',
                    'Por e-mail · ninguém aceitou ainda',
                  ),
                  (
                    EstadoDaLinha.ativo,
                    'Acompanhado por Carlos Henrique Souza',
                    'Conta no Me Deve · desde 09/11 · só vê',
                  ),
                  (
                    EstadoDaLinha.convidar,
                    'Convidar pra acompanhar',
                    'Carlos Henrique Souza não acompanha mais desde 12/11',
                  ),
                ]) ...[
                  LinhaDeAcompanhamento(
                    estado: estado,
                    titulo: titulo,
                    apoio: apoio,
                    aoTocar: () {},
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
      '47b-linha-acompanhamento',
    );
  });

  testWidgets('47b — a linha nos três estados, no escuro', (tester) async {
    await retratar(
      tester,
      Scaffold(
        backgroundColor: paletaEscura.fundo,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                for (final (estado, titulo, apoio) in [
                  (
                    EstadoDaLinha.convidar,
                    'Convidar pra acompanhar',
                    'A pessoa passa a ver estas dívidas no app, sem mexer',
                  ),
                  (
                    EstadoDaLinha.pendente,
                    'Convite pendente · vale até 16/11',
                    'Por e-mail · ninguém aceitou ainda',
                  ),
                  (
                    EstadoDaLinha.ativo,
                    'Acompanhado por Carlos Henrique Souza',
                    'Conta no Me Deve · desde 09/11 · só vê',
                  ),
                  (
                    EstadoDaLinha.convidar,
                    'Convidar pra acompanhar',
                    'Carlos Henrique Souza não acompanha mais desde 12/11',
                  ),
                ]) ...[
                  LinhaDeAcompanhamento(
                    estado: estado,
                    titulo: titulo,
                    apoio: apoio,
                    aoTocar: () {},
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
      '47b-linha-acompanhamento-escuro',
      paleta: paletaEscura,
    );
  });

  testWidgets('7c — pagamento com escolha de dívida', (tester) async {
    await retratar(
      tester,
      Scaffold(
        body: SheetDePagamento(
          devedor: carlosComDuasDividas,
          hoje: DateTime(2026, 8, 27),
          aoConfirmar: (_) {},
          aoEscolherData: (a, b, c) async => null,
        ),
      ),
      '7c-pagamento-duas-dividas',
    );
  });

  testWidgets('1g — nova dívida', (tester) async {
    await retratar(
      tester,
      TelaNovaDivida(
        hoje: DateTime(2026, 8, 27),
        aoSalvar: (_) {},
        aoVoltar: () {},
        aoEscolherContato: () {},
        aoEscolherData: (a, b, c) async => null,
      ),
      '1g-nova-divida',
    );
  });

  testWidgets('27d — nova dívida preenchida, com a prévia', (tester) async {
    await retratar(
      tester,
      TelaNovaDivida(
        hoje: DateTime(2026, 8, 27),
        aoSalvar: (_) {},
        aoVoltar: () {},
        aoEscolherContato: () {},
        aoEscolherData: (a, b, c) async => null,
      ),
      '27d-nova-divida-preenchida',
      antes: (tester) async {
        // O retrato do artboard: o nome mais longo do desenho e o maior valor que o campo
        // aceita, que é onde a régua do `t27` tem de aguentar.
        await tester.enterText(find.byType(TextField).first, 'Construtora Horizonte');
        await tester.enterText(find.byType(TextField).at(1), '99999999');
        await tester.enterText(
          find.byType(TextField).last,
          'reforma inteira da casa, material e mão de obra',
        );
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('1c — o passo do nome no onboarding', (tester) async {
    await retratar(
      tester,
      TelaNome(valorInicial: '', aoContinuar: (_) {}, aoEntrar: () {}),
      '1c-onboarding-nome',
    );
  });

  testWidgets('8c — entrar', (tester) async {
    await retratar(
      tester,
      TelaEntrar(aoEntrar: (_, __) {}, aoCriarConta: () {}, aoEsquecerSenha: () {}),
      '8c-entrar',
    );
  });

  testWidgets('11c — quitados', (tester) async {
    await retratar(
      tester,
      TelaQuitados(
        estado: EstadoDoInicio.comDados,
        hoje: DateTime(2026, 9, 5),
        quitados: [bianca, rafael],
        totalPagoFormatado: r'R$ 1.400,00',
        totalPagoCentavos: 140000,
        quantidadeDeDividas: 2,
        desde: DateTime(2026, 8, 20),
        aoAbrirDevedor: (_) {},
        aoVoltar: () {},
        aoTentarDeNovo: () {},
      ),
      '11c-quitados',
    );
  });

  testWidgets('11d — editar dívida, com a linha de pagamento aberta', (tester) async {
    await retratar(
      tester,
      _edicao,
      '11d-editar-divida',
      antes: (tester) async {
        await tester.pumpAndSettle();
        // A linha aberta é o estado que mais mudou, e o que estava quebrado no aparelho.
        await tester.tap(find.bySemanticsLabel('Editar').first);
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('`16b` — a mesma edição no escuro', (tester) async {
    await retratar(
      tester,
      _edicao,
      '11d-editar-divida-escuro',
      paleta: paletaEscura,
      antes: (tester) async {
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Editar').first);
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('9b — sair da conta', (tester) async {
    await retratar(
      tester,
      Scaffold(
        body: SheetDeSair(aoSair: () {}, aoCancelar: () {}),
      ),
      '9b-sair-da-conta',
    );
  });

  testWidgets('1l — Ajustes', (tester) async {
    await retratar(
      tester,
      TelaAjustes(
        aparencia: ThemeMode.system,
        aoEscolherAparencia: (_) {},
        versao: '1.0.0',
        estado: EstadoDoInicio.comDados,
        perfil: perfil(),
        // O desenho escreve "depois R$ 7,99/mês · cancele pelo Google Play". Sem preço, o card
        // cai no texto de reserva — o ramo de quando a loja não respondeu — e o único retrato
        // de `1l` deixava de guardar a linha desenhada.
        precoDoPro: r'R$ 7,99',
        aoMudarLembreteDeAtraso: (_, __) {},
        aoMudarLembreteDiario: (_, __) {},
        aoAlterarSenha: (_) {},
        aoExportar: () {},
        aoSair: () {},
        aoExcluirConta: () {},
        aoAbrirPro: () {},
        aoAbrirTermos: () {},
        aoAbrirPrivacidade: () {},
        aoAbrirExclusaoNaWeb: () {},
        aoTrocarAba: (_) {},
        aoAbrirTeo: () {},
        aoTentarDeNovo: () {},
      ),
      '1l-ajustes',
    );
  });

  testWidgets('2a — plano Pro', (tester) async {
    await retratar(tester, TelaPlanoPro(aoAssinar: () {}, aoVoltar: () {}), '2a-plano-pro');
  });

  testWidgets('12b — assinatura ativa', (tester) async {
    // `12b` é `2a` com o conteúdo trocado de oferta para confirmação, e a única prova de que as
    // duas continuam a mesma tela é o retrato lado a lado. Foi por não existir que a tela
    // passou tanto tempo com outra estrutura.
    await retratar(tester, _assinaturaAtiva(), '12b-assinatura-ativa');
  });

  testWidgets('12b — assinatura ativa em carência (RN-143)', (tester) async {
    await retratar(tester, _assinaturaAtiva(emCarencia: true), '12b-assinatura-em-carencia');
  });

  testWidgets('3b — conversa com o Téo', (tester) async {
    await retratar(
      tester,
      TelaDaConversa(
        estado: EstadoDoInicio.comDados,
        pro: true,
        mensagens: [
          daPessoa('Quanto o Carlos ainda me deve?'),
          doTeo(
            r'O Carlos ainda deve R$ 450,00 — e está 12 dias atrasado. '
            r'Ele já pagou R$ 150 dos R$ 600.',
            blocos: [BlocoDaConversa(tipo: 'devedor', devedor: inicio.retrato.devedores.first)],
          ),
        ],
        aoEnviar: (_) {},
        aoFalar: () {},
        aoVoltar: () {},
        aoTentarDeNovo: () {},
        aoDesfazer: (_) {},
        aoConfirmarProposta: (_) {},
        aoCancelarProposta: (_) {},
        aoCobrarNoWhatsApp: (_) {},
        aoVerDetalhe: (_) {},
        aoVerResumo: () {},
        aoCompartilharMes: (_) {},
      ),
      '3b-teo',
    );
  });

  testWidgets('9a — alterar senha', (tester) async {
    await retratar(
      tester,
      TelaAlterarSenha(aoSalvar: (_, __) {}, aoVoltar: () {}, aoEsquecerSenha: () {}),
      '9a-alterar-senha',
    );
  });

  testWidgets('9c — excluir conta', (tester) async {
    await retratar(
      tester,
      TelaExcluirConta(aoExcluir: (_) {}, aoCancelar: () {}, aoVoltar: () {}),
      '9c-excluir-conta',
    );
  });

  testWidgets('8a — o passo do e-mail', (tester) async {
    // `8a` desenha o campo **digitado** — "marina@gmail.com" em 20/600 — e o "Continuar" verde.
    // Com o campo vazio, o retrato guardava o botão cinza e nenhuma das duas coisas que o
    // desenho mostra.
    await retratar(
      tester,
      TelaEmail(valorInicial: '', aoContinuar: (_) {}),
      '8a-onboarding-email',
      // Digitado, e não `valorInicial`: o campo nasce com `autofocus`, e um controlador já
      // preenchido sobe com a alça de seleção visível — o retrato guardava a gota verde
      // pendurada abaixo do campo, que o desenho não tem.
      antes: (tester) async {
        await tester.enterText(find.byType(TextField), 'marina@gmail.com');
        await tester.pumpAndSettle();
      },
    );
  });

  testWidgets('8b — o passo da senha', (tester) async {
    await retratar(
      tester,
      TelaSenha(aoCriarConta: (_) {}, aoIrParaEntrar: () {}),
      '8b-onboarding-senha',
      // `8b` desenha 7 pontos e o "Criar conta" verde: o retrato precisa da senha digitada.
      antes: (tester) async => tester.enterText(find.byType(TextField), 'senha12'),
    );
  });

  testWidgets('4b — a proposta do Téo, esperando confirmação', (tester) async {
    await retratar(
      tester,
      TelaDaConversa(
        estado: EstadoDoInicio.comDados,
        pro: true,
        mensagens: [
          daPessoa('a Bianca pegou 80 reais ontem e vai pagar até o dia 15'),
          doTeo(
            'Entendi assim — confere?',
            blocos: [
              BlocoDaConversa(
                tipo: 'proposta',
                propostaId: 'p-1',
                titulo: 'Nova dívida',
                detalhe: 'Bianca Ramos',
                aviso: 'dos contatos',
                rotuloDaAcao: 'Criar dívida',
                campos: [
                  CampoDaProposta(rotulo: 'Valor', valor: r'R$ 80,00'),
                  CampoDaProposta(rotulo: 'Emprestado em', valor: '26/08', nota: 'ontem'),
                  CampoDaProposta(rotulo: 'Pagar até', valor: '15/09'),
                ],
              ),
            ],
          ),
        ],
        aoEnviar: (_) {},
        aoFalar: () {},
        aoVoltar: () {},
        aoTentarDeNovo: () {},
        aoDesfazer: (_) {},
        aoConfirmarProposta: (_) {},
        aoCancelarProposta: (_) {},
        aoCobrarNoWhatsApp: (_) {},
        aoVerDetalhe: (_) {},
        aoVerResumo: () {},
        aoCompartilharMes: (_) {},
      ),
      '4b-teo-proposta',
    );
  });

  testWidgets('4c — a confirmação destrutiva na conversa', (tester) async {
    await retratar(
      tester,
      TelaDaConversa(
        estado: EstadoDoInicio.comDados,
        pro: true,
        mensagens: [
          daPessoa('Apaga a dívida da Ana'),
          doTeo(
            '',
            blocos: [
              BlocoDaConversa(
                tipo: 'confirmacao',
                propostaId: 'p-9',
                titulo: 'Tem certeza?',
                aviso:
                    r'Isso apaga a dívida de R$ 380,00 de Ana Beatriz e o histórico dela. '
                    'Não dá pra desfazer.',
                rotuloDaAcao: 'Apagar dívida',
              ),
            ],
          ),
        ],
        aoEnviar: (_) {},
        aoFalar: () {},
        aoVoltar: () {},
        aoTentarDeNovo: () {},
        aoDesfazer: (_) {},
        aoConfirmarProposta: (_) {},
        aoCancelarProposta: (_) {},
        aoCobrarNoWhatsApp: (_) {},
        aoVerDetalhe: (_) {},
        aoVerResumo: () {},
        aoCompartilharMes: (_) {},
      ),
      '4c-teo-confirmacao',
    );
  });

  testWidgets('4d — o resumo dentro da conversa', (tester) async {
    // O gráfico compacto é o mesmo componente do Resumo com outra medida, e sem retrato ninguém
    // via que mexer numa tela mudava a outra: o valor sobre a barra nasceu aqui e vazou para lá.
    await retratar(
      tester,
      TelaDaConversa(
        estado: EstadoDoInicio.comDados,
        pro: true,
        mensagens: [
          daPessoa('como foi meu agosto?'),
          doTeo(
            r'Você recebeu R$ 320 em agosto — seu melhor mês até agora.',
            blocos: [BlocoDaConversa(tipo: 'resumo', resumo: resumo.retrato)],
          ),
        ],
        aoEnviar: (_) {},
        aoFalar: () {},
        aoVoltar: () {},
        aoTentarDeNovo: () {},
        aoDesfazer: (_) {},
        aoConfirmarProposta: (_) {},
        aoCancelarProposta: (_) {},
        aoCobrarNoWhatsApp: (_) {},
        aoVerDetalhe: (_) {},
        aoVerResumo: () {},
        aoCompartilharMes: (_) {},
      ),
      '4d-resumo-na-conversa',
    );
  });

  testWidgets('1b — boas-vindas, com a capa', (tester) async {
    // A primeira tela do app é a única com arte, e sem retrato ninguém veria a capa sair do
    // lugar: o recorte é o que mantém os dois rostos e as duas telas no enquadramento.
    await retratar(
      tester,
      TelaBoasVindas(aoContinuar: () {}),
      '1b-boas-vindas',
      // `Image.asset` decodifica fora do relógio do teste: sem esperar por ela, o retrato sai
      // com o fundo laranja da capa e mais nada — e é a arte que o golden existe para vigiar.
      antes: (t) async {
        await t.runAsync(() async {
          await precacheImage(
            const AssetImage('assets/onboarding-amigos.png'),
            t.element(find.byType(TelaBoasVindas)),
          );
        });
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('25b — a folha de exportação', (tester) async {
    await retratar(
      tester,
      Scaffold(
        backgroundColor: paletaClara.veuDoSheet,
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SheetDeExportar(
            hoje: DateTime(2026, 9, 4),
            recorte: const RecorteDaExportacao(),
            previa: (dividas: 38, pagamentos: 51, pessoas: 4, titulo: 'Tudo'),
            pro: true,
            aoMudar: (_) {},
            aoGerar: () {},
            aoEscolherPessoas: () {},
            aoEscolherDatas: () {},
          ),
        ),
      ),
      '25b-exportar',
    );
  });

  testWidgets('25c — o arquivo pronto', (tester) async {
    await retratar(
      tester,
      Scaffold(
        backgroundColor: paletaClara.veuDoSheet,
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SheetDeCompartilhar(
            titulo: 'Planilha pronta',
            nomeDoArquivo: 'me-deve-tudo-2026-09-04.csv',
            resumo: '38 dívidas · 51 pagamentos · 24 KB',
            formato: 'CSV',
            aoCompartilhar: () {},
            aoSalvarNoCelular: () {},
          ),
        ),
      ),
      '25c-arquivo-pronto',
    );
  });

  testWidgets('12d — desabilitado, foco visível e erro de valor', (tester) async {
    final comValor = TextEditingController(text: '50000');
    addTearDown(comValor.dispose);

    await retratar(
      tester,
      Scaffold(
        backgroundColor: paletaClara.superficie,
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Os três blocos que `12d` desenha, na ordem do desenho. O retrato anterior
              // trazia repouso e envio — que são de `11b` — e deixava de fora o foco visível,
              // que é a razão de `12d` existir.
              Text(
                'BOTÃO DESABILITADO (até o campo obrigatório ser preenchido)',
                style: Tipos.minimoForte.copyWith(color: paletaClara.textoSecundario),
              ),
              const SizedBox(height: Medidas.espaco8),
              BotaoMeDeve.primario(rotulo: 'Continuar', aoTocar: null),
              const SizedBox(height: Medidas.espaco24),
              Text(
                'FOCO VISÍVEL (teclado / TalkBack) — anel de 3dp em tudo',
                style: Tipos.minimoForte.copyWith(color: paletaClara.textoSecundario),
              ),
              // O anel sai do foco de verdade: `antes` põe o teclado no mesmo nó que o TAB
              // alcança, e o que a imagem guarda é o caminho que a pessoa percorre.
              const SizedBox(height: Medidas.espaco12),
              BotaoMeDeve.primario(rotulo: 'Continuar', aoTocar: () {}),
              const SizedBox(height: Medidas.espaco24),
              Text(
                'ERRO DE VALOR — pagamento maior que a dívida (1i / 7c)',
                style: Tipos.minimoForte.copyWith(color: paletaClara.textoSecundario),
              ),
              const SizedBox(height: Medidas.espaco8),
              // O campo de valor é o de `1i`/`7c` — R$ 500 em 30/800 com os centavos cinza —,
              // não o campo de texto comum: é ele que o desenho mostra no erro.
              ValorDoSheet(
                controlador: comValor,
                // Com os centavos: `ValorDoSheet` separa o que vem depois da vírgula para
                // pintar em cinza, como `1i` desenha.
                formatar: () => r'R$ 500,00',
                erro: r'Maior que os R$ 450 em aberto — confere o valor?',
              ),
            ],
          ),
        ),
      ),
      '12d-estados',
      antes: (tester) async {
        // O campo de valor de `1i` nasce com `autofocus`; o retrato de `12d` é sobre o botão,
        // então o foco é movido para lá depois que a tela assentou. O nó escolhido é o primeiro
        // que a travessia alcança — o do botão habilitado, já que o desabilitado não recebe foco.
        final no = tester.binding.focusManager.rootScope.traversalDescendants.firstWhere(
          (no) => no.context?.findAncestorWidgetOfExactType<BotaoMeDeve>() != null,
        );
        no.requestFocus();
        await tester.pumpAndSettle();
      },
    );
  });

  // ---------------------------------------------------------------------------
  // `t16` — "Verde Noite". As mesmas telas do claro, na outra pele: layout, medidas e raios são
  // idênticos, e é justamente por isso que o retrato vale — o que muda tem que ser só a cor.
  // ---------------------------------------------------------------------------

  testWidgets('16b — detalhe no escuro', (tester) async {
    await retratar(
      tester,
      TelaDetalhe(
        devedor: carlosComDuasDividas,
        hoje: DateTime(2026, 8, 27),
        aoVoltar: () {},
        aoAbrirMenu: () {},
        aoRegistrarPagamento: () {},
        aoCobrarNoWhatsApp: () {},
        aoQuitar: () {},
      ),
      '16b-detalhe-escuro',
      paleta: paletaEscura,
    );
  });

  testWidgets('16c — conversa com o Téo no escuro', (tester) async {
    await retratar(
      tester,
      TelaDaConversa(
        estado: EstadoDoInicio.comDados,
        pro: true,
        mensagens: [
          daPessoa('Quanto o Carlos ainda me deve?'),
          doTeo(
            r'O Carlos ainda deve R$ 450,00 — e está 12 dias atrasado.',
            blocos: [BlocoDaConversa(tipo: 'devedor', devedor: inicio.retrato.devedores.first)],
          ),
        ],
        aoEnviar: (_) {},
        aoFalar: () {},
        aoVoltar: () {},
        aoTentarDeNovo: () {},
        aoDesfazer: (_) {},
        aoConfirmarProposta: (_) {},
        aoCancelarProposta: (_) {},
        aoCobrarNoWhatsApp: (_) {},
        aoVerDetalhe: (_) {},
        aoVerResumo: () {},
        aoCompartilharMes: (_) {},
      ),
      '16c-teo-escuro',
      paleta: paletaEscura,
    );
  });

  testWidgets('16d — Ajustes no escuro, com a escolha de aparência', (tester) async {
    await retratar(
      tester,
      TelaAjustes(
        aparencia: ThemeMode.system,
        aoEscolherAparencia: (_) {},
        versao: '1.0.0',
        estado: EstadoDoInicio.comDados,
        perfil: perfil(),
        precoDoPro: r'R$ 7,99',
        aoMudarLembreteDeAtraso: (_, __) {},
        aoMudarLembreteDiario: (_, __) {},
        aoAlterarSenha: (_) {},
        aoExportar: () {},
        aoSair: () {},
        aoExcluirConta: () {},
        aoAbrirPro: () {},
        aoAbrirTermos: () {},
        aoAbrirPrivacidade: () {},
        aoAbrirExclusaoNaWeb: () {},
        aoTrocarAba: (_) {},
        aoAbrirTeo: () {},
        aoTentarDeNovo: () {},
      ),
      '16d-ajustes-escuro',
      paleta: paletaEscura,
    );
  });

  testWidgets('t15 — os dez momentos do Téo', (tester) async {
    // Um retrato só, com os dez lado a lado: é assim que uma diferença de forma entre eles
    // aparece — um por imagem esconderia justamente o que os separa.
    await retratar(tester, const _MostruarioDoTeo(), 't15-momentos-do-teo');
  });

  testWidgets('`16f` — os mesmos momentos, recoloridos no escuro', (tester) async {
    await retratar(
      tester,
      const _MostruarioDoTeo(),
      't15-momentos-do-teo-escuro',
      paleta: paletaEscura,
    );
  });
}

/// Os dez momentos do Téo numa grade, para o retrato de `t15`.
class _MostruarioDoTeo extends StatelessWidget {
  const _MostruarioDoTeo();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cores.fundo,
      body: SafeArea(
        child: Center(
          child: Wrap(
            spacing: 24,
            runSpacing: 24,
            alignment: WrapAlignment.center,
            children: [
              for (final estado in EstadoDoTeo.values)
                SizedBox(
                  width: 110,
                  child: Column(
                    children: [
                      OrbeDoTeo(estado: estado, lado: 88),
                      const SizedBox(height: 8),
                      Text(estado.name, style: Tipos.status, textAlign: TextAlign.center),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `11d` como ela chega do menu "⋯": a dívida do Carlos, com um pagamento já registrado.
Widget get _edicao => TelaEditarDivida(
  devedor: carlosComUmaDivida,
  divida: conserto,
  hoje: hoje,
  aoSalvar: (_) {},
  aoApagar: () {},
  aoVoltar: () {},
  aoEscolherData: (_, __, ___) async => null,
  aoTrocarPessoa: () {},
  aoRegistrarPagamento: () {},
  aoRemoverPagamento: (_) {},
);

/// `12b` com o cenário canônico do desenho: Marina, assinante desde 27/08, cobrança em 27/09.
TelaAssinaturaAtiva _assinaturaAtiva({bool emCarencia = false}) => TelaAssinaturaAtiva(
  nome: 'Marina',
  assinanteDesde: '27/08',
  proximaCobranca: '27/09',
  // O número do desenho, para o retrato bater com ele letra por letra.
  relatoriosNoMes: 4,
  emCarencia: emCarencia,
  aoGerenciarNoPlay: () {},
  aoVoltar: () {},
);
