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
    super.key,
  });

  final Widget marca;
  final String titulo;
  final String descricao;

  /// O Téo é o benefício que paga a mensalidade — ganha o fundo verde.
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$titulo. $descricao',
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
                        : Tipos.descricaoDeBeneficio,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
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
      label: '$oferta, $condicao, $valor$periodo',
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
                  Text(oferta, style: Tipos.minimoForte.copyWith(color: context.cores.acao)),
                  Text(condicao, style: Tipos.status),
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
                  children: [TextSpan(text: periodo, style: Tipos.periodoDoPreco)],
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

/// Linha "✓ benefício" da assinatura ativa (`12b`).
class LinhaDeBeneficioAtivo extends StatelessWidget {
  const LinhaDeBeneficioAtivo({required this.rotulo, this.ultima = false, super.key});

  final String rotulo;
  final bool ultima;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$rotulo, incluído',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: ultima
            ? null
            : BoxDecoration(
                border: Border(bottom: BorderSide(color: context.cores.superficieApoio)),
              ),
        child: Row(
          children: [
            // `✓` desenhado, não escrito: a Figtree não tem o glifo (ver `marcas.dart`).
            Icon(Icones.confirmado.desenho, size: 17, color: context.cores.acao),
            const SizedBox(width: Medidas.espaco12),
            Expanded(child: Text(rotulo, style: Tipos.beneficioAtivo)),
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
