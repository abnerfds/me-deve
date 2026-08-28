import 'package:flutter/material.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'cartoes.dart';
import '../icones.dart';

/// Cabeçalho branco do Início (`5a`, `1f`): saudação, total a receber e o progresso do mês.
///
/// Os centavos vêm menores que os reais — 20/700 contra 38/800 —, o que deixa o número grande
/// legível de relance sem perder a precisão.
class TopoDoInicio extends StatelessWidget {
  const TopoDoInicio({
    required this.nome,
    required this.totalFormatado,
    this.recebidoFormatado,
    this.emAbertoFormatado,
    this.percentualRecebido,
    super.key,
  });

  final String nome;

  /// "R$ 1.240,00" — o card separa os centavos sozinho.
  final String totalFormatado;

  /// Ausentes no estado vazio (`1f`), onde não há barra nenhuma.
  final String? recebidoFormatado;
  final String? emAbertoFormatado;
  final int? percentualRecebido;

  @override
  Widget build(BuildContext context) {
    final vazio = percentualRecebido == null;
    final partes = totalFormatado.split(',');
    final reais = partes.first;
    final centavos = partes.length > 1 ? ',${partes[1]}' : '';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, vazio ? 20 : 18, 20, vazio ? 20 : 16),
      decoration: const BoxDecoration(
        color: Cores.superficie,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(Medidas.raioCabecalho),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Oi, $nome', style: Tipos.saudacao),
          SizedBox(height: vazio ? 14 : 10),
          Text('Ainda tenho a receber', style: Tipos.rotuloDoTotal),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: reais,
                  // Sem nada a receber, o número perde o peso visual em vez de sumir.
                  style: Tipos.heroi.copyWith(color: vazio ? Cores.dica : Cores.texto),
                ),
                TextSpan(
                  text: centavos,
                  style: Tipos.centavosDoHeroi.copyWith(
                    color: vazio ? Cores.dica : Cores.textoSecundario,
                  ),
                ),
              ],
            ),
          ),
          if (!vazio) ...[
            const SizedBox(height: Medidas.espaco12),
            BarraDeProgresso(
              percentual: percentualRecebido!,
              status: StatusVisual.emDia,
              rotulo: '$percentualRecebido por cento do total já recebido',
            ),
            const SizedBox(height: 6),
            // As duas legendas encolhem em vez de estourar: num total muito grande, ou numa
            // tela estreita, o texto trunca — nunca corta a linha ao meio.
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    '$recebidoFormatado recebido',
                    style: Tipos.legendaDaBarra.copyWith(color: Cores.acao),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: Medidas.espaco8),
                Flexible(
                  child: Text(
                    '$emAbertoFormatado em aberto',
                    style: Tipos.legendaDaBarra.copyWith(color: Cores.textoSecundario),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Cabeçalho da lista: "Quem me deve" e o link "Quitados (N) →" (`5a`).
class TituloDaLista extends StatelessWidget {
  const TituloDaLista({required this.quantidadeQuitados, required this.aoAbrirQuitados, super.key});

  final int quantidadeQuitados;
  final VoidCallback aoAbrirQuitados;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: Text('Quem me deve', style: Tipos.tituloDaLista, maxLines: 1)),
        if (quantidadeQuitados > 0)
          Semantics(
            // `container: true` cria um nó próprio; sem ele a anotação se funde ao nó de cima
            // e o rótulo some da árvore de acessibilidade.
            container: true,
            button: true,
            label: 'Quitados, $quantidadeQuitados',
            excludeSemantics: true,
            child: InkWell(
              onTap: aoAbrirQuitados,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Text('Quitados ($quantidadeQuitados) →', style: Tipos.linkDaLista),
              ),
            ),
          ),
      ],
    );
  }
}

/// O FAB de `5a`: 60×60, raio 20, com sombra verde. Não é circular — o quadrado arredondado é
/// o que o distingue do botão de microfone logo abaixo.
class BotaoNovaDivida extends StatelessWidget {
  const BotaoNovaDivida({required this.aoTocar, super.key});

  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: Icones.novaDivida.nome,
      child: Material(
        color: Cores.acao,
        borderRadius: BorderRadius.circular(Medidas.raioFab),
        elevation: 0,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: BorderRadius.circular(Medidas.raioFab),
          child: Container(
            width: Medidas.ladoFab,
            height: Medidas.ladoFab,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Medidas.raioFab),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x66197A34),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Icon(Icones.novaDivida.desenho, size: 30, color: Cores.branco),
          ),
        ),
      ),
    );
  }
}

/// A barra do Téo na base do Início (`5a`, `1f`).
///
/// Dá para falar **ou** digitar. Sem permissão de microfone o botão vira teclado e o texto muda
/// (`12c`) — o Téo continua 100% funcional por texto.
class BarraDoTeo extends StatelessWidget {
  const BarraDoTeo({
    required this.dica,
    required this.aoTocar,
    required this.aoFalar,
    this.microfoneDisponivel = true,
    this.rotuloDaAcao,
    super.key,
  });

  /// 'Pergunte pro Téo: "Carlos pagou 100"' no Início com dados; outra frase no vazio.
  final String dica;

  final VoidCallback aoTocar;
  final VoidCallback aoFalar;

  /// `12c` — sem permissão, o botão de microfone vira teclado.
  final bool microfoneDisponivel;

