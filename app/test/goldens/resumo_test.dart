@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/telas/inicio/tela_inicio.dart';
import 'package:medeve/telas/resumo/tela_resumo.dart';
import 'package:medeve_api/api.dart' as api;

import '../apoio/fixtures.dart' as fixtures;
import '../apoio/fontes.dart';
import '../telas/resumo_test.dart' show hojeDoExtrato, mesDoRetrato, retratoDoExtrato;
import 'telas_test.dart' show retratar;

/// `45a` a `45n` — o Resumo novo, em pares escuro/claro. O primeiro código de cada par é o
/// escuro, como no desenho. `45i`/`45j` (sem internet com cópia salva) não entram: sem internet
/// o Resumo fica na tela de `1m`, decisão do dono.
void main() {
  setUpAll(carregarFontes);

  TelaResumo tela({
    EstadoDoInicio estado = EstadoDoInicio.comDados,
    api.Extrato? extrato,
    api.MesDoExtrato? mesEscolhido,
    bool anuncio = false,
  }) => TelaResumo(
    estado: estado,
    hoje: hojeDoExtrato,
    extrato: extrato ?? (estado == EstadoDoInicio.comDados ? retratoDoExtrato : null),
    mesEscolhido: mesEscolhido,
    mostrarAnuncio: anuncio,
    falhasSeguidas: 2,
    aoEscolherMes: (_) {},
    aoAbrirDevedor: (_) {},
    aoVerAtrasados: () {},
    aoTrocarAba: (_) {},
    aoAbrirTeo: () {},
    aoTentarDeNovo: () {},
    aoFalarComSuporte: () {},
  );

  final pares = <(String, String, String, TelaResumo Function(), bool)>[
    ('45a', '45b', 'pro', tela, false),
    ('45c', '45d', 'com-anuncio', () => tela(anuncio: true), false),
    ('45e', '45f', 'carregando', () => tela(estado: EstadoDoInicio.carregando), true),
    ('45g', '45h', 'erro', () => tela(estado: EstadoDoInicio.erro), false),
    (
      '45k',
      '45l',
      'conta-nova',
      () => tela(extrato: api.Extrato.fromJson(fixtures.extratoVazio)),
      false,
    ),
    ('45m', '45n', 'mes-vazio', () => tela(mesEscolhido: mesDoRetrato(7)), false),
  ];
  for (final (escuro, claro, nome, construir, animado) in pares) {
    testWidgets('$escuro — $nome, escuro', (tester) async {
      await retratar(
        tester,
        construir(),
        '$escuro-resumo-$nome',
        paleta: paletaEscura,
        animado: animado,
      );
    });
    testWidgets('$claro — $nome, claro', (tester) async {
      await retratar(tester, construir(), '$claro-resumo-$nome', animado: animado);
    });
  }
}
