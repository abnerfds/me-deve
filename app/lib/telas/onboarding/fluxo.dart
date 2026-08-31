import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/erros.dart';
import '../../estado/provedores.dart';
import 'boas_vindas.dart';
import 'entrar.dart';
import 'passos.dart';

/// Os quatro passos do onboarding, mais "Entrar" e "Esqueci minha senha".
///
/// A conta só nasce no último passo (`8b`): antes disso nada vai para a rede. É o que permite
/// voltar e corrigir o e-mail sem deixar conta pela metade no banco.
enum PassoDaConta { boasVindas, nome, email, senha, entrar, esqueciSenha }

class FluxoDaConta extends ConsumerStatefulWidget {
  const FluxoDaConta({required this.aoEntrarNoApp, this.passoInicial, super.key});

  final VoidCallback aoEntrarNoApp;

  /// Usado quando a sessão cai e o app volta direto para `8c`.
  final PassoDaConta? passoInicial;

  @override
  ConsumerState<FluxoDaConta> createState() => _FluxoDaContaState();
}

class _FluxoDaContaState extends ConsumerState<FluxoDaConta> {
  late PassoDaConta _passo = widget.passoInicial ?? PassoDaConta.boasVindas;
  bool _enviando = false;
  bool _linkEnviado = false;
  String? _erro;
  String? _campoComErro;

  void _ir(PassoDaConta destino) {
    setState(() {
      _passo = destino;
      _erro = null;
      _campoComErro = null;
    });
  }

  /// Traduz a falha e coloca a mensagem embaixo do campo certo (`11b`).
  void _mostrarFalha(Object bruto) {
    final erro = traduzirFalha(bruto);
    setState(() {
      _enviando = false;
      if (erro is ErroDaApiLocal) {
        _erro = erro.mensagem;
        _campoComErro = erro.campo;
      } else if (erro is ErroDeRede) {
        _erro = erro.mensagem;
        _campoComErro = null;
      }
    });
  }

  Future<void> _criarConta(String senha) async {
    final rascunho = ref.read(rascunhoProvider);
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      final criada = await ref
          .read(contaApiProvider)
          .cadastrar(PedidoDeCadastro(nome: rascunho.nome, email: rascunho.email, senha: senha));
      if (criada == null) throw const ErroDeRede(semInternet: false);
      await _abrirSessao(criada.sessao, criada.perfil);
    } catch (erro) {
      _mostrarFalha(erro);
    }
  }

  Future<void> _entrar(String email, String senha) async {
    setState(() {
      _enviando = true;
      _erro = null;
    });
    try {
      final conta = await ref
          .read(contaApiProvider)
          .entrar(PedidoDeLogin(email: email, senha: senha));
      if (conta == null) throw const ErroDeRede(semInternet: false);
      await _abrirSessao(conta.sessao, conta.perfil);
    } catch (erro) {
      _mostrarFalha(erro);
    }
  }

  Future<void> _abrirSessao(Sessao sessao, Perfil perfil) async {
    await ref
        .read(sessaoProvider)
        .guardar(acesso: sessao.tokenDeAcesso, renovacao: sessao.tokenDeRenovacao);
    ref.read(perfilProvider.notifier).state = perfil;
    if (!mounted) return;
    setState(() => _enviando = false);
    widget.aoEntrarNoApp();
  }

  Future<void> _enviarLink(String email) async {
    setState(() => _enviando = true);
    try {
      await ref.read(contaApiProvider).esquecerSenha(PedidoDeEsquecimento(email: email));
      // RN-103 — a tela sempre vira confirmação, exista ou não a conta.
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _linkEnviado = true;
      });
    } catch (erro) {
      _mostrarFalha(erro);
    }
  }

  /// Para onde o botão de voltar do Android leva, a partir de cada passo.
  ///
  /// `1c`, `8a` e `8b` não têm seta na tela — o desenho começa direto nos pontinhos. Voltar é
  /// do sistema, e sem isto a pessoa ficaria presa no passo em que estivesse.
  PassoDaConta? get _passoAnterior => switch (_passo) {
    PassoDaConta.boasVindas => null,
    PassoDaConta.nome => PassoDaConta.boasVindas,
    PassoDaConta.email => PassoDaConta.nome,
    PassoDaConta.senha => PassoDaConta.email,
    PassoDaConta.entrar => PassoDaConta.boasVindas,
    PassoDaConta.esqueciSenha => PassoDaConta.entrar,
  };

  @override
  Widget build(BuildContext context) {
    final anterior = _passoAnterior;
    return PopScope(
      canPop: anterior == null,
      onPopInvokedWithResult: (saiu, _) {
        if (!saiu && anterior != null) _ir(anterior);
      },
      child: _tela(),
    );
  }

  Widget _tela() {
    switch (_passo) {
      case PassoDaConta.boasVindas:
        return TelaBoasVindas(aoContinuar: () => _ir(PassoDaConta.nome));

      case PassoDaConta.nome:
        return TelaNome(
          valorInicial: ref.read(rascunhoProvider).nome,
          aoContinuar: (nome) {
            ref.read(rascunhoProvider.notifier).update((r) => r.comNome(nome));
            _ir(PassoDaConta.email);
          },
          aoEntrar: () => _ir(PassoDaConta.entrar),
        );

      case PassoDaConta.email:
        return TelaEmail(
          valorInicial: ref.read(rascunhoProvider).email,
          aoContinuar: (email) {
            ref.read(rascunhoProvider.notifier).update((r) => r.comEmail(email));
            _ir(PassoDaConta.senha);
          },
        );

      case PassoDaConta.senha:
        return TelaSenha(
          aoCriarConta: _criarConta,
          aoIrParaEntrar: () => _ir(PassoDaConta.entrar),
          erroDoServidor: _erro,
          enviando: _enviando,
        );

      case PassoDaConta.entrar:
        return TelaEntrar(
          aoEntrar: _entrar,
          aoCriarConta: () => _ir(PassoDaConta.boasVindas),
          aoEsquecerSenha: () {
            _linkEnviado = false;
            _ir(PassoDaConta.esqueciSenha);
          },
          erroDoServidor: _erro,
          campoComErro: _campoComErro,
          enviando: _enviando,
        );

      case PassoDaConta.esqueciSenha:
        return TelaEsqueciSenha(
          aoEnviarLink: _enviarLink,
          aoVoltar: () => _ir(PassoDaConta.entrar),
          aoAbrirEmail: () => _ir(PassoDaConta.entrar),
          enviado: _linkEnviado,
          enviando: _enviando,
          erroDoServidor: _erro,
        );
    }
  }
}
