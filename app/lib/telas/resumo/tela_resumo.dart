import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart' as api;

import '../../dados/dinheiro.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/inicio.dart';
import '../../design/componentes/marcas.dart';
import '../../design/componentes/resumo.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../inicio/tela_inicio.dart';
import '../../design/icones.dart';

/// `1k` — Resumo: os números do mês, a rosca, o gráfico e quem está atrasado.
///
/// Anúncio aparece aqui e no Início, em nenhuma outra tela (RN-150).
class TelaResumo extends StatelessWidget {
  const TelaResumo({
    required this.estado,
    required this.aoCobrar,
    required this.aoTrocarAba,
    required this.aoAbrirTeo,
    required this.aoTentarDeNovo,
    this.resumo,
    this.mostrarAnuncio = true,
    this.anuncio,
    this.semInternet = false,
    this.falhasSeguidas = 0,
    this.aoFalarComSuporte,
    super.key,
  });

  final EstadoDoInicio estado;

  /// Presente quando [estado] é [EstadoDoInicio.comDados].
  final api.Resumo? resumo;

  final ValueChanged<api.DevedorAtrasado> aoCobrar;
  final ValueChanged<Aba> aoTrocarAba;

  /// `22a` — o Téo vive na barra de abas, e por isso está nas três telas que a têm.
  final VoidCallback aoAbrirTeo;
  final VoidCallback aoTentarDeNovo;

  final bool mostrarAnuncio;

  /// O criativo vindo da rede, quando já carregou.
  final Widget? anuncio;
  final bool semInternet;
  final int falhasSeguidas;
  final VoidCallback? aoFalarComSuporte;

  /// RN-150 — sem nada emprestado não há o que monetizar; o vazio fica limpo, como em `1f`.
  bool get _semDados => resumo == null || resumo!.totalEmprestadoCentavos == 0;

