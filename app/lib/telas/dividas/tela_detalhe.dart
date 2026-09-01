import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart';

import '../../dados/dinheiro.dart';
import '../../design/componentes/botoes.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/detalhe.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// Detalhe do devedor — `1h` com uma dívida, `7b` com duas ou mais.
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
      backgroundColor: Cores.fundo,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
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
              const SizedBox(height: Medidas.espaco12),
              _cartaoDeSaldo(),
              const SizedBox(height: Medidas.espaco12),
              Expanded(child: _umaDivida ? _historico() : _listaDeDividas()),
              const SizedBox(height: Medidas.espaco12),
              _acoes(),
            ],
          ),
        ),
      ),
    );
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
      StatusVisual.emDia =>
        divida.venceEm == null
            ? 'Em dia · sem data combinada'
            : 'Em dia · até ${_diaEMes(divida.venceEm!)}',
    };
  }

  Widget _cartaoDeSaldo() {
    final atrasado = _status == StatusVisual.atrasada;
    return CartaoDeSaldo(
      rotulo: _umaDivida ? 'Falta receber' : 'Falta receber no total',
      respiroDaBarra: _umaDivida ? 14 : 12,
      valorFormatado: devedor.totalAbertoFormatado,
      percentual: devedor.percentualPago,
      status: _status,
      pilulaDeAtraso: atrasado && _umaDivida ? _textoDeAtraso(devedor.diasDeAtraso) : null,
      legendaEsquerda: _umaDivida
          ? 'pagou ${_compacto(devedor.totalPagoFormatado)} (${devedor.percentualPago}%)'
          : 'pagou ${_compacto(devedor.totalPagoFormatado)}',
      legendaDireita: _umaDivida
          ? 'de ${_compacto(devedor.totalEmprestadoFormatado)}'
          : 'de ${_compacto(devedor.totalEmprestadoFormatado)} emprestados',
      datas: _umaDivida ? _regua() : null,
    );
  }

  List<DataDoDetalhe> _regua() {
    final divida = devedor.dividas.first;
    final pagamentos = divida.pagamentos.where((p) => !p.desfeito).toList();
    return [
      DataDoDetalhe(rotulo: 'EMPRESTADO', valor: _diaEMes(divida.emprestadoEm)),
      DataDoDetalhe(
        rotulo: 'COMBINADO',
        valor: divida.venceEm == null ? '—' : _diaEMes(divida.venceEm!),
        emAtraso: statusDoTexto(divida.status) == StatusVisual.atrasada,
      ),
      DataDoDetalhe(
        rotulo: 'ÚLTIMO PGTO.',
        valor: pagamentos.isEmpty ? '—' : _diaEMes(pagamentos.first.pagoEm),
      ),
    ];
  }

  Widget _historico() {
    final divida = devedor.dividas.first;
    final pagamentos = divida.pagamentos.where((p) => !p.desfeito).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Pagamentos', style: Tipos.tituloDaLista),
        const SizedBox(height: Medidas.espaco8),
        Expanded(
          // A observação anda **com** a lista, não depois dela: fora do `ListView`, o `Expanded`
          // comia toda a folga e empurrava a caixa para a base da tela — em `1h` sobravam uns
          // 200dp entre o último pagamento e "Obs.:". O desenho a põe 10 abaixo do último
          // pagamento, com o vazio embaixo.
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              if (pagamentos.isEmpty)
                Text('Nenhum pagamento ainda.', style: Tipos.status.copyWith(color: Cores.dica))
              else
                for (final (indice, pagamento) in pagamentos.indexed) ...[
                  if (indice > 0) const SizedBox(height: Medidas.espaco8),
                  LinhaDePagamento(
                    valorFormatado: pagamento.valorFormatado,
                    detalhe:
                        '${_diaEMes(pagamento.pagoEm)} · ficou faltando '
                        '${_compacto(pagamento.saldoAposFormatado)}',
                  ),
                ],
              if (divida.descricao != null && divida.descricao!.isNotEmpty) ...[
                const SizedBox(height: 10),
                CaixaDeObservacao(texto: divida.descricao!),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _listaDeDividas() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Dívidas (${devedor.dividas.length})', style: Tipos.tituloDaLista),
        const SizedBox(height: Medidas.espaco8),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.zero,
            itemCount: devedor.dividas.length,
            separatorBuilder: (_, __) => const SizedBox(height: Medidas.espaco8),
            itemBuilder: (context, indice) {
              final divida = devedor.dividas[indice];
              final status = statusDoTexto(divida.status);
              return LinhaDeDivida(
                titulo: divida.descricao?.isNotEmpty == true ? divida.descricao! : 'Sem observação',
                valorFormatado: divida.saldoFormatado,
                datas: _datasDaDivida(divida),
                textoDeStatus: switch (status) {
                  StatusVisual.atrasada => _textoDeAtraso(divida.diasDeAtraso),
                  StatusVisual.quitada => 'quitada',
                  StatusVisual.emDia => 'em dia',
                },
                percentual: divida.percentualPago,
                status: status,
                aberta: _aberta == divida.id,
                pagamentos: [
                  for (final pagamento in divida.pagamentos.where((p) => !p.desfeito))
                    (
                      valor: pagamento.valorFormatado,
                      detalhe:
                          '${_diaEMes(pagamento.pagoEm)} · ficou faltando '
                          '${_compacto(pagamento.saldoAposFormatado)}',
                    ),
                ],
                // `7b` — "Toque numa dívida para ver os pagamentos dela": abre e fecha aqui
                // mesmo. Registrar pagamento é o botão do rodapé, que pergunta de qual dívida
                // abater (`7c`).
                aoTocar: () => setState(() => _aberta = _aberta == divida.id ? null : divida.id),
              );
            },
          ),
        ),
        const SizedBox(height: Medidas.espaco8),
        Text('Toque numa dívida para ver os pagamentos dela', style: Tipos.minimo),
      ],
    );
  }

  Widget _acoes() {
    final tudoQuitado = _status == StatusVisual.quitada;
    return Column(
      children: [
        BotaoMeDeve.primario(
          rotulo: 'Registrar pagamento',
          carregando: carregando,
          altura: 58,
          aoTocar: tudoQuitado ? null : widget.aoRegistrarPagamento,
        ),
        const SizedBox(height: Medidas.espaco8),
        BotaoWhatsApp(aoTocar: widget.aoCobrarNoWhatsApp),
        const SizedBox(height: Medidas.espaco8),
        if (!tudoQuitado)
          BotaoDeTexto(
            // "Marcar como quitado" mora sempre neste rodapé (`1h`); com duas ou mais dívidas
            // vira "Marcar tudo como quitado" (`7b`).
            rotulo: _umaDivida ? 'Marcar como quitado' : 'Marcar tudo como quitado',
            cor: Cores.textoSecundario,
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

  /// "R$ 150,00" vira "R$ 150" nos textos corridos do detalhe.
  String _compacto(String formatado) => compactarDinheiro(formatado);
}
