import 'package:flutter/material.dart';

import '../../dados/dinheiro.dart';
import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'botoes.dart';
import 'cartoes.dart';
import 'detalhe.dart' show FaixaDoDesfazer;
import 'valor.dart';

/// `27e` — o topo de Quitados: um número que resume tudo o que a lista abaixo mostra.
class TopoDosQuitados extends StatelessWidget {
  const TopoDosQuitados({
    required this.totalFormatado,
    required this.centavos,
    required this.frase,
    super.key,
  });

  final String totalFormatado;
  final int centavos;

  /// "12 dívidas acertadas desde abril. Ninguém aqui aparece na lista principal."
  final String frase;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.circular(Medidas.raioCardGrande),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Já voltou pra mim, ao todo',
            style: Tipos.rotuloDoHeroi.copyWith(color: context.cores.textoSecundario),
          ),
          // RN-183 — com o centavo, e verde: é dinheiro que voltou, e é o número que a pessoa
          // confere contra o próprio bolso.
          ValorGrande(
            formatado: totalFormatado,
            tamanho: escadaDoValor(centavos, base: 30),
            cor: context.cores.acao,
            entressinal: -0.8,
          ),
          const SizedBox(height: 6),
          Text(frase, style: Tipos.rotuloDoPar.copyWith(color: context.cores.textoSecundario)),
        ],
      ),
    );
  }
}

/// O lado do ✓ que abre a linha do cartão de `27e`.
const _ladoDoAvatar = 36.0;

/// O que fica reservado para o nome mesmo no pior caso: abaixo disso ele deixa de ser um nome e
/// vira duas letras com reticências, e aí é melhor o valor ceder junto.
const _minimoDoNome = 56.0;

/// `27e` — o quinto estado do cartão: quem já acertou.
///
/// Três coisas o separam dos outros quatro (RN-184): o avatar traz o ✓ no lugar da inicial, o
/// valor é verde, e **não há barra** — cem por cento em toda linha da lista não informa nada. O
/// espaço que ela ocupava vai para a observação, que ganha a linha inteira embaixo do nome.
class CardDeQuitado extends StatelessWidget {
  const CardDeQuitado({
    required this.nome,
    required this.valorFormatado,
    required this.linhaDeContexto,
    required this.aoTocar,
    this.aoDesfazerQuitacao,
    super.key,
  });

  final String nome;

  /// O que a pessoa pagou ao todo — verde, porque é dinheiro que voltou.
  final String valorFormatado;

  /// "Ingresso do show · 2 pagamentos · quitado em 03/09".
  final String linhaDeContexto;

  final VoidCallback aoTocar;

  /// `52k` — a quitação que pôs a pessoa aqui ainda pode ser desfeita: pelos mesmos 5 minutos,
  /// o cartão ganha o realce do `52f` e a faixa "Quitado agora · Desfazer quitação".
  final VoidCallback? aoDesfazerQuitacao;

  static const _respiro = 16.0;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final aoDesfazer = aoDesfazerQuitacao;
    final realce = aoDesfazer != null;
    // O nó é o cartão inteiro, mas sem `excludeSemantics`: sobre ele, o "Desfazer quitação"
    // sumiria para o TalkBack. O que sai é o conteúdo, que o rótulo já lê.
    return Semantics(
      container: true,
      button: true,
      label: ['$nome, $valorFormatado, $linhaDeContexto', if (realce) 'quitado agora'].join(', '),
      // O toque vive no nó: o `InkWell` não publica o dele.
      onTap: aoTocar,
      child: Material(
        color: realce ? cores.containerVerde : cores.superficie,
        // O contorno do realce é desenhado por dentro (`box-shadow: inset`): o cartão não muda
        // de tamanho quando ele some.
        shape: RoundedRectangleBorder(
          borderRadius: Medidas.raioCardBorda,
          side: realce
              ? BorderSide(color: cores.acao, width: Medidas.bordaCampoRepouso)
              : BorderSide.none,
        ),
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.raioCard,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioCardBorda,
            excludeFromSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(_respiro, 13, _respiro, realce ? 0 : 13),
                  child: ExcludeSemantics(child: _conteudo(context, realce: realce)),
                ),
                if (aoDesfazer != null)
                  // `52k` — a faixa inteira é zona sem ação: só o botão desfaz. Um toque que erra
                  // o botão por 1px não abre a pessoa. Um `InkWell` sem tinta, e não um
                  // `GestureDetector`, para o cartão também não acender.
                  InkWell(
                    onTap: () {},
                    // Sem som de clique nem aviso de "clicado": o toque não fez nada.
                    enableFeedback: false,
                    excludeFromSemantics: true,
                    canRequestFocus: false,
                    splashFactory: NoSplash.splashFactory,
                    highlightColor: Colors.transparent,
                    hoverColor: Colors.transparent,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FaixaDoDesfazer(
                          rotulo: 'Quitado agora',
                          rotuloDoBotao: 'Desfazer quitação',
                          rotuloSemantico: 'Desfazer quitação de $nome',
                          aoTocar: aoDesfazer,
                          respiroLateral: _respiro,
                        ),
                        // `padding-bottom:13px`, com os 2 que o alvo da faixa já ocupa.
                        const SizedBox(height: 13 - FaixaDoDesfazer.sobraDoAlvo),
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

  Widget _conteudo(BuildContext context, {required bool realce}) {
    final cores = context.cores;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // `LayoutBuilder` porque o valor precisa de um **teto** finito: num `Row`, filho
        // não-flexível recebe largura infinita e o `scaleDown` dele não encolhe nada; com
        // `Flexible`, ele passa a dividir o espaço livre meio a meio com o nome e para de encostar
        // na borda. O teto resolve os dois.
        LayoutBuilder(
          builder: (context, restricoes) => Row(
            children: [
              // O mesmo `Avatar` do resto do app: ele já troca a inicial pelo ✓ quando o status
              // é quitada, e o glifo é ícone porque a Figtree não o tem.
              Avatar(
                inicial: '',
                status: StatusVisual.quitada,
                lado: _ladoDoAvatar,
                fundo: realce ? cores.discoSobreRealce : null,
              ),
              const SizedBox(width: Medidas.espaco12),
              Expanded(
                child: Text(
                  nome,
                  style: Tipos.nomeDoQuitado,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: Medidas.espaco12),
              // Quem cede é o nome, que trunca: `27e` dá ao valor `flex-shrink:0` e ao nome
              // `min-width:0`, e o valor só encolhe quando já não há linha nem para ele
              // (RN-180). Com um teto proporcional, num aparelho de 320dp o dinheiro encolhia
              // antes de o nome truncar.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      restricoes.maxWidth - _ladoDoAvatar - 2 * Medidas.espaco12 - _minimoDoNome,
                ),
                child: ValorGrande(
                  formatado: valorFormatado,
                  tamanho: 18,
                  cor: cores.acao,
                  // `27e` escreve o aperto no herói do topo e **não** aqui: em 18 o número já
                  // lê como bloco, e o recuo só o aproxima do nome ao lado.
                  entressinal: 0,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        // A linha inteira, embaixo: é o único jeito de a observação caber, porque o valor
        // sempre compete pela direita (RN-184).
        Text(linhaDeContexto, style: Tipos.apoioDoCartao.copyWith(color: cores.textoSecundario)),
      ],
    );
  }
}

/// `27e` — o rótulo de mês que abre cada grupo da lista: "SETEMBRO".
class MesDaLista extends StatelessWidget {
  const MesDaLista({required this.texto, super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Text(texto, style: Tipos.rotuloDoGrupo.copyWith(color: context.cores.textoSecundario));
  }
}
