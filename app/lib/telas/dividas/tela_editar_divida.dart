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
  });

  final int valorCentavos;
  final DateTime emprestadoEm;

  /// Texto vazio quer dizer "apagar a observação" — nunca ausente.
  final String descricao;
}

/// `11d` — Editar dívida. Vem do menu "⋯" (`4e`).
///
/// A pessoa **não muda** (RN-111): ela aparece num cartão fixo no topo, com o aviso explícito.
/// Baixar o valor abaixo do que já foi pago é recusado com a mensagem de RN-110.
class TelaEditarDivida extends StatefulWidget {
  const TelaEditarDivida({
    required this.devedor,
    required this.divida,
    required this.hoje,
    required this.aoSalvar,
    required this.aoApagar,
    required this.aoVoltar,
    required this.aoEscolherData,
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
  String? _erroDoValor;

  @override
  void dispose() {
    _valor.dispose();
    _descricao.dispose();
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
        // Vazio vai como texto vazio, não como ausente: `11d` manda os três campos de uma vez,
        // e mandar nulo era o mesmo que "não mexi" — não havia como apagar uma observação.
        descricao: _descricao.text.trim(),
      ),
    );
  }

  /// O erro do servidor que não pertence a nenhum dos três campos desta tela.
  String? get _erroSemCampo {
    final erro = widget.erroDoServidor;
    if (erro == null) return null;
    const daTela = {'valor', 'valor_centavos', 'emprestado_em', 'descricao'};
    return daTela.contains(widget.campoComErro) ? null : erro;
  }

  Future<void> _escolherData() async {
    final escolhida = await widget.aoEscolherData(
      _emprestadoEm,
      DateTime(widget.hoje.year - 5),
      widget.hoje,
    );
    if (escolhida != null) setState(() => _emprestadoEm = escolhida);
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
              _pessoaFixa(),
              const SizedBox(height: Medidas.espaco16),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    CampoDeDinheiro(
                      rotulo: 'Quanto?',
                      controlador: _valor,
                      paraEditar: true,
                      erro:
                          _erroDoValor ??
                          (ehOValor(widget.campoComErro) ? widget.erroDoServidor : null),
                    ),
                    const SizedBox(height: Medidas.espaco16),
                    CampoDeData(
                      rotulo: 'Quando emprestei',
                      texto: _textoDaData(),
                      aoTocar: _escolherData,
                      paraEditar: true,
                      erro: widget.campoComErro == 'emprestado_em' ? widget.erroDoServidor : null,
                    ),
                    const SizedBox(height: Medidas.espaco16),
                    CampoDeTexto(
                      rotulo: 'Observação',
                      controlador: _descricao,
                      dica: 'Conserto do carro',
                      paraEditar: true,
                      maximoDeCaracteres: 120,
                      erro: widget.campoComErro == 'descricao' ? widget.erroDoServidor : null,
                    ),
                    // O que não couber em nenhum campo — `vence_em`, falta de internet, uma
                    // regra nova — aparece aqui. Antes sumia, e a tela só parava de girar.
                    if (_erroSemCampo != null) ...[
                      const SizedBox(height: Medidas.espaco16),
                      ErroDeCampo(_erroSemCampo!),
                    ],
                  ],
                ),
              ),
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

  /// RN-111 — a pessoa não muda, e a tela diz isso em vez de só desabilitar um campo.
  Widget _pessoaFixa() {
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
          // A nota encolhe antes do nome: rígida, ela estourava a linha 31dp num aparelho de
          // 360dp com a fonte grande do sistema.
          Flexible(
            child: Text(
              'a pessoa não muda',
              style: Tipos.minimo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  String _textoDaData() {
    final dia = _emprestadoEm.day.toString().padLeft(2, '0');
    final mes = _emprestadoEm.month.toString().padLeft(2, '0');
    return '$dia/$mes/${_emprestadoEm.year}';
  }
}
