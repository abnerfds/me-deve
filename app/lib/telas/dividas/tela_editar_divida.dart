import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/formulario.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import 'tela_nova_divida.dart' show ehOValor;

/// O que a edição devolve. Só o que mudou vai para a API.
class DadosDaEdicao {
  const DadosDaEdicao({
    required this.valorCentavos,
    required this.emprestadoEm,
    required this.descricao,
    this.venceEm,
    this.limparVencimento = false,
  });

  final int valorCentavos;
  final DateTime emprestadoEm;

  /// Texto vazio quer dizer "apagar a observação" — nunca ausente.
  final String descricao;

  final DateTime? venceEm;

  /// Tirar o prazo é diferente de não ter mexido nele.
  final bool limparVencimento;
}

/// Um pagamento sendo corrigido na própria linha (`11d`, RN-113).
class EdicaoDePagamento {
  const EdicaoDePagamento({required this.id, required this.valorCentavos, required this.pagoEm});

  final String id;
  final int valorCentavos;
  final DateTime pagoEm;
}

/// `11d` — Editar dívida. Vem do menu "⋯" (`4e`).
///
/// Tudo o que a dívida tem se corrige aqui, e nada abre um segundo nível: a pessoa troca no
/// cartão do topo, e cada pagamento se edita na linha em que já está. O que se cria, se edita.
class TelaEditarDivida extends StatefulWidget {
  const TelaEditarDivida({
    required this.devedor,
    required this.divida,
    required this.hoje,
    required this.aoSalvar,
    required this.aoApagar,
    required this.aoVoltar,
    required this.aoEscolherData,
    required this.aoTrocarPessoa,
    required this.aoRegistrarPagamento,
    required this.aoSalvarPagamento,
    required this.aoRemoverPagamento,
    this.erroDoServidor,
    this.campoComErro,
    this.enviando = false,
    super.key,
  });

  final DetalheDoDevedor devedor;
  final DividaLida divida;

  /// Injetado — a tela não lê o relógio (RN-061).
  final DateTime hoje;

  final ValueChanged<DadosDaEdicao> aoSalvar;
  final VoidCallback aoApagar;
  final VoidCallback aoVoltar;
  final Future<DateTime?> Function(DateTime atual, DateTime primeira, DateTime ultima)
  aoEscolherData;

  /// `11d` — "Trocar" move a dívida para outra pessoa (RN-111).
  final VoidCallback aoTrocarPessoa;

  /// "+ Registrar" — o mesmo caminho de `1i`, aberto de dentro da edição.
  final VoidCallback aoRegistrarPagamento;

  final ValueChanged<EdicaoDePagamento> aoSalvarPagamento;
  final ValueChanged<PagamentoLido> aoRemoverPagamento;

  final String? erroDoServidor;
  final String? campoComErro;
  final bool enviando;

  @override
  State<TelaEditarDivida> createState() => _TelaEditarDividaState();
}

class _TelaEditarDividaState extends State<TelaEditarDivida> {
  late final _valor = ControladorDeDinheiro(centavos: widget.divida.valorCentavos);
  late final _descricao = TextEditingController(text: widget.divida.descricao ?? '');
  late DateTime _emprestadoEm = widget.divida.emprestadoEm;
  late DateTime? _venceEm = widget.divida.venceEm;
  String? _erroDoValor;

  /// Qual linha de pagamento está aberta em edição. Uma por vez.
  String? _editando;
  ControladorDeDinheiro? _valorDoPagamento;
  DateTime? _dataDoPagamento;

  @override
  void dispose() {
    _valor.dispose();
    _descricao.dispose();
    _valorDoPagamento?.dispose();
    super.dispose();
  }

