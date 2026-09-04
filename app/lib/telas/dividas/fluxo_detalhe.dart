import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/dinheiro.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/detalhe.dart';
import '../../dados/links.dart';
import '../../design/cores.dart';
import '../../design/componentes/menus.dart';
import '../../design/componentes/sheet.dart';
import '../../design/icones.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../pagamento/sheet_pagamento.dart';
import '../dividas/sheet_compartilhar.dart';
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

  /// Como [_executar], mas devolvendo o que a chamada trouxe: as ações de `11d` redesenham a
  /// própria tela de edição com o detalhe novo, em vez de fechá-la.
  Future<T?> _comRetorno<T>(Future<T?> Function() acao) async {
    if (_trabalhando) return null;
    setState(() => _trabalhando = true);
    try {
      return await chamarApi(ref, acao);
    } catch (bruto) {
      if (!mounted) return null;
      _avisar(FalhaNaTela.de(bruto).mensagem);
      return null;
    } finally {
      if (mounted) setState(() => _trabalhando = false);
    }
  }

  /// Executa uma escrita e recarrega o devedor. Devolve `false` quando falhou.
  ///
  /// Apoia-se em [_comRetorno] para a trava de "uma ação por vez" morar num lugar só: dois
  /// toques rápidos em "Marcar como quitado" mandavam a segunda chamada bater em RN-055, e o
  /// toast de erro substituía o de sucesso — levando junto o "Desfazer" da quitação que deu certo.
  Future<bool> _executar(Future<void> Function() acao) async {
    final feito = await _comRetorno<bool>(() async {
      await acao();
      return true;
    });
    if (feito != true) return false;
    await _carregar();
    return true;
  }

  void _avisar(String mensagem, {String? journalId}) {
    // O aviso vai para o `Overlay` da raiz: desenhado aqui, ele ficava atrás de `11d` — e o
    // "Desfazer" de RN-120 era invisível para quem registrou o pagamento de dentro da edição.
    ref
        .read(avisosProvider)
        .mostrar(
          context,
          mensagem,
          journalId: journalId,
          aoDesfazer: journalId == null ? null : () => unawaited(_desfazer(journalId)),
        );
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

  /// `1i` e `7c` — o pagamento acontece **dentro** do sheet.
  ///
  /// Fechar antes da resposta jogava fora o que a pessoa digitou e transformava a recusa do
  /// servidor num toast solto; o desenho pede o erro embaixo do campo (`11b`, `12d`). O sheet
  /// só fecha quando o pagamento entra.
  Future<void> _abrirPagamento(DetalheDoDevedor devedor, {String? dividaId}) async {
    final feito = await abrirSheet<({PagamentoRegistrado resposta, int valorCentavos})>(
      context,
      (contexto) => _PagamentoAoVivo(
        devedor: devedor,
        hoje: widget.hoje,
        dividaPreSelecionada: dividaId,
        aoEscolherData: _escolherData,
        registrar: (dados) => chamarApi(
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
        ),
      ),
    );
    if (feito == null || !mounted) return;

    await _carregar();
    if (!mounted) return;

    await widget.aoRegistrarPagamento?.call(quitou: feito.resposta.quitou);
    if (!mounted) return;

    if (feito.resposta.quitou) {
      await _comemorar(feito.resposta);
      return;
    }
    _avisar(
      'Pagamento de ${formatarDinheiro(feito.valorCentavos)} anotado',
      journalId: feito.resposta.desfazer.journalId,
    );
  }

  /// `1t` — quitou: a tela comemora antes de voltar à lista.
  Future<void> _comemorar(PagamentoRegistrado registrado) async {
    await abrirSheet<void>(
      context,
      (contexto) => SheetDeQuitacao(
        nome: registrado.devedor.nome,
        // "quitou os R$ 450 que faltavam": o saldo que a operação encerrou, que o servidor
        // informa. Aqui ia o total emprestado — R$ 600 —, que é outro número e sempre maior.
        valorQuitadoFormatado: compactarDinheiro(registrado.quitadoFormatado),
        totalRecebidoFormatado: compactarDinheiro(registrado.devedor.totalPagoFormatado),
        // O botão nomeia o canal: ele abre a conversa com a mensagem de agradecimento, como
        // "Cobrar pelo WhatsApp" abre com a de cobrança. Só fechar o sheet deixava o rótulo
        // prometendo o que não acontecia.
        // Quem quitou já vem com a mensagem pronta do servidor ("Tudo certo entre a gente —
        // obrigado por acertar"): o texto é dele, como o da cobrança, e o app só abre o canal
        // que o botão nomeia.
        aoAgradecer: () {
          Navigator.of(contexto).pop();
          unawaited(ref.read(saidasProvider).abrirWhatsApp(registrado.devedor.mensagemDeCobranca));
        },
      ),
    );
  }

  /// Com duas dívidas ou mais, editar/quitar/apagar precisam saber qual (`7b`).
  ///
  /// O desenho não desenhou esse passo — `4e` foi feito para o caso de uma dívida só. Sem ele,
  /// as ações caíam sempre na dívida mais antiga e a segunda ficava inalcançável.
  Future<DividaLida?> _escolherDivida(DetalheDoDevedor devedor, String acao) async {
    if (devedor.dividas.isEmpty) return null;
    if (devedor.dividas.length == 1) return devedor.dividas.first;

    return abrirSheet<DividaLida>(
      context,
      (contexto) => SheetMeDeve(
        children: [
          Text('$acao qual dívida?', style: Tipos.tituloDoSheet),
          const SizedBox(height: Medidas.espaco12),
          for (final divida in devedor.dividas)
            Padding(
              padding: const EdgeInsets.only(bottom: Medidas.espaco8),
              child: LinhaDeDivida(
                titulo: divida.descricao?.isNotEmpty == true ? divida.descricao! : 'Sem observação',
                valorFormatado: divida.saldoFormatado,
                datas: divida.emprestadoEm.toIso8601String().substring(0, 10),
                textoDeStatus: divida.status == 'quitada' ? 'quitada' : '',
                percentual: divida.percentualPago,
                status: statusDoTexto(divida.status),
                aoTocar: () => Navigator.of(contexto).pop(divida),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _abrirMenu(DetalheDoDevedor devedor) async {
    await abrirSheet<void>(
      context,
      (contexto) => MenuDoDevedor(
        nome: devedor.nome,
        inicial: devedor.inicial,
        resumo: 'deve ${devedor.totalAbertoFormatado}',
        status: statusDoTexto(devedor.status),
        itens: [
          ItemDeMenu(
            titulo: Icones.editar.nome,
            descricao: 'valor, datas, observação e pagamentos',
            icone: Icones.editar.desenho,
            aoTocar: () {
              Navigator.of(contexto).pop();
              unawaited(_comDivida(devedor, 'Editar', (d) => _editar(devedor, d)));
            },
          ),
          ItemDeMenu(
            titulo: Icones.quitar.nome,
            descricao: 'encerra com o que já foi pago',
            icone: Icones.quitar.desenho,
            aoTocar: () {
              Navigator.of(contexto).pop();
              // RN-055 — quitar **esta** dívida. O rodapé de `7b` é quem quita tudo (RN-056).
              unawaited(_comDivida(devedor, 'Quitar', _quitarDivida));
            },
          ),
          ItemDeMenu(
            titulo: Icones.renomear.nome,
            descricao: 'corrige o nome em todas as dívidas dela',
            icone: Icones.renomear.desenho,
            neutro: true,
            aoTocar: () {
              Navigator.of(contexto).pop();
              unawaited(_renomear(devedor));
            },
          ),
          ItemDeMenu(
            titulo: Icones.compartilhar.nome,
            descricao: 'PDF com os pagamentos (Pro)',
            icone: Icones.compartilhar.desenho,
            neutro: true,
            aoTocar: () {
              Navigator.of(contexto).pop();
              unawaited(_compartilhar(devedor));
            },
          ),
          ItemDeMenu(
            titulo: Icones.apagar.nome,
            descricao: 'pede confirmação · não tem volta',
            icone: Icones.apagar.desenho,
            destrutivo: true,
            aoTocar: () {
              Navigator.of(contexto).pop();
              unawaited(_comDivida(devedor, 'Apagar', (d) => _apagarPeloMenu(devedor, d)));
            },
          ),
        ],
      ),
    );
  }

  Future<void> _editar(DetalheDoDevedor devedor, DividaLida divida) async {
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
              // `11d` — a linha de pagamento aberta vai no mesmo pedido, e não numa chamada
              // à parte: a tela tem um ponto de confirmação só, e em duas chamadas cada uma
              // era julgada contra o estado que a outra ainda não tinha mudado.
              final pagamento = dados.pagamento;
              await chamarApi(
                ref,
                () => ref
                    .read(devedoresApiProvider)
                    .editarDivida(
                      divida.id,
                      PedidoDeEdicaoDeDivida(
                        valorCentavos: dados.valorCentavos,
                        emprestadoEm: dados.emprestadoEm,
                        venceEm: dados.venceEm,
                        limparVencimento: dados.limparVencimento,
                        descricao: dados.descricao,
                        pagamento: pagamento == null
                            ? null
                            : PedidoDeEdicaoDePagamentoNaDivida(
                                id: pagamento.id,
                                valorCentavos: pagamento.valorCentavos,
                                pagoEm: pagamento.pagoEm,
                              ),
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
          // O devedor vem de quem está na tela **agora**: depois de "Trocar", a dívida é de
          // outra pessoa, e apagar pelo devedor capturado na abertura apagava quem não devia.
          aoApagar: (atual, aDivida) async {
            final fim = await _confirmarExclusao(atual, aDivida);
            if (!fim.certo || !contexto.mounted) return;
            Navigator.of(contexto).pop();
            // Sem a pessoa não há detalhe atrás para voltar: o Início é o destino.
            if (fim.semAPessoa && mounted) await Navigator.of(context).maybePop();
          },
          aoTrocarPessoa: _trocarPessoa,
          aoRegistrarPagamento: _registrarDeDentroDaEdicao,
          aoRemoverPagamento: _removerPagamento,
        ),
      ),
    );
  }

  /// Apagar pelo menu do detalhe: sem a pessoa, não há detalhe para mostrar.
  Future<void> _apagarPeloMenu(DetalheDoDevedor devedor, DividaLida divida) async {
    final fim = await _confirmarExclusao(devedor, divida);
    if (fim.semAPessoa && mounted) await Navigator.of(context).maybePop();
  }

  /// Todo mundo que pode receber uma dívida — inclusive quem já quitou tudo, e além da
  /// primeira página.
  ///
  /// A lista principal traz 30 por vez e só quem tem saldo em aberto: quem passasse disso não
  /// conseguiria mover uma dívida para o resto das pessoas, e ninguém conseguiria mover para
  /// alguém que já acertou as contas.
  Future<List<DevedorNaLista>> _todasAsPessoas() async {
    final api = ref.read(devedoresApiProvider);
    final juntas = <String, DevedorNaLista>{};

    String? cursor;
    do {
      final pagina = await api.listar(cursor: cursor);
      if (pagina == null) break;
      for (final pessoa in pagina.devedores) {
        juntas[pessoa.id] = pessoa;
      }
      cursor = pagina.proximoCursor;
    } while (cursor != null);

    for (final pessoa in await api.listarQuitados() ?? const <DevedorNaLista>[]) {
      juntas[pessoa.id] = pessoa;
    }
    return juntas.values.toList();
  }

  /// `4e` — "Renomear pessoa": um nome, e ele vale para tudo que é dela (RN-112).
  Future<void> _renomear(DetalheDoDevedor devedor) async {
    final nome = await abrirSheet<String>(
      context,
      (contexto) => SheetDeRenomear(
        nomeAtual: devedor.nome,
        inicial: devedor.inicial,
        status: statusDoTexto(devedor.status),
        aoConfirmar: (String escolhido) => Navigator.of(contexto).pop(escolhido),
      ),
    );
    if (nome == null || !mounted) return;

    final certo = await _executar(
      () => ref
          .read(devedoresApiProvider)
          .renomearDevedor(devedor.id, PedidoDeRenomeacao(nome: nome))
          .then((_) {}),
    );
    if (certo && mounted) _avisar('Agora é $nome');
  }

  /// `11d` — "Trocar": escolhe outra pessoa e leva a dívida inteira para ela (RN-111).
  Future<DetalheDoDevedor?> _trocarPessoa(String donoAtual, DividaLida divida) async {
    final pessoas = await _comRetorno(_todasAsPessoas);
    if (pessoas == null || !mounted) return null;

    final candidatas = pessoas
        // Quem está na tela agora: depois de uma troca, o dono da dívida mudou, e oferecer
        // ele mesmo como destino era um caminho que não fazia nada.
        .where((DevedorNaLista pessoa) => pessoa.id != donoAtual)
        .toList();

    // Sem ninguém para receber, o sheet abre mesmo assim e diz isso: o toast do detalhe fica
    // **atrás** da tela de edição, e o aviso nunca chegaria a ser visto.
    final escolhida = await abrirSheet<DevedorNaLista>(
      context,
      (contexto) => SheetDeEscolhaDePessoa(
        pessoas: candidatas,
        aoEscolher: (DevedorNaLista pessoa) => Navigator.of(contexto).pop(pessoa),
      ),
    );
    if (escolhida == null || !mounted) return null;

    final editada = await _comRetorno(
      () => ref
          .read(devedoresApiProvider)
          .editarDivida(divida.id, PedidoDeEdicaoDeDivida(devedorId: escolhida.id)),
    );
    if (editada == null) return null;
    await _carregar();
    return editada.devedor;
  }

  /// "+ Registrar" dentro de `11d`: o mesmo sheet de `1i`, já apontado para esta dívida.
  Future<DetalheDoDevedor?> _registrarDeDentroDaEdicao(
    DetalheDoDevedor devedor,
    DividaLida divida,
  ) async {
    // A dívida vai escolhida: quem entrou por "+ Registrar" de dentro da edição de uma dívida
    // não espera que o dinheiro seja rateado entre as outras (RN-080).
    await _abrirPagamento(devedor, dividaId: divida.id);
    if (!mounted) return null;
    return _devedor;
  }

  /// RN-114 — "Remover" tira a linha do histórico, e a confirmação nomeia a consequência.
  Future<DetalheDoDevedor?> _removerPagamento(PagamentoLido pagamento) async {
    final certo = await abrirSheet<bool>(
      context,
      (contexto) => ConfirmacaoDestrutiva(
        titulo: 'Remover este pagamento?',
        mensagem:
            'Os ${pagamento.valorFormatado} saem do histórico e a dívida volta a contar com '
            'eles em aberto.',
        rotuloDaAcao: 'Remover pagamento',
        aoConfirmar: () => Navigator.of(contexto).pop(true),
        aoCancelar: () => Navigator.of(contexto).pop(false),
      ),
    );
    if (certo != true || !mounted) return null;

    final detalhe = await _comRetorno(
      () => ref.read(devedoresApiProvider).apagarPagamento(pagamento.id),
    );
    if (detalhe == null) return null;
    await _carregar();
    return detalhe;
  }

  /// Pergunta qual dívida quando há mais de uma e executa a ação sobre ela.
  Future<void> _comDivida(
    DetalheDoDevedor devedor,
    String acao,
    Future<void> Function(DividaLida) fazer,
  ) async {
    final escolhida = await _escolherDivida(devedor, acao);
    if (escolhida == null || !mounted) return;
    await fazer(escolhida);
  }

  /// RN-055 — encerra uma dívida com o que já foi pago.
  Future<void> _quitarDivida(DividaLida divida) async {
    PagamentoRegistrado? registrado;
    final certo = await _executar(() async {
      registrado = await chamarApi(
        ref,
        () => ref.read(devedoresApiProvider).quitarDivida(divida.id),
      );
    });
    final resposta = registrado;
    if (!certo || resposta == null) return;
    if (!mounted) return;

    _avisar('Dívida quitada', journalId: resposta.desfazer.journalId);
  }

  Future<void> _quitar(DetalheDoDevedor devedor) async {
    PagamentoRegistrado? registrado;
    final certo = await _executar(() async {
      registrado = await chamarApi(
        ref,
        () => ref.read(devedoresApiProvider).quitarTudo(devedor.id),
      );
    });
    final resposta = registrado;
    if (!certo || resposta == null) return;
    if (!mounted) return;

    _avisar('${devedor.nome} quitado', journalId: resposta.desfazer.journalId);
  }

  /// RN-123 — apagar não tem volta, então a confirmação nomeia a perda (`4c`).
  ///
  /// Devolve também se a **pessoa** foi embora junto: quem fecha as telas é quem as abriu, e
  /// fechar daqui derrubava a rota do topo — que, vindo de `11d`, é a própria edição.
  Future<({bool certo, bool semAPessoa})> _confirmarExclusao(
    DetalheDoDevedor devedor,
    DividaLida divida,
  ) async {
    final confirmou = await abrirSheet<bool>(
      context,
      (contexto) => ConfirmacaoDestrutiva(
        titulo: 'Tem certeza?',
        mensagem:
            'Isso apaga a dívida de ${divida.valorFormatado} de ${devedor.nome} '
            'e o histórico dela. Não dá pra desfazer.',
        rotuloDaAcao: 'Apagar dívida',
        aoConfirmar: () => Navigator.of(contexto).pop(true),
        aoCancelar: () => Navigator.of(contexto).pop(false),
      ),
    );
    if (confirmou != true || !mounted) return (certo: false, semAPessoa: false);

    // Apagar a última dívida apaga a pessoa junto: sem isso ela ficaria no banco sem aparecer
    // em tela nenhuma, e sem caminho para ser removida.
    final ultima = devedor.dividas.length == 1;

    final certo = await _executar(
      () => chamarApi(
        ref,
        () => ultima
            ? ref.read(devedoresApiProvider).apagarDevedor(devedor.id)
            : ref.read(devedoresApiProvider).apagarDivida(divida.id),
      ),
    );
    return (certo: certo, semAPessoa: certo && ultima);
  }

  /// `11f` — gera o arquivo e entrega. RN-145: quem diz se há Pro é a chamada, não o app.
  Future<void> _compartilhar(DetalheDoDevedor devedor) async {
    await abrirSheet<void>(
      context,
      (contexto) => _SheetDeExportacao(
        devedor: devedor,
        exportar: (formato) => chamarApi(
          ref,
          () => formato == 'PDF'
              ? ref.read(devedoresApiProvider).exportarHistoricoEmPdf(devedor.id)
              : ref.read(devedoresApiProvider).exportarHistorico(devedor.id),
        ),
        saidas: ref.read(saidasProvider),
        aoPrecisarDoPro: () {
          Navigator.of(contexto).pop();
          widget.aoPrecisarDoPro?.call();
        },
      ),
    );
  }

  Future<void> _desfazer(String journalId) async {
    final certo = await _executar(
      () => chamarApi(ref, () => ref.read(devedoresApiProvider).desfazer(journalId)),
    );
    if (certo && mounted) _avisar('Desfeito');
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
          aoFalarComSuporte: () => abrirSuporte(ref),
        );
      }
      // RN-163 — esqueleto, como em toda tela que lê da nuvem (`11a`); nunca spinner de tela
      // cheia, que esconde o que estava lá e não diz o que está vindo.
      return Scaffold(
        backgroundColor: context.cores.fundo,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                EsqueletoDeCard(),
                SizedBox(height: Medidas.espaco12),
                EsqueletoDeCard(),
                SizedBox(height: Medidas.espaco12),
                EsqueletoDeCard(),
              ],
            ),
          ),
        ),
      );
    }

    return Stack(
      children: [
        TelaDetalhe(
          devedor: devedor,
          hoje: widget.hoje,
          carregando: _trabalhando,
          aoVoltar: () => Navigator.of(context).maybePop(),
          aoAbrirMenu: () => unawaited(_abrirMenu(devedor)),
          aoRegistrarPagamento: () => unawaited(_abrirPagamento(devedor)),
          aoCobrarNoWhatsApp: () =>
              unawaited(ref.read(saidasProvider).abrirWhatsApp(devedor.mensagemDeCobranca)),
          aoQuitar: () => unawaited(_quitar(devedor)),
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
    required this.aoTrocarPessoa,
    required this.aoRegistrarPagamento,
    required this.aoRemoverPagamento,
  });

  final DetalheDoDevedor devedor;
  final DividaLida divida;
  final DateTime hoje;

  /// Devolve a falha quando o servidor recusa, para a tela mostrá-la embaixo do campo (`11b`).
  final Future<FalhaNaTela?> Function(DadosDaEdicao) aoSalvar;
  final Future<void> Function(DetalheDoDevedor, DividaLida) aoApagar;
  final Future<DateTime?> Function(DateTime, DateTime, DateTime) aoEscolherData;

  /// As quatro ações que acontecem sem sair de `11d`. Cada uma devolve o detalhe novo — ou
  /// nulo, quando a pessoa desistiu ou a chamada falhou e o erro já apareceu.
  final Future<DetalheDoDevedor?> Function(String, DividaLida) aoTrocarPessoa;
  final Future<DetalheDoDevedor?> Function(DetalheDoDevedor, DividaLida) aoRegistrarPagamento;
  final Future<DetalheDoDevedor?> Function(PagamentoLido) aoRemoverPagamento;

  @override
  State<_TelaDeEdicao> createState() => _TelaDeEdicaoState();
}

class _TelaDeEdicaoState extends State<_TelaDeEdicao> {
  bool _enviando = false;
  FalhaNaTela? _falha;

  /// O detalhe mais recente. Editar ou remover um pagamento devolve a pessoa inteira, e a tela
  /// se redesenha com ela — sem fechar, sem voltar ao detalhe e sem recarregar a mão.
  late DetalheDoDevedor _devedor = widget.devedor;
  late DividaLida _divida = widget.divida;

  /// A dívida, como ela está no detalhe recém-chegado. Some quando ela deixa de existir.
  DividaLida? _daResposta(DetalheDoDevedor detalhe) {
    for (final divida in detalhe.dividas) {
      if (divida.id == _divida.id) return divida;
    }
    return null;
  }

  void _absorver(DetalheDoDevedor? detalhe) {
    if (detalhe == null || !mounted) return;
    final atualizada = _daResposta(detalhe);
    if (atualizada == null) {
      // A dívida saiu desta pessoa — foi o que "Trocar" acabou de fazer. Continuar editando
      // aqui seria editar algo que não é mais dela; a tela volta para o detalhe.
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _devedor = detalhe;
      _divida = atualizada;
    });
  }

  @override
  Widget build(BuildContext context) {
    return TelaEditarDivida(
      devedor: _devedor,
      divida: _divida,
      hoje: widget.hoje,
      enviando: _enviando,
      erroDoServidor: _falha?.mensagem,
      campoComErro: _falha?.campo,
      aoEscolherData: widget.aoEscolherData,
      aoVoltar: () => Navigator.of(context).maybePop(),
      aoApagar: () => unawaited(widget.aoApagar(_devedor, _divida)),
      aoTrocarPessoa: () => unawaited(widget.aoTrocarPessoa(_devedor.id, _divida).then(_absorver)),
      aoRegistrarPagamento: () =>
          unawaited(widget.aoRegistrarPagamento(_devedor, _divida).then(_absorver)),
      aoRemoverPagamento: (pagamento) =>
          unawaited(widget.aoRemoverPagamento(pagamento).then(_absorver)),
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

/// O sheet de `11f`, com o arquivo sendo gerado enquanto ele está aberto.
///
/// A exportação acontece aqui dentro para o estado "gerando" existir de verdade: fora, o sheet
/// só abria com o trabalho já feito e o carregando nunca aparecia.
class _SheetDeExportacao extends StatefulWidget {
  const _SheetDeExportacao({
    required this.devedor,
    required this.exportar,
    required this.saidas,
    required this.aoPrecisarDoPro,
  });

  final DetalheDoDevedor devedor;
  final Future<ArquivoExportado?> Function(String formato) exportar;
  final Saidas saidas;
  final VoidCallback aoPrecisarDoPro;

  @override
  State<_SheetDeExportacao> createState() => _SheetDeExportacaoState();
}

class _SheetDeExportacaoState extends State<_SheetDeExportacao> {
  String _formato = 'PDF';
  bool _gerando = false;
  String? _erro;

  /// O que já foi gerado nesta abertura, por formato.
  ///
  /// Voltar a um formato que já veio não pede o arquivo de novo: além da espera e do tráfego,
  /// cada pedido conta um relatório em RN-145, e ir e voltar entre PDF e CSV somava três
  /// "relatórios gerados este mês" para quem fechou o sheet sem mandar nada.
  final Map<String, ArquivoExportado> _prontos = {};

  ArquivoExportado? get _arquivo => _prontos[_formato];

  @override
  void initState() {
    super.initState();
    unawaited(_gerar());
  }

  /// Qual geração está valendo. Trocar o formato duas vezes rápido deixava duas no ar, e quem
  /// respondesse por último vencia — o selo podia dizer "PDF" com o CSV carregado.
  int _geracao = 0;

  Future<void> _gerar() async {
    final pedido = _formato;
    if (_prontos.containsKey(pedido)) {
      // Já veio antes. A geração que estiver no ar deixa de valer aqui e não só quando
      // responder: sem isto o sheet ficava girando para sempre em cima de um arquivo pronto,
      // esperando o outro formato que ninguém mais quer.
      _geracao++;
      if (_gerando) setState(() => _gerando = false);
      return;
    }

    final minha = ++_geracao;
    setState(() {
      _gerando = true;
      _erro = null;
    });
    try {
      final arquivo = await widget.exportar(pedido);
      if (!mounted || minha != _geracao || arquivo == null) return;
      setState(() => _prontos[pedido] = arquivo);
    } catch (bruto) {
      if (!mounted || minha != _geracao) return;
      final falha = FalhaNaTela.de(bruto);
      // RN-145 — sem Pro, o convite do plano no lugar de uma mensagem de erro.
      if (falha.precisaSerPro) {
        widget.aoPrecisarDoPro();
        return;
      }
      setState(() => _erro = falha.mensagem);
    } finally {
      // Só a geração mais nova destrava os botões: senão a primeira a terminar liberava
      // "Mandar no WhatsApp" com o arquivo da outra ainda vindo.
      if (mounted && minha == _geracao) setState(() => _gerando = false);
    }
  }

  /// `11f` — [comMensagem] só na folha do sistema: quem salva no celular não quer a cobrança
  /// escrita junto do arquivo.
  Future<void> _entregar({required bool comMensagem}) async {
    final arquivo = _arquivo;
    if (arquivo == null) return;

    await widget.saidas.compartilharArquivo(
      nome: arquivo.nome,
      conteudo: base64Decode(arquivo.conteudoBase64),
      tipo: arquivo.tipo,
      texto: comMensagem ? widget.devedor.mensagemDeCobranca : null,
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final arquivo = _arquivo;
    return SheetDeCompartilhar(
      nomeDoArquivo: arquivo?.nome ?? 'Gerando o arquivo…',
      resumo: _erro ?? (arquivo == null ? 'só um instante' : '${arquivo.resumo} · gerado agora'),
      formato: _formato,
      gerando: _gerando,
      aoTrocarFormato: (formato) {
        setState(() {
          _formato = formato;
          _erro = null;
        });
        unawaited(_gerar());
      },
      aoCompartilhar: () => unawaited(_entregar(comMensagem: true)),
      aoSalvarNoCelular: () => unawaited(_entregar(comMensagem: false)),
    );
  }
}

/// `1i`/`7c` com a chamada por dentro: é o que faz o estado "enviando" existir de verdade e o
/// erro do servidor voltar para o campo, em vez de o sheet fechar e o valor se perder.
class _PagamentoAoVivo extends StatefulWidget {
  const _PagamentoAoVivo({
    required this.devedor,
    required this.hoje,
    required this.aoEscolherData,
    required this.registrar,
    this.dividaPreSelecionada,
  });

  final DetalheDoDevedor devedor;
  final DateTime hoje;
  final String? dividaPreSelecionada;
  final Future<DateTime?> Function(DateTime atual, DateTime primeira, DateTime ultima)
  aoEscolherData;
  final Future<PagamentoRegistrado?> Function(DadosDoPagamento dados) registrar;

  @override
  State<_PagamentoAoVivo> createState() => _PagamentoAoVivoState();
}

class _PagamentoAoVivoState extends State<_PagamentoAoVivo> {
  bool _enviando = false;
  String? _erro;

  Future<void> _confirmar(DadosDoPagamento dados) async {
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      final resposta = await widget.registrar(dados);
      if (!mounted) return;
      Navigator.of(context).pop((resposta: resposta!, valorCentavos: dados.valorCentavos));
    } catch (bruto) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _erro = FalhaNaTela.de(bruto).mensagem;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SheetDePagamento(
      devedor: widget.devedor,
      hoje: widget.hoje,
      dividaPreSelecionada: widget.dividaPreSelecionada,
      aoEscolherData: widget.aoEscolherData,
      enviando: _enviando,
      erroDoServidor: _erro,
      aoConfirmar: (valores) => unawaited(_confirmar(valores)),
    );
  }
}
