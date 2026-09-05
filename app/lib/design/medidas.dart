import 'package:flutter/widgets.dart';

/// Forma, espaçamento e alvo de toque, de `1b` e `1u`.
abstract final class Medidas {
  // Espaçamento em passos de 4. Valores de 1 a 3 só dentro de ícones.
  static const espaco4 = 4.0;
  static const espaco8 = 8.0;
  static const espaco12 = 12.0;
  static const espaco16 = 16.0;
  static const espaco24 = 24.0;

  /// Margem lateral padrão das telas.
  static const margemLateral = 20.0;

  // Raios. Nunca 999 em card, sheet ou imagem.
  static const raioApoio = 12.0;
  static const raioCampo = 16.0;
  static const raioCard = 18.0;
  static const raioCardGrande = 20.0;
  static const raioSheet = 28.0;
  static const raioPill = 999.0;

  /// `27b` — o bloco de observação e a linha de pagamento, entre o apoio e o campo.
  static const raioBloco = 14.0;

  /// Alvo mínimo de toque no Android. O desenho pode ser menor; a área não.
  static const alvoMinimo = 48.0;

  static const alturaBotaoPrimario = 56.0;
  static const alturaBotaoSecundario = 48.0;

  /// `1h` — o botão do WhatsApp fica entre o primário e o secundário.
  static const alturaBotaoWhatsApp = 54.0;
  static const alturaChipVisual = 40.0;

  /// `24b` — a barra cresceu 12 para o Téo de 56 caber inteiro dentro dela.
  static const alturaBarraDeAbas = 76.0;

  /// A faixa inteira da barra do Téo: a pílula de 56 mais 10 de respiro em cima e embaixo (`5a`).

  /// `24b` — o Téo dentro da barra de abas, sem disco e sem nada vazando.
  static const orbeDaBarra = 56.0;

  /// `20a` — o que a lista reserva embaixo. A nota de `t20` é explícita: 24.
  static const folgaDoFabNaLista = 24.0;

  /// A folga entre o FAB e a barra do Téo. O desenho põe o botão **acima** das barras
  /// (`5a` bottom:196, `12a` bottom:146 — os 50 de diferença são a faixa de anúncio), nunca
  /// sobre elas, que é onde o `endFloat` padrão do Scaffold o deixaria.
  /// `20a` — o FAB fica 20 acima da barra de abas.
  static const folgaDoFab = 20.0;
  static const ladoFab = 60.0;
  static const raioFab = 20.0;
  static const ladoMic = 48.0;

  static const larguraToggle = 52.0;
  static const alturaToggle = 30.0;
  static const alturaLinhaDeAjuste = 56.0;

  static const bordaCampoRepouso = 1.5;
  static const bordaCampoFoco = 2.0;
  static const bordaChipSelecionado = 2.0;

  /// Anel de foco de `12d` — duplo, para funcionar sobre qualquer fundo.
  static const anelDeFoco = 3.0;

  static const alturaBanner = 50.0;

  /// `5a` — a barra do card e a do topo têm 8dp, raio 4.
  static const alturaBarraDeProgresso = 8.0;

  /// Altura de um campo do formulário (`1g`): 15 + 17 + 15, arredondado.
  static const alturaCampo = 54.0;

  /// Avatar do card (`5a`).
  static const ladoAvatar = 46.0;

  /// Raio dos cantos de baixo do cabeçalho branco do Início (`5a`, `1f`).
  static const raioCabecalho = 28.0;

  static const raioApoioBorda = BorderRadius.all(Radius.circular(raioApoio));
  static const raioCampoBorda = BorderRadius.all(Radius.circular(raioCampo));
  static const raioCardBorda = BorderRadius.all(Radius.circular(raioCard));
  static const raioPillBorda = BorderRadius.all(Radius.circular(raioPill));
  static const raioBlocoBorda = BorderRadius.all(Radius.circular(raioBloco));
  static const raioSheetBorda = BorderRadius.vertical(top: Radius.circular(raioSheet));
}

/// Durações de `12f`. Movimento é parte do desenho, não enfeite.
abstract final class Tempos {
  static const sheet = Duration(milliseconds: 240);
  static const toast = Duration(milliseconds: 180);
  static const shimmer = Duration(milliseconds: 1200);
  static const trocaDeAba = Duration(milliseconds: 150);
}