  void _salvar() {
    final centavos = _valor.centavos;
    if (centavos <= 0) {
      setState(() => _erroDoValor = 'Digite um valor maior que zero');
      return;
    }
    // RN-110 — o backend é a autoridade; isto aqui só evita uma ida à rede para avisar o óbvio.
    if (centavos < widget.divida.totalPagoCentavos) {
      setState(() => _erroDoValor = 'Já recebeu ${widget.divida.totalPagoFormatado} desta dívida');
      return;
    }
    setState(() => _erroDoValor = null);

    widget.aoSalvar(
      DadosDaEdicao(
        valorCentavos: centavos,
        emprestadoEm: _emprestadoEm,
        // Vazio vai como texto vazio, não como ausente: `11d` manda os campos de uma vez, e
        // mandar nulo era o mesmo que "não mexi" — não havia como apagar uma observação.
        descricao: _descricao.text.trim(),
        venceEm: _venceEm,
        limparVencimento: _venceEm == null && widget.divida.venceEm != null,
      ),
    );
  }

  /// O erro do servidor que não pertence a nenhum campo desta tela.
  String? get _erroSemCampo {
    final erro = widget.erroDoServidor;
    if (erro == null) return null;
    const daTela = {'valor', 'valor_centavos', 'emprestado_em', 'vence_em', 'descricao'};
    return daTela.contains(widget.campoComErro) ? null : erro;
  }

  Future<void> _escolherEmprestimo() async {
    final escolhida = await widget.aoEscolherData(
      _emprestadoEm,
      DateTime(widget.hoje.year - 5),
      widget.hoje,
    );
    if (escolhida != null) setState(() => _emprestadoEm = escolhida);
  }

  Future<void> _escolherVencimento() async {
    final escolhida = await widget.aoEscolherData(
      _venceEm ?? widget.hoje,
      _emprestadoEm,
      DateTime(widget.hoje.year + 5),
    );
    if (escolhida != null) setState(() => _venceEm = escolhida);
  }

  void _abrirEdicaoDe(PagamentoLido pagamento) {
    setState(() {
      _valorDoPagamento?.dispose();
      _editando = pagamento.id;
      _valorDoPagamento = ControladorDeDinheiro(centavos: pagamento.valorCentavos);
      _dataDoPagamento = pagamento.pagoEm;
    });
  }

  void _fecharEdicao() {
    setState(() {
      _valorDoPagamento?.dispose();
      _valorDoPagamento = null;
      _editando = null;
      _dataDoPagamento = null;
    });
  }

  /// O valor e a data vêm de quem desenha a linha aberta: lá eles existem por construção, e
  /// aqui uma guarda contra nulo seria um caminho que nenhum toque alcança.
  void _salvarPagamento(PagamentoLido pagamento, ControladorDeDinheiro valor, DateTime data) {
    widget.aoSalvarPagamento(
      EdicaoDePagamento(id: pagamento.id, valorCentavos: valor.centavos, pagoEm: data),
    );
    _fecharEdicao();
  }

