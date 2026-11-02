import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/erros.dart';
import '../../dados/links.dart';
import '../../estado/tema.dart';
import '../../design/componentes/inicio.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../../design/componentes/sheet.dart';
import '../inicio/tela_inicio.dart';
import '../onboarding/entrar.dart';
import 'tela_ajustes.dart';
import 'fluxo_exportar.dart';
import 'telas_de_conta.dart';

/// Liga `1l` e as telas de conta (`9a`, `9b`, `9c`) à API.
class FluxoDeAjustes extends ConsumerStatefulWidget {
  const FluxoDeAjustes({
    required this.hoje,
    required this.aoTrocarAba,
    required this.aoAbrirTeo,
    required this.aoAbrirPro,
    required this.aoSairDaConta,
    super.key,
  });

  /// Injetado pela casca — a folha de exportação escreve um ano na tela, e ele tem de ser o
  /// mesmo dia civil que o servidor usa para recortar (RN-061).
  final DateTime hoje;

  final ValueChanged<Aba> aoTrocarAba;

  /// `22a` — o Téo na barra de abas.
  final VoidCallback aoAbrirTeo;
  final VoidCallback aoAbrirPro;

  /// Sair e excluir conta levam ao mesmo lugar: a tela de entrar (`8c`).
  final VoidCallback aoSairDaConta;

  @override
  ConsumerState<FluxoDeAjustes> createState() => _FluxoDeAjustesState();
}

class _FluxoDeAjustesState extends ConsumerState<FluxoDeAjustes> {
  EstadoDoInicio _estado = EstadoDoInicio.carregando;
  bool _semInternet = false;
  int _falhasSeguidas = 0;

  /// `1l` mostra a versão instalada e o preço que a loja informou — nenhum dos dois é constante
  /// no código: a versão muda a cada publicação, e o preço muda por país.
  String _versao = '';
  String? _preco;
  bool _mesGratis = true;

  /// O celular não deixa o app notificar. Relido ao voltar para o app: é nas configurações do
  /// celular, fora daqui, que a pessoa libera.
  bool _bloqueadas = false;
  late final AppLifecycleListener _vigia;

