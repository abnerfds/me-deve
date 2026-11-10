import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A paleta do app, nas duas peles: "Verde Claro" (`1b`) e "Verde Noite" (`16e`).
///
/// O modo escuro **não é inversão** — é a mesma hierarquia em outro material. Três regras do
/// desenho valem mais que a lista de cores, e explicam por que os valores não são simétricos:
///
/// * o fundo é cinza-grafite, nunca preto puro: o preto causa *smearing* em OLED e halo nas
///   bordas dos cards;
/// * a elevação vem de **superfície mais clara**, não de sombra — no escuro a sombra some no
///   fundo, então o FAB, a barra do Téo e os sheets se destacam por serem mais claros e perdem
///   a sombra;
/// * o verde troca de papel: `#6FCB80` para texto, ícone e botão cheio, com texto **escuro** por
///   cima, e o `#197A34` sai de cena.
///
/// Todo par texto/fundo aqui passou por medição de contraste WCAG AA, e no escuro a medição é
/// contra o card `#1E2124`, que é o pior caso — contra o fundo as razões são maiores.
@immutable
class Paleta extends ThemeExtension<Paleta> {
  const Paleta({
    required this.acao,
    required this.acaoEscura,
    required this.sobreAcao,
    required this.erro,
    required this.destrutiva,
    required this.sobreDestrutiva,
    required this.aviso,
    required this.avisoEscura,
    required this.whatsapp,
    required this.whatsappIcone,
    required this.fundo,
    required this.superficie,
    required this.texto,
    required this.textoSecundario,
    required this.dica,
    required this.borda,
    required this.divisor,
    required this.superficieApoio,
    required this.containerVerde,
    required this.discoVerde,
    required this.discoSobreRealce,
    required this.letraDoAvatar,
    required this.blocoNoCartao,
    required this.containerVermelho,
    required this.bordaDoAtrasado,
    required this.containerAviso,
    required this.barraGrafico,
    required this.pontoInativo,
    required this.veuDoSheet,
    required this.balaoDoUsuario,
    required this.branco,
    required this.comSombra,
    required this.folha,
    required this.contorno,
    required this.divisorDaLista,
    required this.textoDeApoio,
    required this.venceHoje,
    required this.pontoDeVenceHoje,
    required this.fundoDoAnuncio,
    required this.barraDoMes,
  });

  /// Ação e recebido.
  final Color acao;

  /// Par escuro de [acao], para uso sobre [containerVerde].
  final Color acaoEscura;

  /// O texto que vai **em cima** do verde cheio: branco no claro, quase preto no escuro.
  final Color sobreAcao;

  /// Atrasado e erro.
  final Color erro;

  /// Par destrutivo — o botão de "Apagar" e "Excluir" (`9c`, `4c`).
  final Color destrutiva;

  /// O texto que vai **em cima** do vermelho cheio. Branco no claro; no escuro, o vermelho
  /// clareia até virar salmão e o branco em cima dele fica em 2,4:1 — ali o texto escurece.
  final Color sobreDestrutiva;

  /// Aviso de verdade, nunca decoração (`7a`).
  final Color aviso;
  final Color avisoEscura;

  /// Botão "Cobrar pelo WhatsApp" (`1h`).
  final Color whatsapp;

  /// Ícone do WhatsApp — só dentro do botão dele.
  final Color whatsappIcone;

  final Color fundo;
  final Color superficie;
  final Color texto;
  final Color textoSecundario;

  /// Dica e legenda. Mínimo 12px — abaixo disso o contraste deixa de valer.
  final Color dica;

  /// Borda de campo em repouso, e trilho do toggle desligado.
  final Color borda;

  /// Divisor e trilha de barra de progresso.
  final Color divisor;

  /// Superfície de apoio, chip em repouso e campo.
  final Color superficieApoio;

  final Color containerVerde;

  /// `16e`/`52d` — o disco verde de ícone: o ↓ do pagamento, o ✓ do quitado. No escuro é o mesmo
  /// verde do [balaoDoUsuario]; o [containerVerde] fica para o realce (`52g`), e com ele no disco
  /// o disco sumiria dentro do bloco realçado.
  final Color discoVerde;

