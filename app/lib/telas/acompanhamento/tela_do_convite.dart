import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/convite.dart';
import '../../dados/datas.dart';
import '../../dados/lembretes.dart' show diaEmSaoPaulo;
import '../../design/componentes/botoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/onboarding.dart';
import '../../design/cores.dart';
import '../../design/icones.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../../estado/chamada.dart';
import '../../estado/convite.dart';
import '../../estado/provedores.dart';

/// `49a`/`49d` — o convite aberto por um link, já com a pessoa dentro do app.
///
/// Os nove caminhos de `t49` terminam aqui: a tela só mostra quem convidou e quantas dívidas,
/// nenhum valor (RN-189). Qualquer convite que não serve vira `49d`, com o mesmo texto para os
/// cinco motivos (RN-191).
class FluxoDoConvite extends ConsumerStatefulWidget {
  const FluxoDoConvite({
    required this.hoje,
    required this.aoTrocarDeConta,
    this.convite,
    this.conviteId,
    this.aoAceito,
    super.key,
  }) : assert((convite == null) != (conviteId == null), 'pelo link ou pela notificação');

  /// `49a` — "Aceitar" leva direto ao detalhe de quem emprestou em "Eu devo" (`50b`).
  final ValueChanged<String>? aoAceito;

  /// Aberto por um link: o convite guardado no cofre (`t49`).
  final ConviteAberto? convite;

  /// Aberto pelo cartão de `48b`: o id basta, porque a notificação só existe para quem provou o
  /// e-mail (RN-190). Daqui, o cofre não é mexido — o convite de link que estiver lá é outro.
  final String? conviteId;
  final DateTime hoje;

  /// `49d` — "Trocar de conta": sai, e o convite continua guardado para a conta certa.
  final VoidCallback aoTrocarDeConta;

  @override
  ConsumerState<FluxoDoConvite> createState() => _FluxoDoConviteState();
}

class _FluxoDoConviteState extends ConsumerState<FluxoDoConvite> {
  PreviaDoConvite? _previa;
  bool _indisponivel = false;
  FalhaNaTela? _falha;
  int _falhasSeguidas = 0;
  bool _aceitando = false;

  /// Aceitar e recusar, um de cada vez: com o aceite no ar, um "Recusar" tocado em seguida
  /// mandaria a recusa de um convite que acabou de ser usado.
  bool _decidindo = false;

  PedidoSobreConvite get _pedido =>
      PedidoSobreConvite(token: widget.convite?.token, conviteId: widget.conviteId);

  /// Só o convite que veio por link mora no cofre.
  Future<void> _esquecerDoCofre() async {
    if (widget.convite != null) await ref.read(conviteProvider.notifier).esquecer();
  }

  @override
  void initState() {
    super.initState();
    _ler();
  }

  Future<void> _ler() async {
    setState(() => _falha = null);
    try {
      final previa = await chamarApi(
        ref,
        () => ref.read(acompanhamentoApiProvider).verConvite(_pedido),
      );
      if (!mounted) return;
      setState(() {
        _previa = previa;
        _falhasSeguidas = 0;
      });
    } catch (bruto) {
      _falhou(bruto);
    }
  }

  /// RN-191 vira `49d`; o resto (rede, servidor) é a tela de erro de sempre, com "Tentar de novo".
  void _falhou(Object bruto) {
    final falha = FalhaNaTela.de(bruto);
    if (falha.regra == 'RN-191') {
      // Ainda no cofre: "Trocar de conta" leva o convite para a conta certa. Sai dele quando a
      // pessoa vai para o Início.
      setState(() => _indisponivel = true);
      return;
    }
    setState(() {
      _falha = falha;
      _falhasSeguidas++;
    });
  }

  /// Fecha a tela e diz o que aconteceu no Início.
  void _sair(String? aviso) {
    // O aviso vive no `Overlay` da raiz: sobrevive à tela que sai.
    if (aviso != null) ref.read(avisosProvider).mostrar(context, aviso);
    Navigator.of(context).pop();
  }

  Future<void> _aceitar() async {
    if (_decidindo) return;
    _decidindo = true;
    setState(() => _aceitando = true);
    try {
      final aceito = await chamarApi(
        ref,
        () => ref.read(acompanhamentoApiProvider).aceitarConvite(_pedido),
      );
      await _esquecerDoCofre();
      if (!mounted) return;
      _sair('Agora você acompanha ${aceito?.nome ?? _previa!.quemConvidou}');
      if (aceito != null) widget.aoAceito?.call(aceito.quemEmprestouId);
    } catch (bruto) {
      _decidindo = false;
      if (!mounted) return;
      setState(() => _aceitando = false);
      final falha = FalhaNaTela.de(bruto);
      if (falha.regra == 'RN-191') return _falhou(bruto);
      ref.read(avisosProvider).mostrar(context, falha.mensagem);
    }
  }