  @override
  Widget build(BuildContext context) {
    if (estado == EstadoDoInicio.erro) {
      return TelaDeErro(
        semInternet: semInternet,
        falhasSeguidas: falhasSeguidas,
        aoTentarDeNovo: aoTentarDeNovo,
        aoFalarComSuporte: aoFalarComSuporte,
      );
    }

    return Scaffold(
      backgroundColor: context.cores.fundo,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
              child: Text('Resumo', style: Tipos.tituloTela),
            ),
            Expanded(child: _miolo(context)),
            if (mostrarAnuncio && estado == EstadoDoInicio.comDados && !_semDados)
              BannerDeAnuncio(criativo: anuncio),
            BarraDeAbas(ativa: Aba.resumo, aoTrocar: aoTrocarAba, aoAbrirTeo: aoAbrirTeo),
          ],
        ),
      ),
    );
  }

  Widget _miolo(BuildContext context) {
    if (estado == EstadoDoInicio.carregando) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        children: const [
          EsqueletoDeCard(),
          SizedBox(height: Medidas.espaco12),
          EsqueletoDeCard(),
        ],
      );
    }

    if (_semDados) return _vazio(context);
    final dados = resumo!;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      children: [
        _cartoesDoTopo(context, dados),
        const SizedBox(height: Medidas.espaco12),
        _rosca(context, dados),
        const SizedBox(height: Medidas.espaco12),
        GraficoDeMeses(
          meses: [
            for (final mes in dados.grafico)
              MesDoGrafico(
                rotulo: mes.rotulo,
                valorFormatado: mes.recebidoFormatado,
                centavos: mes.recebidoCentavos,
                corrente: mes.rotulo == dados.mesCorrente,
              ),
          ],
        ),
        if (dados.atrasados.isNotEmpty) ...[
          const SizedBox(height: Medidas.espaco12),
          _atrasados(context, dados),
        ],
      ],
    );
  }

  Widget _vazio(BuildContext context) {
    return EstadoIlustrado(
      titulo: 'Ainda não há números',
      descricao: 'Assim que você anotar o primeiro empréstimo, o resumo do mês aparece aqui.',
      icone: Icones.resumo.desenho,
      corDoCirculo: context.cores.containerVerde,
      corDaForma: context.cores.acao,
    );
  }

  Widget _cartoesDoTopo(BuildContext context, api.Resumo dados) {
    final atrasados = dados.devedoresAtrasados;
    // `IntrinsicHeight` para os dois cartões ficarem da mesma altura mesmo quando um deles
    // não tem rodapé. Dentro de uma lista, `stretch` sozinho pediria altura infinita.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: CartaoDeNumero(
              rotulo: 'Recebi em ${_mesPorExtenso(dados.mesCorrente)}',
              numero: dados.recebidoNoMesFormatado,
              rodape: dados.melhorMes ? 'melhor mês' : '',
              comMarcaDeAlta: dados.melhorMes,
              corDoNumero: context.cores.acao,
              corDoRodape: context.cores.acao,
            ),
          ),
          const SizedBox(width: Medidas.espaco8),
          Expanded(
            child: CartaoDeNumero(
              rotulo: 'Devedores ativos',
              numero: '${dados.devedoresAtivos}',
              rodape: atrasados == 0
                  ? ''
                  : atrasados == 1
                  ? '1 atrasado'
                  : '$atrasados atrasados',
              corDoNumero: context.cores.texto,
              corDoRodape: context.cores.erro,
            ),
          ),
        ],
      ),
    );
  }

  Widget _rosca(BuildContext context, api.Resumo dados) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
      ),
      child: Row(
        children: [
          RoscaDoResumo(percentual: dados.percentualRecebido),
          const SizedBox(width: Medidas.espaco16),
          Expanded(
            child: Column(
              children: [
                _LinhaDaRosca(rotulo: 'Emprestei', valor: dados.totalEmprestadoFormatado),
                const SizedBox(height: Medidas.espaco8),
                _LinhaDaRosca(
                  rotulo: 'Recebi',
                  ponto: PontoDaLegenda(cor: context.cores.acao),
                  valor: dados.totalRecebidoFormatado,
                  cor: context.cores.acao,
                ),
                const SizedBox(height: Medidas.espaco8),
                _LinhaDaRosca(
                  rotulo: 'Em aberto',
                  ponto: PontoDaLegenda(cor: context.cores.textoSecundario, cheio: false),
                  valor: dados.totalAbertoFormatado,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _atrasados(BuildContext context, api.Resumo dados) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  'Quem está atrasado',
                  style: Tipos.tituloDaLista.copyWith(color: context.cores.erro),
                  maxLines: 1,
                ),
              ),
              const SizedBox(width: Medidas.espaco8),
              // `Flexible` com truncamento: o lado esquerdo já tinha, este não. Com fonte
              // grande do sistema, ou com carteira grande em escala normal (três atrasados
              // somando R$ 100.000), a linha estourava para fora do card.
              Flexible(
                child: Text(
                  '${_compacto(dados.totalAtrasadoCentavos, dados.atrasados)} · '
                  '${dados.percentualAtrasadoDoAberto}% do aberto',
                  style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final atrasado in dados.atrasados)
            LinhaDeAtrasado(
              nome: atrasado.nome,
              inicial: atrasado.inicial,
              detalhe:
                  '${atrasado.saldoFormatado} · '
                  '${_textoDeAtraso(atrasado.diasDeAtraso)}',
              aoCobrar: () => aoCobrar(atrasado),
            ),
        ],
      ),
    );
  }

  /// A API manda o total atrasado em centavos; com um atrasado só, o formatado dele já é o texto.
  String _compacto(int centavos, List<api.DevedorAtrasado> atrasados) => atrasados.length == 1
      ? compactarDinheiro(atrasados.first.saldoFormatado)
      : dinheiroCompacto(centavos);

  String _textoDeAtraso(int dias) => dias == 1 ? '1 dia de atraso' : '$dias dias de atraso';

  /// "ago" vira "agosto" no rótulo do cartão.
  String _mesPorExtenso(String curto) =>
      const {
        'jan': 'janeiro',
        'fev': 'fevereiro',
        'mar': 'março',
        'abr': 'abril',
        'mai': 'maio',
        'jun': 'junho',
        'jul': 'julho',
        'ago': 'agosto',
        'set': 'setembro',
        'out': 'outubro',
        'nov': 'novembro',
        'dez': 'dezembro',
      }[curto] ??
      curto;
}

class _LinhaDaRosca extends StatelessWidget {
  const _LinhaDaRosca({required this.rotulo, required this.valor, this.ponto, this.cor});

  final String rotulo;
  final String valor;

  /// O `●`/`○` da legenda, desenhado — a Figtree não tem nenhum dos dois (ver `marcas.dart`).
  final Widget? ponto;

  final Color? cor;

  @override
  Widget build(BuildContext context) {
    final marca = ponto;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Marca e rótulo andam juntos: com o `spaceBetween` de fora, soltos, o ponto grudaria na
        // borda esquerda e o texto fugiria para o meio.
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (marca != null) ...[marca, const SizedBox(width: 6)],
              Flexible(
                child: Text(
                  rotulo,
                  style: Tipos.linhaDaRosca.copyWith(color: cor ?? context.cores.textoSecundario),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: Medidas.espaco8),
        Flexible(
          child: Text(
            valor,
            style: Tipos.valorDaRosca.copyWith(color: cor ?? context.cores.texto),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
