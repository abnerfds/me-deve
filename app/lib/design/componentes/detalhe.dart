import 'package:flutter/material.dart';

import 'botoes.dart';
import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'cartoes.dart';
import '../icones.dart';

/// Cabeçalho do detalhe (`1h`, `7b`): seta, avatar, nome, resumo do estado e o menu "⋯".
class CabecalhoDoDevedor extends StatelessWidget {
  const CabecalhoDoDevedor({
    required this.nome,
    required this.inicial,
    required this.resumo,
    required this.status,
    required this.aoVoltar,
    required this.aoAbrirMenu,
    this.resumoNeutro = false,
    super.key,
  });

  final String nome;
  final String inicial;

  /// "Atrasado · era pra 15/08" ou "2 dívidas · 1 atrasada".
  final String resumo;

  /// A contagem de `7b` é cinza; a linha de status de `1h` é colorida.
  final bool resumoNeutro;

  final StatusVisual status;
  final VoidCallback aoVoltar;
  final VoidCallback aoAbrirMenu;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Redondo(rotulo: Icones.voltar.nome, icone: Icones.voltar.desenho, aoTocar: aoVoltar),
        const SizedBox(width: Medidas.espaco12),
        Avatar(inicial: inicial, status: status, lado: 44),
        const SizedBox(width: Medidas.espaco12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(nome, style: Tipos.nomeDoDevedor, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(
                resumo,
                // `7b` — a contagem de dívidas é informação neutra, 12/600 cinza; só a linha de
                // status de `1h` ("Atrasado · era pra 15/08") se pinta pelo estado.
                style: resumoNeutro
                    ? Tipos.rotuloDoSaldo
                    : Tipos.resumoDoDevedor.copyWith(color: corDoStatus(context, status)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: Medidas.espaco12),
        _Redondo(
          rotulo: Icones.maisOpcoes.nome,
          icone: Icones.maisOpcoes.desenho,
          aoTocar: aoAbrirMenu,
        ),
      ],
    );
  }
}

class _Redondo extends StatelessWidget {
  const _Redondo({required this.rotulo, required this.icone, required this.aoTocar});

  final String rotulo;
  final IconData icone;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: rotulo,
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco8,
        child: InkResponse(
          onTap: aoTocar,
          radius: Medidas.alvoMinimo / 2,
          child: Container(
            width: Medidas.alvoMinimo,
            height: Medidas.alvoMinimo,
            decoration: BoxDecoration(color: context.cores.superficie, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(icone, size: 20, color: context.cores.texto),
          ),
        ),
      ),
    );
  }
}

/// O cartão de saldo do detalhe (`1h` com uma dívida, `7b` com duas ou mais).
///
/// Com uma dívida vem a pílula de atraso e a régua de datas; com duas ou mais, só o total —
/// as datas vivem dentro de cada dívida.
class CartaoDeSaldo extends StatelessWidget {
  const CartaoDeSaldo({
    required this.rotulo,
    required this.valorFormatado,
    required this.percentual,
    required this.status,
    required this.legendaEsquerda,
    required this.legendaDireita,
    this.pilulaDeAtraso,
    this.datas,
    this.respiroDaBarra = 14,
    super.key,
  });

  /// `1h` abre 14 entre o valor e a barra; `7b`, que tem uma dívida a mais para caber, abre 12.
  final double respiroDaBarra;

  /// "Falta receber" ou "Falta receber no total".
  final String rotulo;

  final String valorFormatado;
  final int percentual;
  final StatusVisual status;

  /// "pagou R$ 150 (25%)".
  final String legendaEsquerda;

  /// "de R$ 600" ou "de R$ 630 emprestados".
  final String legendaDireita;

  /// "12 dias de atraso" — só quando há atraso.
  final String? pilulaDeAtraso;

  /// A régua EMPRESTADO · COMBINADO · ÚLTIMO PGTO. de `1h`.
  final List<DataDoDetalhe>? datas;

