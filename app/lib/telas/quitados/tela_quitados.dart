import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart';

import '../../dados/datas.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/formulario.dart';
import '../../design/componentes/inicio.dart';
import '../../design/componentes/quitados.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../inicio/tela_inicio.dart';
import '../../design/icones.dart';

/// `27e` — Quitados: quem já acertou, fora da lista principal (RN-070).
///
/// É o quinto estado do cartão, e o único com lista própria — chega pelo chip "12 quitados →"
/// do topo de `27a`. Como quitado é histórico, a lista agrupa por mês: é assim que se procura
/// aqui ("acho que foi em agosto"), enquanto na lista principal se procura por urgência.
class TelaQuitados extends StatelessWidget {
  const TelaQuitados({
    required this.estado,
    required this.hoje,
    required this.aoAbrirDevedor,
    required this.aoVoltar,
    required this.aoTentarDeNovo,
    this.quitados = const [],
    this.totalPagoFormatado = r'R$ 0,00',
    this.totalPagoCentavos = 0,
    this.quantidadeDeDividas = 0,
    this.desde,
    this.semInternet = false,
    this.falhasSeguidas = 0,
    this.aoFalarComSuporte,
    this.quitacoes = const [],
    this.aoDesfazerQuitacao,
    super.key,
  });

  /// `52k` — a quitação de quem acabou de entrar aqui, que ainda pode ser desfeita.
  final List<QuitacaoNosQuitados> quitacoes;

  /// Recebe o journal.
  final ValueChanged<String>? aoDesfazerQuitacao;

  final EstadoDoInicio estado;
  final List<DevedorNaLista> quitados;

  /// Injetado — a tela não lê o relógio (RN-061). Serve para saber quando o ano precisa
  /// aparecer no rótulo do mês.
  final DateTime hoje;

  /// RN-183 — o total que já voltou, somado e escrito pelo servidor, com o centavo.
  final String totalPagoFormatado;
  final int totalPagoCentavos;

  /// Quantas dívidas foram acertadas ao todo — uma pessoa pode ter acertado várias.
  final int quantidadeDeDividas;

  /// A quitação mais antiga da lista, para o "desde abril" do topo.
  final DateTime? desde;

  final ValueChanged<DevedorNaLista> aoAbrirDevedor;
  final VoidCallback aoVoltar;
  final VoidCallback aoTentarDeNovo;

  final bool semInternet;
  final int falhasSeguidas;
  final VoidCallback? aoFalarComSuporte;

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