  final String? rotuloDaAcao;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Cores.fundo,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Material(
        color: Cores.superficie,
        borderRadius: Medidas.raioPillBorda,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: Medidas.raioPillBorda,
          child: Container(
            height: Medidas.alturaBarraDoTeo,
            padding: const EdgeInsets.only(left: 14, right: 8),
            decoration: BoxDecoration(
              borderRadius: Medidas.raioPillBorda,
              border: Border.all(color: Cores.borda, width: Medidas.bordaCampoRepouso),
              boxShadow: const [
                BoxShadow(color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 4)),
              ],
            ),
            child: Row(
              children: [
                const _LosangoDoTeo(),
                const SizedBox(width: Medidas.espaco12),
                Expanded(
                  child: Text(
                    dica,
                    style: Tipos.dicaDoTeo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: Medidas.espaco12),
                Semantics(
                  button: true,
                  label: rotuloDaAcao ??
                      (microfoneDisponivel ? Icones.microfone.nome : Icones.teclado.nome),
                  child: InkResponse(
                    onTap: aoFalar,
                    radius: Medidas.ladoMic / 2,
                    child: Container(
                      width: Medidas.ladoMic,
                      height: Medidas.ladoMic,
                      decoration: const BoxDecoration(
                        color: Cores.acao,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        microfoneDisponivel ? Icones.microfone.desenho : Icones.teclado.desenho,
                        size: 22,
                        color: Cores.branco,
                      ),
                    ),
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

/// O losango verde é a marca do Téo (`12e`).
class _LosangoDoTeo extends StatelessWidget {
  const _LosangoDoTeo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: const BoxDecoration(color: Cores.containerVerde, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Transform.rotate(
        angle: 0.7853981633974483, // 45°
        child: Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: Cores.acao,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ),
    );
  }
}

/// Faixa do banner (`5a`, `1k`): largura da tela × 50dp, adaptativo — não o formato fixo
/// 320×50 (`12f`). Assinante Pro não vê nenhum anúncio (RN-152).
class BannerDeAnuncio extends StatelessWidget {
  const BannerDeAnuncio({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        height: Medidas.alturaBanner,
        width: double.infinity,
        decoration: const BoxDecoration(
          color: Cores.superficieApoio,
          border: Border(top: BorderSide(color: Cores.divisor)),
        ),
        alignment: Alignment.center,
        child: Text('Anúncio', style: Tipos.minimo),
      ),
    );
  }
}

/// As três abas fixas da base (`1a`, `5a`): Início · Resumo · Ajustes.
enum Aba { inicio, resumo, ajustes }

class BarraDeAbas extends StatelessWidget {
  const BarraDeAbas({required this.ativa, required this.aoTrocar, super.key});

  final Aba ativa;
  final ValueChanged<Aba> aoTrocar;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: Medidas.alturaBarraDeAbas,
      decoration: const BoxDecoration(
        color: Cores.superficie,
        border: Border(top: BorderSide(color: Cores.divisor)),
      ),
      child: Row(
        children: [
          _ItemDeAba(
            rotulo: Icones.inicio.nome,
            icone: Icones.inicio.desenho,
            ativa: ativa == Aba.inicio,
            aoTocar: () => aoTrocar(Aba.inicio),
          ),
          _ItemDeAba(
            rotulo: Icones.resumo.nome,
            icone: Icones.resumo.desenho,
            ativa: ativa == Aba.resumo,
            aoTocar: () => aoTrocar(Aba.resumo),
          ),
          _ItemDeAba(
            rotulo: Icones.ajustes.nome,
            icone: Icones.ajustes.desenho,
            ativa: ativa == Aba.ajustes,
            aoTocar: () => aoTrocar(Aba.ajustes),
          ),
        ],
      ),
    );
  }
}

class _ItemDeAba extends StatelessWidget {
  const _ItemDeAba({
    required this.rotulo,
    required this.icone,
    required this.ativa,
    required this.aoTocar,
  });

  final String rotulo;
  final IconData icone;
  final bool ativa;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        container: true,
        button: true,
        selected: ativa,
        label: rotulo,
        excludeSemantics: true,
        child: InkWell(
          onTap: aoTocar,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icone, size: 22, color: ativa ? Cores.acao : Cores.dica),
              const SizedBox(height: Medidas.espaco4),
              Text(rotulo, style: ativa ? Tipos.abaAtiva : Tipos.abaInativa),
            ],
          ),
        ),
      ),
    );
  }
}

/// Estado ilustrado de tela cheia — `1f` (vazio) e `1m` (erro).
///
/// Círculo de 120dp com a forma dentro, título 22/800 e corpo 15, tudo centralizado com 40dp
/// de margem lateral.
class EstadoIlustrado extends StatelessWidget {
  const EstadoIlustrado({
    required this.titulo,
    required this.descricao,
    required this.icone,
    required this.corDoCirculo,
    required this.corDaForma,
    this.acoes = const [],
    super.key,
  });

  final String titulo;
  final String descricao;
  final IconData icone;
  final Color corDoCirculo;
  final Color corDaForma;
  final List<Widget> acoes;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(color: corDoCirculo, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: corDaForma,
                  borderRadius: BorderRadius.circular(Medidas.raioCard),
                ),
                alignment: Alignment.center,
                child: Icon(icone, size: 30, color: Cores.branco),
              ),
            ),
            const SizedBox(height: Medidas.espaco16),
            Text(titulo, style: Tipos.tituloDeEstado, textAlign: TextAlign.center),
            const SizedBox(height: Medidas.espaco16),
            Text(
              descricao,
              style: Tipos.corpoLongo,
              textAlign: TextAlign.center,
            ),
            for (final acao in acoes) ...[
              const SizedBox(height: Medidas.espaco16),
              acao,
            ],
          ],
        ),
      ),
    );
  }
}