  /// `52k`/`52n` — o disco do ✓ sobre o cartão realçado: branco no claro (o realce tem a cor do
  /// disco, e ele sumia); no escuro, o mesmo [discoVerde], que já difere do realce.
  final Color discoSobreRealce;

  /// App 3, "Estilo herdado" — a letra do avatar fora das listas, sobre [superficieApoio]:
  /// #3C4043 no claro (`52h`), #E8EAED no escuro (`52j`).
  final Color letraDoAvatar;

  /// `52c`/`52d` — o bloco de pagamento dentro do cartão da dívida aberta (`7b`): o cartão já é
  /// [superficie], e o bloco na mesma cor sumia.
  final Color blocoNoCartao;
  final Color containerVermelho;

  /// A borda do card atrasado (`5b`) — o aviso que o card dá antes de alguém ler o valor.
  final Color bordaDoAtrasado;
  final Color containerAviso;

  /// Barras do gráfico do Resumo (`1k`).
  final Color barraGrafico;

  /// Ponto inativo do indicador de passo do onboarding (`1b`).
  final Color pontoInativo;

  /// Véu atrás do bottom sheet (`1i`): 55% no claro, 60% no escuro.
  final Color veuDoSheet;

  /// O balão da pessoa na conversa do Téo (`3b`).
  final Color balaoDoUsuario;

  /// Branco de verdade — o que **não** muda com o tema: o ícone dentro do botão do WhatsApp,
  /// o spinner sobre o verde cheio no claro.
  final Color branco;

  /// `36b` — a folha da lista que sobe sobre o topo verde: o fundo no escuro, branco no claro.
  final Color folha;

  /// O contorno neutro da folha: a alça, o círculo da inicial e o chip desligado (`39a`).
  final Color contorno;

  /// O fio entre duas pessoas na folha (`36b`).
  final Color divisorDaLista;

  /// A inicial no círculo e o texto do chip desligado — um degrau acima do secundário.
  final Color textoDeApoio;

  /// `t39` — "vence hoje": âmbar, porque ainda não é atraso. O ponto é o âmbar de aviso.
  final Color venceHoje;
  final Color pontoDeVenceHoje;

  /// `38e` — a faixa de anúncio, um tom abaixo da barra para não se confundir com o app.
  final Color fundoDoAnuncio;

  /// `45a` — as barras de "Recebi por mês" que não estão escolhidas. A escolhida é [acao].
  final Color barraDoMes;

  /// Se as sombras existem nesta pele.
  ///
  /// No escuro elas somem no fundo, e o desenho troca sombra por superfície mais clara. Guardar
  /// isso aqui, junto das cores, evita `if (escuro)` espalhado pelos componentes.
  final bool comSombra;

  @override
  Paleta copyWith({Color? acao}) => this;

  @override
  Paleta lerp(covariant Paleta? outra, double t) => t < 0.5 ? this : (outra ?? this);
}

/// "Verde Claro" (cores Google), transcrita de `1b`.
const paletaClara = Paleta(
  acao: Color(0xFF197A34),
  acaoEscura: Color(0xFF15662D),
  sobreAcao: Color(0xFFFFFFFF),
  erro: Color(0xFFC5221F),
  destrutiva: Color(0xFFB3261E),
  sobreDestrutiva: Color(0xFFFFFFFF),
  aviso: Color(0xFFF9AB00),
  avisoEscura: Color(0xFF7A5900),
  whatsapp: Color(0xFF0F7A41),
  whatsappIcone: Color(0xFF25D366),
  fundo: Color(0xFFF8F9FA),
  superficie: Color(0xFFFFFFFF),
  texto: Color(0xFF202124),
  textoSecundario: Color(0xFF5F6368),
  dica: Color(0xFF6B7570),
  borda: Color(0xFF82898A),
  divisor: Color(0xFFE8EAED),
  superficieApoio: Color(0xFFF1F3F4),
  containerVerde: Color(0xFFE6F4EA),
  discoVerde: Color(0xFFE6F4EA),
  discoSobreRealce: Color(0xFFFFFFFF),
  letraDoAvatar: Color(0xFF3C4043),
  blocoNoCartao: Color(0xFFF8F9FA),
  containerVermelho: Color(0xFFFCE8E6),
  bordaDoAtrasado: Color(0xFFFADAD7),
  containerAviso: Color(0xFFFFF8E1),
  barraGrafico: Color(0xFF4C9E68),
  pontoInativo: Color(0xFFDADCE0),
  veuDoSheet: Color(0x8C202124),
  balaoDoUsuario: Color(0xFF197A34),
  branco: Color(0xFFFFFFFF),
  comSombra: true,
  folha: Color(0xFFFFFFFF),
  contorno: Color(0xFFDADCE0),
  divisorDaLista: Color(0xFFEEF0F1),
  textoDeApoio: Color(0xFF3C4043),
  venceHoje: Color(0xFF7A5900),
  pontoDeVenceHoje: Color(0xFFF9AB00),
  fundoDoAnuncio: Color(0xFFF1F3F4),
  barraDoMes: Color(0xFFE6F4EA),
);