    // `52k` — só a barra de topo fica fixa: o total, os meses e o rodapé rolam juntos. Com o
    // total preso, dois cartões com a faixa do desfazer numa tela pequena deixavam a lista sem
    // espaço (`52m`).
    return Scaffold(
      backgroundColor: context.cores.fundo,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              // `27e` — 14 no topo do artboard; entra como 10 porque a linha do cabeçalho mede 48
              // para o alvo de toque, e os 4 que sobram acima do disco de 40 são parte desses 14.
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: CabecalhoDeTela(titulo: 'Quitados', aoVoltar: aoVoltar, circuloBranco: true),
            ),
            Expanded(child: _miolo(context)),
          ],
        ),
      ),
    );
  }

  /// "12 dívidas acertadas desde abril. Ninguém aqui aparece na lista principal."
  String _frase() {
    final quantas = quantidadeDeDividas == 1
        ? '1 dívida acertada'
        : '$quantidadeDeDividas dívidas acertadas';
    final quando = desde == null ? '' : ' desde ${_mes(desde!)}';
    return '$quantas$quando. Ninguém aqui aparece na lista principal.';
  }

  /// "abril", ou "abril de 2025" quando a quitação é de outro ano — sem o ano, um histórico
  /// longo diz "desde abril" para uma data de três anos atrás.
  String _mes(DateTime data) {
    final nome = nomeDoMes(data.month);
    return data.year == hoje.year ? nome : '$nome de ${data.year}';
  }

  Widget _miolo(BuildContext context) {
    if (estado == EstadoDoInicio.carregando) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, Medidas.espaco16, 20, 0),
        itemCount: 2,
        separatorBuilder: (_, __) => const SizedBox(height: Medidas.espaco12),
        itemBuilder: (_, __) => const EsqueletoDeCard(),
      );
    }

    if (quitados.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: EstadoIlustrado(
          titulo: 'Ninguém quitou ainda',
          descricao: 'Quando alguém acertar tudo com você, o histórico fica guardado aqui.',
          icone: Icones.confirmado.desenho,
          corDoCirculo: context.cores.containerVerde,
          corDaForma: context.cores.acao,
        ),
      );
    }

    return _ListaComDegrade(
      children: [
        // 10, e não 14: a linha do cabeçalho mede 48 por causa do alvo de toque, e os 4 que
        // sobram abaixo do disco já contam como respiro.
        const SizedBox(height: 10),
        TopoDosQuitados(
          totalFormatado: totalPagoFormatado,
          centavos: totalPagoCentavos,
          frase: _frase(),
        ),
        const SizedBox(height: 14),
        ..._porMes(),
        // `gap:14px` e `padding:4px 0 18px` do rodapé.
        const SizedBox(height: 18),
        Center(
          child: Text(
            'Emprestou de novo? Toque no nome pra abrir uma nova dívida.',
            style: Tipos.apoioDoCartao.copyWith(color: context.cores.textoSecundario),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  /// `52k` — o journal da quitação desfazível desta pessoa, se houver quem desfaça.
  String? _quitacaoDe(DevedorNaLista devedor) {
    if (aoDesfazerQuitacao == null) return null;
    for (final quitacao in quitacoes) {
      if (quitacao.devedorId == devedor.id) return quitacao.journalId;
    }
    return null;
  }

  /// A lista agrupada por mês, na ordem em que a API já mandou — do mais recente ao mais antigo.
  List<Widget> _porMes() {
    final itens = <Widget>[];
    String? mesAberto;

    for (final devedor in quitados) {
      final data = devedor.dataDeReferencia;
      final mes = _mes(data).toUpperCase();
      if (mes != mesAberto) {
        if (mesAberto != null) itens.add(const SizedBox(height: 14));
        itens.add(MesDaLista(texto: mes));
        itens.add(const SizedBox(height: Medidas.espaco8));
        mesAberto = mes;
      } else {
        itens.add(const SizedBox(height: Medidas.espaco8));
      }
      final journal = _quitacaoDe(devedor);
      itens.add(
        CardDeQuitado(
          nome: devedor.nome,
          valorFormatado: devedor.totalPagoFormatado,
          linhaDeContexto: _contexto(devedor),
          aoTocar: () => aoAbrirDevedor(devedor),
          aoDesfazerQuitacao: journal == null ? null : () => aoDesfazerQuitacao!(journal),
        ),
      );
    }
    return itens;
  }

  /// "Ingresso do show · 2 pagamentos · quitado em 20/08".
  String _contexto(DevedorNaLista devedor) {
    final data = devedor.dataDeReferencia;
    final dia = data.day.toString().padLeft(2, '0');
    final mes = data.month.toString().padLeft(2, '0');
    // Zero pagamentos é impossível em quem quitou: o número só chega assim de um servidor
    // anterior a `27e`, que não manda o campo. Nesse caso o trecho some, em vez de a linha
    // afirmar uma coisa que não pode ser verdade.
    final quantos = devedor.quantidadeDePagamentos;
    final descricao = devedor.descricao;
    // Com duas ou mais dívidas, a observação some: ela é de **uma** delas, e ao lado de uma
    // contagem que é de todas a linha dizia que a Reforma teve dois pagamentos quando o segundo
    // foi do Uber. Aí quem abre a frase é a contagem de dívidas.
    final varias = devedor.quantidadeDeDividas > 1;
    return [
      if (varias)
        '${devedor.quantidadeDeDividas} dívidas'
      else if (descricao != null && descricao.isNotEmpty)
        descricao,
      if (quantos > 0) quantos == 1 ? '1 pagamento' : '$quantos pagamentos',
      'quitado em $dia/$mes',
    ].join(' · ');
  }
}

/// `52m` — a lista que rola sob a barra, com o degradê no fim avisando que há mais.
class _ListaComDegrade extends StatefulWidget {
  const _ListaComDegrade({required this.children});

  final List<Widget> children;

  @override
  State<_ListaComDegrade> createState() => _ListaComDegradeState();
}

class _ListaComDegradeState extends State<_ListaComDegrade> {
  bool _maisEmbaixo = false;

  bool _medir(ScrollMetricsNotification aviso) {
    final mais = aviso.metrics.extentAfter > 0;
    if (mais != _maisEmbaixo) setState(() => _maisEmbaixo = mais);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final fundo = context.cores.fundo;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _medir,
      child: Stack(
        children: [
          ListView(padding: const EdgeInsets.symmetric(horizontal: 20), children: widget.children),
          if (_maisEmbaixo)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 48,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [fundo.withValues(alpha: 0), fundo],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
