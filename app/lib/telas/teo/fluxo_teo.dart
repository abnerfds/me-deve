import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../design/componentes/orbe_do_teo.dart';
import '../../estado/momento_do_teo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/escuta.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../../design/componentes/sheet.dart';
import '../inicio/tela_inicio.dart';
import 'sheet_de_escuta.dart';
import 'tela_convite.dart';
import 'tela_conversa.dart';

/// Liga a conversa do Téo (`3b`, `4b`, `4c`, `4d`, `12c`) à API.
///
/// As regras do Téo moram no servidor (RN-170 a RN-174). Aqui só chega o que ele respondeu, e o
/// 402 vira o convite de `4f` — nunca uma tela de erro.
class FluxoDoTeo extends ConsumerStatefulWidget {
  const FluxoDoTeo({
    required this.aoAbrirPro,
    required this.aoAbrirDevedor,
    required this.aoVerResumo,
    super.key,
  });

  final VoidCallback aoAbrirPro;
  final ValueChanged<DevedorNaLista> aoAbrirDevedor;
  final VoidCallback aoVerResumo;

  @override
  ConsumerState<FluxoDoTeo> createState() => _FluxoDoTeoState();
}

class _FluxoDoTeoState extends ConsumerState<FluxoDoTeo> {
  EstadoDoInicio _estado = EstadoDoInicio.carregando;

  /// O sheet de `3c` está aberto. O convite de `4f` espera a vez: empilhar um sobre o outro
  /// deixava a pessoa com o plano na frente e o microfone gravando atrás.
  bool _ouvindo = false;
  final List<MensagemDaConversa> _mensagens = [];
  int? _restantes;

  /// A cota do dia vem do servidor (RN-144): escrever "3" aqui faria a tela mentir no dia em que
  /// a configuração mudasse, e o número aparece em três lugares diferentes.
  int _porDia = 3;
  bool _pro = false;
  bool _enviando = false;
  bool _semInternet = false;

  /// `15f` — a fala do Téo que ainda está aparecendo. Nula quando nada está sendo dito.
  String? _falaQueChega;
  bool get _falando => _falaQueChega != null;
  int _falhasSeguidas = 0;

