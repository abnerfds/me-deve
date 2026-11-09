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

  @override
  State<TelaDetalhe> createState() => _TelaDetalheState();
}

class _TelaDetalheState extends State<TelaDetalhe> {
  /// Qual dívida está aberta em `7b`. Nula quando nenhuma foi tocada ainda.
  String? _aberta;

  DetalheDoDevedor get devedor => widget.devedor;
  DateTime get hoje => widget.hoje;
  bool get carregando => widget.carregando;

  bool get _umaDivida => devedor.dividas.length == 1;

  StatusVisual get _status => statusDoTexto(devedor.status);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cores.fundo,
      body: SafeArea(
        child: Padding(
          // `27b` — 14 no topo e 18 no pé no artboard. O topo entra como 10 porque a linha do
          // cabeçalho mede 48 para o alvo de toque, e os 4 que sobram acima do disco de 40 são
          // parte desses 14.
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CabecalhoDoDevedor(
                nome: devedor.nome,
                inicial: devedor.inicial,
                resumo: _resumo(),
                resumoNeutro: !_umaDivida,
                status: _status,
                aoVoltar: widget.aoVoltar,
                aoAbrirMenu: widget.aoAbrirMenu,
              ),
              const SizedBox(height: 14),
              // O cartão de saldo e a lista moram na **mesma** área rolável. Com a fonte grande
              // do sistema (1,3×), cabeçalho + cartão + rodapé de ações passavam dos 880 da tela
              // e o "Marcar como quitado" — a ação de RN-055 — ficava inteiro abaixo da borda,
              // sem rolagem que o alcançasse.
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    // `47a` — 14 abaixo do nome e 12 acima do cartão. Mora na lista que rola, e
                    // não fixa acima dela: com a fonte grande, cada linha fixa a mais empurrava o
                    // rodapé de ações para fora da tela.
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
              const SizedBox(height: 14),
              // O aviso de "Desfazer" sobe acima destes botões, em vez de cobrir o de quitar.
              ReservaDoAviso(child: _acoes()),
            ],
          ),
        ),
      ),
    );
  }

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
        switch (acompanhamento) {
          EstadoDoAcompanhamento(:final encerradoNome?, :final encerradoEm?) =>
            '$encerradoNome não acompanha mais desde ${dia(encerradoEm)}',
          EstadoDoAcompanhamento(:final ultimoConviteExpirouEm?) =>
            'O último convite expirou em ${dia(ultimoConviteExpirouEm)}',
          _ => 'A pessoa passa a ver estas dívidas no app, sem mexer',
        },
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
            valorFormatado: pagamento.valorFormatado,
            detalhe: '${_diaEMes(pagamento.pagoEm)} · sobrou ${pagamento.saldoAposFormatado}',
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
    return LinhaDeDivida(
      titulo: divida.descricao?.isNotEmpty == true ? divida.descricao! : 'Sem observação',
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
        for (final pagamento in divida.pagamentos.where((p) => !p.desfeito))
          (
            valor: pagamento.valorFormatado,
            detalhe: '${_diaEMes(pagamento.pagoEm)} · sobrou ${pagamento.saldoAposFormatado}',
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
          altura: 58,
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
