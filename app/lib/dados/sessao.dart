import 'dart:async';

import 'package:medeve_api/api.dart';

import 'erros.dart';

/// Onde os tokens ficam entre execuções do app.
///
/// Em produção é o armazenamento seguro do Android; nos testes, um mapa em memória. A interface
/// existe justamente para o teste não precisar de plugin de plataforma.
abstract interface class CofreDeTokens {
  Future<String?> ler(String chave);
  Future<void> gravar(String chave, String valor);
  Future<void> apagar(String chave);
}

class CofreEmMemoria implements CofreDeTokens {
  final Map<String, String> _dados = {};

  @override
  Future<String?> ler(String chave) async => _dados[chave];

  @override
  Future<void> gravar(String chave, String valor) async => _dados[chave] = valor;

  @override
  Future<void> apagar(String chave) async => _dados.remove(chave);
}

const _chaveAcesso = 'token_de_acesso';
const _chaveRenovacao = 'token_de_renovacao';

/// O que saiu de uma tentativa de renovação. `semResposta` preenchido quer dizer que a nuvem não
/// respondeu — a sessão continua válida e o erro sobe para a tela.
typedef Renovacao = ({bool renovou, ErroDeRede? semResposta});

/// Guarda a sessão e renova sozinha quando o token de acesso expira (RN-102).
///
/// A renovação acontece **uma vez por chamada**: se a segunda tentativa também der 401, o
/// usuário volta para `8c`. Sem esse limite, um token de renovação inválido viraria laço.
class GerenciadorDeSessao {
  GerenciadorDeSessao({required CofreDeTokens cofre, required this.aoPerderASessao})
    : _cofre = cofre;

  final CofreDeTokens _cofre;

  /// Chamado quando nem a renovação salva — o app leva o usuário para "Entrar" (`8c`).
  final void Function() aoPerderASessao;

  String? _acesso;
  String? _renovacao;
  Future<Renovacao>? _renovacaoEmAndamento;

  bool get autenticada => _acesso != null;
  String? get tokenDeAcesso => _acesso;

  Future<void> carregar() async {
    _acesso = await _cofre.ler(_chaveAcesso);
    _renovacao = await _cofre.ler(_chaveRenovacao);
  }

  Future<void> guardar({required String acesso, required String renovacao}) async {
    _acesso = acesso;
    _renovacao = renovacao;
    await _cofre.gravar(_chaveAcesso, acesso);
    await _cofre.gravar(_chaveRenovacao, renovacao);
  }

  /// Quantas vezes a sessão foi limpa. Quem espera uma resposta para então limpar ("sair",
  /// "excluir") confere que ela não mudou: senão um pedido antigo, terminando depois de a
  /// pessoa ter entrado de novo, apagava a sessão nova.
  int get limpezas => _limpezas;
  int _limpezas = 0;

  Future<void> limpar() async {
    _limpezas++;
    _acesso = null;
    _renovacao = null;
    await _cofre.apagar(_chaveAcesso);
    await _cofre.apagar(_chaveRenovacao);
  }

  /// Executa a chamada e, num 401, renova e tenta de novo — uma única vez.
  Future<T> comRenovacao<T>(Future<T> Function() chamada, ContaApi conta) async {
    try {
      return await chamada();
    } catch (bruto) {
      final erro = traduzirFalha(bruto);
      if (erro is! ErroDaApiLocal || !erro.sessaoExpirada) throw erro;

      final renovacao = await _renovar(conta);
      // A nuvem não respondeu: o token de renovação continua valendo e a sessão fica de pé. Quem
      // chamou vê "sem internet" (RN-161) em vez de ser mandado para "Entrar".
      final semResposta = renovacao.semResposta;
      if (semResposta != null) throw semResposta;
      if (!renovacao.renovou) {
        await limpar();
        aoPerderASessao();
        throw erro;
      }
      try {
        return await chamada();
      } catch (segundo) {
        throw traduzirFalha(segundo);
      }
    }
  }

  Future<Renovacao> _renovar(ContaApi conta) {
    // Várias telas podem tomar 401 ao mesmo tempo; uma renovação só atende todas.
    return _renovacaoEmAndamento ??= _renovarAgora(conta).whenComplete(() {
      _renovacaoEmAndamento = null;
    });
  }

  Future<Renovacao> _renovarAgora(ContaApi conta) async {
    final renovacao = _renovacao;
    if (renovacao == null) return const (renovou: false, semResposta: null);
    try {
      final nova = await conta.renovar(PedidoDeRenovacao(tokenDeRenovacao: renovacao));
      if (nova == null) return const (renovou: false, semResposta: null);
      await guardar(acesso: nova.tokenDeAcesso, renovacao: nova.tokenDeRenovacao);
      return const (renovou: true, semResposta: null);
    } catch (bruto) {
      final erro = traduzirFalha(bruto);
      // Resposta da nuvem abaixo de 500 é recusa: o token de renovação morreu e a sessão acabou.
      // Timeout, DNS, 5xx — nada disso diz que o token expirou, e apagá-lo por causa deles expulsa
      // quem só está sem sinal.
      if (erro is ErroDaApiLocal && erro.status < 500) {
        return const (renovou: false, semResposta: null);
      }
      return (
        renovou: false,
        semResposta: erro is ErroDeRede ? erro : const ErroDeRede(semInternet: false),
      );
    }
  }
}

/// Injeta o `Authorization` em toda chamada autenticada.
class AutenticacaoPorToken implements Authentication {
  AutenticacaoPorToken(this.sessao);

  final GerenciadorDeSessao sessao;

  @override
  Future<void> applyToParams(List<QueryParam> queryParams, Map<String, String> headerParams) async {
    final token = sessao.tokenDeAcesso;
    if (token != null) headerParams['Authorization'] = 'Bearer $token';
  }
}
