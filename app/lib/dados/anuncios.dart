import 'sessao.dart';

/// Contador local do intersticial (RN-151).
///
/// O anúncio aparece no máximo a cada 3 pagamentos, **depois** de confirmar, e nunca no primeiro
/// uso. O contador é do aparelho, não da conta: mora no mesmo armazenamento dos tokens.
class PoliticaDeIntersticial {
  PoliticaDeIntersticial({required CofreDeTokens cofre, this.aCada = 3}) : _cofre = cofre;

  final CofreDeTokens _cofre;

  /// Quantos pagamentos entre um anúncio e o próximo.
  final int aCada;

  static const _chaveDesdeOUltimo = 'pagamentos_desde_o_anuncio';
  static const _chaveTotal = 'pagamentos_registrados';

  /// Chamado **depois** de o pagamento entrar. Diz se o intersticial deve subir agora.
  Future<bool> registrouPagamento({required bool pro}) async {
    final total = await _ler(_chaveTotal) + 1;
    await _cofre.gravar(_chaveTotal, '$total');

    // Assinante não vê anúncio (RN-152) e o contador volta a zero: quem cancelar recebe os
    // mesmos 3 pagamentos de folga de quem está começando.
    if (pro) {
      await _cofre.gravar(_chaveDesdeOUltimo, '0');
      return false;
    }

    final desde = await _ler(_chaveDesdeOUltimo) + 1;

    // O primeiro pagamento da vida do aparelho nunca vira anúncio (RN-151).
    if (total <= 1 || desde < aCada) {
      await _cofre.gravar(_chaveDesdeOUltimo, '$desde');
      return false;
    }

    await _cofre.gravar(_chaveDesdeOUltimo, '0');
    return true;
  }

  Future<int> _ler(String chave) async {
    final bruto = await _cofre.ler(chave);
    // Valor corrompido no armazenamento não pode derrubar o app: vale zero.
    return bruto == null ? 0 : int.tryParse(bruto) ?? 0;
  }
}
