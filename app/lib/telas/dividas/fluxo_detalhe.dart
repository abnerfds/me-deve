import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/menus.dart';
import '../../design/componentes/sheet.dart';
import '../../design/componentes/teo.dart';
import '../../design/icones.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../pagamento/sheet_pagamento.dart';
import '../quitados/sheet_compartilhar.dart';
import 'tela_detalhe.dart';
import 'tela_editar_divida.dart';

/// Liga `1h`/`7b` à API: carrega o devedor e conduz pagamento, menu, edição e exportação.
///
/// Toda ação reversível volta com o toast de "Desfazer" (RN-120); as que não têm volta passam
/// pela confirmação de `4c`.
class FluxoDoDetalhe extends ConsumerStatefulWidget {
  const FluxoDoDetalhe({
    required this.devedorId,
    required this.hoje,
    this.aoPrecisarDoPro,
    this.aoRegistrarPagamento,
    super.key,
  });

  final String devedorId;
  final DateTime hoje;

  /// RN-145 — sem Pro, a exportação abre o convite do plano em vez de um erro.
  final VoidCallback? aoPrecisarDoPro;

  /// O Início conta os pagamentos para o intersticial de RN-151.
  final Future<void> Function({required bool quitou})? aoRegistrarPagamento;

  @override
  ConsumerState<FluxoDoDetalhe> createState() => _FluxoDoDetalheState();
}

class _FluxoDoDetalheState extends ConsumerState<FluxoDoDetalhe> {
  DetalheDoDevedor? _devedor;
  FalhaNaTela? _falha;
  int _falhasSeguidas = 0;
  bool _trabalhando = false;