  Future<void> _escolherDataDoPagamento() async {
    final escolhida = await widget.aoEscolherData(
      _dataDoPagamento ?? widget.hoje,
      _emprestadoEm,
      widget.hoje,
    );
    if (escolhida != null) setState(() => _dataDoPagamento = escolhida);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cores.superficie,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CabecalhoDeTela(titulo: 'Editar dívida', aoVoltar: widget.aoVoltar, compacto: true),
              const SizedBox(height: Medidas.espaco16),
              // Tudo rola junto — inclusive a pessoa e a lista de pagamentos. Sem isto os dois
              // botões do rodapé eram espremidos quando a dívida tinha muitos pagamentos.
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _pessoa(),
                    const SizedBox(height: Medidas.espaco16),
                    CampoDeDinheiro(
                      // `11d` — o que foi emprestado, não o que falta: o saldo é derivado, e
                      // editar um número derivado deixaria a pessoa corrigindo a conta errada.
                      rotulo: 'Quanto emprestei?',
                      controlador: _valor,
                      paraEditar: true,
                      erro:
                          _erroDoValor ??
                          (ehOValor(widget.campoComErro) ? widget.erroDoServidor : null),
                    ),
                    const SizedBox(height: Medidas.espaco8),
                    _apoioDoValor(context),
                    const SizedBox(height: Medidas.espaco16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: CampoDeData(
                            rotulo: 'Quando emprestei',
                            texto: _comoData(_emprestadoEm),
                            aoTocar: _escolherEmprestimo,
                            paraEditar: true,
                            erro: widget.campoComErro == 'emprestado_em'
                                ? widget.erroDoServidor
                                : null,
                          ),
                        ),
                        const SizedBox(width: Medidas.espaco8),
                        Expanded(
                          child: CampoDeData(
                            rotulo: 'Vai pagar até',
                            texto: _venceEm == null ? 'Escolher data' : _comoData(_venceEm!),
                            vazio: _venceEm == null,
                            aoTocar: _escolherVencimento,
                            paraEditar: true,
                            erro: widget.campoComErro == 'vence_em' ? widget.erroDoServidor : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Medidas.espaco16),
                    CampoDeTexto(
                      rotulo: 'Observação',
                      controlador: _descricao,
                      dica: 'Pra que foi o dinheiro',
                      paraEditar: true,
                      maximoDeCaracteres: 120,
                      erro: widget.campoComErro == 'descricao' ? widget.erroDoServidor : null,
                    ),
                    const SizedBox(height: Medidas.espaco24),
                    _pagamentos(context),
                  ],
                ),
              ),
              // O que não couber em nenhum campo — falta de internet, uma regra nova — fica
              // colado no rodapé, e não no fim da lista: com muitos pagamentos ele nasceria
              // fora da tela, e a pessoa só veria o botão parar de girar.
              if (_erroSemCampo != null) ...[
                const SizedBox(height: Medidas.espaco12),
                ErroDeCampo(_erroSemCampo!),
              ],
              const SizedBox(height: Medidas.espaco16),
              BotaoMeDeve.primario(
                rotulo: 'Salvar alterações',
                carregando: widget.enviando,
                aoTocar: _salvar,
              ),
              const SizedBox(height: Medidas.espaco8),
              Center(
                child: BotaoDeTexto(
                  rotulo: 'Apagar esta dívida',
                  cor: context.cores.erro,
                  aoTocar: widget.aoApagar,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// `11d` — a pessoa, com a saída para trocá-la (RN-111).
  Widget _pessoa() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: context.cores.fundo, borderRadius: Medidas.raioCampoBorda),
      child: Row(
        children: [
          Avatar(
            inicial: widget.devedor.inicial,
            status: statusDoTexto(widget.devedor.status),
            lado: 34,
            // `11d` — 14, como em `7a`: a proporção do card de 46 daria 13,3 aqui.
            tamanhoDaInicial: 14,
          ),
          const SizedBox(width: Medidas.espaco8),
          Expanded(
            child: Text(
              widget.devedor.nome,
              style: Tipos.nomeFixo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: Medidas.espaco8),
          AcaoDeLinha(rotulo: 'Trocar', aoTocar: widget.aoTrocarPessoa),
        ],
      ),
    );
  }

  /// "já recebeu R$ 150,00 · faltam R$ 450,00" — o que o valor emprestado não conta sozinho.
  Widget _apoioDoValor(BuildContext context) {
    if (widget.divida.totalPagoCentavos == 0) {
      return Text('nada recebido ainda', style: Tipos.minimo);
    }
    return Text(
      'já recebeu ${widget.divida.totalPagoFormatado} · '
      'faltam ${widget.divida.saldoFormatado}',
      style: Tipos.minimo,
    );
  }

  Widget _pagamentos(BuildContext context) {
    final linhas = widget.divida.pagamentos.where((p) => !p.desfeito).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // O título encolhe antes do contador e da ação: com a fonte grande do sistema os
            // três juntos passam da largura da tela.
            Flexible(
              child: Text(
                'Pagamentos registrados',
                style: Tipos.rotuloDeSecao,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: Medidas.espaco8),
            Flexible(
              child: Text(
                '${linhas.length} · ${widget.divida.totalPagoFormatado}',
                style: Tipos.minimo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Spacer(),
            AcaoDeLinha(rotulo: '+ Registrar', aoTocar: widget.aoRegistrarPagamento),
          ],
        ),
        const SizedBox(height: Medidas.espaco8),
        if (linhas.isEmpty)
          Text('Nada recebido desta dívida ainda', style: Tipos.minimo)
        else
          for (final pagamento in linhas) ...[
            if (pagamento.id == _editando)
              _LinhaEmEdicao(
                valor: _valorDoPagamento!,
                data: _comoData(_dataDoPagamento!),
                aoEscolherData: _escolherDataDoPagamento,
                aoRemover: () => widget.aoRemoverPagamento(pagamento),
                aoConfirmar: () =>
                    _salvarPagamento(pagamento, _valorDoPagamento!, _dataDoPagamento!),
              )
            else
              _LinhaFechada(
                pagamento: pagamento,
                data: _comoData(pagamento.pagoEm),
                aoEditar: () => _abrirEdicaoDe(pagamento),
              ),
            const SizedBox(height: Medidas.espaco8),
          ],
      ],
    );
  }

  String _comoData(DateTime data) {
    final dia = data.day.toString().padLeft(2, '0');
    final mes = data.month.toString().padLeft(2, '0');
    return '$dia/$mes/${data.year}';
  }
}