/// "Verde Noite", transcrita de `16e`. As razões de contraste anotadas são as do desenho,
/// medidas contra o card `#1E2124`.
const paletaEscura = Paleta(
  // 8,1:1 — e é ele que vira botão cheio, com texto escuro por cima.
  acao: Color(0xFF6FCB80),
  // O texto sobre o container verde escuro: a linha "Verde container — texto" de `16e`.
  acaoEscura: Color(0xFFA8E3B3),
  // 8,4:1 sobre o verde cheio.
  sobreAcao: Color(0xFF0B2612),
  // 6,5:1 — o saturado do claro vibra no escuro, então suaviza.
  erro: Color(0xFFF28B82),
  destrutiva: Color(0xFFF28B82),
  sobreDestrutiva: Color(0xFF1F0605),
  aviso: Color(0xFFF9AB00),
  avisoEscura: Color(0xFFFFD98A),
  // 7,6:1 — o contorno do botão do WhatsApp.
  whatsapp: Color(0xFF4CC96A),
  whatsappIcone: Color(0xFF25D366),
  // Cinza-grafite, nunca preto puro.
  fundo: Color(0xFF121417),
  superficie: Color(0xFF1E2124),
  // 13,6:1.
  texto: Color(0xFFE8EAED),
  // 6,4:1.
  textoSecundario: Color(0xFF9AA0A6),
  // `16e` declara 4,6:1 e traz `#80868B`. Medido contra o card `#1E2124`, que é a referência
  // que o próprio `16e` diz usar, esse valor dá **4,39:1** — abaixo do mínimo AA para texto
  // normal. Dois pontos mais claro chega a 4,51 e honra o número declarado. É a única cor do
  // "Verde Noite" que não foi transcrita literalmente, e a divergência está registrada em
  // `docs/decisoes.md`.
  dica: Color(0xFF82888D),
  // Também o trilho do toggle desligado.
  borda: Color(0xFF3C4144),
  divisor: Color(0xFF2E3236),
  // Campo e barra do Téo.
  superficieApoio: Color(0xFF24282B),
  // 9,2:1 com o texto `acaoEscura` por cima.
  containerVerde: Color(0xFF17331F),
  discoVerde: Color(0xFF1F5A30),
  discoSobreRealce: Color(0xFF1F5A30),
  letraDoAvatar: Color(0xFFE8EAED),
  blocoNoCartao: Color(0xFF24282B),
  containerVermelho: Color(0xFF3A1F1F),
  bordaDoAtrasado: Color(0xFF5A2E2A),
  containerAviso: Color(0xFF3A3020),
  // `16e` não tem linha para a barra do gráfico, e ela nascera igual ao verde cheio — com isso
  // o mês corrente ficava indistinguível dos outros cinco. `26a` fixa o verde fraco.
  barraGrafico: Color(0xFF3E7A52),
  pontoInativo: Color(0xFF3C4144),
  // O scrim sobe de 55% para 60% no escuro.
  veuDoSheet: Color(0x99000000),
  // 6,2:1.
  balaoDoUsuario: Color(0xFF1F5A30),
  branco: Color(0xFFFFFFFF),
  comSombra: false,
  folha: Color(0xFF121417),
  contorno: Color(0xFF2E3236),
  divisorDaLista: Color(0xFF1E2124),
  textoDeApoio: Color(0xFFC6CBCD),
  venceHoje: Color(0xFFFDD663),
  pontoDeVenceHoje: Color(0xFFFDD663),
  fundoDoAnuncio: Color(0xFF0E1013),
  barraDoMes: Color(0xFF1F5A30),
);