  /// O aviso verde do canto de baixo (`1u`), com o "Desfazer" quando cabe.
  ({String mensagem, String? journalId})? _toast;

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
  }

  Future<void> _carregar() async {
    setState(() => _falha = null);
    try {
      final detalhe = await chamarApi(
        ref,
        () => ref.read(devedoresApiProvider).detalhar(widget.devedorId),
      );
      if (!mounted) return;
      setState(() {
        _devedor = detalhe;
        _falhasSeguidas = 0;
      });
    } catch (bruto) {
      if (!mounted) return;
      setState(() {
        _falha = FalhaNaTela.de(bruto);
        _falhasSeguidas++;
      });
    }
  }

  /// Executa uma escrita e recarrega o devedor. Devolve `false` quando falhou.
  Future<bool> _executar(Future<void> Function() acao) async {
    setState(() => _trabalhando = true);
    try {
      await acao();
      await _carregar();
      return true;
    } catch (bruto) {
      if (!mounted) return false;
      final falha = FalhaNaTela.de(bruto);
      if (falha.precisaSerPro) {
        widget.aoPrecisarDoPro?.call();
      } else {
        _avisar(falha.mensagem);
      }
      return false;
    } finally {
      if (mounted) setState(() => _trabalhando = false);
    }
  }

  void _avisar(String mensagem, {String? journalId}) {
    setState(() => _toast = (mensagem: mensagem, journalId: journalId));
  }

  Future<DateTime?> _escolherData(DateTime atual, DateTime primeira, DateTime ultima) {
    return showDatePicker(
      context: context,
      initialDate: atual,
      firstDate: primeira,
      lastDate: ultima,
      locale: const Locale('pt', 'BR'),
    );
  }

  // -------------------------------------------------------------------------------------------
  // Ações
  // -------------------------------------------------------------------------------------------

  Future<void> _abrirPagamento({String? dividaId}) async {
    final devedor = _devedor;
    if (devedor == null) return;

    final dados = await showModalBottomSheet<DadosDoPagamento>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (contexto) => SheetDePagamento(
        devedor: devedor,
        hoje: widget.hoje,
        dividaPreSelecionada: dividaId,
        aoEscolherData: _escolherData,
        aoConfirmar: (valores) => Navigator.of(contexto).pop(valores),
      ),
    );
    if (dados == null || !mounted) return;

    PagamentoRegistrado? registrado;
    final certo = await _executar(() async {
      registrado = await chamarApi(
        ref,
        () => ref
            .read(devedoresApiProvider)
            .registrarPagamento(
              devedor.id,
              PedidoDePagamento(
                valorCentavos: dados.valorCentavos,
                pagoEm: dados.pagoEm,
                dividaId: dados.dividaId,
              ),
            ),
      );
    });
    final resposta = registrado;
    if (!certo || resposta == null || !mounted) return;

    await widget.aoRegistrarPagamento?.call(quitou: resposta.quitou);
    if (!mounted) return;

    if (resposta.quitou) {
      await _comemorar(resposta);
      return;
    }
    _avisar(
      'Pagamento de ${_formatar(dados.valorCentavos)} anotado',
      journalId: resposta.desfazer.journalId,
    );
  }

  /// `1t` — quitou: a tela comemora antes de voltar à lista.
  Future<void> _comemorar(PagamentoRegistrado registrado) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (contexto) => SheetDeQuitacao(
        nome: registrado.devedor.nome,
        valorQuitadoFormatado: registrado.devedor.totalEmprestadoFormatado,
        totalRecebidoFormatado: registrado.devedor.totalPagoFormatado,
        aoAgradecer: () => Navigator.of(contexto).pop(),
      ),
    );
  }

  Future<void> _abrirMenu() async {
    final devedor = _devedor;
    if (devedor == null) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (contexto) => MenuDoDevedor(
        nome: devedor.nome,
        inicial: devedor.inicial,
        resumo: 'deve ${devedor.totalAbertoFormatado}',
        status: statusDoTexto(devedor.status),
        itens: [
          ItemDeMenu(
            titulo: Icones.editar.nome,
            descricao: 'valor, datas e observação',
            icone: Icones.editar.desenho,
            aoTocar: () {
              Navigator.of(contexto).pop();
              unawaited(_editar(devedor.dividas.first));
            },
          ),
          ItemDeMenu(
            titulo: Icones.quitar.nome,
            descricao: 'encerra com o que já foi pago',
            icone: Icones.quitar.desenho,
            aoTocar: () {
              Navigator.of(contexto).pop();
              unawaited(_quitar());
            },
          ),
          ItemDeMenu(
            titulo: Icones.compartilhar.nome,
            descricao: 'PDF com os pagamentos (Pro)',
            icone: Icones.compartilhar.desenho,
            neutro: true,
            aoTocar: () {
              Navigator.of(contexto).pop();
              unawaited(_compartilhar());
            },
          ),
          ItemDeMenu(
            titulo: Icones.apagar.nome,
            descricao: 'pede confirmação · não tem volta',
            icone: Icones.apagar.desenho,
            destrutivo: true,
            aoTocar: () {
              Navigator.of(contexto).pop();
              unawaited(_confirmarExclusao(devedor.dividas.first));
            },
          ),
        ],
      ),
    );
  }

  Future<void> _editar(DividaLida divida) async {
    final devedor = _devedor;
    if (devedor == null) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (contexto) => _TelaDeEdicao(
          devedor: devedor,
          divida: divida,
          hoje: widget.hoje,
          aoEscolherData: _escolherData,
          // A recusa da edição não vira toast: ela pertence ao campo que a causou (`11b`).
          aoSalvar: (dados) async {
            try {
              await chamarApi(
                ref,
                () => ref
                    .read(devedoresApiProvider)
                    .editarDivida(
                      divida.id,
                      PedidoDeEdicaoDeDivida(
                        valorCentavos: dados.valorCentavos,
                        emprestadoEm: dados.emprestadoEm,
                        descricao: dados.descricao,
                      ),
                    ),
              );
            } catch (bruto) {
              return FalhaNaTela.de(bruto);
            }
            await _carregar();
            if (contexto.mounted) Navigator.of(contexto).pop();
            return null;
          },
          aoApagar: () async {
            final certo = await _confirmarExclusao(divida);
            if (certo && contexto.mounted) Navigator.of(contexto).pop();
          },
        ),
      ),
    );
  }

  Future<void> _quitar() async {
    final devedor = _devedor;
    if (devedor == null) return;

    PagamentoRegistrado? registrado;
    final certo = await _executar(() async {
      registrado = await chamarApi(
        ref,
        () => ref.read(devedoresApiProvider).quitarTudo(devedor.id),
      );
    });
    final resposta = registrado;
    if (!certo || resposta == null || !mounted) return;

    _avisar('${devedor.nome} quitado', journalId: resposta.desfazer.journalId);
  }

  /// RN-123 — apagar não tem volta, então a confirmação nomeia a perda (`4c`).
  Future<bool> _confirmarExclusao(DividaLida divida) async {
    final devedor = _devedor;
    if (devedor == null) return false;

    final confirmou = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (contexto) => SheetMeDeve(
        children: [
          ConfirmacaoDestrutiva(
            titulo: 'Tem certeza?',
            mensagem:
                'Isso apaga a dívida de ${divida.valorFormatado} de ${devedor.nome} '
                'e o histórico dela. Não dá pra desfazer.',
            rotuloDaAcao: 'Apagar dívida',
            aoConfirmar: () => Navigator.of(contexto).pop(true),
            aoCancelar: () => Navigator.of(contexto).pop(false),
          ),
        ],
      ),
    );
    if (confirmou != true || !mounted) return false;

    return _executar(
      () => chamarApi(ref, () => ref.read(devedoresApiProvider).apagarDivida(divida.id)),
    );
  }

  Future<void> _compartilhar() async {
    final devedor = _devedor;
    if (devedor == null) return;

    // RN-145 — a chamada é quem diz se há Pro; o app não decide isso sozinho.
    final certo = await _executar(
      () => chamarApi(ref, () => ref.read(devedoresApiProvider).exportarHistoricoEmPdf(devedor.id)),
    );
    if (!certo || !mounted) return;

    final pagamentos = devedor.dividas.expand((d) => d.pagamentos).where((p) => !p.desfeito).length;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (contexto) => SheetDeCompartilhar(
        nomeDoArquivo: '${devedor.nome.replaceAll(' ', '-')}-historico.pdf',
        resumo:
            '${devedor.dividas.length} '
            '${devedor.dividas.length == 1 ? 'dívida' : 'dívidas'} · '
            '$pagamentos ${pagamentos == 1 ? 'pagamento' : 'pagamentos'} · gerado agora',
        aoMandarNoWhatsApp: () {
          Navigator.of(contexto).pop();
          unawaited(ref.read(saidasProvider).abrirWhatsApp(devedor.mensagemDeCobranca));
        },
        aoSalvarNoCelular: () => Navigator.of(contexto).pop(),
      ),
    );
  }

  Future<void> _desfazer(String journalId) async {
    setState(() => _toast = null);
    final certo = await _executar(
      () => chamarApi(ref, () => ref.read(devedoresApiProvider).desfazer(journalId)),
    );
    if (certo && mounted) _avisar('Desfeito');
  }

  String _formatar(int centavos) {
    final reais = (centavos ~/ 100).toString();
    final centavosRestantes = (centavos % 100).toString().padLeft(2, '0');
    return 'R\$ $reais,$centavosRestantes';
  }

  // -------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final devedor = _devedor;
    final falha = _falha;

    if (devedor == null) {
      if (falha != null) {
        return TelaDeErro(
          semInternet: falha.semInternet,
          falhasSeguidas: _falhasSeguidas,
          aoTentarDeNovo: () => unawaited(_carregar()),
        );
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final aviso = _toast;
    return Stack(
      children: [
        TelaDetalhe(
          devedor: devedor,
          hoje: widget.hoje,
          carregando: _trabalhando,
          aoVoltar: () => Navigator.of(context).maybePop(),
          aoAbrirMenu: () => unawaited(_abrirMenu()),
          aoRegistrarPagamento: () => unawaited(_abrirPagamento()),
          aoCobrarNoWhatsApp: () =>
              unawaited(ref.read(saidasProvider).abrirWhatsApp(devedor.mensagemDeCobranca)),
          aoQuitar: () => unawaited(_quitar()),
          aoAbrirDivida: (divida) => unawaited(_abrirPagamento(dividaId: divida.id)),
        ),
        if (aviso != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: ToastDoTeo(
              // A chave troca junto com a mensagem: um toast novo não herda a animação de
              // saída do anterior, que já estava se fechando.
              key: ValueKey(aviso.mensagem),
              mensagem: aviso.mensagem,
              rotuloDaAcao: aviso.journalId == null ? null : 'Desfazer',
              aoTocarNaAcao: aviso.journalId == null
                  ? null
                  : () => unawaited(_desfazer(aviso.journalId!)),
              aoFechar: () {
                if (mounted) setState(() => _toast = null);
              },
            ),
          ),
      ],
    );
  }
}

