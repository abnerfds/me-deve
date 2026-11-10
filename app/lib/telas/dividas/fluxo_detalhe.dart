import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/dinheiro.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/detalhe.dart';
import '../../design/cores.dart';
import '../../design/componentes/menus.dart';
import '../../design/componentes/sheet.dart';
import '../../design/icones.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../../dados/datas.dart';
import '../../dados/lembretes.dart' show diaEmSaoPaulo;
import '../acompanhamento/sheets_do_convite.dart';
import '../pagamento/sheet_pagamento.dart';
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
    this.aoRegistrarPagamento,
    super.key,
  });

  final String devedorId;
  final DateTime hoje;

  /// O Início conta os pagamentos para o intersticial de RN-151.
  final Future<void> Function({required bool quitou})? aoRegistrarPagamento;

  @override
  ConsumerState<FluxoDoDetalhe> createState() => _FluxoDoDetalheState();
}

class _FluxoDoDetalheState extends ConsumerState<FluxoDoDetalhe> {
  DetalheDoDevedor? _devedor;

  /// `47a` — nulo enquanto não chegou, ou quando não deu para ler: a linha some, o resto fica.
  EstadoDoAcompanhamento? _acompanhamento;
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
    final acompanhamento = _lerAcompanhamento();
    try {
      final detalhe = await chamarApi(
        ref,
        () => ref.read(devedoresApiProvider).detalhar(widget.devedorId),
      );
      // `47a` — na primeira abertura a linha tem um instante para entrar junto com o detalhe:
      // chegando depois, a lista já desenhada descia uns 74dp, e o dedo que ia numa dívida caía
      // em outra. Só ali, e com teto: numa recarga depois de um pagamento, esperar a rota nova
      // deixava o saldo velho e "Registrar pagamento" na tela — e dava para pagar duas vezes.
      final lido = _devedor == null
          ? await acompanhamento.timeout(_esperaDaLinha, onTimeout: () => null)
          : null;
      if (!mounted) return;
      setState(() {
        _devedor = detalhe;
        if (lido != null) _acompanhamento = lido;
        _falhasSeguidas = 0;
      });
      if (lido == null) unawaited(_aplicarQuandoChegar(acompanhamento));
      _vigiarAJanelaDoDesfazer();
    } catch (bruto) {
      if (!mounted) return;
      setState(() {
        _falha = FalhaNaTela.de(bruto);
        _falhasSeguidas++;
      });
    }
  }

  /// O que a primeira abertura espera pela linha antes de desenhar a pessoa sem ela.
  static const _esperaDaLinha = Duration(milliseconds: 600);

  /// A linha que chegou depois do detalhe. Uma falha passageira só da rota nova devolve nulo e
  /// não apaga a linha que estava certa.
  Future<void> _aplicarQuandoChegar(Future<EstadoDoAcompanhamento?> leitura) async {
    final lido = await leitura;
    if (lido == null) return;
    if (!mounted) return;
    setState(() => _acompanhamento = lido);
  }

  /// `47a` — à parte do detalhe: um servidor sem a rota, ou uma falha só dela, não pode
  /// derrubar a tela da pessoa. Nulo quando não deu para ler.
  Future<EstadoDoAcompanhamento?> _lerAcompanhamento() async {
    try {
      return await chamarApi(
        ref,
        () => ref.read(acompanhamentoApiProvider).lerAcompanhamento(widget.devedorId),
      );
    } catch (_) {
      return null;
    }
  }

  /// Como [_executar], mas devolvendo o que a chamada trouxe: as ações de `11d` redesenham a
  /// própria tela de edição com o detalhe novo, em vez de fechá-la.
  Future<T?> _comRetorno<T>(Future<T?> Function() acao) async {
    if (_trabalhando) return null;
    final emVoo = _travar();
    try {
      return await chamarApi(ref, acao);
    } catch (bruto) {
      if (!mounted) return null;
      _avisar(FalhaNaTela.de(bruto).mensagem);
      return null;
    } finally {
      _soltar(emVoo);
    }
  }

  /// A ação que segura a trava agora — o "Desfazer" espera por ela em vez de ser descartado.
  Completer<void>? _emVoo;

  /// Trava o rodapé: uma ação por vez, e quem chega depois espera ou é recusado.
  Completer<void> _travar() {
    setState(() => _trabalhando = true);
    return _emVoo = Completer<void>();
  }

  /// Solta a trava — mesmo com a tela já fechada: quem esperava na fila segue em frente.
  void _soltar(Completer<void> emVoo) {
    _emVoo = null;
    emVoo.complete();
    if (mounted) setState(() => _trabalhando = false);
  }

  /// Executa uma escrita e recarrega o devedor. Devolve `false` quando falhou.
  ///
  /// Apoia-se em [_comRetorno] para a trava de "uma ação por vez" morar num lugar só: dois
  /// toques rápidos em "Marcar como quitado" mandavam a segunda chamada bater em RN-055, e o
  /// toast de erro substituía o de sucesso — levando junto o "Desfazer" da quitação que deu certo.
  ///
  /// A recarga mora **dentro** da trava: fora dela, entre a escrita entrar e o detalhe novo
  /// chegar, o rodapé voltava a aceitar toques sobre o saldo velho.
  Future<bool> _executar(Future<void> Function() acao) async {
    final feito = await _comRetorno<bool>(() async {
      await acao();
      await _carregar();
      return true;
    });
    return feito == true;
  }

  /// `52c` — o "Desfazer" da linha some quando a janela de 5 minutos fecha.
  ///
  /// Some aqui mesmo, sem reler: a releitura esbarrava na trava (um desfazer no ar no
  /// vencimento), falhava calada sem rede, e com o relógio do aparelho adiantado não saía nunca
  /// — o botão ficava para sempre, respondendo "O prazo para desfazer já passou.". Já vencido
  /// para o aparelho, o timer dispara de imediato.
  final _janelas = <Timer>[];

  void _vigiarAJanelaDoDesfazer() {
    for (final janela in _janelas) {
      janela.cancel();
    }
    _janelas
      ..clear()
      ..addAll([
        for (final d in _devedor?.dividas ?? const <DividaLida>[])
          for (final p in d.pagamentos)
            if (p.desfazer case final desfazer?)
              Timer(
                desfazer.expiraEm.difference(DateTime.now()),
                () => setState(() => p.desfazer = null),
              ),
        // `52h` — o cartão da quitação some junto com a janela dela.
        if (_devedor?.quitacaoRecente case final quitacao?)
          Timer(
            quitacao.expiraEm.difference(DateTime.now()),
            () => setState(() => _devedor?.quitacaoRecente = null),
          ),
      ]);
  }

  /// O botão sai da linha: o desfazer saiu, ou o servidor disse que não dá mais (RN-121 — o
  /// relógio do aparelho atrasado, ou a volta de uma suspensão em que o timer não andou).
  void _tirarODesfazer(String journalId) {
    // O toast pode ser de uma tela já fechada.
    if (!mounted) return;
    setState(() {
      for (final d in _devedor?.dividas ?? const <DividaLida>[]) {
        for (final p in d.pagamentos) {
          if (p.desfazer?.journalId == journalId) p.desfazer = null;
        }
      }
      if (_devedor?.quitacaoRecente?.journalId == journalId) _devedor?.quitacaoRecente = null;
    });
  }

  @override
  void dispose() {
    for (final janela in _janelas) {
      janela.cancel();
    }
    super.dispose();
  }

  void _avisar(String mensagem, {String? journalId, String feito = 'Desfeito'}) {
    // O aviso vai para o `Overlay` da raiz: desenhado aqui, ele ficava atrás de `11d` — e o
    // "Desfazer" de RN-120 era invisível para quem registrou o pagamento de dentro da edição.
    ref
        .read(avisosProvider)
        .mostrar(
          context,
          mensagem,
          journalId: journalId,
          aoDesfazer: journalId == null ? null : _desfazedor(journalId, feito: feito),
        );
  }

  /// O "Desfazer" do toast (RN-120), solto desta tela.
  ///
  /// O toast mora no `Overlay` da raiz e sobrevive a ela, então o desfazer não pode depender da
  /// tela: o que a chamada precisa é tomado agora, enquanto ela existe, e o aviso vai pelo
  /// `Overlay` da raiz. A chamada sai sempre — a pessoa pode ter saído da tela no meio, e cada
  /// versão que decidia o caminho pela tela perdia o desfazer de um jeito (descartado pela trava,
  /// `setState` numa tela descartada, guarda de `mounted` que voltava sem chamar).
  ///
  /// A tela só entra para travar: com ela aberta, o desfazer espera a ação em voo terminar e
  /// segura o rodapé até o detalhe novo chegar. Senão, o rodapé ficava ativo sobre o saldo de
  /// antes, e uma quitação em voo cruzava com ele.
  VoidCallback _desfazedor(String journalId, {String feito = 'Desfeito'}) {
    final sessao = ref.read(sessaoProvider);
    final conta = ref.read(contaApiProvider);
    final api = ref.read(devedoresApiProvider);
    final avisos = ref.read(avisosProvider);
    final raiz = Overlay.of(context, rootOverlay: true);
    final mudou = ref.read(dadosMudaramProvider.notifier);
    final saidos = ref.read(desfazeresProvider);
    return () => unawaited(() async {
      // Um desfazer por journal: o segundo toque (na faixa, ou no toast junto com a faixa)
      // levava 410, e a pessoa lia que não tinha desfeito. Uma falha devolve a vez.
      if (saidos.feitos.contains(journalId)) {
        // Já feito: uma faixa que voltou com uma leitura velha não fica muda na tela — sai,
        // como sairia com o 410.
        _tirarODesfazer(journalId);
        return;
      }
      if (!saidos.noAr.add(journalId)) return;
      for (var emVoo = _emVoo; emVoo != null; emVoo = _emVoo) {
        await emVoo.future;
      }
      final trava = mounted ? _travar() : null;
      try {
        await sessao.comRenovacao(() => api.desfazer(journalId), conta);
        saidos.feitos.add(journalId);
        avisos.mostrarNo(raiz, feito);
        // Esta tela, ainda aberta, relê dentro da trava; o sinal leva os outros (o Início, ou
        // outro detalhe da mesma pessoa) a ler de novo — e esbarra na trava daqui, sem repetir.
        // O botão sai já: se a releitura falhar, ele não pode ficar oferecendo o que foi feito.
        if (mounted) {
          _tirarODesfazer(journalId);
          await _carregar();
        }
        mudou.state++;
      } catch (bruto) {
        final falha = FalhaNaTela.de(bruto);
        avisos.mostrarNo(raiz, falha.mensagem);
        // 410 vem também de um desfazer feito em outro lugar (RN-122): o saldo daqui está velho.
        if (falha.foraDoPrazo && mounted) {
          _tirarODesfazer(journalId);
          await _carregar();
        }
      } finally {
        saidos.noAr.remove(journalId);
        if (trava != null) _soltar(trava);
      }
    }());
  }

  // -------------------------------------------------------------------------------------------
  // `47c` a `47g` — acompanhamento
  // -------------------------------------------------------------------------------------------

  String _dia(DateTime instante) => dataCurta(diaEmSaoPaulo(instante), widget.hoje);

  /// O mesmo destino da linha (`47a`) e do menu (`47h`): a folha certa para o estado. As duas
  /// entradas só aparecem com o estado já lido, e ele nunca volta a nulo.
  Future<void> _abrirAcompanhamento(DetalheDoDevedor devedor) async {
    switch (_acompanhamento!) {
      case EstadoDoAcompanhamento(estado: 'ativo', :final nomeDaConta?, :final desde?):
        await _quemAcompanha(devedor, nomeDaConta, desde);
      case EstadoDoAcompanhamento(
        estado: 'convidado',
        :final convitePor?,
        :final conviteEnviadoEm?,
        :final conviteValeAte?,
      ):
        await _convitePendente(devedor, convitePor, conviteEnviadoEm, conviteValeAte);
      case EstadoDoAcompanhamento():
        await _convidar(devedor);
    }
  }

  /// Relê a linha depois de uma ação: o estado é do servidor.
  Future<void> _relerAcompanhamento() => _aplicarQuandoChegar(_lerAcompanhamento());

  /// `47c`/`47i` — convidar por e-mail ou pelo link. Depois do e-mail, a resposta única (`47d`).
  Future<void> _convidar(DetalheDoDevedor devedor, {String? avisoDePendente}) async {
    final nomeDaConta = await _nomeDaConta();
    if (nomeDaConta == null) return;
    if (!mounted) return;
    final api = ref.read(acompanhamentoApiProvider);
    final saidas = ref.read(saidasProvider);
    final quantas = devedor.dividas.length;
    ConviteCriado? enviado;
    await abrirSheet<void>(
      context,
      (contexto) => SheetConvidar(
        nomeDaPessoa: devedor.nome,
        nomeDaConta: nomeDaConta,
        resumoDaPessoa:
            '${quantas == 1 ? '1 dívida' : '$quantas dívidas'} · falta ${devedor.totalAbertoFormatado}',
        emailsEsgotados: _acompanhamento?.convitesPorEmailEsgotados ?? false,
        avisoDePendente: avisoDePendente,
        aoEnviar: (email) async {
          try {
            enviado = await chamarApi(
              ref,
              () => api.convidar(devedor.id, PedidoDeConvite(email: email)),
            );
            if (contexto.mounted) Navigator.of(contexto).pop();
            return ResultadoDoEnvio.enviado;
          } catch (bruto) {
            final falha = FalhaNaTela.de(bruto);
            // RN-191 — o limite do dia: a folha troca o campo pela faixa de `47i`.
            if (falha.regra == 'RN-191') return ResultadoDoEnvio.esgotado;
            _avisar(falha.mensagem);
            return ResultadoDoEnvio.falhou;
          }
        },
        aoCompartilhar: () async {
          try {
            final convite = await chamarApi(ref, () => api.convidar(devedor.id, PedidoDeConvite()));
            await saidas.compartilharTexto(_textoDoLink(nomeDaConta, convite?.link));
            if (contexto.mounted) Navigator.of(contexto).pop();
          } catch (bruto) {
            _avisar(FalhaNaTela.de(bruto).mensagem);
          }
        },
      ),
    );
    final convite = enviado;
    if (convite != null && mounted) {
      await abrirSheet<void>(
        context,
        (contexto) => SheetConviteEnviado(
          valeAte: _dia(convite.valeAte),
          aoPronto: () => Navigator.of(contexto).pop(),
        ),
      );
    }
    if (!mounted) return;
    await _relerAcompanhamento();
  }

  /// RN-189 — o nome de quem convida é o que a pessoa vê do convite. A casca lê o perfil uma
  /// vez só e engole a falha; sem ele aqui, a prévia quebrava e o link saía sem nome.
  Future<String?> _nomeDaConta() async {
    final lido = ref.read(perfilProvider);
    if (lido != null) return lido.nome;
    try {
      final perfil = await chamarApi(ref, () => ref.read(contaApiProvider).lerConfiguracoes());
      if (!mounted) return null;
      ref.read(perfilProvider.notifier).state = perfil;
      return perfil?.nome;
    } catch (bruto) {
      _avisar(FalhaNaTela.de(bruto).mensagem);
      return null;
    }
  }

  /// `47c` — o texto do link: sem valor nenhum, e o token depois do `#` (RN-188).
  String _textoDoLink(String nomeDaConta, String? link) =>
      '$nomeDaConta te convidou pra acompanhar no Me Deve. Abra: ${link ?? ''}';

  /// `47e` — reenviar (link novo), convidar de outro jeito, ou cancelar.
  Future<void> _convitePendente(
    DetalheDoDevedor devedor,
    String por,
    DateTime enviadoEm,
    DateTime valeAte,
  ) async {
    final nomeDaConta = await _nomeDaConta();
    if (nomeDaConta == null) return;
    if (!mounted) return;
    final api = ref.read(acompanhamentoApiProvider);
    final saidas = ref.read(saidasProvider);
    final porEmail = por == 'email';
    var outroJeito = false;
    ConviteCriado? reenviado;
    await abrirSheet<void>(
      context,
      (contexto) => SheetConvitePendente(
        porEmail: porEmail,
        enviadoEm: _dia(enviadoEm),
        valeAte: _dia(valeAte),
        emailsEsgotados: _acompanhamento?.convitesPorEmailEsgotados ?? false,
        aoReenviar: () async {
          try {
            final convite = await chamarApi(ref, () => api.reenviarConvite(devedor.id));
            if (!porEmail) await saidas.compartilharTexto(_textoDoLink(nomeDaConta, convite?.link));
            reenviado = convite;
            if (contexto.mounted) Navigator.of(contexto).pop();
          } catch (bruto) {
            _avisar(FalhaNaTela.de(bruto).mensagem);
          }
        },
        aoOutroJeito: () {
          outroJeito = true;
          Navigator.of(contexto).pop();
        },
        aoCancelar: () async {
          try {
            await chamarApi(ref, () => api.cancelarConvite(devedor.id));
            _avisar('Convite cancelado');
            if (contexto.mounted) Navigator.of(contexto).pop();
          } catch (bruto) {
            _avisar(FalhaNaTela.de(bruto).mensagem);
          }
        },
      ),
    );
    if (!mounted) return;
    final convite = reenviado;
    if (convite != null && porEmail) {
      await abrirSheet<void>(
        context,
        (contexto) => SheetConviteEnviado(
          valeAte: _dia(convite.valeAte),
          aoPronto: () => Navigator.of(contexto).pop(),
        ),
      );
      if (!mounted) return;
    }
    if (outroJeito) {
      return _convidar(
        devedor,
        avisoDePendente:
            'Isso cancela o convite pendente. Ele foi ${porEmail ? 'por e-mail' : 'por link'} e '
            'vale até ${_dia(valeAte)}. Mandar um novo, por e-mail ou por link, faz o anterior '
            'parar de funcionar.',
      );
    }
    await _relerAcompanhamento();
  }

  /// `47f`/`47g` — quem acompanha, e parar de compartilhar.
  Future<void> _quemAcompanha(DetalheDoDevedor devedor, String nomeDaConta, DateTime desde) async {
    final parar = await abrirSheet<bool>(
      context,
      (contexto) => SheetQuemAcompanha(
        nomeDaConta: nomeDaConta,
        desde: _dia(desde),
        nomeDaPessoa: devedor.nome,
        tambemAcompanha: _acompanhamento?.tambemAcompanha ?? const [],
        aoParar: () => Navigator.of(contexto).pop(true),
        aoFechar: () => Navigator.of(contexto).pop(false),
      ),
    );
    if (parar != true || !mounted) return;
    final confirmou = await abrirSheet<bool>(
      context,
      (contexto) => ConfirmacaoDestrutiva(
        titulo: 'Parar de compartilhar com $nomeDaConta?',
        mensagem:
            'Essa conta deixa de ver as dívidas. Nada é apagado: as anotações continuam com '
            'você. Pra voltar, faça um convite novo.',
        rotuloDaAcao: 'Parar de compartilhar',
        aoConfirmar: () => Navigator.of(contexto).pop(true),
        aoCancelar: () => Navigator.of(contexto).pop(false),
      ),
    );
    if (confirmou != true || !mounted) return;
    try {
      await chamarApi(
        ref,
        () => ref.read(acompanhamentoApiProvider).pararDeCompartilhar(devedor.id),
      );
      _avisar('$nomeDaConta não acompanha mais');
    } catch (bruto) {
      _avisar(FalhaNaTela.de(bruto).mensagem);
    }
    if (!mounted) return;
    await _relerAcompanhamento();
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

    // Com a tela travada até o detalhe novo chegar: o sheet já fechou, e com o saldo velho e
    // "Registrar pagamento" ativo, quem achava que não tinha dado certo pagava de novo — e o
    // servidor aceitava os dois.
    await _comRetorno<bool>(() async {
      await _carregar();
      return true;
    });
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
      // `52c` — o mesmo texto do "Desfazer" da linha.
      feito: 'Pagamento desfeito',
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
    final acompanhar = switch (_acompanhamento) {
      null => null,
      EstadoDoAcompanhamento(estado: 'ativo', :final nomeDaConta?, :final desde?) => (
        'Quem acompanha · $nomeDaConta',
        'desde ${_dia(desde)} · só vê, não mexe',
        Icones.acompanhar,
      ),
      EstadoDoAcompanhamento(estado: 'convidado', convitePor: final por?, :final conviteValeAte?) =>
        (
          'Ver convite pendente',
          '${por == 'email' ? 'por e-mail' : 'por link'} · vale até ${_dia(conviteValeAte)}',
          Icones.convitePendente,
        ),
      final estado => (
        'Convidar pra acompanhar',
        lembrancaDoAcompanhamento(estado, _dia) ??
            'a pessoa vê as dívidas e os pagamentos, sem mexer',
        Icones.acompanhar,
      ),
    };
    await abrirSheet<void>(
      context,
      (contexto) => MenuDoDevedor(
        nome: devedor.nome,
        inicial: devedor.inicial,
        resumo: 'deve ${devedor.totalAbertoFormatado}',
        status: statusDoTexto(devedor.status),
        itens: [
          // `47h`/`47l` — o mesmo destino da linha de `47a`, com o título e o subtítulo do estado:
          // a mesma informação da linha (`47b`), nunca o e-mail.
          if (acompanhar case (final titulo, final descricao, final icone))
            ItemDeMenu(
              titulo: titulo,
              descricao: descricao,
              icone: icone.desenho,
              aoTocar: () {
                Navigator.of(contexto).pop();
                unawaited(_abrirAcompanhamento(devedor));
              },
            ),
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

    final quitados = await api.listarQuitados();
    for (final pessoa in quitados?.devedores ?? const <DevedorNaLista>[]) {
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

  // -------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    // RN-120 — um desfazer de outro toast mudou dados: relê, pela trava, como qualquer ação.
    ref.listen<int>(
      dadosMudaramProvider,
      (_, _) => unawaited(
        _comRetorno<bool>(() async {
          await _carregar();
          return true;
        }),
      ),
    );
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
          acompanhamento: _acompanhamento,
          aoTocarAcompanhamento: () => unawaited(_abrirAcompanhamento(devedor)),
          aoDesfazerPagamento: (journalId) => _desfazedor(journalId, feito: 'Pagamento desfeito')(),
          aoDesfazerQuitacao: (journalId) => _desfazedor(journalId)(),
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
