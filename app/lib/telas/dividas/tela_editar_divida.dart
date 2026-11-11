import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart';

import '../../estado/avisos.dart';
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
    this.pagamento,
  });

  final int valorCentavos;
  final DateTime emprestadoEm;

  /// Texto vazio quer dizer "apagar a observação" — nunca ausente.
  final String descricao;

  final DateTime? venceEm;

  /// Tirar o prazo é diferente de não ter mexido nele.
  final bool limparVencimento;

  /// `11d` — a linha de pagamento que estava aberta quando a pessoa salvou. Nula quando
  /// nenhuma estava.
  final EdicaoDePagamento? pagamento;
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

  final ValueChanged<PagamentoLido> aoRemoverPagamento;

  final String? erroDoServidor;
  final String? campoComErro;
  final bool enviando;

  @override
  State<TelaEditarDivida> createState() => _TelaEditarDividaState();
}

class _TelaEditarDividaState extends State<TelaEditarDivida> {
  final _rolagem = ScrollController();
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
  void didUpdateWidget(TelaEditarDivida anterior) {
    super.didUpdateWidget(anterior);
    // A dívida chegou nova de fora — foi um pagamento removido, ou um registrado. Se a linha
    // que estava aberta não existe mais, o estado dela precisa ir junto: senão o próximo
    // "Salvar alterações" manda corrigir um pagamento apagado, leva 404 e não salva nada.
    final aberta = _editando;
    if (aberta == null) return;
    final aindaExiste = widget.divida.pagamentos.any((p) => p.id == aberta && !p.desfeito);
    if (aindaExiste) return;
    _valorDoPagamento?.dispose();
    _valorDoPagamento = null;
    _dataDoPagamento = null;
    _editando = null;
  }