  /// "Recusar" fecha sem confirmação. Quem emprestou nunca fica sabendo (RN-187).
  Future<void> _recusar() async {
    if (_decidindo) return;
    _decidindo = true;
    try {
      await chamarApi(ref, () => ref.read(acompanhamentoApiProvider).recusarConvite(_pedido));
      await _esquecerDoCofre();
      if (!mounted) return;
      // Vindo de Notificações, volta para lá sem aviso: o cartão é que vira "Você recusou".
      _sair(widget.conviteId == null ? 'Convite recusado' : null);
    } catch (bruto) {
      _decidindo = false;
      if (!mounted) return;
      final falha = FalhaNaTela.de(bruto);
      if (falha.regra == 'RN-191') return _falhou(bruto);
      ref.read(avisosProvider).mostrar(context, falha.mensagem);
    }
  }

  /// O ✕ deixa para depois: o convite sai do cofre (pelo `PopScope`), e o link continua valendo.
  void _fechar() => _sair(null);

  @override
  Widget build(BuildContext context) {
    final nomeDaConta = ref.watch(perfilProvider)?.nome;
    // Toda saída desta tela tira o convite do cofre: o ✕, o voltar do sistema, "Ir pro Início".
    // Guardado, ele voltaria a abrir a cada login — inclusive para outra conta no mesmo aparelho,
    // que poderia aceitar o convite por link de quem saiu. Só "Trocar de conta" o mantém, e ela
    // não passa por aqui: sair recria o navegador.
    return PopScope(
      onPopInvokedWithResult: (saiu, _) {
        if (saiu) unawaited(_esquecerDoCofre());
      },
      child: _tela(nomeDaConta),
    );
  }

  Widget _tela(String? nomeDaConta) {
    if (_indisponivel) {
      return TelaDoConviteIndisponivel(
        nomeDaConta: nomeDaConta,
        aoIrProInicio: () => _sair(null),
        aoTrocarDeConta: widget.aoTrocarDeConta,
      );
    }
    if (_falha case final falha?) {
      return TelaDeErro(
        semInternet: falha.semInternet,
        falhasSeguidas: _falhasSeguidas,
        aoTentarDeNovo: _ler,
        aoFalarComSuporte: () => abrirSuporte(ref),
      );
    }
    final previa = _previa;
    return TelaDoConvite(
      previa: previa,
      nomeDaConta: nomeDaConta,
      valeAte: previa == null ? '' : dataCurta(diaEmSaoPaulo(previa.valeAte), widget.hoje),
      aceitando: _aceitando,
      aoAceitar: _aceitar,
      aoRecusar: _recusar,
      aoFechar: _fechar,
    );
  }
}

/// `49a` — de quem é, quantas dívidas, aceitar ou recusar. Sem a prévia ainda, só o ✕.
class TelaDoConvite extends StatelessWidget {
  const TelaDoConvite({
    required this.previa,
    required this.nomeDaConta,
    required this.valeAte,
    required this.aoAceitar,
    required this.aoRecusar,
    required this.aoFechar,
    this.aceitando = false,
    super.key,
  });

  final PreviaDoConvite? previa;

