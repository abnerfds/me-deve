import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart';

import '../../dados/datas.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/detalhe.dart' show CartaoDaQuitacao, dividaNoCartao;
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

    return Scaffold(
      backgroundColor: context.cores.fundo,
      body: SafeArea(
        child: Padding(
          // `27e` — 14 no topo e 18 no pé no artboard. O topo entra como 10 porque a linha do
          // cabeçalho mede 48 para o alvo de toque, e os 4 que sobram acima do disco de 40 são
          // parte desses 14.
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CabecalhoDeTela(titulo: 'Quitados', aoVoltar: aoVoltar, circuloBranco: true),
              // `52k` — o cartão vem antes de tudo, logo abaixo da barra (14 no artboard, 10 aqui
              // pelos mesmos 4 do disco), e o total fica 12 abaixo dele: o total já conta a
              // quitação, e volta se ela for desfeita.
              if (_cartoes() case final cartoes when cartoes.isNotEmpty) ...[
                const SizedBox(height: 10),
                // Vários cartões numa tela baixa: rolam no próprio lugar, sem empurrar o total
                // para fora; sobrando espaço, aparecem inteiros.
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height / 2),
                  child: SingleChildScrollView(child: Column(children: cartoes)),
                ),
              ],
              if (quitados.isNotEmpty) ...[
                // 10, e não 14: a linha do cabeçalho mede 48 por causa do alvo de toque,
                // e os 4 que sobram abaixo do disco já contam como respiro. Depois do cartão
                // da quitação, 12.
                SizedBox(height: _cartoes().isEmpty ? 10 : Medidas.espaco12),
                TopoDosQuitados(
                  totalFormatado: totalPagoFormatado,
                  centavos: totalPagoCentavos,
                  frase: _frase(),
                ),
              ],
              const SizedBox(height: Medidas.espaco16),
              Expanded(child: _miolo(context)),
              if (quitados.isNotEmpty) ...[
                const SizedBox(height: Medidas.espaco12),
                Center(
                  child: Text(
                    'Emprestou de novo? Toque no nome pra abrir uma nova dívida.',
                    style: Tipos.apoioDoCartao.copyWith(color: context.cores.textoSecundario),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ],
          ),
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
        padding: EdgeInsets.zero,
        itemCount: 2,
        separatorBuilder: (_, __) => const SizedBox(height: Medidas.espaco12),
        itemBuilder: (_, __) => const EsqueletoDeCard(),
      );
    }

    if (quitados.isEmpty) {
      return EstadoIlustrado(
        titulo: 'Ninguém quitou ainda',
        descricao: 'Quando alguém acertar tudo com você, o histórico fica guardado aqui.',
        icone: Icones.confirmado.desenho,
        corDoCirculo: context.cores.containerVerde,
        corDaForma: context.cores.acao,
      );
    }

    return ListView(padding: EdgeInsets.zero, children: _porMes());
  }

  /// `52k` — os cartões de quem acabou de entrar, o mais novo em cima, 6 entre eles.
  List<Widget> _cartoes() {
    final aoDesfazer = aoDesfazerQuitacao;
    if (aoDesfazer == null || estado != EstadoDoInicio.comDados) return const [];
    return [
      for (final (indice, quitacao) in quitacoes.indexed) ...[
        if (indice > 0) const SizedBox(height: 6),
        CartaoDaQuitacao(
          titulo: _tituloDoCartao(quitacao),
          texto: '${quitacao.nome} não te deve mais nada e acabou de entrar aqui.',
          rotuloDoBotao: 'Desfazer a quitação de ${quitacao.nome}',
          aoDesfazer: () => aoDesfazer(quitacao.journalId),
        ),
      ],
    ];
  }

  /// `52l` — com o nome da pessoa, porque aqui a lista mistura todo mundo.
  String _tituloDoCartao(QuitacaoNosQuitados quitacao) {
    final divida = quitacao.divida;
    if (quitacao.quantidade == 1 && divida != null) {
      final qual = dividaNoCartao(
        descricao: divida.descricao,
        valorFormatado: divida.valorFormatado,
        emprestadoEm: divida.emprestadoEm,
      );
      return 'Você marcou $qual, de ${quitacao.nome}, como quitada';
    }
    return 'Você marcou as ${quitacao.quantidade} dívidas de ${quitacao.nome} como quitadas';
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
      itens.add(
        CardDeQuitado(
          nome: devedor.nome,
          valorFormatado: devedor.totalPagoFormatado,
          linhaDeContexto: _contexto(devedor),
          aoTocar: () => aoAbrirDevedor(devedor),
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