  @override
  void dispose() {
    _rolagem.dispose();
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
    // RN-110 — o backend é a autoridade; isto aqui só evita uma ida à rede para avisar o
    // óbvio. Com uma linha de pagamento aberta o total ainda vai mudar, e julgar pelo antigo
    // recusava localmente uma combinação que o servidor aceitaria.
    if (_editando == null && centavos < widget.divida.totalPagoCentavos) {
      setState(() => _erroDoValor = 'Já recebeu ${widget.divida.totalPagoFormatado} desta dívida');
      return;
    }
    setState(() => _erroDoValor = null);

    // A linha de pagamento aberta vai junto: `11d` tem um ponto de confirmação só, e é este.
    final controlador = _valorDoPagamento;
    final quando = _dataDoPagamento;
    final aberta = _editando;
    widget.aoSalvar(
      DadosDaEdicao(
        pagamento: (aberta == null || controlador == null || quando == null)
            ? null
            : EdicaoDePagamento(id: aberta, valorCentavos: controlador.centavos, pagoEm: quando),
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

    // A linha aberta é mais alta que a fechada: quem tocou em "Editar" no fim da lista precisa
    // ver as caixas que acabaram de nascer, e não o topo do formulário. A lista sempre tem
    // clientes aqui — o toque veio de dentro dela.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _rolagem.animateTo(
        _rolagem.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    });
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
          // `28a` — 14 no topo, e 10 aqui porque a linha do cabeçalho mede 48 para o alvo de
          // toque: os 4 que sobram acima do disco de 40 são parte desses 14.
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CabecalhoDeTela(titulo: 'Editar dívida', aoVoltar: widget.aoVoltar),
              const SizedBox(height: Medidas.espaco16),
              // Tudo rola junto — inclusive a pessoa e a lista de pagamentos. Sem isto os dois
              // botões do rodapé eram espremidos quando a dívida tinha muitos pagamentos.
              Expanded(
                child: ListView(
                  controller: _rolagem,
                  // A lista termina num rodapé fixo de dois botões. Sem folga, o último item —
                  // que é a linha de pagamento aberta em edição — fica atrás dele, e "Remover"
                  // e "Pronto" não têm como ser alcançados.
                  padding: const EdgeInsets.only(bottom: Medidas.espaco16),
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
                      // Alinhadas pelo **topo**: pela base, o campo sem erro descia até a altura da
                      // mensagem do outro — 42dp de desalinho no caminho mais comum das duas
                      // telas. O que fazia as molduras nascerem tortas era o rótulo quebrando em
                      // duas linhas, e quem resolve isso é o rótulo, que agora encolhe.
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
                            // Sem isto, um prazo posto por engano ficava para sempre: o campo
                            // só sabia trocar de data, nunca esvaziar.
                            aoLimpar: _venceEm == null
                                ? null
                                : () => setState(() => _venceEm = null),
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
                      // `28a` — duas linhas: numa só, "reforma inteira da casa, material e mão
                      // de obra" terminava em "…material e mã".
                      linhas: 2,
                      maximoDeCaracteres: 120,
                      erro: widget.campoComErro == 'descricao' ? widget.erroDoServidor : null,
                    ),
                    const SizedBox(height: Medidas.espaco16),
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
              ReservaDoAviso(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BotaoMeDeve.primario(
                      rotuloForte: true,
                      rotulo: 'Salvar alterações',
                      carregando: widget.enviando,
                      aoTocar: _salvar,
                    ),
                    const SizedBox(height: Medidas.espaco8),
                    Center(
                      child: BotaoDeTexto(
                        rotulo: 'Apagar esta dívida',
                        cor: context.cores.erro,
                        // Com o "Salvar" em voo, apagar corria contra ele: os dois mexem na
                        // mesma dívida, e os dois fecham a tela.
                        aoTocar: widget.enviando ? null : widget.aoApagar,
                      ),
                    ),
                  ],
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
            foraDaLista: true,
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
          AcaoDeLinha(
            rotulo: 'Trocar',
            aoTocar: widget.aoTrocarPessoa,
            desabilitada: widget.enviando,
          ),
        ],
      ),
    );
  }

  /// "já recebeu R$ 150,00 · faltam R$ 450,00" — o que o valor emprestado não conta sozinho.
  Widget _apoioDoValor(BuildContext context) {
    if (widget.divida.totalPagoCentavos == 0) {
      return Text('nada recebido ainda', style: Tipos.minimo.copyWith(color: context.cores.dica));
    }
    return Text(
      'já recebeu ${widget.divida.totalPagoFormatado} · '
      'faltam ${widget.divida.saldoFormatado}',
      style: Tipos.minimo.copyWith(color: context.cores.dica),
    );
  }

  Widget _pagamentos(BuildContext context) {
    final linhas = widget.divida.pagamentos.where((p) => !p.desfeito).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // `28a` — "Pagamentos", e não "Pagamentos registrados": o rótulo comprido comia a
            // contagem, e era ele que sobrava para encurtar. Nenhum dado trunca aqui — o número
            // é o que a pessoa veio conferir.
            //
            // O par vai dentro de um `Expanded`, e não com um `Spacer` ao lado: `Spacer` é
            // flexível como a ação, os dois dividiam o espaço livre em partes iguais e o alvo
            // de "+ Registrar" ficava com 47dp.
            Expanded(
              // `Wrap`, e não `Row`: quando a fonte do sistema cresce, a contagem desce de
              // linha em vez de ser cortada. `t27` é explícito — se faltar largura, encurte o
              // rótulo ou desça o valor de linha, nunca corte o número.
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Medidas.espaco8,
                children: [
                  Text(
                    'Pagamentos',
                    style: Tipos.rotuloDeSecao.copyWith(color: context.cores.textoSecundario),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${linhas.length} · ${widget.divida.totalPagoFormatado}',
                    style: Tipos.minimo.copyWith(color: context.cores.dica),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
            AcaoDeLinha(
              rotulo: '+ Registrar',
              aoTocar: widget.aoRegistrarPagamento,
              desabilitada: widget.enviando,
            ),
          ],
        ),
        const SizedBox(height: Medidas.espaco8),
        if (linhas.isEmpty)
          Text(
            'Nada recebido desta dívida ainda',
            style: Tipos.minimo.copyWith(color: context.cores.dica),
          )
        else
          for (final pagamento in linhas) ...[
            if (pagamento.id == _editando)
              _LinhaEmEdicao(
                valor: _valorDoPagamento!,
                data: _curta(_dataDoPagamento!),
                aoEscolherData: _escolherDataDoPagamento,
                aoRemover: () => widget.aoRemoverPagamento(pagamento),
                enviando: widget.enviando,
              )
            else
              _LinhaFechada(
                pagamento: pagamento,
                data: _comoData(pagamento.pagoEm),
                aoEditar: () => _abrirEdicaoDe(pagamento),
                enviando: widget.enviando,
              ),
            const SizedBox(height: Medidas.espaco8),
          ],
      ],
    );
  }

  /// `11d` — a data do pagamento é dia/mês: "12/07", ou "Hoje, 27/08" quando é hoje. O ano
  /// não cabe na caixa ao lado do valor, e numa linha de histórico ele não acrescenta nada.
  String _curta(DateTime data) {
    final dia = data.day.toString().padLeft(2, '0');
    final mes = data.month.toString().padLeft(2, '0');
    final hoje = widget.hoje;
    final ehHoje = data.year == hoje.year && data.month == hoje.month && data.day == hoje.day;
    return ehHoje ? 'Hoje, $dia/$mes' : '$dia/$mes';
  }

  String _comoData(DateTime data) {
    final dia = data.day.toString().padLeft(2, '0');
    final mes = data.month.toString().padLeft(2, '0');
    return '$dia/$mes/${data.year}';
  }
}