  /// `1l` — o que impediu de gravar o interruptor. É o único caminho de escrita do app cujo erro
  /// não tinha para onde ir.

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
    unawaited(_lerVersao());
    unawaited(_lerPreco());
    unawaited(_lerBloqueio());
    _vigia = AppLifecycleListener(onResume: () => unawaited(_lerBloqueio()));
  }

  @override
  void dispose() {
    _vigia.dispose();
    super.dispose();
  }

  Future<void> _lerBloqueio() async {
    final bloqueadas = await ref.read(lembretesProvider).bloqueadas();
    if (mounted) setState(() => _bloqueadas = bloqueadas);
  }

  Future<void> _lerVersao() async {
    final numero = await ref.read(versaoProvider).numero();
    if (mounted) setState(() => _versao = numero);
  }

  Future<void> _lerPreco() async {
    final oferta = await ref.read(lojaProvider).oferta();
    if (!mounted) return;
    setState(() {
      _preco = oferta?.preco;
      _mesGratis = oferta?.mesGratis ?? true;
    });
  }

  Future<void> _carregar() async {
    setState(() => _estado = EstadoDoInicio.carregando);
    try {
      final perfil = await chamarApi(ref, () => ref.read(contaApiProvider).lerConfiguracoes());
      if (!mounted) return;
      ref.read(perfilProvider.notifier).state = perfil;
      setState(() {
        _falhasSeguidas = 0;
        _estado = EstadoDoInicio.comDados;
      });
    } catch (bruto) {
      if (!mounted) return;
      final falha = FalhaNaTela.de(bruto);
      setState(() {
        _semInternet = falha.semInternet;
        _falhasSeguidas++;
        _estado = EstadoDoInicio.erro;
      });
    }
  }

  /// Os toggles de `1l` mudam na hora e voltam sozinhos se a chamada falhar.
  Future<void> _mudarLembretes(Perfil atual, {bool? atraso, bool? diario}) async {
    // A permissão vem antes de salvar. Pedida depois, a recusa deixava o interruptor ligado e
    // nenhum lembrete chegando. Recusou: nada muda, e a pessoa fica sabendo onde liberar —
    // depois da segunda recusa o Android nem mostra mais o pedido, e o toque parecia não pegar.
    if (atraso ?? diario ?? false) {
      final permitidas = await ref.read(lembretesProvider).preparar();
      if (!mounted) return;
      setState(() => _bloqueadas = !permitidas);
      if (!permitidas) {
        ref.read(falhaAoSalvarProvider.notifier).state =
            'O celular está bloqueando as notificações do Me Deve. Libere nas configurações '
            'para receber os lembretes.';
        return;
      }
    }

    final antes = atual;
    // Remontar o perfil campo a campo esquecia o que não fosse citado: `assinanteDesde` sumia e
    // `12b` passava a mostrar "Assinante desde —" depois de qualquer toque num interruptor.
    ref.read(perfilProvider.notifier).state = Perfil(
      id: atual.id,
      nome: atual.nome,
      email: atual.email,
      lembreteAtraso: atraso ?? atual.lembreteAtraso,
      lembreteDiario: diario ?? atual.lembreteDiario,
      tema: atual.tema,
      pro: atual.pro,
      proAte: atual.proAte,
      assinanteDesde: atual.assinanteDesde,
      emCarencia: atual.emCarencia,
      assinaturaCancelada: atual.assinaturaCancelada,
      relatoriosNoMes: atual.relatoriosNoMes,
    );

    try {
      final salvo = await chamarApi(
        ref,
        () => ref
            .read(contaApiProvider)
            .atualizarConfiguracoes(
              PedidoDeConfiguracoes(lembreteAtraso: atraso, lembreteDiario: diario),
            ),
      );
      // O que ficou guardado é o que o servidor devolve, e não o que a tela montou. O perfil
      // montado à mão ficava com o `tema` do momento da abertura: mexer num interruptor depois
      // de trocar a aparência desfazia a troca, porque a raiz sincroniza a pele pelo perfil.
      final perfil = salvo?.perfil;
      if (perfil != null) ref.read(perfilProvider.notifier).state = perfil;
    } catch (bruto) {
      // O toggle volta ao que estava, para a tela não mentir — e a pessoa fica sabendo por quê.
      // Voltar em silêncio parecia o interruptor não funcionar.
      ref.read(perfilProvider.notifier).state = antes;
      ref.read(falhaAoSalvarProvider.notifier).state = FalhaNaTela.de(bruto).mensagem;
      return;
    }

    // Salvo: o agendamento muda já, e não na próxima abertura do app.
    if (!mounted) return;
    await reagendarLembretes(ref);
  }

  /// RN-149 — a aparência vai para a conta, como os interruptores ao lado dela.
  ///
  /// Pinta antes de salvar: trocar o tema e esperar a rede para ver a tela mudar seria pior que
  /// não ter a opção. Se o servidor recusar, volta a pele anterior e diz por quê — o mesmo
  /// caminho dos lembretes.
  Future<void> _mudarAparencia(ThemeMode modo) async {
    final antes = ref.read(temaEscolhidoProvider);
    if (modo == antes) return;
    final pedido = TemaEscolhido.nomeNaConta(modo);
    await ref.read(temaEscolhidoProvider.notifier).escolher(modo);

    try {
      final salvo = await chamarApi(
        ref,
        () =>
            ref.read(contaApiProvider).atualizarConfiguracoes(PedidoDeConfiguracoes(tema: pedido)),
      );
      final perfil = salvo?.perfil;
      // Um servidor anterior a RN-149 **ignora** o campo e responde 200: a escolha morreria no
      // cofre, e a primeira recarga de perfil a desfaria sem nada dizer. Aqui isso vira falha,
      // com a mesma volta atrás de qualquer recusa.
      if (perfil == null || perfil.tema != pedido) {
        throw const ErroDaApiLocal(
          status: 409,
          mensagem: 'Não conseguimos guardar a aparência nesta conta.',
        );
      }
      ref.read(perfilProvider.notifier).state = perfil;
    } catch (bruto) {
      // A pele volta mesmo que a pessoa já tenha saído da tela: o tema é do app inteiro, e
      // deixar o app escuro por uma escolha que não foi salva é a tela mentindo de longe.
      //
      // Só que voltar **para o que estava antes desta chamada** só vale se ninguém escolheu
      // outra coisa no meio: com dois toques seguidos, o primeiro a falhar devolvia uma pele
      // que não era nem a do servidor nem a última que a pessoa pediu.
      if (ref.read(temaEscolhidoProvider) == modo) {
        await ref.read(temaEscolhidoProvider.notifier).escolher(antes);
      }
      ref.read(falhaAoSalvarProvider.notifier).state = FalhaNaTela.de(bruto).mensagem;
    }
  }

  Future<void> _alterarSenha(String email) async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => _FluxoDeAlterarSenha(email: email)));
  }

  Future<void> _sair() async {
    final confirmou = await abrirSheet<bool>(
      context,
      (contexto) => SheetDeSair(
        aoSair: () => Navigator.of(contexto).pop(true),
        aoCancelar: () => Navigator.of(contexto).pop(false),
      ),
    );
    if (confirmou != true) return;

    // Lidos antes da espera: se a pessoa trocar de aba com o pedido no ar, esta tela some, e
    // sair é do app, não dela — com `ref` depois do `dispose`, o token ficava no cofre.
    final sessao = ref.read(sessaoProvider);
    final conta = ref.read(contaApiProvider);
    final aoSair = widget.aoSairDaConta;
    final limpezas = sessao.limpezas;
    try {
      await chamarApi(ref, conta.sair);
    } catch (_) {
      // Mesmo se o servidor não responder, a sessão local vai embora: quem pediu para sair, sai.
    }
    // A sessão já caiu no meio, e talvez a pessoa tenha entrado de novo: essa não é a que ela
    // pediu para encerrar.
    if (sessao.limpezas != limpezas) return;
    await sessao.limpar();
    aoSair();
  }

  /// `25a` — a folha de exportação. Ela abre para quem não é Pro também: o que a assinatura
  /// compra é o botão de gerar, e esconder a folha esconderia o que se está vendendo.
  Future<void> _exportar() async {
    await abrirSheet<void>(
      context,
      (_) => FluxoDeExportar(
        hoje: widget.hoje,
        pro: ref.read(perfilProvider)?.pro ?? false,
        aoPrecisarDoPro: () {
          Navigator.of(context).pop();
          widget.aoAbrirPro();
        },
      ),
    );
  }

  Future<void> _excluirConta() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _FluxoDeExclusao(aoSairDaConta: widget.aoSairDaConta)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final falha = ref.watch(falhaAoSalvarProvider);
    return TelaAjustes(
      estado: _estado,
      perfil: ref.watch(perfilProvider),
      aparencia: ref.watch(temaEscolhidoProvider),
      aoEscolherAparencia: (modo) => unawaited(_mudarAparencia(modo)),
      versao: _versao,
      precoDoPro: _preco,
      mesGratis: _mesGratis,
      avisoDeFalha: falha == null
          ? null
          : (
              mensagem: falha,
              aoFechar: () => ref.read(falhaAoSalvarProvider.notifier).state = null,
            ),
      notificacoesBloqueadas: _bloqueadas,
      semInternet: _semInternet,
      falhasSeguidas: _falhasSeguidas,
      aoMudarLembreteDeAtraso: (perfil, valor) => unawaited(_mudarLembretes(perfil, atraso: valor)),
      aoMudarLembreteDiario: (perfil, valor) => unawaited(_mudarLembretes(perfil, diario: valor)),
      aoAlterarSenha: (perfil) => unawaited(_alterarSenha(perfil.email)),
      aoExportar: () => unawaited(_exportar()),
      aoSair: () => unawaited(_sair()),
      aoExcluirConta: () => unawaited(_excluirConta()),
      aoAbrirPro: widget.aoAbrirPro,
      aoAbrirTermos: () => unawaited(ref.read(saidasProvider).abrirEndereco(Enderecos.termos)),
      aoAbrirExclusaoNaWeb: () =>
          unawaited(ref.read(saidasProvider).abrirEndereco(Enderecos.exclusaoNaWeb)),
      aoAbrirPrivacidade: () =>
          unawaited(ref.read(saidasProvider).abrirEndereco(Enderecos.privacidade)),
      aoTrocarAba: widget.aoTrocarAba,
      aoAbrirTeo: widget.aoAbrirTeo,
      aoTentarDeNovo: () => unawaited(_carregar()),
      aoFalarComSuporte: () => abrirSuporte(ref),
    );
  }
}

