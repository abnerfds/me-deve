import 'dart:math' as math;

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

  /// Quanto do fim da tela está ocupado por ações que o aviso não pode cobrir ([ReservaDoAviso]).
  ///
  /// Fixo a 16dp do fim, o aviso caía em cima de "Marcar como quitado" em `1h`: quem registrava
  /// um pagamento e quitava em seguida tocava no aviso, e nada acontecia.
  static final reserva = ValueNotifier<double>(0);

  /// O que cada [ReservaDoAviso] na árvore mediu. Vale a maior: o Início tem duas (as abas e o
  /// FAB acima delas), e só a última medida punha o aviso em cima do FAB.
  static final _medidas = <Object, double>{};

  static void _anotar(Object dono, double? medida) {
    medida == null ? _medidas.remove(dono) : _medidas[dono] = medida;
    reserva.value = _medidas.values.fold(0, math.max);
  }

  /// Mostra [mensagem]. Com [journalId], o toast traz o "Desfazer" de RN-120.
  ///
  /// `rootOverlay` é o que tira o aviso de dentro da tela: ele sobe até o `Overlay` da raiz da
  /// navegação, acima de qualquer rota empilhada.
  void mostrar(
    BuildContext context,
    String mensagem, {
    String? journalId,
    VoidCallback? aoDesfazer,
  }) => mostrarNo(
    Overlay.of(context, rootOverlay: true),
    mensagem,
    journalId: journalId,
    aoDesfazer: aoDesfazer,
  );

  /// O mesmo, com o `Overlay` da raiz já em mãos: para quem avisa depois de um `await`, quando a
  /// tela que pediu o aviso pode não existir mais — o "Desfazer" tocado já no Início.
  void mostrarNo(
    OverlayState overlay,
    String mensagem, {
    String? journalId,
    VoidCallback? aoDesfazer,
  }) {
    // Saiu da conta com um desfazer no ar: o `MaterialApp` foi refeito, e o `Overlay` de antes
    // já não existe. Não há onde avisar — inserir ali lançava dentro de um `unawaited`.
    if (!overlay.mounted) return;
    esconder();
    final entrada = OverlayEntry(
      builder: (context) => ValueListenableBuilder<double>(
        valueListenable: reserva,
        builder: (context, reservado, toast) {
          // Mais a área da navegação do sistema: sem ela, 24 dos 48dp do alvo do "Desfazer"
          // caíam sobre os botões do Android.
          final noFim = 16 + MediaQuery.viewPaddingOf(context).bottom;
          return Positioned(
            left: 16,
            right: 16,
            // E acima das ações que a tela reservou — menos com o teclado aberto: as ações sobem
            // com ele, o campo em foco rola para logo acima delas, e o aviso caía em cima do que
            // a pessoa está digitando. Atrás do teclado, ele volta quando o teclado desce.
            bottom: MediaQuery.viewInsetsOf(context).bottom > 0
                ? noFim
                : math.max(noFim, reservado + 8),
            child: toast!,
          );
        },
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

/// Marca [child] como área que o aviso não cobre — as ações fixas no rodapé de uma tela.
///
/// Mede a própria posição depois de cada quadro e informa [Avisos.reserva]; ao sair da árvore,
/// devolve o espaço. Só vale a reserva da tela que está **na frente**: a do detalhe, coberta pela
/// edição `11d`, punha o aviso em cima de um botão da edição.
class ReservaDoAviso extends StatefulWidget {
  const ReservaDoAviso({required this.child, super.key});

  final Widget child;

  @override
  State<ReservaDoAviso> createState() => _ReservaDoAvisoState();
}

class _ReservaDoAvisoState extends State<ReservaDoAviso> {
  bool _naFrente = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(_medir);
  }

  @override
  Widget build(BuildContext context) {
    // A tela deixa de estar na frente quando outra sobe por cima — isto reconstrói nos dois
    // sentidos.
    _naFrente = ModalRoute.of(context)?.isCurrent ?? true;
    return widget.child;
  }

  /// Depois de **todo** quadro, e não só depois do build: o teclado mexe no lugar das ações sem
  /// reconstruir nada aqui dentro (o `Scaffold` tira o `viewInsets` do corpo), e a medida feita
  /// com ele descendo ficava — o aviso subia até o meio da tela. Não pede quadro novo, e
  /// [Avisos.reserva] só avisa quando o valor muda.
  void _medir(Duration _) {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback(_medir);
    if (!_naFrente) return Avisos._anotar(this, null);
    final caixa = context.findRenderObject()! as RenderBox;
    final topo = caixa.localToGlobal(Offset.zero).dy;
    Avisos._anotar(this, MediaQuery.sizeOf(context).height - topo);
  }

  @override
  void dispose() {
    // Depois do quadro: no `dispose` a árvore está travada, e avisar o aviso aqui quebrava.
    WidgetsBinding.instance.addPostFrameCallback((_) => Avisos._anotar(this, null));
    super.dispose();
  }
}

/// Tira o aviso quando um diálogo ou sheet sobe.
///
/// O aviso vive no `Overlay` da raiz, acima de qualquer rota: com o calendário de `11d` aberto,
/// ele pairava sobre o "Cancelar" e o "OK" — e o toque caía nele.
class EsconderAvisoAoAbrir extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) const Avisos().esconder();
  }
}
