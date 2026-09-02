import 'package:flutter/material.dart';

import 'botoes.dart';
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
Color _trilhaDoStatus(BuildContext context, StatusVisual status) =>
    status == StatusVisual.atrasada ? context.cores.containerVermelho : context.cores.divisor;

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
    super.key,
  });

  final String inicial;
  final StatusVisual status;
  final double lado;

  /// A inicial acompanha o lado, exceto onde o desenho manda outro corpo: no avatar de 32 de
  /// `7a` ela é 14, e não os 12,5 que a proporção do card daria.
  final double? tamanhoDaInicial;

  @override
  Widget build(BuildContext context) {
    final atrasado = status == StatusVisual.atrasada;
    return Container(
      width: lado,
      height: lado,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: atrasado ? context.cores.containerVermelho : context.cores.containerVerde,
        shape: BoxShape.circle,
      ),
      child: status == StatusVisual.quitada
          ? Icon(
              Icones.confirmado.desenho,
              size: lado * (20 / Medidas.ladoAvatar),
              color: context.cores.acao,
            )
          : Text(
              inicial,
              style: Tipos.inicialDoAvatar.copyWith(
                color: atrasado ? context.cores.erro : context.cores.acao,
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
    super.key,
  });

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

    // `12f` — o valor nunca trunca: acima de R$ 99.999 a fonte cai de 18 para 15. O corte é por
    // comprimento, e "R$ 99.999,00" tem 12 caracteres: o limite ainda cabe inteiro.
    final valorLongo = valorFormatado.length > 12;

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
          // `5b` — o atraso ganha borda; os outros dois estados não têm nenhuma.
          shape: RoundedRectangleBorder(
            borderRadius: Medidas.raioCardBorda,
            side: status == StatusVisual.atrasada
                ? BorderSide(color: context.cores.bordaDoAtrasado, width: 1.5)
                : BorderSide.none,
          ),
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioCardBorda,
            child: Padding(
              padding: const EdgeInsets.all(Medidas.espaco16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Avatar(inicial: inicial, status: status),
                      const SizedBox(width: Medidas.espaco12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // `12f` — nome e descrição truncam em uma linha, com reticências.
                            Text(
                              nome,
                              style: Tipos.nomeDoCard,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              linhaDeContexto,
                              style: Tipos.contextoDoCard,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: Medidas.espaco12),
                      // `Flexible` e truncamento também aqui: o lado esquerdo já tinha, este
                      // era rígido, e num aparelho de 393dp com a fonte grande do sistema a
                      // linha estourava 18dp à direita (51 num de 360). O valor é o que a
                      // pessoa vem ver — ele encolhe por último, mas encolhe.
                      Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            // O valor **encolhe**, não trunca: `5b` manda cair de 18 para 15
                            // quando é longo, e um saldo com reticências não é um saldo. O
                            // `FittedBox` continua a mesma ideia quando nem 15 cabe — na fonte
                            // grande do sistema, num aparelho estreito.
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                valorFormatado,
                                style: (valorLongo ? Tipos.valorCardLongo : Tipos.valorCard)
                                    .copyWith(color: corDoValor),
                                maxLines: 1,
                              ),
                            ),
                            Text(
                              textoDeStatus,
                              style: Tipos.statusDoCard.copyWith(
                                color: corDoStatus(context, status),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Medidas.espaco12),
                  BarraDeProgresso(percentual: percentual, status: status),
                  const SizedBox(height: Medidas.espaco12),
                  Text.rich(
                    TextSpan(
                      style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
                      children: [
                        const TextSpan(text: 'Pago: '),
                        TextSpan(
                          text: pagoFormatado,
                          style: Tipos.minimo.copyWith(
                            color: context.cores.texto,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(text: ' ($percentual%)'),
                      ],
                    ),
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