/// `9a` — trocar a senha derruba as outras sessões, mas não a atual.
class _FluxoDeAlterarSenha extends ConsumerStatefulWidget {
  const _FluxoDeAlterarSenha({required this.email});

  /// O e-mail da conta, para `11e` não perguntar o que já se sabe.
  final String email;

  @override
  ConsumerState<_FluxoDeAlterarSenha> createState() => _FluxoDeAlterarSenhaState();
}

class _FluxoDeAlterarSenhaState extends ConsumerState<_FluxoDeAlterarSenha> {
  bool _enviando = false;
  FalhaNaTela? _falha;

  /// `11e` — quem não lembra a senha atual pede o link por e-mail sem sair da conta. RN-103: a
  /// tela vira confirmação de qualquer jeito, exista ou não a conta no endereço.
  Future<void> _esquecerSenha(String email) async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => _FluxoDeEsquecimento(email: email)));
  }

  Future<void> _salvar(String atual, String nova) async {
    setState(() {
      _enviando = true;
      _falha = null;
    });
    try {
      final sessao = await chamarApi(
        ref,
        () => ref
            .read(contaApiProvider)
            .trocarSenha(PedidoDeTrocaDeSenha(senhaAtual: atual, novaSenha: nova)),
      );
      if (!mounted) return;
      // RN-105 derruba todas as sessões, inclusive esta: sem guardar o par que vem na resposta,
      // a primeira renovação devolveria a pessoa para `8c` logo depois de ela trocar a senha.
      await ref
          .read(sessaoProvider)
          .guardar(acesso: sessao!.tokenDeAcesso, renovacao: sessao.tokenDeRenovacao);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (bruto) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _falha = FalhaNaTela.de(bruto);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final falha = _falha;
    return TelaAlterarSenha(
      enviando: _enviando,
      erroDoServidor: falha?.mensagem,
      campoComErro: falha?.campo ?? (falha == null ? null : 'senha_atual'),
      aoSalvar: (atual, nova) => unawaited(_salvar(atual, nova)),
      aoVoltar: () => Navigator.of(context).maybePop(),
      aoEsquecerSenha: () => unawaited(_esquecerSenha(widget.email)),
    );
  }
}

