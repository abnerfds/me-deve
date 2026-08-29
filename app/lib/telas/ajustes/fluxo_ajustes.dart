import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/links.dart';
import '../../design/componentes/inicio.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../inicio/tela_inicio.dart';
import 'tela_ajustes.dart';
import 'telas_de_conta.dart';

/// Liga `1l` e as telas de conta (`9a`, `9b`, `9c`) à API.
class FluxoDeAjustes extends ConsumerStatefulWidget {
  const FluxoDeAjustes({
    required this.aoTrocarAba,
    required this.aoAbrirPro,
    required this.aoSairDaConta,
    super.key,
  });

  final ValueChanged<Aba> aoTrocarAba;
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

  @override
  void initState() {
    super.initState();
    unawaited(_carregar());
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
  Future<void> _mudarLembretes({bool? atraso, bool? diario}) async {
    final atual = ref.read(perfilProvider);
    if (atual == null) return;

    final antes = atual;
    ref.read(perfilProvider.notifier).state = Perfil(
      id: atual.id,
      nome: atual.nome,
      email: atual.email,
      lembreteAtraso: atraso ?? atual.lembreteAtraso,
      lembreteDiario: diario ?? atual.lembreteDiario,
      pro: atual.pro,
      proAte: atual.proAte,
      emCarencia: atual.emCarencia,
    );

    try {
      await chamarApi(
        ref,
        () => ref.read(contaApiProvider).atualizarConfiguracoes(
              PedidoDeConfiguracoes(lembreteAtraso: atraso, lembreteDiario: diario),
            ),
      );
    } catch (_) {
      if (!mounted) return;
      // Não deu para salvar: o toggle volta ao que estava, para a tela não mentir.
      ref.read(perfilProvider.notifier).state = antes;
    }
  }

  Future<void> _alterarSenha() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const _FluxoDeAlterarSenha()),
    );
  }

  Future<void> _sair() async {
    final confirmou = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (contexto) => SheetDeSair(
        aoSair: () => Navigator.of(contexto).pop(true),
        aoCancelar: () => Navigator.of(contexto).pop(false),
      ),
    );
    if (confirmou != true) return;

    try {
      await chamarApi(ref, () => ref.read(contaApiProvider).sair());
    } catch (_) {
      // Mesmo se o servidor não responder, a sessão local vai embora: quem pediu para sair, sai.
    }
    await ref.read(sessaoProvider).limpar();
    if (!mounted) return;
    widget.aoSairDaConta();
  }

  Future<void> _excluirConta() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _FluxoDeExclusao(aoSairDaConta: widget.aoSairDaConta),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return TelaAjustes(
      estado: _estado,
      perfil: ref.watch(perfilProvider),
      semInternet: _semInternet,
      falhasSeguidas: _falhasSeguidas,
      aoMudarLembreteDeAtraso: (valor) => unawaited(_mudarLembretes(atraso: valor)),
      aoMudarLembreteDiario: (valor) => unawaited(_mudarLembretes(diario: valor)),
      aoAlterarSenha: () => unawaited(_alterarSenha()),
      aoSair: () => unawaited(_sair()),
      aoExcluirConta: () => unawaited(_excluirConta()),
      aoAbrirPro: widget.aoAbrirPro,
      aoAbrirTermos: () =>
          unawaited(ref.read(saidasProvider).abrirEndereco(Enderecos.termos)),
      aoAbrirPrivacidade: () =>
          unawaited(ref.read(saidasProvider).abrirEndereco(Enderecos.privacidade)),
      aoTrocarAba: widget.aoTrocarAba,
      aoTentarDeNovo: () => unawaited(_carregar()),
      aoFalarComSuporte: () =>
          unawaited(ref.read(saidasProvider).abrirEndereco(Enderecos.suporte)),
    );
  }
}

/// `9a` — trocar a senha derruba as outras sessões, mas não a atual.
class _FluxoDeAlterarSenha extends ConsumerStatefulWidget {
  const _FluxoDeAlterarSenha();

  @override
  ConsumerState<_FluxoDeAlterarSenha> createState() => _FluxoDeAlterarSenhaState();
}

class _FluxoDeAlterarSenhaState extends ConsumerState<_FluxoDeAlterarSenha> {
  bool _enviando = false;
  FalhaNaTela? _falha;

  Future<void> _salvar(String atual, String nova) async {
    setState(() {
      _enviando = true;
      _falha = null;
    });
    try {
      await chamarApi(
        ref,
        () => ref.read(contaApiProvider).trocarSenha(
              PedidoDeTrocaDeSenha(senhaAtual: atual, novaSenha: nova),
            ),
      );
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
      aoEsquecerSenha: () =>
          unawaited(ref.read(saidasProvider).abrirEndereco(Enderecos.suporte)),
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
    try {
      await chamarApi(
        ref,
        () => ref.read(contaApiProvider).excluirConta(PedidoDeExclusaoDeConta(senha: senha)),
      );
      await ref.read(sessaoProvider).limpar();
      if (!mounted) return;
      widget.aoSairDaConta();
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
