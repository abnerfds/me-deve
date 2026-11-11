import 'package:flutter/material.dart';

import 'botoes.dart';
import 'valor.dart';
import '../cores.dart';
import '../icones.dart';
import '../medidas.dart';
import '../tipografia.dart';

/// Status vindo da API. É o backend que decide (RN-054); o app só desenha.
enum StatusVisual { emDia, atrasada, quitada }

StatusVisual statusDoTexto(String bruto) => switch (bruto) {
  'atrasada' => StatusVisual.atrasada,
  'quitada' => StatusVisual.quitada,
  _ => StatusVisual.emDia,
};

/// Cor do valor e do status no card (`5b`): preto em dia, vermelho atrasado, verde quitado.
Color corDoStatus(BuildContext context, StatusVisual status) => switch (status) {
  StatusVisual.atrasada => context.cores.erro,
  StatusVisual.quitada => context.cores.acao,
  StatusVisual.emDia => context.cores.acao,
};

/// Fundo da trilha da barra: é ele que avisa o atraso, não a barra (`5b`).
///
/// Só o atraso troca a trilha. Quitado com menos de 100% pago (`4e` — "encerra com o que já foi
/// pago") deixaria a parte que faltou pintada de verde, como se tivesse voltado.
/// O trilho da barra é sempre o divisor — `27a` e `27b` o desenham em `#2E3236` inclusive nos
/// cartões atrasados. Pintado de vermelho, ele lia como "parte da dívida já venceu", que é uma
/// informação que a barra não tem: ela mede o que foi pago.
Color _trilhaDoStatus(BuildContext context, StatusVisual _) => context.cores.divisor;

/// Avatar do card (`5a`, `5b`).
///
/// Quitado troca a letra por um ✓ **desenhado** e atrasado usa o container vermelho. O ✓ é
/// decisão daqui, não do servidor: a Figtree não tem o glifo, e recebê-lo pronto num campo de
/// texto dava caixa vazia no aparelho.
class Avatar extends StatelessWidget {
  const Avatar({
    required this.inicial,
    required this.status,
    this.lado = Medidas.ladoAvatar,
    this.tamanhoDaInicial,
    this.pagando = false,
    this.fundo,
    this.foraDaLista = false,
    super.key,
  });

  /// App 3, "Estilo herdado" — fora das listas (cabeçalho do detalhe, menus, `7a`, `11d`), o
  /// disco é cheio no tom do status: atrasado em vermelho; os demais em cinza, com a letra —
  /// sem o ✓ e sem o verde, que são da lista.
  final bool foraDaLista;

  /// `52k` — o disco sobre o cartão realçado: no verde-claro do realce, o disco verde-claro
  /// sumia.
  final Color? fundo;

  final String inicial;
  final StatusVisual status;
  final double lado;

  /// `27a` — a pessoa já pagou alguma coisa e não está atrasada.
  ///
  /// A cor é o que ela significa: vermelho é atraso, verde é dinheiro que voltou. Quem está em
  /// dia mas ainda não pagou nada fica no cinza — antes o verde vinha de "não está atrasado", e
  /// a lista inteira parecia cheia de gente pagando.
  final bool pagando;

  /// A inicial acompanha o lado, exceto onde o desenho manda outro corpo: no avatar de 32 de
  /// `7a` ela é 14, e não os 12,5 que a proporção do card daria.
  final double? tamanhoDaInicial;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final atrasado = status == StatusVisual.atrasada;
    final quitado = status == StatusVisual.quitada && !foraDaLista;
    final verde = !foraDaLista && (quitado || pagando);
    final fundo =
        this.fundo ??
        (atrasado
            ? cores.containerVermelho
            : foraDaLista
            ? cores.superficieApoio
            // `27e` — o disco do ✓ é o `discoVerde` (#1F5A30 no escuro), como o `52d` registrou
            // para o `16e`. O "pagando" mostra a **letra**, e sobre #1F5A30 ela daria 4,1:1
            // (`decisoes.md`): fica no container.
            : quitado
            ? cores.discoVerde
            : (verde ? cores.containerVerde : cores.divisor));
    final tinta = atrasado
        ? cores.erro
        : foraDaLista
        ? cores.letraDoAvatar
        : (verde ? cores.acao : cores.texto);

