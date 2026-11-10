import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/datas.dart';
import '../../dados/lembretes.dart' show diaEmSaoPaulo;
import '../../design/componentes/botoes.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/formulario.dart';
import '../../design/cores.dart';
import '../../design/icones.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../acompanhamento/tela_do_convite.dart';

/// `48b`, `48c` e `48e` — Notificações, aberta pelo sino. Nesta versão, só convites (RN-197).
class FluxoDasNotificacoes extends ConsumerStatefulWidget {
  const FluxoDasNotificacoes({
    required this.hoje,
    required this.aoTrocarDeConta,
    this.aoAceito,
    super.key,
  });

  /// `49a` → `50b`: aceito daqui, o detalhe de quem emprestou abre por cima.
  final ValueChanged<String>? aoAceito;

  /// Injetado pela casca — a tela não lê o relógio (RN-061).
  final DateTime hoje;

  /// Para a `49d` aberta daqui.
  final VoidCallback aoTrocarDeConta;

  @override
  ConsumerState<FluxoDasNotificacoes> createState() => _FluxoDasNotificacoesState();
}

class _FluxoDasNotificacoesState extends ConsumerState<FluxoDasNotificacoes> {
  Notificacoes? _lidas;
  FalhaNaTela? _falha;
  int _falhasSeguidas = 0;
  bool _pedindoCodigo = false;

  @override
  void initState() {
    super.initState();
    unawaited(_ler());
  }

  Future<void> _ler() async {
    setState(() => _falha = null);
    final api = ref.read(acompanhamentoApiProvider);
    try {
      final lidas = await chamarApi(ref, api.lerNotificacoes);
      if (!mounted) return;
      setState(() {
        _lidas = lidas;
        _falhasSeguidas = 0;
      });
      // `48a` — o ponto do sino some porque a pessoa abriu Notificações, mesmo sem decidir.
      unawaited(_marcarVistas(api));
    } catch (bruto) {
      if (!mounted) return;
      setState(() {
        _falha = FalhaNaTela.de(bruto);
        _falhasSeguidas++;
      });
    }
  }

  Future<void> _marcarVistas(AcompanhamentoApi api) async {
    try {
      await chamarApi(ref, api.marcarNotificacoesVistas);
    } catch (_) {
      // O ponto fica até a próxima abertura: nada que a pessoa precise saber.
    }
  }

  /// `48c` → `48d`: o código vai, e a tela do código abre.
  Future<void> _pedirCodigo() async {
    // Sem trava aqui: o botão fica desligado enquanto o pedido está no ar.
    setState(() => _pedindoCodigo = true);
    try {
      await chamarApi(ref, () => ref.read(acompanhamentoApiProvider).pedirCodigo());
      if (!mounted) return;
      setState(() => _pedindoCodigo = false);
      final confirmou = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => FluxoDoCodigo(email: ref.read(perfilProvider)?.email ?? ''),
        ),
      );
      if (confirmou == true && mounted) await _ler();
    } catch (bruto) {
      if (!mounted) return;
      setState(() => _pedindoCodigo = false);
      ref.read(avisosProvider).mostrar(context, FalhaNaTela.de(bruto).mensagem);
    }
  }

  Future<void> _verConvite(ConviteRecebido convite) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FluxoDoConvite(
          conviteId: convite.id,
          hoje: widget.hoje,
          aoTrocarDeConta: widget.aoTrocarDeConta,
          aoAceito: widget.aoAceito,
        ),
      ),
    );
    // O cartão vira "Você aceitou" ou "Você recusou".
    if (mounted) await _ler();
  }

  String _dia(DateTime instante) => dataCurta(diaEmSaoPaulo(instante), widget.hoje);

  @override
  Widget build(BuildContext context) {
    if (_falha case final falha?) {
      return TelaDeErro(
        semInternet: falha.semInternet,
        falhasSeguidas: _falhasSeguidas,
        aoTentarDeNovo: () => unawaited(_ler()),
        aoFalarComSuporte: () => abrirSuporte(ref),
      );
    }
    return TelaDasNotificacoes(
      lidas: _lidas,
      email: ref.watch(perfilProvider)?.email ?? '',
      hoje: widget.hoje,
      dia: _dia,
      pedindoCodigo: _pedindoCodigo,
      aoVoltar: () => Navigator.of(context).pop(),
      aoConfirmarEmail: () => unawaited(_pedirCodigo()),
      aoVerConvite: (convite) => unawaited(_verConvite(convite)),
    );
  }
}