/// Uma linha do histórico, fechada: "R$ 30,00 · 12/07 · à mão" e a saída para editar.
class _LinhaFechada extends StatelessWidget {
  const _LinhaFechada({required this.pagamento, required this.data, required this.aoEditar});

  final PagamentoLido pagamento;
  final String data;
  final VoidCallback aoEditar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        borderRadius: Medidas.raioCampoBorda,
        border: Border.all(color: context.cores.divisor, width: Medidas.bordaCampoRepouso),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              // RN-115 — a origem aparece sempre: um valor que a pessoa não reconhece é
              // diferente de um que o Téo ouviu errado.
              '${pagamento.valorFormatado} · $data · '
              '${pagamento.origem == 'teo' ? 'pelo Téo' : 'à mão'}',
              style: Tipos.corpoDeLinha,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: Medidas.espaco8),
          AcaoDeLinha(rotulo: 'Editar', aoTocar: aoEditar),
        ],
      ),
    );
  }
}

/// A mesma linha, aberta: valor, data e "Remover", sem sair da tela (`11d`).
class _LinhaEmEdicao extends StatelessWidget {
  const _LinhaEmEdicao({
    required this.valor,
    required this.data,
    required this.aoEscolherData,
    required this.aoRemover,
    required this.aoConfirmar,
  });

  final ControladorDeDinheiro valor;
  final String data;
  final VoidCallback aoEscolherData;
  final VoidCallback aoRemover;
  final VoidCallback aoConfirmar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: Medidas.raioCampoBorda,
        border: Border.all(color: context.cores.acao, width: Medidas.bordaCampoFoco),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: CampoDeDinheiro(controlador: valor, paraEditar: true)),
              const SizedBox(width: Medidas.espaco8),
              Expanded(
                child: CampoDeData(texto: data, aoTocar: aoEscolherData, paraEditar: true),
              ),
            ],
          ),
          const SizedBox(height: Medidas.espaco8),
          Row(
            children: [
              AcaoDeLinha(rotulo: 'Remover', aoTocar: aoRemover, destrutiva: true),
              const Spacer(),
              AcaoDeLinha(rotulo: 'Pronto', aoTocar: aoConfirmar),
            ],
          ),
        ],
      ),
    );
  }
}
