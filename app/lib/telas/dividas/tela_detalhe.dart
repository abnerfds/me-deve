import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart';

import '../../dados/datas.dart';
import '../../dados/lembretes.dart' show diaEmSaoPaulo;
import '../../estado/avisos.dart';
import '../../design/componentes/acompanhamento.dart';
import '../../design/componentes/botoes.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/detalhe.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// Detalhe do devedor — `27b` com uma dívida, `7b` com duas ou mais.
///
/// São a mesma tela. Com uma dívida, o histórico de pagamentos ocupa o miolo e o cartão de
/// saldo traz a régua de datas; com duas ou mais, a lista de dívidas toma o lugar do histórico
/// (que passa a viver dentro de cada uma) e o rodapé troca para "Marcar tudo como quitado".

/// `47b`/`47l` — o que houve até o próximo convite: o vínculo que acabou ou o convite que expirou.
String? lembrancaDoAcompanhamento(EstadoDoAcompanhamento estado, String Function(DateTime) dia) =>
    switch (estado) {
      EstadoDoAcompanhamento(:final encerradoNome?, :final encerradoEm?) =>
        '$encerradoNome não acompanha mais desde ${dia(encerradoEm)}',
      EstadoDoAcompanhamento(:final ultimoConviteExpirouEm?) =>
        'O último convite expirou em ${dia(ultimoConviteExpirouEm)}',
      _ => null,
    };

class TelaDetalhe extends StatefulWidget {
  const TelaDetalhe({
    required this.devedor,
    required this.hoje,
    required this.aoVoltar,
    required this.aoAbrirMenu,
    required this.aoRegistrarPagamento,
    required this.aoCobrarNoWhatsApp,
    required this.aoQuitar,
    this.carregando = false,
    this.acompanhamento,
    this.aoTocarAcompanhamento,
    this.aoDesfazerPagamento,
    this.aoDesfazerQuitacao,
    super.key,
  });

  final DetalheDoDevedor devedor;

  /// Injetado — a tela não lê o relógio (RN-061).
  final DateTime hoje;

  final VoidCallback aoVoltar;
  final VoidCallback aoAbrirMenu;
  final VoidCallback aoRegistrarPagamento;
  final VoidCallback aoCobrarNoWhatsApp;
  final VoidCallback aoQuitar;

  final bool carregando;

  /// `47a` — a linha de acompanhamento. Nula enquanto não carregou: a tela não inventa estado.
  final EstadoDoAcompanhamento? acompanhamento;
  final VoidCallback? aoTocarAcompanhamento;

  /// `52c` — o "Desfazer" na linha do pagamento, com o journal que ele desfaz.
  final ValueChanged<String>? aoDesfazerPagamento;

  /// `52h` — o "Desfazer quitação" do cartão; recebe o journal.
  final ValueChanged<String>? aoDesfazerQuitacao;

  @override
  State<TelaDetalhe> createState() => _TelaDetalheState();
}

class _TelaDetalheState extends State<TelaDetalhe> {
  /// Qual dívida está aberta em `7b`. Nula quando nenhuma foi tocada ainda.
  String? _aberta;

  @override
  void initState() {
    super.initState();
    _abrirAComPagamentoNovo();
  }