    return Container(
      width: lado,
      height: lado,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fundo, shape: BoxShape.circle),
      child: quitado
          ? Icon(
              Icones.confirmado.desenho,
              size: lado * (20 / Medidas.ladoAvatar),
              color: context.cores.acao,
            )
          : Text(
              inicial,
              style: Tipos.inicialDoAvatar.copyWith(
                color: tinta,
                fontSize: tamanhoDaInicial ?? lado * (18 / Medidas.ladoAvatar),
              ),
            ),
    );
  }
}

/// Barra de progresso do card e do topo do Início (`5a`, `5b`).
///
/// A barra é **sempre verde** — ela mostra o que já voltou. Quem avisa o atraso é o fundo da
/// trilha, que vira o container vermelho. Quitado usa cores rebaixadas explícitas, nunca
/// opacidade sobre o card: opacidade derrubaria o contraste AA junto.
class BarraDeProgresso extends StatelessWidget {
  const BarraDeProgresso({
    required this.percentual,
    required this.status,
    this.altura = Medidas.alturaBarraDeProgresso,
    this.rotulo,
    super.key,
  });

  final int percentual;
  final StatusVisual status;

  /// O desenho usa três alturas: 8 no card da lista (`5b`), 10 no card de saldo (`1h`) e 7 na
  /// dívida dentro da lista de `7b`.
  final double altura;