  /// `t15` — quem decide o gesto do Téo. A tela conta o que acontece; ele escolhe o movimento.
  late final MomentoDoTeo _momento = MomentoDoTeo()
    ..escutar(() {
      if (mounted) setState(() {});
    });

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
    unawaited(_lerOferta());
  }

  /// Se o convite pode prometer o mês grátis — o Google só o oferece a quem nunca usou.
  ///
  /// Notificador, e não estado da tela: o convite pode abrir antes de o Play responder, e o
  /// sheet é outra rota — um `setState` aqui não o redesenharia, e a promessa ficava na tela.
  final _mesGratis = ValueNotifier<bool>(true);

  Future<void> _lerOferta() async {
    final oferta = await ref.read(lojaProvider).oferta();
    if (mounted && oferta != null) _mesGratis.value = oferta.mesGratis;
  }

  @override
  void dispose() {
    _momento.dispose();
    _mesGratis.dispose();
    super.dispose();
  }

  /// Conta ao Téo o que está acontecendo agora. Chamado depois de cada mudança de sinal —
  /// nunca durante o `build`, que é onde um aviso de mudança viraria erro.
  void _contarAoTeo() {
    _momento.sincronizar(
      ouvindo: _ouvindo,
      pensando: _enviando,
      falando: _falando,
      semConexao: _semInternet,
    );
  }

  Future<void> _carregar() async {
    setState(() => _estado = EstadoDoInicio.carregando);
    try {
      final historico = await chamarApi(ref, () => ref.read(teoApiProvider).historico());
      if (!mounted) return;
      setState(() {
        _mensagens
          ..clear()
          ..addAll(historico?.mensagens ?? const []);
        _restantes = historico?.comandosGratisRestantes;
        _porDia = historico?.comandosGratisPorDia ?? _porDia;
        _pro = historico?.pro ?? false;
        _falhasSeguidas = 0;
        _estado = EstadoDoInicio.comDados;
      });
      _contarAoTeo();

      // `4f` — quem ainda não assina começa pelo convite, que explica o Téo e mostra quantos
      // comandos grátis restam. Não é bloqueio: "Usar comando grátis" entra na conversa.
      //
      // Com o microfone já aberto (o atalho da barra do Início), o convite fica para depois: ele
      // cobriria o sheet de escuta com a gravação correndo por baixo.
      if (!_pro && _restantes != null && _mensagens.isEmpty && !_ouvindo) await _abrirConvite();
    } catch (bruto) {
      if (!mounted) return;
      final falha = FalhaNaTela.de(bruto);
      setState(() {
        _semInternet = falha.semInternet;
        _falhasSeguidas++;
        _estado = EstadoDoInicio.erro;
      });
      _contarAoTeo();
    }
  }

  /// A resposta do servidor vira uma fala do Téo: o primeiro bloco é o texto, o resto são cards.
  void _guardarResposta(RespostaDoTeo resposta) {
    final primeiro = resposta.blocos.isEmpty ? null : resposta.blocos.first;
    final texto = primeiro?.tipo == 'texto' ? (primeiro?.texto ?? '') : '';
    final cards = primeiro?.tipo == 'texto' ? resposta.blocos.skip(1) : resposta.blocos;

    setState(() {
      _mensagens.add(
        MensagemDaConversa(
          id: resposta.mensagemId,
          papel: 'teo',
          texto: texto,
          blocos: cards.toList(),
        ),
      );
      _restantes = resposta.comandosGratisRestantes;
      _porDia = resposta.comandosGratisPorDia;
      _pro = resposta.pro;
      // `15f` — é esta fala que aparece palavra por palavra, e só ela.
      _falaQueChega = texto.isEmpty ? null : resposta.mensagemId;
    });
    _contarAoTeo();
  }

  Future<void> _enviar(String texto) async {
    setState(() {
      _mensagens.add(
        MensagemDaConversa(id: 'local-${_mensagens.length}', papel: 'usuario', texto: texto),
      );
      _enviando = true;
    });
    _contarAoTeo();

    var acabaramOsComandos = false;
    try {
      final resposta = await chamarApi(
        ref,
        () => ref.read(teoApiProvider).falar(PedidoDeMensagem(texto: texto)),
      );
      if (!mounted) return;
      if (resposta != null) _guardarResposta(resposta);
    } catch (bruto) {
      if (!mounted) return;
      final falha = FalhaNaTela.de(bruto);
      // RN-144 — acabaram os comandos grátis: convite, não bloqueio. Só esta regra zera o
      // contador: o 402 de RN-145 (um recurso do Pro dentro da conversa) não gasta comando
      // nenhum, e dizer que os três acabaram seria mentira.
      acabaramOsComandos = falha.regra == 'RN-144';
      if (acabaramOsComandos) {
        setState(() => _restantes = 0);
      } else {
        _guardarFalaDoTeo(falha.mensagem);
      }
    } finally {
      if (mounted) {
        setState(() => _enviando = false);
        _contarAoTeo();
      }
    }

    // O convite abre com o envio já encerrado: um sheet sobre um botão que ainda gira dá a
    // impressão de que a mensagem foi mandada.
    if (acabaramOsComandos && mounted) await _abrirConvite();
  }

  void _guardarFalaDoTeo(String texto) {
    setState(() {
      _mensagens.add(
        MensagemDaConversa(id: 'erro-${_mensagens.length}', papel: 'teo', texto: texto),
      );
    });
  }

  Future<void> _abrirConvite() async {
    await abrirSheet<void>(
      context,
      (contexto) => ValueListenableBuilder<bool>(
        valueListenable: _mesGratis,
        builder: (_, mesGratis, __) => ConviteDoTeo(
          usados: _porDia - (_restantes ?? 0),
          total: _porDia,
          aoAssinar: () {
            Navigator.of(contexto).pop();
            widget.aoAbrirPro();
          },
          aoUsarComandoGratis: () => Navigator.of(contexto).pop(),
          mesGratis: mesGratis,
        ),
      ),
    );
  }

  Future<void> _confirmar(String propostaId) async {
    setState(() => _enviando = true);
    _contarAoTeo();
    try {
      final resposta = await chamarApi(ref, () => ref.read(teoApiProvider).confirmar(propostaId));
      if (!mounted) return;
      if (resposta != null) {
        _guardarResposta(resposta);
        _momento.reagir(_reacaoDe(resposta));
      }
      _tirarCard(propostaId);
    } catch (bruto) {
      if (!mounted) return;
      _guardarFalaDoTeo(FalhaNaTela.de(bruto).mensagem);
    } finally {
      if (mounted) {
        setState(() => _enviando = false);
        _contarAoTeo();
      }
    }
  }

  /// A fala terminou de aparecer (`15f`): o Téo para a cadência e volta ao repouso.
  void _pararDeFalar() {
    setState(() => _falaQueChega = null);
    _contarAoTeo();
  }

  /// `15g` e `15h` — o gesto que a confirmação merece.
  ///
  /// O pulo é a única comemoração do app, e fica reservado para a dívida quitada por completo:
  /// se ele aparecesse a cada pagamento anotado, deixaria de dizer alguma coisa.
  EstadoDoTeo _reacaoDe(RespostaDoTeo resposta) {
    final quitou = resposta.blocos.any((b) => b.devedor?.saldoCentavos == 0);
    return quitou ? EstadoDoTeo.quitou : EstadoDoTeo.anotado;
  }

  /// Proposta usada ou descartada some da conversa: um card que não vale mais não fica na tela.
  void _tirarCard(String propostaId) {
    setState(() {
      for (var i = 0; i < _mensagens.length; i++) {
        final mensagem = _mensagens[i];
        if (!mensagem.blocos.any((b) => b.propostaId == propostaId)) continue;
        _mensagens[i] = MensagemDaConversa(
          id: mensagem.id,
          papel: mensagem.papel,
          texto: mensagem.texto,
          blocos: mensagem.blocos.where((b) => b.propostaId != propostaId).toList(),
        );
      }
    });
  }

  /// As ações do card verde que chamam a rede: uma de cada vez, como as propostas (RN-171).
  final Set<String> _emVoo = <String>{};

  Future<void> _desfazer(String journalId) async {
    if (!_emVoo.add('desfazer:$journalId')) return;
    try {
      await chamarApi(ref, () => ref.read(devedoresApiProvider).desfazer(journalId));
      if (!mounted) return;
      _guardarFalaDoTeo('Pronto, desfeito.');
    } catch (bruto) {
      if (!mounted) return;
      _guardarFalaDoTeo(FalhaNaTela.de(bruto).mensagem);
    } finally {
      _emVoo.remove('desfazer:$journalId');
    }
  }

  /// `4d` — o PDF do mês sai pela folha do sistema, como o de `11f`.
  Future<void> _compartilharMes(MesExportado mes) async {
    // Dois toques rápidos gerariam dois PDFs e abririam duas folhas de compartilhamento.
    if (!_emVoo.add('mes:${mes.ano}-${mes.mes}')) return;
    try {
      final arquivo = await chamarApi(
        ref,
        () => ref.read(devedoresApiProvider).exportarMesEmPdf(mes.ano, mes.mes),
      );
      if (!mounted) return;
      // O client gera `ArquivoExportado?` porque o OpenAPI admite corpo vazio; esta rota
      // sempre responde 200 com o arquivo, e um nulo aqui é falha de contrato, não um caso.
      await ref
          .read(saidasProvider)
          .compartilharArquivo(
            nome: arquivo!.nome,
            conteudo: base64Decode(arquivo.conteudoBase64),
            tipo: arquivo.tipo,
          );
    } catch (bruto) {
      if (!mounted) return;
      _guardarFalaDoTeo(FalhaNaTela.de(bruto).mensagem);
    } finally {
      _emVoo.remove('mes:${mes.ano}-${mes.mes}');
    }
  }

  /// `3c` — ouvir. Sem microfone, o caminho é o convite de permissão de `12c`.
  Future<void> _falar() async {
    final escuta = ref.read(escutaProvider);
    if (!await escuta.disponivel()) {
      await _pedirMicrofone();
      return;
    }
    if (!mounted) return;

    _ouvindo = true;
    _contarAoTeo();
    final dito = await abrirSheet<String>(
      context,
      (contexto) => _SheetDeEscutaAoVivo(escuta: escuta),
    );
    _ouvindo = false;
    _contarAoTeo();
    final texto = dito?.trim() ?? '';
    if (!mounted) return;
    // `15i` — enviou sem que nada fosse reconhecido. Cancelar (que volta nulo) não é falha:
    // quem desistiu não precisa que o Téo tremba de não ter entendido.
    if (texto.isEmpty) {
      if (dito != null) {
        _momento.reagir(EstadoDoTeo.naoEntendi);
        _guardarFalaDoTeo('Não peguei o que você falou. Pode repetir?');
      }
      return;
    }
    await _enviar(texto);
  }

  Future<void> _pedirMicrofone() async {
    final escuta = ref.read(escutaProvider);
    if (!mounted) return;

    await abrirSheet<void>(
      context,
      (contexto) => SheetDePermissaoDeMicrofone(
        aoPermitir: () {
          Navigator.of(contexto).pop();
          unawaited(escuta.preparar());
        },
        aoDigitar: () => Navigator.of(contexto).pop(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return TelaDaConversa(
      estado: _estado,
      // Uma cópia, e não a lista viva: entregando sempre o mesmo objeto, a tela comparava a
      // contagem de mensagens consigo mesma e nunca via mensagem nova — foi assim que a
      // conversa parou de rolar para a resposta.
      mensagens: List.unmodifiable(_mensagens),
      estadoDoTeo: _momento.estado,
      aoTerminarAReacao: _momento.terminouAReacao,
      falaQueChega: _falaQueChega,
      aoTerminarDeFalar: _pararDeFalar,
      aoFicarQuieto: (quieto) => _momento.ficarQuieto(quieto: quieto),
      pro: _pro,
      comandosGratisRestantes: _restantes,
      comandosGratisPorDia: _porDia,
      enviando: _enviando,
      semInternet: _semInternet,
      falhasSeguidas: _falhasSeguidas,
      aoEnviar: (texto) => unawaited(_enviar(texto)),
      aoFalar: () => unawaited(_falar()),
      aoVoltar: () => Navigator.of(context).maybePop(),
      aoTentarDeNovo: () => unawaited(_carregar()),
      aoFalarComSuporte: () => abrirSuporte(ref),
      aoDesfazer: (id) => unawaited(_desfazer(id)),
      aoConfirmarProposta: (id) => unawaited(_confirmar(id)),
      aoCancelarProposta: _tirarCard,
      aoCobrarNoWhatsApp: (devedor) => unawaited(
        ref
            .read(saidasProvider)
            .abrirWhatsApp(
              'Oi ${devedor.nome.split(' ').first}! Passando pra lembrar dos '
              '${devedor.saldoFormatado} que ficaram. Consegue acertar essa semana?',
            ),
      ),
      aoVerDetalhe: widget.aoAbrirDevedor,
      aoCompartilharMes: (mes) => unawaited(_compartilharMes(mes)),
      aoVerResumo: widget.aoVerResumo,
      aoAssinar: widget.aoAbrirPro,
    );
  }
}

/// `3c` com o reconhecimento ligado: a transcrição chega em pedaços.
class _SheetDeEscutaAoVivo extends StatefulWidget {
  const _SheetDeEscutaAoVivo({required this.escuta});

  final Escuta escuta;

  @override
  State<_SheetDeEscutaAoVivo> createState() => _SheetDeEscutaAoVivoState();
}

class _SheetDeEscutaAoVivoState extends State<_SheetDeEscutaAoVivo> {
  String _transcricao = '';

  /// O motor é desligado uma vez só, venha o fim de onde vier.
  bool _encerrado = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      widget.escuta.ouvir((texto, definitivo) {
        if (!mounted) return;
        setState(() => _transcricao = texto);
      }),
    );
  }

  @override
  void dispose() {
    // O sheet também fecha por arrasto, pelo véu e pelo "voltar" do Android, e nenhum desses
    // caminhos passa por `_enviar` ou `_sair`. Sem isto o motor de reconhecimento ficava ligado
    // depois que a tela sumiu — indicador de microfone aceso no Android 12+, bateria indo
    // embora, e o próximo toque chamando `listen()` sobre uma sessão viva.
    if (!_encerrado) unawaited(widget.escuta.cancelar());
    super.dispose();
  }

  Future<void> _enviar() async {
    _encerrado = true;
    await widget.escuta.parar();
    if (!mounted) return;
    Navigator.of(context).pop(_transcricao);
  }

  Future<void> _sair([String? texto]) async {
    _encerrado = true;
    await widget.escuta.cancelar();
    if (!mounted) return;
    Navigator.of(context).pop(texto);
  }

  @override
  Widget build(BuildContext context) {
    return SheetDeEscuta(
      transcricao: _transcricao,
      aoEnviar: () => unawaited(_enviar()),
      aoCancelar: () => unawaited(_sair()),
      // "Aa" volta para o teclado com o que já foi dito, sem obrigar a repetir.
      aoDigitar: () => unawaited(_sair(_transcricao)),
    );
  }
}