  @override
  void didUpdateWidget(TelaDetalhe antes) {
    super.didUpdateWidget(antes);
    // `52f` — de volta do formulário, a tela rola até o pagamento novo que a data dele pôs no
    // meio do histórico. Na primeira abertura não: aí a pessoa não acabou de anotar nada.
    if (_abrirAComPagamentoNovo()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final alvo = _chaveDoRealce.currentContext;
        if (alvo == null) return;
        unawaited(
          Scrollable.ensureVisible(
            alvo,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ),
        );
      });
    }
  }

  /// `52f` — o bloco do pagamento que acabou de chegar, para a rolagem achar. Um por tela: num
  /// rateio (RN-082) os dois blocos são do mesmo pagamento, e a rolagem vai ao primeiro.
  final _chaveDoRealce = GlobalKey();

  /// O pagamento novo da última leitura — é até ele que a tela rola, e não ao primeiro realçado:
  /// com dois retroativos seguidos, a rolagem ia ao de antes e o novo ficava fora da tela.
  String? _novo;

  /// `52f` — realce e rolagem são de quem é novo e **não** ficou em primeiro na dívida: pela
  /// posição, não pela data. Anotado hoje com a data de ontem, mas ainda o mais novo, fica no
  /// topo e é o `52c`, sem realce.
  bool _realcado(PagamentoLido pagamento, List<PagamentoLido> daDivida) =>
      pagamento.desfazer != null && daDivida.first.id != pagamento.id;

  Key? _chaveDe(PagamentoLido pagamento, List<PagamentoLido> daDivida) {
    if (!_realcado(pagamento, daDivida) || _novo != pagamento.id) return null;
    return _chaveDoRealce;
  }

  /// Os pagamentos desfazíveis que esta tela já mostrou. Comparar com o detalhe de antes não
  /// servia: o fim da janela tira o desfazer daquele mesmo objeto, e uma releitura que ainda o
  /// trazia parecia pagamento novo — a dívida que a pessoa fechou abria de novo sob o dedo.
  final _jaVistos = <String>{};

  /// `52c` — em `7b`, a dívida que acabou de receber um pagamento abre sozinha, para o "Desfazer"
  /// da linha estar à vista de quem perdeu o toast. Diz se chegou pagamento novo.
  bool _abrirAComPagamentoNovo() {
    String? nova;
    for (final divida in widget.devedor.dividas) {
      for (final p in divida.pagamentos) {
        if (p.desfazer != null && _jaVistos.add(p.id) && nova == null) {
          nova = divida.id;
          _novo = p.id;
        }
      }
    }
    if (nova != null) _aberta = nova;
    return nova != null;
  }

  /// "09/11 · sobrou R$ 250,00" — a data real, mesmo recém-anotado (`52f`): "agora" fica só em
  /// "Anotado agora", que é sobre quando foi anotado.
  String _detalheDoPagamento(PagamentoLido pagamento) => [
    _diaEMes(pagamento.pagoEm),
    // `52h` — o pagamento que a quitação criou se distingue dos comuns.
    if (pagamento.quitacao) 'quitação',
    'sobrou ${pagamento.saldoAposFormatado}',
  ].join(' · ');

  VoidCallback? _desfazerDe(PagamentoLido pagamento) {
    final (desfazer, aoDesfazer) = (pagamento.desfazer, widget.aoDesfazerPagamento);
    if (desfazer == null || aoDesfazer == null) return null;
    return () => aoDesfazer(desfazer.journalId);
  }

  DetalheDoDevedor get devedor => widget.devedor;
  DateTime get hoje => widget.hoje;
  bool get carregando => widget.carregando;

  bool get _umaDivida => devedor.dividas.length == 1;

  StatusVisual get _status => statusDoTexto(devedor.status);

  /// `47j` — o degradê do fim da área que rola, só quando há mais embaixo.
  bool _maisEmbaixo = false;

  /// A altura do rodapé de ações: os três botões têm altura fixa em dp (`47j` — "as alturas dos
  /// botões não mudam" com a fonte grande), mais os espaços e o padding de `47a`.
  // ponytail: estimativa pelos dp fixos dos botões; se algum passar a crescer com o texto, medir.
  static const _alturaDoRodape =
      13.0 + _alturaDoPrimario + 10 + Medidas.alturaBotaoWhatsApp + 10 + 48 + 16;

  /// `47a`/`47j` — o "Registrar pagamento" do rodapé. Era 58 no `1h`; os turnos novos desenham 54.
  static const _alturaDoPrimario = 54.0;

  bool _medirRolagem(ScrollMetricsNotification aviso) {
    final mais = aviso.metrics.extentAfter > 0;
    if (mais != _maisEmbaixo) setState(() => _maisEmbaixo = mais);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    // `47a`/`47j` — o rodapé de ações com fio em cima, para separar do que rola por trás.
    final rodape = DecoratedBox(
      decoration: BoxDecoration(
        color: cores.fundo,
        border: Border(top: BorderSide(color: cores.divisor)),
      ),
      child: Padding(
        // 12 livres abaixo do fio: a borda do `DecoratedBox` não empurra o filho para dentro, e
        // o fio de 1 come o primeiro ponto do padding.
        padding: const EdgeInsets.fromLTRB(20, 13, 20, 16),
        // O aviso de "Desfazer" sobe acima destes botões, em vez de cobrir o de quitar.
        child: ReservaDoAviso(child: _acoes()),
      ),
    );

    return Scaffold(
      backgroundColor: cores.fundo,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, restricoes) {
            // `47j` — fixos são só o cabeçalho e o rodapé. Se a fonte for tão grande que o
            // rodapé passe da metade da tela, ele também entra na rolagem.
            final rodapeRola = restricoes.maxHeight < 2 * _alturaDoRodape;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  // `27b` — 14 no topo no artboard. Entra como 10 porque a linha do cabeçalho
                  // mede 48 para o alvo de toque, e os 4 que sobram acima do disco de 40 são
                  // parte desses 14.
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: CabecalhoDoDevedor(
                    nome: devedor.nome,
                    inicial: devedor.inicial,
                    resumo: _resumo(),
                    resumoNeutro: !_umaDivida,
                    status: _status,
                    aoVoltar: widget.aoVoltar,
                    aoAbrirMenu: widget.aoAbrirMenu,
                  ),
                ),
                // A linha de acompanhamento, o cartão de saldo e a lista moram na **mesma** área
                // rolável (`47j`). Com a fonte grande, cada bloco fixo a mais empurrava o rodapé
                // de ações para fora da tela, sem rolagem que o alcançasse.
                Expanded(
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: _medirRolagem,
                    child: Stack(
                      children: [
                        ListView(
                          padding: EdgeInsets.zero,
                          children: [
                            Padding(
                              // `47j` — os 14 abaixo do nome são o topo da área que rola: rolando,
                              // o conteúdo some logo abaixo do nome, e não 14 abaixo dele. No fim,
                              // nada: o último item encosta no fio, como no artboard.
                              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // `52h` — o primeiro da área que rola, acima de tudo.
                                  if (_cartaoDaQuitacao() case final cartao?) ...[
                                    cartao,
                                    const SizedBox(height: Medidas.espaco12),
                                  ],
                                  // `47a` — 14 abaixo do nome e 12 acima do cartão.
                                  if (_linhaDeAcompanhamento() case final linha?) ...[
                                    linha,
                                    const SizedBox(height: Medidas.espaco12),
                                  ],
                                  _cartaoDeSaldo(),
                                  const SizedBox(height: Medidas.espaco12),
                                  if (_umaDivida) ..._historico() else ..._listaDeDividas(),
                                ],
                              ),
                            ),
                            if (rodapeRola) rodape,
                          ],
                        ),
                        // `47j` — o degradê no fim avisa que há mais embaixo.
                        if (_maisEmbaixo)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: 56,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [cores.fundo.withValues(alpha: 0), cores.fundo],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (!rodapeRola) rodape,
              ],
            );
          },
        ),
      ),
    );
  }

  /// `52h`/`52i`/`52l` — o cartão da quitação que ainda pode ser desfeita, com o texto do caso.
  Widget? _cartaoDaQuitacao() {
    final (quitacao, aoDesfazer) = (devedor.quitacaoRecente, widget.aoDesfazerQuitacao);
    if (quitacao == null || aoDesfazer == null) return null;
    final quitadas = [
      for (final d in devedor.dividas)
        if (quitacao.dividas.contains(d.id)) d,
    ];
    if (quitadas.isEmpty) return null;
    // `52l` — o caso sai do resultado da ação: quantas ela quitou, e se sobrou dívida em aberto.
    // O menor entre o que a ação deixou em aberto e o que há agora: uma dívida anotada depois
    // não vira "continua em aberto", e uma paga depois não fica dizendo que continua. Sem o
    // número guardado (quitação de antes dele), vale o de agora.
    final agora = devedor.dividas
        .where((d) => statusDoTexto(d.status) != StatusVisual.quitada)
        .length;
    final abertas = math.min(quitacao.abertasDepois ?? agora, agora);
    final valor = quitacao.valorFormatado;
    final titulo = switch (quitadas) {
      [final so] =>
        'Você marcou ${dividaNoCartao(descricao: so.descricao, valorFormatado: so.valorFormatado, emprestadoEm: so.emprestadoEm)} como quitada',
      _ => 'Você marcou as ${quitadas.length} dívidas como quitadas',
    };
    final onde = quitadas.length == 1 ? (abertas > 0 ? ' nessa dívida' : '') : ' em cada uma';
    final depois = switch (abertas) {
      0 => '${devedor.nome} não te deve mais nada.',
      1 => '1 dívida continua em aberto.',
      _ => '$abertas dívidas continuam em aberto.',
    };
    final texto = 'Os $valor que faltavam viraram um pagamento de quitação$onde. $depois';
    return CartaoDaQuitacao(
      titulo: titulo,
      texto: texto,
      aoDesfazer: () => aoDesfazer(quitacao.journalId),
    );
  }

  /// O título que a dívida tem na lista de `7b`.
  String _tituloDe(DividaLida divida) =>
      divida.descricao?.isNotEmpty == true ? divida.descricao! : 'Sem observação';

  /// `47b` — o texto de cada estado. Só o vinculado traz um nome, e é o da **conta**.
  ///
  /// Nula sem o estado ou sem o toque, e quando a resposta não fecha: estado que o app não
  /// conhece, ou faltando o que o estado exige. Desenhar "Convidar" no lugar seria pior que não
  /// desenhar — o toque abriria um convite novo, que derruba o que estiver aberto (RN-188).
  Widget? _linhaDeAcompanhamento() {
    final (acompanhamento, aoTocar) = (widget.acompanhamento, widget.aoTocarAcompanhamento);
    if (acompanhamento == null || aoTocar == null) return null;
    String dia(DateTime instante) => dataCurta(diaEmSaoPaulo(instante), hoje);

    final linha = switch (acompanhamento) {
      EstadoDoAcompanhamento(estado: 'ativo', :final nomeDaConta?, :final desde?) => (
        EstadoDaLinha.ativo,
        'Acompanhado por $nomeDaConta',
        'Conta no Me Deve · desde ${dia(desde)} · só vê',
      ),
      EstadoDoAcompanhamento(
        estado: 'convidado',
        convitePor: final por? && ('email' || 'link'),
        :final conviteValeAte?,
      ) =>
        (
          EstadoDaLinha.pendente,
          'Convite pendente · vale até ${dia(conviteValeAte)}',
          '${por == 'email' ? 'Por e-mail' : 'Por link'} · ninguém aceitou ainda',
        ),
      // `nenhum`, com a lembrança do que houve até o próximo convite.
      EstadoDoAcompanhamento(estado: 'nenhum') => (
        EstadoDaLinha.convidar,
        'Convidar pra acompanhar',
        lembrancaDoAcompanhamento(acompanhamento, dia) ??
            'A pessoa passa a ver estas dívidas no app, sem mexer',
      ),
      _ => null,
    };
    if (linha == null) return null;
    final (estado, titulo, apoio) = linha;
    return LinhaDeAcompanhamento(estado: estado, titulo: titulo, apoio: apoio, aoTocar: aoTocar);
  }

  /// "Atrasado · era pra 15/08" com uma dívida; "2 dívidas · 1 atrasada" com duas ou mais.
  String _resumo() {
    if (!_umaDivida) {
      final atrasadas = devedor.dividas
          .where((d) => statusDoTexto(d.status) == StatusVisual.atrasada)
          .length;
      final plural = atrasadas == 1 ? '1 atrasada' : '$atrasadas atrasadas';
      return atrasadas == 0
          ? '${devedor.dividas.length} dívidas'
          : '${devedor.dividas.length} dívidas · $plural';
    }

    final divida = devedor.dividas.first;
    return switch (statusDoTexto(divida.status)) {
      StatusVisual.atrasada => 'Atrasado · era pra ${_diaEMes(divida.venceEm!)}',
      StatusVisual.quitada => 'Quitado · ${_diaEMes(divida.quitadaEm!)}',
      // Sem data combinada não há o que estar "em dia" (decisão do dono, 2026-11-02).
      StatusVisual.emDia =>
        divida.venceEm == null ? 'Sem prazo' : 'Em dia · até ${_diaEMes(divida.venceEm!)}',
    };
  }

  Widget _cartaoDeSaldo() {
    final atrasado = _status == StatusVisual.atrasada;
    return CartaoDeSaldo(
      rotulo: _umaDivida ? 'Falta receber' : 'Falta receber no total',
      respiroDaBarra: _umaDivida ? 14 : 12,
      valorFormatado: devedor.totalAbertoFormatado,
      centavos: devedor.totalAbertoCentavos,
      percentual: devedor.percentualPago,
      status: _status,
      pilulaDeAtraso: atrasado && _umaDivida ? _textoDeAtraso(devedor.diasDeAtraso) : null,
      // `27b` — o mesmo par rótulo→valor do resto do app, e o dinheiro de uma pessoa sempre
      // com o centavo (RN-179): "R$ 982.654,32" arredondado vira conta errada na cobrança.
      linhas: [
        (
          rotulo: 'Já pagou (${devedor.percentualPago}%)',
          valor: devedor.totalPagoFormatado,
          destaque: true,
        ),
        (
          rotulo: _umaDivida ? 'Emprestei' : 'Emprestei no total',
          valor: devedor.totalEmprestadoFormatado,
          destaque: false,
        ),
      ],
      rotuloDaBarra:
          'Já pagou ${devedor.totalPagoFormatado} de ${devedor.totalEmprestadoFormatado}, '
          '${devedor.percentualPago} por cento',
      datas: _umaDivida ? _regua() : null,
    );
  }

  List<DataDoDetalhe> _regua() {
    final divida = devedor.dividas.first;
    final pagamentos = divida.pagamentos.where((p) => !p.desfeito).toList();
    // `27b` — ano de dois dígitos: "29/07/2025" nas três colunas de 108dp cortava o rótulo
    // "ÚLTIMO PGTO." ao lado. O ano precisa estar aqui, porque uma dívida de 2025 aberta em
    // 2026 se lê errado sem ele.
    return [
      DataDoDetalhe(rotulo: 'EMPRESTADO', valor: _dataCurta(divida.emprestadoEm)),
      DataDoDetalhe(
        rotulo: 'COMBINADO',
        valor: divida.venceEm == null ? '—' : _dataCurta(divida.venceEm!),
        emAtraso: statusDoTexto(divida.status) == StatusVisual.atrasada,
      ),
      DataDoDetalhe(
        rotulo: 'ÚLTIMO PGTO.',
        valor: pagamentos.isEmpty ? '—' : _dataCurta(pagamentos.first.pagoEm),
      ),
    ];
  }

  /// A observação e os pagamentos da única dívida (`27b`), na lista que já rola por fora.
  List<Widget> _historico() {
    final divida = devedor.dividas.first;
    final pagamentos = divida.pagamentos.where((p) => !p.desfeito).toList();

    return [
      // `27b` — a observação vem **antes** dos pagamentos: é o que explica a dívida, e no pé da
      // lista ela ficava depois de um histórico que pode ter dezenas de linhas.
      if (divida.descricao != null && divida.descricao!.isNotEmpty) ...[
        CaixaDeObservacao(texto: divida.descricao!),
        const SizedBox(height: Medidas.espaco12),
      ],
      RotuloDeBloco(
        texto: 'PAGAMENTOS',
        aoLado: pagamentos.isEmpty ? null : '${pagamentos.length} · ${divida.totalPagoFormatado}',
      ),
      const SizedBox(height: Medidas.espaco8),
      if (pagamentos.isEmpty)
        Text('Nenhum pagamento ainda.', style: Tipos.status.copyWith(color: context.cores.dica))
      else
        for (final (indice, pagamento) in pagamentos.indexed) ...[
          if (indice > 0) const SizedBox(height: Medidas.espaco8),
          LinhaDePagamento(
            key: _chaveDe(pagamento, pagamentos),
            valorFormatado: pagamento.valorFormatado,
            detalhe: _detalheDoPagamento(pagamento),
            aoDesfazer: _desfazerDe(pagamento),
            realce: _realcado(pagamento, pagamentos),
          ),
        ],
    ];
  }

  /// As dívidas de `7b`, como itens de uma lista que já rola por fora.
  List<Widget> _listaDeDividas() {
    return [
      Text('Dívidas (${devedor.dividas.length})', style: Tipos.tituloDaLista),
      const SizedBox(height: Medidas.espaco8),
      for (final (indice, divida) in devedor.dividas.indexed) ...[
        if (indice > 0) const SizedBox(height: Medidas.espaco8),
        _linhaDaDivida(divida),
      ],
      const SizedBox(height: Medidas.espaco8),
      Text(
        'Toque numa dívida para ver os pagamentos dela',
        style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
      ),
    ];
  }

  Widget _linhaDaDivida(DividaLida divida) {
    final status = statusDoTexto(divida.status);
    final visiveis = divida.pagamentos.where((p) => !p.desfeito).toList();
    return LinhaDeDivida(
      titulo: _tituloDe(divida),
      valorFormatado: divida.saldoFormatado,
      datas: _datasDaDivida(divida),
      textoDeStatus: switch (status) {
        StatusVisual.atrasada => _textoDeAtraso(divida.diasDeAtraso),
        StatusVisual.quitada => 'quitada',
        StatusVisual.emDia => divida.venceEm == null ? 'sem prazo' : 'em dia',
      },
      percentual: divida.percentualPago,
      status: status,
      aberta: _aberta == divida.id,
      pagamentos: [
        for (final pagamento in visiveis)
          (
            valor: pagamento.valorFormatado,
            detalhe: _detalheDoPagamento(pagamento),
            aoDesfazer: _desfazerDe(pagamento),
            realce: _realcado(pagamento, visiveis),
            chave: _chaveDe(pagamento, visiveis),
          ),
      ],
      // `7b` — "Toque numa dívida para ver os pagamentos dela": abre e fecha aqui mesmo.
      // Registrar pagamento é o botão do rodapé, que pergunta de qual dívida abater (`7c`).
      aoTocar: () => setState(() => _aberta = _aberta == divida.id ? null : divida.id),
    );
  }

  Widget _acoes() {
    final tudoQuitado = _status == StatusVisual.quitada;
    return Column(
      children: [
        BotaoMeDeve.primario(
          rotuloForte: true,
          rotulo: 'Registrar pagamento',
          carregando: carregando,
          altura: _alturaDoPrimario,
          aoTocar: tudoQuitado ? null : widget.aoRegistrarPagamento,
        ),
        const SizedBox(height: 10),
        BotaoWhatsApp(aoTocar: widget.aoCobrarNoWhatsApp),
        const SizedBox(height: 10),
        if (!tudoQuitado)
          BotaoDeTexto(
            // "Marcar como quitado" mora sempre neste rodapé (`1h`); com duas ou mais dívidas
            // vira "Marcar tudo como quitado" (`7b`).
            rotulo: _umaDivida ? 'Marcar como quitado' : 'Marcar tudo como quitado',
            cor: context.cores.textoSecundario,
            peso: FontWeight.w600,
            // Enquanto uma ação está em voo o botão não responde, como o primário logo acima:
            // dois toques mandavam duas quitações, e a segunda voltava com "não há nada em
            // aberto para quitar".
            aoTocar: carregando ? null : widget.aoQuitar,
          ),
      ],
    );
  }

  String _datasDaDivida(DividaLida divida) {
    final emprestado = _mesmoDia(divida.emprestadoEm, hoje)
        ? 'hoje, ${_diaEMes(divida.emprestadoEm)}'
        : _diaEMes(divida.emprestadoEm);
    if (divida.venceEm == null) return emprestado;
    return '$emprestado · era pra ${_diaEMes(divida.venceEm!)}';
  }

  String _textoDeAtraso(int dias) => dias == 1 ? '1 dia de atraso' : '$dias dias de atraso';

  bool _mesmoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _diaEMes(DateTime data) =>
      '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}';

  /// "29/07/25" — a data da régua de `27b`, com o ano em dois dígitos.
  String _dataCurta(DateTime data) =>
      '${_diaEMes(data)}/${(data.year % 100).toString().padLeft(2, '0')}';
}