  /// Sobrescreve o texto anunciado ao leitor de tela.
  final String? rotulo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      // Nó próprio: sem isto o rótulo se funde ao do vizinho quando a barra está dentro de um
      // item de lista, e o leitor de tela anuncia o bloco inteiro numa frase só.
      container: true,
      label: rotulo ?? 'Pago $percentual por cento',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(altura / 2),
        child: SizedBox(
          height: altura,
          child: Stack(
            children: [
              Container(color: _trilhaDoStatus(context, status)),
              FractionallySizedBox(
                widthFactor: (percentual / 100).clamp(0.0, 1.0),
                child: Container(color: context.cores.acao),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// O card canônico de `5b`, usado no Início (`5a`) e nos quitados (`11c`).
class CardDeDevedor extends StatelessWidget {
  const CardDeDevedor({
    required this.nome,
    required this.inicial,
    required this.linhaDeContexto,
    required this.valorFormatado,
    required this.textoDeStatus,
    required this.pagoFormatado,
    required this.percentual,
    required this.status,
    required this.aoTocar,
    this.pagando = false,
    super.key,
  });

  /// `27a` — já pagou parte e não está atrasada: o cartão vira verde no avatar e no status.
  final bool pagando;

  final String nome;
  final String inicial;

  /// "Conserto do carro · 02/06" ou "Ingresso do show · quitado em 20/08".
  final String linhaDeContexto;

  final String valorFormatado;

  /// "em dia", "12 dias de atraso" ou "quitado".
  final String textoDeStatus;

  /// O valor já pago, sozinho: o card monta "Pago: **R$ 150,00** (25%)".
  final String pagoFormatado;

  final int percentual;
  final StatusVisual status;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final corDoValor = status == StatusVisual.emDia
        ? context.cores.texto
        : corDoStatus(context, status);
    // `27a` — o texto da direita segue a mesma regra do avatar: verde é dinheiro que voltou.
    final corDoTexto = status == StatusVisual.emDia && !pagando
        ? context.cores.textoSecundario
        : corDoStatus(context, status);

    return Semantics(
      container: true,
      button: true,
      label: '$nome, $valorFormatado, $textoDeStatus',
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      excludeSemantics: true,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioCard,
        child: Material(
          color: context.cores.superficie,
          // `27a` — todo cartão tem borda: a do atrasado é o container vermelho, a dos outros é
          // a divisória. Sem borda nenhuma, os cartões escuros se fundiam num bloco só.
          shape: RoundedRectangleBorder(
            borderRadius: Medidas.raioCardBorda,
            side: BorderSide(
              color: status == StatusVisual.atrasada
                  ? context.cores.bordaDoAtrasado
                  : context.cores.divisor,
            ),
          ),
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioCardBorda,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16, vertical: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // `t27`, regra 1 — o nome tem a linha inteira. Ao lado do valor, "Construtora
                  // Horizonte" virava "Douglas do A…" e o valor perdia tamanho junto: os dois
                  // disputavam 372dp. Separados, o nome trunca só quando passa da largura toda,
                  // e o valor pode ser grande.
                  Row(
                    children: [
                      Avatar(
                        inicial: inicial,
                        status: status,
                        lado: 38,
                        tamanhoDaInicial: 15,
                        pagando: pagando,
                      ),
                      const SizedBox(width: Medidas.espaco12),
                      Expanded(
                        child: Text(
                          nome,
                          style: Tipos.nomeDoCard,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // `27a` — 23 no cartão: o valor desceu de linha e, já que desceu, ganhou
                      // três pontos. Os centavos ficam a 60%, na mesma linha (regra 2).
                      // Sem um `FittedBox` por fora: o `ValorGrande` já traz o seu, e aninhados
                      // o de dentro recebia largura infinita e não fazia nada.
                      Expanded(
                        child: ValorGrande(formatado: valorFormatado, tamanho: 23, cor: corDoValor),
                      ),
                      const SizedBox(width: Medidas.espaco12),
                      Text(
                        textoDeStatus,
                        style: Tipos.statusDoCard.copyWith(color: corDoTexto),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  BarraDeProgresso(percentual: percentual, status: status, altura: 6),
                  const SizedBox(height: 4),
                  // `27a` — "pagou X de Y", e não mais a observação: cortada no meio da palavra
                  // ela não informava nada e custava uma linha. Ela vive no detalhe, onde há
                  // largura.
                  Text(
                    linhaDeContexto,
                    style: Tipos.contextoDoCard.copyWith(color: context.cores.textoSecundario),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O pulso do esqueleto (`11a`): as duas cores do desenho, indo e voltando.
///
/// As faixas do desenho não têm todas o mesmo tom — o título é mais escuro que a linha de
/// apoio —, então quem desenha recebe as duas cores já animadas.
class PulsoDoEsqueleto extends StatefulWidget {
  const PulsoDoEsqueleto({required this.construtor, super.key});

  final Widget Function(BuildContext context, Color forte, Color fraca) construtor;

  @override
  State<PulsoDoEsqueleto> createState() => _PulsoDoEsqueletoState();
}

class _PulsoDoEsqueletoState extends State<PulsoDoEsqueleto> with SingleTickerProviderStateMixin {
  late final AnimationController _controle = AnimationController(
    vsync: this,
    duration: Tempos.shimmer,
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controle,
        builder: (context, _) => widget.construtor(
          context,
          Color.lerp(context.cores.divisor, context.cores.superficieApoio, _controle.value)!,
          Color.lerp(context.cores.superficieApoio, context.cores.superficie, _controle.value)!,
        ),
      ),
    );
  }
}

/// Uma barra cinza do esqueleto (`11a`).
class FaixaDoEsqueleto extends StatelessWidget {
  const FaixaDoEsqueleto({
    required this.cor,
    required this.altura,
    this.largura = double.infinity,
    this.raio,
    super.key,
  });

  final Color cor;
  final double altura;
  final double largura;

  /// O desenho arredonda quase tudo em meia altura; o bloco do valor é a exceção.
  final double? raio;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: largura,
      height: altura,
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.circular(raio ?? altura / 2),
      ),
    );
  }
}

/// Esqueleto do card da lista (`11a`). Toda tela com dado da nuvem tem este estado.
class EsqueletoDeCard extends StatelessWidget {
  const EsqueletoDeCard({super.key});

  @override
  Widget build(BuildContext context) {
    return PulsoDoEsqueleto(
      construtor: (context, forte, fraca) => Container(
        padding: const EdgeInsets.all(Medidas.espaco16),
        decoration: BoxDecoration(
          color: context.cores.superficie,
          borderRadius: Medidas.raioCardBorda,
        ),
        child: Row(
          children: [
            Container(
              width: Medidas.ladoAvatar,
              height: Medidas.ladoAvatar,
              decoration: BoxDecoration(color: forte, shape: BoxShape.circle),
            ),
            const SizedBox(width: Medidas.espaco12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.60,
                    child: FaixaDoEsqueleto(cor: forte, altura: 14),
                  ),
                  const SizedBox(height: Medidas.espaco8),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: 0.42,
                    child: FaixaDoEsqueleto(cor: fraca, altura: 10),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Medidas.espaco12),
            FaixaDoEsqueleto(cor: forte, largura: 72, altura: 16),
          ],
        ),
      ),
    );
  }
}
