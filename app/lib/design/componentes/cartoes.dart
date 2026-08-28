import 'package:flutter/material.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';

/// Status vindo da API. É o backend que decide (RN-054); o app só desenha.
enum StatusVisual { emDia, atrasada, quitada }

StatusVisual statusDoTexto(String bruto) => switch (bruto) {
      'atrasada' => StatusVisual.atrasada,
      'quitada' => StatusVisual.quitada,
      _ => StatusVisual.emDia,
    };

/// Avatar do card. Quitado troca a inicial por ✓ (`5b`).
class Avatar extends StatelessWidget {
  const Avatar({required this.inicial, required this.quitado, this.lado = 44, super.key});

  final String inicial;
  final bool quitado;
  final double lado;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: lado,
      height: lado,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: quitado ? Cores.containerVerde : Cores.superficieApoio,
        shape: BoxShape.circle,
      ),
      child: Text(
        inicial,
        style: Tipos.corpoForte.copyWith(
          color: quitado ? Cores.acaoEscura : Cores.textoSecundario,
          fontSize: lado * 0.4,
        ),
      ),
    );
  }
}

/// Barra de progresso do card (`5b`).
///
/// A barra é **sempre verde** — ela mostra o que já voltou. Quem avisa o atraso é o fundo da
/// trilha, que vira o container vermelho. Quitado usa cores rebaixadas explícitas, nunca
/// opacidade sobre o card: opacidade derrubaria o contraste AA junto.
class BarraDeProgresso extends StatelessWidget {
  const BarraDeProgresso({required this.percentual, required this.status, super.key});

  final int percentual;
  final StatusVisual status;

  @override
  Widget build(BuildContext context) {
    final trilha = switch (status) {
      StatusVisual.atrasada => Cores.containerVermelho,
      StatusVisual.quitada => Cores.containerVerde,
      StatusVisual.emDia => Cores.divisor,
    };
    return Semantics(
      label: 'Pago $percentual por cento',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Medidas.alturaBarraDeProgresso),
        child: SizedBox(
          height: Medidas.alturaBarraDeProgresso,
          child: Stack(
            children: [
              Container(color: trilha),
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

/// O card canônico de `5b`, usado no Início (`5a`), nos quitados (`11c`) e no Resumo.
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

  /// "Pago: R$ 150,00 (25%)".
  final String pagoFormatado;

  final int percentual;
  final StatusVisual status;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    // O valor à direita colore por status: preto em dia, vermelho atrasado, verde quitado.
    final corDoValor = switch (status) {
      StatusVisual.atrasada => Cores.erro,
      StatusVisual.quitada => Cores.acao,
      StatusVisual.emDia => Cores.texto,
    };
    final corDoStatus = switch (status) {
      StatusVisual.atrasada => Cores.erro,
      StatusVisual.quitada => Cores.acao,
      StatusVisual.emDia => Cores.textoSecundario,
    };

    // `12f` — o valor nunca trunca: acima de R$ 99.999 a fonte cai de 18 para 15.
    final valorLongo = valorFormatado.length > 11;

    return Semantics(
      button: true,
      label: '$nome, $valorFormatado, $textoDeStatus',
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Avatar(inicial: inicial, quitado: status == StatusVisual.quitada),
                    const SizedBox(width: Medidas.espaco12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // `12f` — nome e descrição truncam em uma linha, com reticências.
                          Text(
                            nome,
                            style: Tipos.corpoForte,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            linhaDeContexto,
                            style: Tipos.apoio,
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
                          style: (valorLongo ? Tipos.valorCardLongo : Tipos.valorCard)
                              .copyWith(color: corDoValor),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          textoDeStatus,
                          style: Tipos.status.copyWith(color: corDoStatus),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: Medidas.espaco12),
                BarraDeProgresso(percentual: percentual, status: status),
                const SizedBox(height: Medidas.espaco8),
                Text(pagoFormatado, style: Tipos.status),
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

class _EsqueletoDeCardState extends State<EsqueletoDeCard>
    with SingleTickerProviderStateMixin {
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
                      width: 44,
                      height: 44,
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
                _Faixa(cor: cor, largura: double.infinity, altura: 6),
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