  /// "Marina vai ver que você aceitou, com o nome da sua conta" — a contrapartida justa.
  final String? nomeDaConta;
  final String valeAte;
  final bool aceitando;
  final VoidCallback aoAceitar;
  final VoidCallback aoRecusar;
  final VoidCallback aoFechar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final previa = this.previa;
    return Scaffold(
      backgroundColor: cores.superficie,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 16, 0),
              child: Align(
                alignment: Alignment.centerRight,
                child: BotaoVoltar(aoTocar: aoFechar, circular: true, icone: Icones.fechar),
              ),
            ),
            if (previa != null) ...[
              Expanded(child: _corpo(context, previa)),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    BotaoMeDeve.primario(
                      rotulo: 'Aceitar e ver as dívidas',
                      altura: 54,
                      rotuloForte: true,
                      carregando: aceitando,
                      aoTocar: aoAceitar,
                    ),
                    const SizedBox(height: Medidas.espaco8),
                    Center(
                      child: BotaoDeTexto(
                        rotulo: 'Recusar',
                        cor: cores.textoSecundario,
                        aoTocar: aoRecusar,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _corpo(BuildContext context, PreviaDoConvite previa) {
    final cores = context.cores;
    final quem = previa.quemConvidou;
    // "os pagamentos que Marina anotar": o primeiro nome, como numa conversa.
    final primeiroNome = quem.split(' ').first;
    final quantas = previa.quantidadeDeDividas;
    final anotadas = quantas == 1 ? '1 dívida anotada' : '$quantas dívidas anotadas';
    final apoio = Tipos.corpoLongo.copyWith(color: cores.textoDeApoio);
    Widget linha(Icone icone, InlineSpan texto) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icone.desenho, size: 20, color: cores.acao),
        ),
        const SizedBox(width: Medidas.espaco12),
        Expanded(child: Text.rich(texto, style: apoio)),
      ],
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: cores.containerVerde, shape: BoxShape.circle),
              child: Text(
                quem.characters.first.toUpperCase(),
                style: Tipos.inicialDoConvite.copyWith(color: cores.acaoEscura),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '$quem te convidou pra acompanhar o que você deve',
            style: Tipos.tituloDoConviteAberto,
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: cores.superficieApoio,
              borderRadius: BorderRadius.circular(999),
            ),
            // RN-199 — quem já acompanha essa conta por outra pessoa da lista dela ganha "Mais".
            child: Text(
              previa.jaAcompanha ? 'Mais $anotadas' : anotadas,
              style: Tipos.chipEmDestaque.copyWith(color: cores.textoDeApoio),
            ),
          ),
          const SizedBox(height: 18),
          linha(
            Icones.acompanhar,
            TextSpan(
              text:
                  'Você vê os valores, os prazos e os pagamentos que $primeiroNome anotar, agora e '
                  'depois.',
            ),
          ),
          const SizedBox(height: Medidas.espaco12),
          linha(
            Icones.soLeitura,
            const TextSpan(
              text: 'Você só acompanha: não precisa anotar nada, e nada dá pra mudar.',
            ),
          ),
          const SizedBox(height: Medidas.espaco12),
          linha(
            Icones.informacao,
            TextSpan(
              text: '$primeiroNome vai ver que você aceitou, com o nome da sua conta',
              children: [
                if (nomeDaConta case final nome?) ...[
                  const TextSpan(text: ': '),
                  TextSpan(
                    text: nome,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
                const TextSpan(text: '.'),
              ],
            ),
          ),
          const SizedBox(height: Medidas.espaco12),
          linha(Icones.sairQuandoQuiser, const TextSpan(text: 'Dá pra sair quando quiser.')),
          const SizedBox(height: 18),
          Text(
            'Convite válido até $valeAte.',
            style: Tipos.status.copyWith(color: cores.textoSecundario),
          ),
        ],
      ),
    );
  }
}

/// `49d` — a mesma tela e o mesmo texto para os cinco motivos (RN-191). "Conectado como…"
/// aparece sempre: não é pista do motivo, e resolve o caso mais comum, a conta errada.
class TelaDoConviteIndisponivel extends StatelessWidget {
  const TelaDoConviteIndisponivel({
    required this.nomeDaConta,
    required this.aoIrProInicio,
    required this.aoTrocarDeConta,
    super.key,
  });

  final String? nomeDaConta;
  final VoidCallback aoIrProInicio;
  final VoidCallback aoTrocarDeConta;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final miudo = Tipos.status.copyWith(color: cores.textoSecundario, height: 1.5);
    return Scaffold(
      backgroundColor: cores.superficie,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 36),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: cores.superficieApoio,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icones.conviteIndisponivel.desenho,
                        size: 34,
                        color: cores.textoSecundario,
                      ),
                    ),
                    const SizedBox(height: Medidas.espaco12),
                    Text(
                      'Este convite não está mais disponível',
                      style: Tipos.tituloDoConvite,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: Medidas.espaco12),
                    Text(
                      'Se quiser acompanhar, peça um convite novo pra quem te mandou.',
                      style: Tipos.corpoLongo.copyWith(color: cores.textoSecundario),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BotaoMeDeve.primario(
                    rotulo: 'Ir pro Início',
                    altura: 54,
                    rotuloForte: true,
                    aoTocar: aoIrProInicio,
                  ),
                  // `49d` — a frase só informa; quem toca é o botão de texto embaixo, alvo de 48.
                  if (nomeDaConta case final nome?) ...[
                    const SizedBox(height: 10),
                    Text('Conectado como $nome', style: miudo, textAlign: TextAlign.center),
                  ],
                  Center(
                    child: BotaoDeTexto(
                      rotulo: 'Trocar de conta',
                      cor: cores.acao,
                      aoTocar: aoTrocarDeConta,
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