/// A tela de edição precisa do seu próprio "enviando", que só ela conhece.
class _TelaDeEdicao extends StatefulWidget {
  const _TelaDeEdicao({
    required this.devedor,
    required this.divida,
    required this.hoje,
    required this.aoSalvar,
    required this.aoApagar,
    required this.aoEscolherData,
  });

  final DetalheDoDevedor devedor;
  final DividaLida divida;
  final DateTime hoje;

  /// Devolve a falha quando o servidor recusa, para a tela mostrá-la embaixo do campo (`11b`).
  final Future<FalhaNaTela?> Function(DadosDaEdicao) aoSalvar;
  final Future<void> Function() aoApagar;
  final Future<DateTime?> Function(DateTime, DateTime, DateTime) aoEscolherData;

  @override
  State<_TelaDeEdicao> createState() => _TelaDeEdicaoState();
}

class _TelaDeEdicaoState extends State<_TelaDeEdicao> {
  bool _enviando = false;
  FalhaNaTela? _falha;

  @override
  Widget build(BuildContext context) {
    return TelaEditarDivida(
      devedor: widget.devedor,
      divida: widget.divida,
      hoje: widget.hoje,
      enviando: _enviando,
      erroDoServidor: _falha?.mensagem,
      campoComErro: _falha?.campo,
      aoEscolherData: widget.aoEscolherData,
      aoVoltar: () => Navigator.of(context).maybePop(),
      aoApagar: () => unawaited(widget.aoApagar()),
      aoSalvar: (dados) async {
        setState(() {
          _enviando = true;
          _falha = null;
        });
        final falha = await widget.aoSalvar(dados);
        if (mounted) {
          setState(() {
            _enviando = false;
            _falha = falha;
          });
        }
      },
    );
  }
}