/// `48b`/`48c`/`48e`. Sem as notificações lidas, o esqueleto.
class TelaDasNotificacoes extends StatelessWidget {
  const TelaDasNotificacoes({
    required this.lidas,
    required this.email,
    required this.hoje,
    required this.dia,
    required this.aoVoltar,
    required this.aoConfirmarEmail,
    required this.aoVerConvite,
    this.pedindoCodigo = false,
    super.key,
  });

  final Notificacoes? lidas;

  /// O e-mail da própria conta, que `48c` mostra.
  final String email;
  final DateTime hoje;
  final String Function(DateTime) dia;
  final bool pedindoCodigo;
  final VoidCallback aoVoltar;
  final VoidCallback aoConfirmarEmail;
  final ValueChanged<ConviteRecebido> aoVerConvite;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final lidas = this.lidas;
    return Scaffold(
      backgroundColor: cores.superficie,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: CabecalhoDeTela(titulo: 'Notificações', aoVoltar: aoVoltar),
            ),
            Expanded(
              child: switch (lidas) {
                null => ListView(
                  padding: const EdgeInsets.fromLTRB(20, Medidas.espaco16, 20, 0),
                  children: const [EsqueletoDeCard()],
                ),
                Notificacoes(emailConfirmado: false) => _semEmail(context),
                Notificacoes(convites: []) => _vazia(context),
                _ => _lista(context, lidas.convites),
              },
            ),
          ],
        ),
      ),
    );
  }

  /// `48c` — o mesmo cartão para todo mundo: a tela não diz se existe convite (RN-190).
  Widget _semEmail(BuildContext context) {
    final cores = context.cores;
    final corpo = Tipos.textoDaObservacao.copyWith(color: cores.textoDeApoio);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, Medidas.espaco16, 20, 0),
      children: [
        Container(
          padding: const EdgeInsets.all(Medidas.espaco16),
          decoration: BoxDecoration(
            color: cores.containerVerde,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icones.email.desenho, size: 24, color: cores.acaoEscura),
                  const SizedBox(width: Medidas.espaco12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Confirme seu e-mail pra receber convites aqui',
                          style: Tipos.tituloDoAvisoDeEmail.copyWith(color: cores.texto),
                        ),
                        const SizedBox(height: 4),
                        Text.rich(
                          TextSpan(
                            text: 'Quem te emprestou pode te convidar pelo seu e-mail, ',
                            children: [
                              TextSpan(
                                text: email,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const TextSpan(
                                text:
                                    '. Pra mostrar esses convites, a gente precisa saber que ele '
                                    'é seu. É uma vez só.',
                              ),
                            ],
                          ),
                          style: corpo,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Medidas.espaco12),
              BotaoMeDeve.primario(
                rotulo: 'Confirmar e-mail',
                altura: 48,
                carregando: pedindoCodigo,
                aoTocar: aoConfirmarEmail,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          // Nada de "Nada por aqui": afirmaria que não há convite.
          child: Text(
            'Os convites aparecem aqui depois que você confirmar o e-mail.',
            style: Tipos.textoDaObservacao.copyWith(color: cores.textoSecundario),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }

  /// `48e`.
  Widget _vazia(BuildContext context) {
    final cores = context.cores;
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 0, 40, 120),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icones.notificacoes.desenho, size: 48, color: cores.acao),
          const SizedBox(height: 10),
          Text('Nenhuma notificação', style: Tipos.tituloSecao, textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Text(
            'Quando alguém que te emprestou te convidar pra acompanhar uma dívida, o convite '
            'aparece aqui.',
            style: Tipos.corpoLongo.copyWith(color: cores.textoSecundario),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// `48b` — o pendente em cima, com o botão; os resolvidos em "Antes", como histórico.
  Widget _lista(BuildContext context, List<ConviteRecebido> convites) {
    final cores = context.cores;
    final novos = [
      for (final c in convites)
        if (c.estado == 'pendente') c,
    ];
    final antes = [
      for (final c in convites)
        if (c.estado != 'pendente') c,
    ];
    final rotulo = Tipos.rotuloDoGrupo.copyWith(color: cores.textoSecundario);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, Medidas.espaco16, 20, 24),
      children: [
        if (novos.isNotEmpty) ...[
          Text('NOVOS', style: rotulo),
          for (final convite in novos) ...[
            const SizedBox(height: Medidas.espaco12),
            _Pendente(
              convite: convite,
              quando: '${_hojeOu(convite.criadoEm)} · vale até ${dia(convite.valeAte)}',
              aoVer: () => aoVerConvite(convite),
            ),
          ],
          const SizedBox(height: 20),
        ],
        if (antes.isNotEmpty) ...[
          Text('ANTES', style: rotulo),
          const SizedBox(height: 4),
          for (final convite in antes) _Resolvido(convite: convite, situacao: _situacao(convite)),
          const SizedBox(height: 18),
        ],
        Text(
          'Por enquanto, só convites aparecem aqui.',
          style: Tipos.minimo.copyWith(color: cores.dica),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  String _hojeOu(DateTime instante) {
    final data = diaEmSaoPaulo(instante);
    final eHoje = data.year == hoje.year && data.month == hoje.month && data.day == hoje.day;
    return eHoje ? 'Hoje' : dia(instante);
  }

  /// "Você aceitou · 02/11", "Expirou · 21/10".
  String _situacao(ConviteRecebido convite) {
    final quando = dia(convite.resolvidoEm ?? convite.valeAte);
    return switch (convite.estado) {
      'aceito' => 'Você aceitou · $quando',
      'recusado' => 'Você recusou · $quando',
      'expirou' => 'Expirou · $quando',
      _ => 'Não está mais disponível · $quando',
    };
  }
}

/// O disco cinza com a inicial: o avatar fora das listas (App 3, "Estilo herdado").
class _Inicial extends StatelessWidget {
  const _Inicial(this.nome);

  final String nome;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return ExcludeSemantics(
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: cores.superficieApoio, shape: BoxShape.circle),
        child: Text(
          nome.characters.first.toUpperCase(),
          style: Tipos.inicialDoPerfil.copyWith(color: cores.letraDoAvatar),
        ),
      ),
    );
  }
}

/// "**Marina Alves** te convidou pra acompanhar o que você deve." — sem valor nem quantidade.
TextSpan _frase(String quem) => TextSpan(
  children: [
    TextSpan(
      text: quem,
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
    const TextSpan(text: ' te convidou pra acompanhar o que você deve.'),
  ],
);

class _Pendente extends StatelessWidget {
  const _Pendente({required this.convite, required this.quando, required this.aoVer});

  final ConviteRecebido convite;
  final String quando;
  final VoidCallback aoVer;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cores.superficie,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cores.acao, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Inicial(convite.quemConvidou),
              const SizedBox(width: Medidas.espaco12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      _frase(convite.quemConvidou),
                      style: Tipos.textoDaNotificacao.copyWith(color: cores.texto),
                    ),
                    const SizedBox(height: 4),
                    Text(quando, style: Tipos.minimo.copyWith(color: cores.textoSecundario)),
                  ],
                ),
              ),
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 6, left: Medidas.espaco8),
                decoration: BoxDecoration(color: cores.aviso, shape: BoxShape.circle),
              ),
            ],
          ),
          const SizedBox(height: Medidas.espaco12),
          BotaoMeDeve.primario(rotulo: 'Ver convite', altura: 48, aoTocar: aoVer),
        ],
      ),
    );
  }
}

