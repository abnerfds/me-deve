import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dados/erros.dart';
import 'provedores.dart';

/// Executa uma chamada autenticada com a renovação de RN-102 já embutida.
///
/// Toda tela usa isto em vez de falar com a API direto: sem ele, cada fluxo teria a sua própria
/// versão de "tomei 401, e agora?" — e uma delas estaria errada.
Future<T> chamarApi<T>(WidgetRef ref, Future<T> Function() acao) {
  return ref.read(sessaoProvider).comRenovacao(acao, ref.read(contaApiProvider));
}

/// O que a tela mostra quando a chamada falha: mensagem, campo culpado e se é falta de internet.
class FalhaNaTela {
  const FalhaNaTela({
    required this.mensagem,
    this.campo,
    this.regra,
    this.semInternet = false,
    this.precisaSerPro = false,
    this.foraDoPrazo = false,
  });

  factory FalhaNaTela.de(Object bruto) {
    final erro = traduzirFalha(bruto);
    if (erro is ErroDaApiLocal) {
      return FalhaNaTela(
        mensagem: erro.mensagem,
        campo: erro.campo,
        regra: erro.regra,
        precisaSerPro: erro.precisaSerPro,
        foraDoPrazo: erro.foraDoPrazo,
      );
    }
    final rede = erro as ErroDeRede;
    return FalhaNaTela(mensagem: rede.mensagem, semInternet: rede.semInternet);
  }

  final String mensagem;
  final String? campo;

  /// O identificador em `docs/regras-de-negocio.md`. Distingue recusas que chegam com o mesmo
  /// status: 402 por comando grátis esgotado (RN-144) e 402 por recurso do Pro (RN-145).
  final String? regra;

  final bool semInternet;

  /// RN-145 e RN-144 — o app abre o convite do plano em vez de uma tela de erro.
  final bool precisaSerPro;

  /// RN-121 — a janela de cinco minutos do desfazer fechou.
  final bool foraDoPrazo;
}
