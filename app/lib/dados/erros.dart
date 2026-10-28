import 'dart:convert';
import 'dart:io';

import 'package:medeve_api/api.dart';

/// Erro que a API devolveu, já no formato único do contrato (`ErroDaApi`).
///
/// `campo` diz embaixo de qual campo a mensagem aparece (`11b`); `regra` é o identificador em
/// `docs/regras-de-negocio.md`, útil no relato de bug.
class ErroDaApiLocal implements Exception {
  const ErroDaApiLocal({required this.status, required this.mensagem, this.campo, this.regra});

  final int status;
  final String mensagem;
  final String? campo;
  final String? regra;

  /// RN-102 — sessão expirada: o app renova sozinho antes de mostrar qualquer coisa.
  bool get sessaoExpirada => status == 401;

  /// RN-145 — recurso do Pro: o app abre o convite do plano (`4f`).
  bool get precisaSerPro => status == 402;

  /// RN-121 — a janela de desfazer fechou.
  bool get foraDoPrazo => status == 410;

  @override
  String toString() => mensagem;
}

/// Falha de conexão. **Sem internet é diferente de servidor fora** (RN-161): a primeira mostra
/// "Você está sem internet…", a segunda mostra `1m`.
class ErroDeRede implements Exception {
  const ErroDeRede({required this.semInternet});

  final bool semInternet;

  String get mensagem => semInternet
      ? 'Você está sem internet. Suas anotações continuam salvas — a gente sincroniza quando voltar.'
      : 'Não conseguimos falar com a nuvem agora. Suas anotações estão salvas lá — nada se perdeu.';
}

/// Traduz o que o client gerado lança para os dois tipos acima.
Object traduzirFalha(Object erro) {
  if (erro is ErroDaApiLocal || erro is ErroDeRede) return erro;

  if (erro is ApiException) {
    // O client gerado embrulha toda falha de conexão em `ApiException(400)` com texto em inglês
    // ("Socket operation failed: GET /devedores"). Sem olhar o que está dentro, ficar sem
    // internet viraria um erro de campo com essa frase na tela, e RN-161 nunca aconteceria.
    final interna = erro.innerException;
    if (interna != null) return traduzirFalha(interna);

    final corpo = erro.message;
    if (corpo != null && corpo.trimLeft().startsWith('{')) {
      try {
        final lido = jsonDecode(corpo) as Map<String, dynamic>;
        // O 401 de `dependencias.py` é um `HTTPException`, que o FastAPI embrulha em `detail`.
        final mapa = lido['detail'] is Map<String, dynamic>
            ? lido['detail'] as Map<String, dynamic>
            : lido;
        final mensagem = mapa['mensagem'] as String?;
        if (mensagem != null) {
          return ErroDaApiLocal(
            status: erro.code,
            mensagem: mensagem,
            // Acima de 500 não há campo culpado, mesmo que o corpo aponte um: o pedido não
            // chegou a ser avaliado (RN-160).
            campo: erro.code >= 500 ? null : mapa['campo'] as String?,
            regra: mapa['regra'] as String?,
          );
        }
      } on FormatException {
        // Corpo não era JSON; cai nos genéricos abaixo.
      }
    }

    // Código 0 é falha de conexão do client; 5xx sem a nossa forma de erro é servidor fora. Nos
    // dois casos o app mostra `1m` (RN-160).
    if (erro.code == 0 || erro.code >= 500) {
      return const ErroDeRede(semInternet: false);
    }
    return ErroDaApiLocal(status: erro.code, mensagem: corpo ?? 'Algo deu errado.');
  }

  if (erro is SocketException) return const ErroDeRede(semInternet: true);
  if (erro is HttpException) return const ErroDeRede(semInternet: false);
  return const ErroDeRede(semInternet: false);
}