/// `11e` aberta de dentro de `9a`. O e-mail já é conhecido — não há por que perguntar de novo.
class _FluxoDeEsquecimento extends ConsumerStatefulWidget {
  const _FluxoDeEsquecimento({required this.email});

  final String email;

  @override
  ConsumerState<_FluxoDeEsquecimento> createState() => _FluxoDeEsquecimentoState();
}

class _FluxoDeEsquecimentoState extends ConsumerState<_FluxoDeEsquecimento> {
  bool _enviando = false;
  bool _enviado = false;
  String? _erro;

  Future<void> _enviarLink(String email) async {
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      await chamarApi(
        ref,
        () => ref.read(contaApiProvider).esquecerSenha(PedidoDeEsquecimento(email: email)),
      );
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _enviado = true;
      });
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
    return TelaEsqueciSenha(
      emailInicial: widget.email,
      aoEnviarLink: (email) => unawaited(_enviarLink(email)),
      aoVoltar: () => Navigator.of(context).maybePop(),
      aoAbrirEmail: () => Navigator.of(context).maybePop(),
      enviado: _enviado,
      enviando: _enviando,
      erroDoServidor: _erro,
    );
  }
}

/// `9c` — exigência do Google Play. Pede a senha porque não tem volta (RN-092).
class _FluxoDeExclusao extends ConsumerStatefulWidget {
  const _FluxoDeExclusao({required this.aoSairDaConta});

  final VoidCallback aoSairDaConta;

  @override
  ConsumerState<_FluxoDeExclusao> createState() => _FluxoDeExclusaoState();
}

class _FluxoDeExclusaoState extends ConsumerState<_FluxoDeExclusao> {
  bool _enviando = false;
  FalhaNaTela? _falha;

  Future<void> _excluir(String senha) async {
    setState(() {
      _enviando = true;
      _falha = null;
    });
    // Lidos antes da espera: quem volta de `9c` com o pedido no ar desmonta esta tela, e a
    // conta excluída no servidor não pode deixar o app dentro com o token morto no cofre.
    final sessao = ref.read(sessaoProvider);
    final conta = ref.read(contaApiProvider);
    final aoSair = widget.aoSairDaConta;
    final limpezas = sessao.limpezas;
    try {
      await chamarApi(ref, () => conta.excluirConta(PedidoDeExclusaoDeConta(senha: senha)));
      // Como no `_sair` de Ajustes: a sessão nova de quem entrou no meio não é a excluída.
      if (sessao.limpezas == limpezas) {
        await sessao.limpar();
        aoSair();
      }
      // Quem chamou troca a árvore inteira; enquanto isso não acontece, o botão para de girar.
      if (mounted) setState(() => _enviando = false);
    } catch (bruto) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _falha = FalhaNaTela.de(bruto);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return TelaExcluirConta(
      enviando: _enviando,
      erroDoServidor: _falha?.mensagem,
      aoExcluir: (senha) => unawaited(_excluir(senha)),
      aoCancelar: () => Navigator.of(context).maybePop(),
      aoVoltar: () => Navigator.of(context).maybePop(),
    );
  }
}