  @override
  Widget build(BuildContext context) {
    final partes = valorFormatado.split(',');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rotulo, style: Tipos.rotuloDoSaldo),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: partes.first,
                            style: Tipos.heroiMenor.copyWith(
                              color: status == StatusVisual.emDia
                                  ? context.cores.texto
                                  : corDoStatus(context, status),
                            ),
                          ),
                          TextSpan(
                            text: partes.length > 1 ? ',${partes[1]}' : '',
                            style: Tipos.centavosDoSaldo.copyWith(
                              color: status == StatusVisual.emDia
                                  ? context.cores.texto
                                  : corDoStatus(context, status),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (pilulaDeAtraso != null) ...[
                const SizedBox(width: Medidas.espaco8),
                // A pílula de atraso encolhe antes de estourar a linha: com a fonte grande do
                // sistema num aparelho de 360dp, ela empurrava 17dp para fora do card.
                Flexible(child: _Pilula(texto: pilulaDeAtraso!)),
              ],
            ],
          ),
          SizedBox(height: respiroDaBarra),
          BarraDeProgresso(
            percentual: percentual,
            status: status,
            altura: 10,
            rotulo: legendaEsquerda,
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  legendaEsquerda,
                  style: Tipos.legendaDaBarra.copyWith(
                    color: context.cores.acao,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: Medidas.espaco8),
              Flexible(
                child: Text(
                  legendaDireita,
                  style: Tipos.legendaDaBarra.copyWith(
                    color: context.cores.textoSecundario,
                    fontWeight: FontWeight.w400,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
          if (datas != null && datas!.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.only(top: Medidas.espaco12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: context.cores.superficieApoio)),
              ),
              child: Row(
                children: [
                  for (final data in datas!)
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(data.rotulo, style: Tipos.rotuloDaRegua),
                          Text(
                            data.valor,
                            style: Tipos.valorDaRegua.copyWith(
                              color: data.emAtraso ? context.cores.erro : context.cores.texto,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Uma coluna da régua de datas de `1h`.
class DataDoDetalhe {
  const DataDoDetalhe({required this.rotulo, required this.valor, this.emAtraso = false});

  /// "EMPRESTADO", "COMBINADO", "ÚLTIMO PGTO."
  final String rotulo;
  final String valor;
  final bool emAtraso;
}

class _Pilula extends StatelessWidget {
  const _Pilula({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco12, vertical: 5),
      decoration: BoxDecoration(
        color: context.cores.containerVermelho,
        borderRadius: Medidas.raioPillBorda,
      ),
      child: Text(texto, style: Tipos.statusDoCard.copyWith(color: context.cores.erro)),
    );
  }
}

/// Uma linha do histórico de pagamentos (`1h`).
class LinhaDePagamento extends StatelessWidget {
  const LinhaDePagamento({required this.valorFormatado, required this.detalhe, super.key});

  /// "+ R$ 100,00".
  final String valorFormatado;

  /// "10/07 · ficou faltando R$ 450".
  final String detalhe;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Pagamento de $valorFormatado, $detalhe',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: context.cores.superficie,
          borderRadius: Medidas.raioCampoBorda,
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: context.cores.containerVerde,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(Icones.abatido.desenho, size: 18, color: context.cores.acao),
            ),
            const SizedBox(width: Medidas.espaco12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('+ $valorFormatado', style: Tipos.valorDoPagamento),
                  Text(detalhe, style: Tipos.minimo.copyWith(color: context.cores.textoSecundario)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Um item da lista "Dívidas (2)" de `7b`.
/// Um pagamento dentro da dívida aberta (`7b`).
typedef PagamentoDaDivida = ({String valor, String detalhe});

class LinhaDeDivida extends StatelessWidget {
  const LinhaDeDivida({
    required this.titulo,
    required this.valorFormatado,
    required this.datas,
    required this.textoDeStatus,
    required this.percentual,
    required this.status,
    required this.aoTocar,
    this.aberta = false,
    this.pagamentos = const [],
    super.key,
  });

  /// `7b` — "Toque numa dívida para ver os pagamentos dela": abertos, eles aparecem aqui.
  final bool aberta;
  final List<PagamentoDaDivida> pagamentos;

  /// A observação, ou "Sem observação" quando a dívida não tem uma.
  final String titulo;

  final String valorFormatado;

  /// "02/06 · era pra 15/08" ou "hoje, 27/08".
  final String datas;

  final String textoDeStatus;
  final int percentual;
  final StatusVisual status;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: '$titulo, $valorFormatado, $textoDeStatus',
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      child: Material(
        color: context.cores.superficie,
        borderRadius: Medidas.raioCampoBorda,
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.raioCampo,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioCampoBorda,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          titulo,
                          style: Tipos.tituloDaDivida,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: Medidas.espaco8),
                      Text(
                        valorFormatado,
                        style: Tipos.valorDaDivida.copyWith(
                          color: status == StatusVisual.emDia
                              ? context.cores.texto
                              : corDoStatus(context, status),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          datas,
                          style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: Medidas.espaco8),
                      Text(
                        textoDeStatus,
                        style: Tipos.statusDoCard.copyWith(color: corDoStatus(context, status)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  BarraDeProgresso(
                    percentual: percentual,
                    status: status,
                    altura: 7,
                    rotulo: '$titulo: pago $percentual por cento',
                  ),
                  if (aberta) ..._pagamentosDaDivida(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Os pagamentos da dívida aberta, logo abaixo da barra.
  List<Widget> _pagamentosDaDivida() {
    if (pagamentos.isEmpty) {
      return [
        const SizedBox(height: Medidas.espaco12),
        Text('Nenhum pagamento nesta dívida.', style: Tipos.minimo),
      ];
    }
    return [
      const SizedBox(height: Medidas.espaco12),
      for (final pagamento in pagamentos) ...[
        LinhaDePagamento(valorFormatado: pagamento.valor, detalhe: pagamento.detalhe),
        const SizedBox(height: Medidas.espaco8),
      ],
    ];
  }
}

/// A caixa de observação no pé do histórico (`1h`).
class CaixaDeObservacao extends StatelessWidget {
  const CaixaDeObservacao({required this.texto, super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: context.cores.superficieApoio,
        borderRadius: Medidas.raioApoioBorda,
      ),
      child: Text(
        'Obs.: $texto',
        style: Tipos.status.copyWith(color: context.cores.textoSecundario),
      ),
    );
  }
}
