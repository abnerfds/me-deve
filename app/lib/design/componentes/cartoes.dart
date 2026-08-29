import 'package:flutter/material.dart';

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
Color corDoStatus(StatusVisual status) => switch (status) {
  StatusVisual.atrasada => Cores.erro,
  StatusVisual.quitada => Cores.acao,
  StatusVisual.emDia => Cores.acao,
};

/// Fundo da trilha da barra: é ele que avisa o atraso, não a barra (`5b`).
Color _trilhaDoStatus(StatusVisual status) => switch (status) {
  StatusVisual.atrasada => Cores.containerVermelho,
  StatusVisual.quitada => Cores.containerVerde,
  StatusVisual.emDia => Cores.divisor,
};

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
    super.key,
  });

  final String inicial;
  final StatusVisual status;
  final double lado;

  @override
  Widget build(BuildContext context) {
    final atrasado = status == StatusVisual.atrasada;
    return Container(
      width: lado,
      height: lado,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: atrasado ? Cores.containerVermelho : Cores.containerVerde,
        shape: BoxShape.circle,
      ),
      child: status == StatusVisual.quitada
          ? Icon(
              Icones.confirmado.desenho,
              size: lado * (20 / Medidas.ladoAvatar),
              color: Cores.acao,
            )
          : Text(
              inicial,
              style: Tipos.inicialDoAvatar.copyWith(
                color: atrasado ? Cores.erro : Cores.acao,
                fontSize: lado * (18 / Medidas.ladoAvatar),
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
  const BarraDeProgresso({required this.percentual, required this.status, this.rotulo, super.key});

  final int percentual;
  final StatusVisual status;

  /// Sobrescreve o texto anunciado ao leitor de tela.
  final String? rotulo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: rotulo ?? 'Pago $percentual por cento',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Medidas.alturaBarraDeProgresso / 2),
        child: SizedBox(
          height: Medidas.alturaBarraDeProgresso,
          child: Stack(
            children: [
              Container(color: _trilhaDoStatus(status)),
              FractionallySizedBox(
                widthFactor: (percentual / 100).clamp(0.0, 1.0),
                child: Container(color: Cores.acao),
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
    final corDoValor = status == StatusVisual.emDia ? Cores.texto : corDoStatus(status);

    // `12f` — o valor nunca trunca: acima de R$ 99.999 a fonte cai de 18 para 15.
    final valorLongo = valorFormatado.length > 11;

    return Semantics(
      container: true,
      button: true,
      label: '$nome, $valorFormatado, $textoDeStatus',
      excludeSemantics: true,
      child: Material(
        color: Cores.superficie,
        borderRadius: Medidas.raioCardBorda,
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          valorFormatado,
                          style: (valorLongo ? Tipos.valorCardLongo : Tipos.valorCard).copyWith(
                            color: corDoValor,
                          ),
                        ),
                        Text(
                          textoDeStatus,
                          style: Tipos.statusDoCard.copyWith(color: corDoStatus(status)),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: Medidas.espaco12),
                BarraDeProgresso(percentual: percentual, status: status),
                const SizedBox(height: Medidas.espaco12),
                Text.rich(
                  TextSpan(
                    style: Tipos.minimo.copyWith(color: Cores.textoSecundario),
                    children: [
                      const TextSpan(text: 'Pago: '),
                      TextSpan(
                        text: pagoFormatado,
                        style: Tipos.minimo.copyWith(
                          color: Cores.texto,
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
    );
  }
}

/// Esqueleto do carregamento (`11a`). Toda tela com dado da nuvem tem este estado.
class EsqueletoDeCard extends StatefulWidget {
  const EsqueletoDeCard({super.key});

  @override
  State<EsqueletoDeCard> createState() => _EsqueletoDeCardState();
}

class _EsqueletoDeCardState extends State<EsqueletoDeCard> with SingleTickerProviderStateMixin {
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
        builder: (context, _) {
          final cor = Color.lerp(Cores.divisor, Cores.superficieApoio, _controle.value)!;
          return Container(
            padding: const EdgeInsets.all(Medidas.espaco16),
            decoration: const BoxDecoration(
              color: Cores.superficie,
              borderRadius: Medidas.raioCardBorda,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: Medidas.ladoAvatar,
                      height: Medidas.ladoAvatar,
                      decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: Medidas.espaco12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Faixa(cor: cor, largura: 140, altura: 14),
                          const SizedBox(height: Medidas.espaco8),
                          _Faixa(cor: cor, largura: 190, altura: 12),
                        ],
                      ),
                    ),
                    _Faixa(cor: cor, largura: 72, altura: 18),
                  ],
                ),
                const SizedBox(height: Medidas.espaco16),
                _Faixa(cor: cor, largura: double.infinity, altura: 8),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Faixa extends StatelessWidget {
  const _Faixa({required this.cor, required this.largura, required this.altura});

  final Color cor;
  final double largura;
  final double altura;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: largura,
      height: altura,
      decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(altura / 2)),
    );
  }
}
