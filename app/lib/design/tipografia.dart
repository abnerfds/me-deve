import 'package:flutter/widgets.dart';

import 'cores.dart';

/// Escala Figtree de `1b`: 12 · 13 · 14 · 15 · 16 · 17 · 18 · 20 · 22 · 24 · 30 · 34 · 38.
///
/// Papéis: 34–38 números-herói · 30 títulos de onboarding · 20–22 títulos de tela ·
/// 24 valor digitado · 17 botões e valores de campo · 15–16 corpo · 13–14 apoio e rótulos ·
/// 12 mínimo absoluto. Pesos: 400 corpo longo · 600 corpo forte · 700 botões e rótulos ·
/// 800 títulos e números.
abstract final class Tipos {
  static const familia = 'Figtree';

  /// Números sempre tabulares — sem isso o valor "dança" quando o dígito muda.
  static const _tabular = [FontFeature.tabularFigures()];

  static const TextStyle _base = TextStyle(
    fontFamily: familia,
    color: Cores.texto,
    height: 1.3,
  );

  /// 38/800 — o número-herói do topo do Início (`5a`).
  static final heroi = _base.copyWith(
    fontSize: 38,
    fontWeight: FontWeight.w800,
    height: 1.1,
    fontFeatures: _tabular,
  );

  /// 34/800 — "Falta receber" no detalhe (`1h`).
  static final heroiMenor = _base.copyWith(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    height: 1.1,
    fontFeatures: _tabular,
  );

  /// 30/800 — títulos de onboarding (`1b`, `1c`, `8a`, `8b`).
  static final tituloOnboarding = _base.copyWith(
    fontSize: 30,
    fontWeight: FontWeight.w800,
    height: 1.2,
  );

  /// 30/800 com entrelinha 1,15 — o título de `1b`, que ocupa duas linhas.
  static final tituloBoasVindas = _base.copyWith(
    fontSize: 30,
    fontWeight: FontWeight.w800,
    height: 1.15,
  );

  /// 20/600 — o texto digitado no campo do onboarding (`1c`, `8a`, `8b`).
  static final campoDeOnboarding = _base.copyWith(
    fontSize: 20,
    fontWeight: FontWeight.w600,
  );

  /// 17/600 — o campo de `8c`, menor que o dos passos do onboarding.
  static final campoDeLogin = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w600);

  /// 15/400 — subtítulo dos passos do onboarding, colado no título.
  static final subtituloOnboarding = _base.copyWith(
    fontSize: 15,
    height: 1.5,
    color: Cores.textoSecundario,
  );

  /// 17/400 — o corpo maior de `1b`, a única tela sem campo.
  static final corpoOnboarding = _base.copyWith(
    fontSize: 17,
    height: 1.5,
    color: Cores.textoSecundario,
  );

  /// 24/800 — o valor digitado no modal de pagamento (`1i`).
  static final valorDigitado = _base.copyWith(
    fontSize: 24,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
  );

  /// 22/800 — título de tela.
  static final tituloTela = _base.copyWith(fontSize: 22, fontWeight: FontWeight.w800);

  /// 20/800 — título de seção e de sheet.
  static final tituloSecao = _base.copyWith(fontSize: 20, fontWeight: FontWeight.w800);

  /// 18/800 — valor à direita do card (`5b`).
  static final valorCard = _base.copyWith(
    fontSize: 18,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
  );

  /// 15/800 — valor do card quando passa de R$ 99.999 (`12f`).
  static final valorCardLongo = _base.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    fontFeatures: _tabular,
  );

  /// 17/700 — rótulo de botão primário e valor de campo.
  static final botao = _base.copyWith(fontSize: 17, fontWeight: FontWeight.w700);

  /// 16/400 — corpo.
  static final corpo = _base.copyWith(fontSize: 16, height: 1.45);

  /// 16/700 — nome no card.
  static final corpoForte = _base.copyWith(fontSize: 16, fontWeight: FontWeight.w700);

  /// 15/700 — rótulo de botão secundário.
  static final botaoSecundario = _base.copyWith(fontSize: 15, fontWeight: FontWeight.w700);

  /// 15/400 — corpo em texto longo.
  static final corpoLongo = _base.copyWith(
    fontSize: 15,
    height: 1.5,
    color: Cores.textoSecundario,
  );

  /// 14/700 — botão de texto e ação de toast.
  static final acaoTexto = _base.copyWith(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: Cores.acao,
  );

  /// 14/400 — apoio e descrição do card.
  static final apoio = _base.copyWith(fontSize: 14, color: Cores.textoSecundario);

  /// 13/700 — mensagem de erro embaixo do campo (`11b`).
  static final erroDeCampo = _base.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: Cores.erro,
  );

  /// 13/700 — rótulo de campo.
  static final rotulo = _base.copyWith(fontSize: 13, fontWeight: FontWeight.w700);

  /// 13/400 — status abaixo do valor no card.
  static final status = _base.copyWith(fontSize: 13, color: Cores.textoSecundario);

  /// 12 — mínimo absoluto: rótulo de aba, legenda de gráfico, nota de rodapé.
  static final minimo = _base.copyWith(fontSize: 12, color: Cores.dica);

  static final minimoForte = _base.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: Cores.dica,
  );
}