/// `36b` — o topo verde do Início, **igual nos dois temas**: é a cor da marca, como o ícone e o
/// splash. Por isso fica fora da [Paleta], que muda com o tema.
abstract final class CoresDaMarca {
  /// O verde do topo. Texto branco por cima a 5,4:1.
  static const verde = Color(0xFF197A34);

  /// O texto grande sobre o verde.
  static const sobreVerde = Color(0xFFFFFFFF);

  /// Rótulos e centavos sobre o verde, a 4,8:1.
  static const apoioSobreVerde = Color(0xFFE6F4EA);

  /// O ponto do selo "md" (`t31`).
  static const pontoDoSelo = Color(0xFF6FCB80);

  /// `50a` — o rótulo da metade ativa da troca, sobre o branco.
  static const verdeEscuro = Color(0xFF15662D);

  /// `48a` — o ponto âmbar do sino: aviso, não atraso (vermelho só é atraso).
  static const pontoDoSino = Color(0xFFFDD663);
}

/// A paleta desta tela.
///
/// `context.cores.fundo` no lugar de `Cores.fundo`: a cor passa a depender do tema, e o mesmo
/// widget serve às duas peles sem `if` nenhum.
/// A razão de contraste da WCAG entre duas cores opacas.
///
/// Vive aqui, e não só no teste, porque [CoresDoTema.sobreOCheio] precisa dela para escolher a
/// cor de um preenchimento que a paleta não declara.
double _contraste(Color a, Color b) {
  double luminancia(Color cor) {
    double canal(double bruto) =>
        bruto <= 0.03928 ? bruto / 12.92 : math.pow((bruto + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * canal(cor.r) + 0.7152 * canal(cor.g) + 0.0722 * canal(cor.b);
  }

  final la = luminancia(a);
  final lb = luminancia(b);
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}

extension CoresDoTema on BuildContext {
  Paleta get cores => Theme.of(this).extension<Paleta>() ?? paletaClara;

  /// A cor do que vai **em cima** de um fundo cheio.
  ///
  /// Cada cor cheia tem o seu par em `16e`, e o par não é branco: no escuro o verde e o vermelho
  /// clareiam, e o branco em cima deles fica em 2:1 e 2,4:1 — abaixo de AA para texto e dos 3:1
  /// de um elemento gráfico. Quem pinta rótulo, ícone ou spinner sobre um preenchimento pergunta
  /// aqui em vez de escolher.
  Color sobreOCheio(Color fundo) {
    final paleta = cores;
    if (fundo == paleta.acao || fundo == paleta.acaoEscura) return paleta.sobreAcao;
    if (fundo == paleta.destrutiva || fundo == paleta.erro) return paleta.sobreDestrutiva;
    // Fundo que a paleta não declara — o âmbar do aviso, o cinza do trilho apagado, uma cor
    // nova que apareça amanhã. O branco por padrão era a pior resposta possível: sobre o âmbar
    // ele dá 1,9:1. Aqui vale o que contrasta mais com o que está atrás, e o par escuro é o
    // `texto` da paleta — no tema claro `sobreDestrutiva` também é branco, e comparar branco
    // com branco devolvia branco de novo.
    var escolhida = paleta.branco;
    var melhor = _contraste(paleta.branco, fundo);
    for (final candidata in [paleta.texto, paleta.sobreAcao, paleta.sobreDestrutiva]) {
      final razao = _contraste(candidata, fundo);
      if (razao > melhor) {
        melhor = razao;
        escolhida = candidata;
      }
    }
    return escolhida;
  }
}
