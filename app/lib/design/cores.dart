import 'package:flutter/widgets.dart';

/// Paleta "Verde Claro" (cores Google), transcrita de `1b` no design doc.
///
/// Regra de uso: a cor-base vale sobre branco; o par escuro vale sobre o container tonal.
/// Âmbar é só aviso de verdade (`7a`); observação usa superfície neutra e erro usa o vermelho.
/// Link e ação são verde — o azul saiu da paleta.
///
/// Os valores passaram por auditoria de contraste WCAG AA: todo par texto/fundo aqui atinge
/// 4,5:1 (texto normal) ou 3:1 (texto grande e gráfico não textual).
abstract final class Cores {
  /// Ação e recebido. 5,42:1 sobre branco.
  static const acao = Color(0xFF197A34);

  /// Par escuro de [acao], para uso sobre [containerVerde].
  static const acaoEscura = Color(0xFF15662D);

  /// Atrasado e erro. 4,92:1 sobre [containerVermelho].
  static const erro = Color(0xFFC5221F);

  /// Par destrutivo — o botão de "Apagar" e "Excluir" (`9c`, `4c`).
  static const destrutiva = Color(0xFFB3261E);

  /// Aviso de verdade, nunca decoração (`7a`).
  static const aviso = Color(0xFFF9AB00);

  /// Par escuro do aviso, sobre [containerAviso].
  static const avisoEscura = Color(0xFF7A5900);

  /// Botão "Cobrar pelo WhatsApp" (`1h`).
  static const whatsapp = Color(0xFF0F7A41);

  /// Ícone do WhatsApp — só dentro do botão dele.
  static const whatsappIcone = Color(0xFF25D366);

  static const fundo = Color(0xFFF8F9FA);
  static const superficie = Color(0xFFFFFFFF);

  static const texto = Color(0xFF202124);
  static const textoSecundario = Color(0xFF5F6368);

  /// Dica e legenda. Mínimo 12px — abaixo disso o contraste deixa de valer.
  static const dica = Color(0xFF6B7570);

  /// Borda de campo em repouso. 3:1 sobre branco, o mínimo para elemento não textual.
  static const borda = Color(0xFF82898A);

  /// Divisor e trilha de barra de progresso.
  static const divisor = Color(0xFFE8EAED);

  /// Superfície de apoio e chip em repouso.
  static const superficieApoio = Color(0xFFF1F3F4);

  static const containerVerde = Color(0xFFE6F4EA);
  static const containerVermelho = Color(0xFFFCE8E6);

  /// A borda do card atrasado (`5b`) — o aviso que o card dá antes de alguém ler o valor.
  static const bordaDoAtrasado = Color(0xFFFADAD7);
  static const containerAviso = Color(0xFFFFF8E1);

  /// Barras do gráfico do Resumo (`1k`). 3,3:1 — passa como gráfico não textual.
  static const barraGrafico = Color(0xFF4C9E68);

  /// Ponto inativo do indicador de passo do onboarding (`1b`).
  static const pontoInativo = Color(0xFFDADCE0);

  /// Véu atrás do bottom sheet (`1i`): o cinza de texto a 55%.
  static const veuDoSheet = Color(0x8C202124);

  static const branco = Color(0xFFFFFFFF);
}