/// Uma linha do histórico, fechada: "R$ 30,00 · 05/05/2025" e a saída para editar.
class _LinhaFechada extends StatelessWidget {
  const _LinhaFechada({
    required this.pagamento,
    required this.data,
    required this.aoEditar,
    required this.enviando,
  });

  final PagamentoLido pagamento;
  final String data;
  final VoidCallback aoEditar;
  final bool enviando;

  @override
  Widget build(BuildContext context) {
    return Container(
      // Altura em vez de padding: `28a` desenha a linha fechada com 52, e dentro dela mora um
      // alvo de toque de 48 ("Editar"). Com padding vertical, os dois se somavam e a linha ia a
      // 73; com a altura mínima, o alvo cabe e a linha fica no tamanho do desenho.
      // 52 cheios: o `ConstrainedBox` que o `Container` monta fica **por fora** da borda, então
      // descontar a borda aqui tirava 3dp da linha que `28a` desenha.
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: Medidas.raioCampoBorda,
        border: Border.all(color: context.cores.divisor, width: Medidas.bordaCampoRepouso),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              // `11d` — o valor é o que se lê primeiro; a data e a origem são apoio, num tom
              // e num tamanho abaixo. RN-115 — a origem aparece sempre: um valor que a pessoa
              // não reconhece é diferente de um que o Téo ouviu errado.
              TextSpan(
                style: Tipos.valorDaLinha,
                children: [
                  TextSpan(text: pagamento.valorFormatado),
                  TextSpan(
                    // RN-115 — "pelo Téo" aparece; "à mão" não. O padrão é a pessoa mesma ter
                    // registrado, e escrever isso em toda linha empurrava a data para fora
                    // ("05/05…"), que é justamente o dado que se vem conferir aqui. O que a
                    // regra protege é reconhecer o que o Téo lançou, e isso continua escrito.
                    text: pagamento.origem == 'teo' ? ' · $data · pelo Téo' : ' · $data',
                    style: Tipos.apoioDaLinha.copyWith(color: context.cores.textoSecundario),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 4),
          AcaoDeLinha(rotulo: 'Editar', aoTocar: aoEditar, desabilitada: enviando),
        ],
      ),
    );
  }
}

/// A mesma linha, aberta: valor, data e "Remover", tudo numa linha só (`11d`).
///
/// Não há botão de confirmar aqui: quem confirma é "Salvar alterações", no rodapé. Um segundo
/// ponto de confirmação dentro da linha faria a tela ter duas ideias de "pronto".
class _LinhaEmEdicao extends StatelessWidget {
  const _LinhaEmEdicao({
    required this.valor,
    required this.data,
    required this.aoEscolherData,
    required this.aoRemover,
    required this.enviando,
  });

  final ControladorDeDinheiro valor;
  final String data;
  final VoidCallback aoEscolherData;
  final VoidCallback aoRemover;
  final bool enviando;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: Medidas.raioCampoBorda,
        border: Border.all(color: context.cores.acao, width: Medidas.bordaCampoFoco),
      ),
      child: Row(
        children: [
          // O valor tem a largura que precisa; a data fica com o resto (`11d`).
          // As caixas de dentro da linha são menores que as do formulário: `11d` desenha
          // raio 12, padding 9/10, valor 16/800 e data 14/600. Elas dividem o espaço em vez de
          // o valor ter largura fixa: com a fonte grande do sistema, "R$ 1.234,56" estourava
          // a linha para fora da tela.
          Expanded(flex: 5, child: CampoDeDinheiro(controlador: valor, naLinha: true)),
          const SizedBox(width: Medidas.espaco8),
          Expanded(
            flex: 4,
            child: CampoDeData(texto: data, aoTocar: aoEscolherData, naLinha: true),
          ),
          const SizedBox(width: Medidas.espaco8),
          // A ação sai do rateio: dividindo o espaço com os dois campos, "Remover" chegava a
          // caber em "Re" — e `t27` é explícito, quem cede largura é o rótulo, nunca o dado.
          // Aqui o rótulo é a ação, então ela reserva o que precisa e os campos ficam com o
          // resto.
          AcaoDeLinha(
            rotulo: 'Remover',
            aoTocar: aoRemover,
            destrutiva: true,
            desabilitada: enviando,
          ),
        ],
      ),
    );
  }
}
