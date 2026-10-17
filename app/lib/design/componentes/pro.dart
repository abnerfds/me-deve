import 'package:flutter/material.dart';

import 'botoes.dart';
import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import '../icones.dart';

/// O selo em pílula do Pro: "ME DEVE PRO" (`2a`), "1º MÊS GRÁTIS" (`1l`), "ATIVA" (`12b`).
class SeloDoPro extends StatelessWidget {
  const SeloDoPro({required this.rotulo, required this.fundo, required this.cor, super.key});

  final String rotulo;
  final Color fundo;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fundo, borderRadius: Medidas.raioPillBorda),
      child: Text(rotulo, style: Tipos.selo.copyWith(color: cor, letterSpacing: 0.5)),
    );
  }
}

/// O ícone redondo de um benefício (`2a`): círculo de cor com uma marca dentro.
class MarcaDeBeneficio extends StatelessWidget {
  const MarcaDeBeneficio({required this.fundo, required this.miolo, super.key});

  final Color fundo;
  final Widget miolo;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(color: fundo, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: miolo,
    );
  }
}

/// Card de benefício de `2a`. O do Téo vem em destaque, verde; os outros em cinza.
class CardDeBeneficio extends StatelessWidget {
  const CardDeBeneficio({
    required this.marca,
    required this.titulo,
    required this.descricao,
    this.destaque = false,
    this.confirmado = false,
    super.key,
  });

  final Widget marca;
  final String titulo;
  final String descricao;

  /// O Téo é o benefício que paga a mensalidade — ganha o fundo verde.
  final bool destaque;

  /// `12b` — o ✓ à direita, em quem já é Pro. O card do Téo não leva: ali o benefício é o
  /// próprio orbe, e o desenho o deixa sem marca de conferido.
  final bool confirmado;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$titulo. $descricao${confirmado ? '. Incluído no seu plano' : ''}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16, vertical: 14),
        decoration: BoxDecoration(
          color: destaque ? context.cores.containerVerde : context.cores.fundo,
          borderRadius: const BorderRadius.all(Radius.circular(Medidas.raioCard)),
        ),
        child: Row(
          children: [
            marca,
            const SizedBox(width: Medidas.espaco12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    titulo,
                    style: destaque
                        ? Tipos.tituloDeBeneficio.copyWith(
                            color: context.cores.acaoEscura,
                            fontWeight: FontWeight.w800,
                          )
                        : Tipos.tituloDeBeneficio,
                  ),
                  Text(
                    descricao,
                    style: destaque
                        // `2a` — 85% do verde escuro: a descrição recua um passo do título sem
                        // virar cinza, que quebraria o bloco verde.
                        ? Tipos.descricaoDeBeneficio.copyWith(
                            color: context.cores.acaoEscura.withValues(alpha: 0.85),
                          )
                        : Tipos.descricaoDeBeneficio.copyWith(color: context.cores.textoSecundario),
                  ),
                ],
              ),
            ),
            // O ✓ do desenho vem do set de `12e`, e não do caractere U+2713: a Figtree não
            // desenha esse glifo, e no aparelho ele viraria um quadrado vazio. O 17 é o mesmo
            // do desenho, e o espaço antes dele é o `gap:12` que o card usa entre as colunas —
            // sem ele, uma descrição mais longa encosta na marca.
            if (confirmado) ...[
              const SizedBox(width: Medidas.espaco12),
              Icon(Icones.confirmado.desenho, size: 17, color: context.cores.acao),
            ],
          ],
        ),
      ),
    );
  }
}

/// A marca do topo de `2a` e `12b`: quadrado verde de 34, raio 12, com a cápsula branca de 9×14.
///
/// Aqui a marca é o **selo do produto**, e não o Téo: o Téo aparece logo abaixo, no card de
/// benefício, e usá-lo nos dois lugares tirava do topo a única aparição da marca.
class SeloDoProduto extends StatelessWidget {
  const SeloDoProduto({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: context.cores.acao,
        borderRadius: BorderRadius.circular(Medidas.raioApoio),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 9,
        height: 14,
        decoration: BoxDecoration(
          color: context.cores.sobreAcao,
          borderRadius: const BorderRadius.all(Radius.circular(5)),
        ),
      ),
    );
  }
}

/// A pastilha colorida dos benefícios que não são o Téo — losango quando girada (`2a`, `12b`).
class PastilhaDeBeneficio extends StatelessWidget {
  const PastilhaDeBeneficio({
    required this.cor,
    required this.lado,
    this.girada = false,
    super.key,
  });

  final Color cor;
  final double lado;
  final bool girada;

  @override
  Widget build(BuildContext context) {
    final forma = Container(
      width: lado,
      height: lado,
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.all(Radius.circular(girada ? 4 : 5)),
      ),
    );
    return girada ? Transform.rotate(angle: 0.7853981633974483, child: forma) : forma;
  }
}

/// A faixa de preço de `2a`: a oferta à esquerda, o valor à direita.
class FaixaDePreco extends StatelessWidget {
  const FaixaDePreco({
    required this.oferta,
    required this.condicao,
    required this.valor,
    required this.periodo,
    super.key,
  });

  final String oferta;
  final String condicao;
  final String valor;
  final String periodo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: [if (oferta.isNotEmpty) oferta, condicao, '$valor$periodo'].join(', '),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: context.cores.fundo,
          borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCard)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Aqui é texto, não o selo em pílula de `1l`: 12/700.
                  if (oferta.isNotEmpty)
                    Text(oferta, style: Tipos.minimoForte.copyWith(color: context.cores.acao)),
                  Text(
                    condicao,
                    style: Tipos.status.copyWith(color: context.cores.textoSecundario),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Medidas.espaco8),
            // O preço encolhe por último, mas encolhe: rígido, ele estourava a faixa 18dp à
            // direita num aparelho de 360dp com a fonte grande do sistema.
            Flexible(
              child: Text.rich(
                TextSpan(
                  text: valor,
                  style: Tipos.precoDoPro,
                  children: [
                    TextSpan(
                      text: periodo,
                      style: Tipos.periodoDoPreco.copyWith(color: context.cores.textoSecundario),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A faixa âmbar de carência (`12b`, RN-143): a cobrança falhou, mas o Pro segue por até 7 dias.
class FaixaDeCarencia extends StatelessWidget {
  const FaixaDeCarencia({required this.aoAtualizarPagamento, super.key});

  final VoidCallback aoAtualizarPagamento;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Não conseguimos cobrar — atualize o pagamento no Play',
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoAtualizarPagamento,
      child: Material(
        color: context.cores.containerAviso,
        borderRadius: const BorderRadius.all(Radius.circular(Medidas.raioCard)),
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.espaco8,
          child: InkWell(
            onTap: aoAtualizarPagamento,
            borderRadius: const BorderRadius.all(Radius.circular(Medidas.raioCard)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16, vertical: 14),
              child: Row(
                children: [
                  Icon(Icones.cobrancaFalhou.desenho, size: 20, color: context.cores.avisoEscura),
                  const SizedBox(width: Medidas.espaco12),
                  Expanded(
                    child: Text(
                      'Não conseguimos cobrar — atualize o pagamento no Play',
                      style: Tipos.avisoAmbar,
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