class _Resolvido extends StatelessWidget {
  const _Resolvido({required this.convite, required this.situacao});

  final ConviteRecebido convite;
  final String situacao;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final aceito = convite.estado == 'aceito';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Medidas.espaco12, horizontal: 2),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: cores.divisorDaLista)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Inicial(convite.quemConvidou),
          const SizedBox(width: Medidas.espaco12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  _frase(convite.quemConvidou),
                  style: Tipos.textoDaNotificacao.copyWith(
                    color: aceito ? cores.textoDeApoio : cores.textoSecundario,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  situacao,
                  style: aceito
                      ? Tipos.minimoForte.copyWith(color: cores.acaoEscura)
                      : Tipos.minimo.copyWith(color: cores.textoSecundario),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `48d` — provar o e-mail com o código de 6 números (RN-190). Ao acertar, volta para `48b`.
class FluxoDoCodigo extends ConsumerStatefulWidget {
  const FluxoDoCodigo({required this.email, super.key});

  final String email;

  @override
  ConsumerState<FluxoDoCodigo> createState() => _FluxoDoCodigoState();
}

class _FluxoDoCodigoState extends ConsumerState<FluxoDoCodigo> {
  String? _erro;
  bool _confirmando = false;

  Future<void> _confirmar(String codigo) async {
    if (_confirmando) return;
    setState(() {
      _confirmando = true;
      _erro = null;
    });
    try {
      await chamarApi(
        ref,
        () =>
            ref.read(acompanhamentoApiProvider).confirmarEmail(PedidoDeConfirmacao(codigo: codigo)),
      );
      if (!mounted) return;
      ref.read(avisosProvider).mostrar(context, 'E-mail confirmado');
      Navigator.of(context).pop(true);
    } catch (bruto) {
      if (!mounted) return;
      // "Código errado. Confira e tente de novo." — embaixo das caixas, só no envio.
      setState(() {
        _confirmando = false;
        _erro = FalhaNaTela.de(bruto).mensagem;
      });
    }
  }

  Future<bool> _reenviar() async {
    try {
      await chamarApi(ref, () => ref.read(acompanhamentoApiProvider).pedirCodigo());
      return true;
    } catch (bruto) {
      if (mounted) ref.read(avisosProvider).mostrar(context, FalhaNaTela.de(bruto).mensagem);
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return TelaDoCodigo(
      email: widget.email,
      erro: _erro,
      confirmando: _confirmando,
      aoConfirmar: _confirmar,
      aoReenviar: _reenviar,
      aoVoltar: () => Navigator.of(context).pop(false),
    );
  }
}

/// As seis caixas, o botão e o "Reenviar em 0:42" (RN-190: um código por minuto).
class TelaDoCodigo extends StatefulWidget {
  const TelaDoCodigo({
    required this.email,
    required this.aoConfirmar,
    required this.aoReenviar,
    required this.aoVoltar,
    this.erro,
    this.confirmando = false,
    super.key,
  });

  final String email;
  final String? erro;
  final bool confirmando;
  final ValueChanged<String> aoConfirmar;
  final Future<bool> Function() aoReenviar;
  final VoidCallback aoVoltar;

  /// O intervalo entre códigos que a API aceita (RN-190).
  static const espera = Duration(minutes: 1);

  @override
  State<TelaDoCodigo> createState() => _TelaDoCodigoState();
}

class _TelaDoCodigoState extends State<TelaDoCodigo> {
  final _codigo = TextEditingController();
  final _foco = FocusNode();
  Timer? _relogio;
  late int _faltam;

  @override
  void initState() {
    super.initState();
    _codigo.addListener(() => setState(() {}));
    _foco.addListener(() => setState(() {}));
    _contar();
  }

  /// O código acabou de sair: o próximo só daqui a um minuto.
  void _contar() {
    _faltam = TelaDoCodigo.espera.inSeconds;
    _relogio?.cancel();
    _relogio = Timer.periodic(const Duration(seconds: 1), (relogio) {
      setState(() => _faltam--);
      if (_faltam <= 0) relogio.cancel();
    });
  }

  Future<void> _reenviar() async {
    if (await widget.aoReenviar() && mounted) setState(_contar);
  }

  /// O botão fica ligado, como no desenho. Com menos de 6 números o código está errado, e isso
  /// se diz aqui: mandado, ele gastaria uma das 5 tentativas (RN-190).
  String? _incompleto;

  void _enviar(String digitos) {
    if (digitos.length < 6) {
      setState(() => _incompleto = 'Código errado. Confira e tente de novo.');
      return;
    }
    setState(() => _incompleto = null);
    widget.aoConfirmar(digitos);
  }

  @override
  void dispose() {
    _relogio?.cancel();
    _codigo.dispose();
    _foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final digitos = _codigo.text;
    final minutos = _faltam ~/ 60;
    final segundos = (_faltam % 60).toString().padLeft(2, '0');
    return Scaffold(
      backgroundColor: cores.superficie,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          children: [
            CabecalhoDeTela(titulo: '', aoVoltar: widget.aoVoltar),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 20, 4, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Digite o código', style: Tipos.tituloDoConviteAberto),
                  const SizedBox(height: Medidas.espaco16),
                  Text.rich(
                    TextSpan(
                      text: 'Mandamos 6 números pra ',
                      children: [
                        TextSpan(
                          text: widget.email,
                          style: TextStyle(fontWeight: FontWeight.w700, color: cores.texto),
                        ),
                        const TextSpan(text: '. Olhe também no spam.'),
                      ],
                    ),
                    style: Tipos.corpoLongo.copyWith(color: cores.textoSecundario),
                  ),
                  const SizedBox(height: 20),
                  // Um campo só, por baixo das caixas: o teclado numérico, e colar o código do
                  // e-mail preenche as seis de uma vez.
                  Stack(
                    children: [
                      Row(
                        children: [
                          for (var i = 0; i < 6; i++) ...[
                            if (i > 0) const SizedBox(width: Medidas.espaco8),
                            Expanded(
                              child: _Caixa(
                                digito: i < digitos.length ? digitos[i] : '',
                                atual: i == digitos.length && _foco.hasFocus,
                                preenchida: i < digitos.length,
                              ),
                            ),
                          ],
                        ],
                      ),
                      Positioned.fill(
                        child: Opacity(
                          opacity: 0,
                          // Invisível, mas é ele que o TalkBack encontra e foca.
                          alwaysIncludeSemantics: true,
                          child: TextField(
                            controller: _codigo,
                            focusNode: _foco,
                            autofocus: true,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Código de 6 números',
                              border: InputBorder.none,
                            ),
                            onSubmitted: (_) => _enviar(digitos),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_incompleto ?? widget.erro case final erro?) ...[
                    const SizedBox(height: Medidas.espaco8),
                    Text(erro, style: Tipos.erroDeCampo.copyWith(color: cores.destrutiva)),
                  ],
                  const SizedBox(height: Medidas.espaco16),
                  BotaoMeDeve.primario(
                    rotulo: 'Confirmar e-mail',
                    altura: 54,
                    rotuloForte: true,
                    carregando: widget.confirmando,
                    aoTocar: () => _enviar(digitos),
                  ),
                  const SizedBox(height: Medidas.espaco8),
                  Center(
                    child: _faltam > 0
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: Text.rich(
                              TextSpan(
                                text: 'Não chegou? ',
                                children: [
                                  TextSpan(
                                    text: 'Reenviar em $minutos:$segundos',
                                    style: TextStyle(
                                      color: cores.acao,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              style: Tipos.apoio.copyWith(color: cores.textoSecundario),
                            ),
                          )
                        : BotaoDeTexto(
                            rotulo: 'Não chegou? Reenviar o código',
                            cor: cores.acao,
                            aoTocar: () => unawaited(_reenviar()),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Caixa extends StatelessWidget {
  const _Caixa({required this.digito, required this.atual, required this.preenchida});

  final String digito;
  final bool atual;
  final bool preenchida;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      height: 60,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          width: 1.5,
          color: atual
              ? cores.acao
              : preenchida
              ? cores.divisor
              : cores.borda,
        ),
      ),
      child: Text(digito, style: Tipos.digitoDoCodigo.copyWith(color: cores.texto)),
    );
  }
}
