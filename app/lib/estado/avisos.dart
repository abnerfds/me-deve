import 'package:flutter/material.dart';

import '../design/componentes/teo.dart';

/// Onde os avisos do app aparecem (`12f`).
///
/// Fica no `Overlay` da raiz, e não dentro de uma tela: o toast desenhado numa tela some assim
/// que outra sobe por cima dela. Foi o que aconteceu com `11d` — registrar um pagamento de
/// dentro da edição não mostrava confirmação nenhuma, e o "Desfazer" de RN-120, que vive nesse
/// toast, ficava inalcançável naquele caminho.
class Avisos {
  const Avisos();

  static OverlayEntry? _naTela;

  /// Mostra [mensagem]. Com [journalId], o toast traz o "Desfazer" de RN-120.
  ///
  /// `rootOverlay` é o que tira o aviso de dentro da tela: ele sobe até o `Overlay` da raiz da
  /// navegação, acima de qualquer rota empilhada.
  void mostrar(
    BuildContext context,
    String mensagem, {
    String? journalId,
    VoidCallback? aoDesfazer,
  }) {
    final overlay = Overlay.of(context, rootOverlay: true);
    esconder();
    final entrada = OverlayEntry(
      builder: (context) => Positioned(
        left: 16,
        right: 16,
        // Mais a área da navegação do sistema: sem ela, 24 dos 48dp do alvo do "Desfazer"
        // caíam sobre os botões do Android.
        bottom: 16 + MediaQuery.viewPaddingOf(context).bottom,
        child: ToastDoTeo(
          // A chave troca junto com a mensagem: um toast novo não herda a animação de saída
          // do anterior, que já estava se fechando.
          key: ValueKey(mensagem),
          mensagem: mensagem,
          rotuloDaAcao: journalId == null ? null : 'Desfazer',
          aoTocarNaAcao: journalId == null
              ? null
              : () {
                  esconder();
                  aoDesfazer?.call();
                },
          aoFechar: esconder,
        ),
      ),
    );
    _naTela = entrada;
    overlay.insert(entrada);
  }

  /// Tira o que estiver na tela. Idempotente: o toast se fecha sozinho por tempo, e a ação
  /// também o fecha.
  void esconder() {
    _naTela?.remove();
    _naTela = null;
  }
}
