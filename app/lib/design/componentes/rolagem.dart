import 'package:flutter/material.dart';

/// O miolo de uma tela que **cabe** na maioria dos aparelhos, e rola quando não cabe.
///
/// Nasceu da fonte grande do sistema: no maior passo que o Android oferece nos ajustes (1,3×),
/// `1b`, `1g`, `1h` e `2a` estouravam a coluna, e em `1h` o "Marcar como quitado" ficava
/// inteiro abaixo da borda da tela — sem rolagem que o alcançasse, quem usa fonte grande perdia
/// a ação de quitar.
///
/// Enquanto o conteúdo couber, nada muda: o `minHeight` mantém a altura de antes, e com ela o
/// `MainAxisAlignment` que a tela pediu — é por isso que a centralização de `1b` continua igual.
class MioloQueRola extends StatelessWidget {
  const MioloQueRola({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, restricoes) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: restricoes.maxHeight),
          child: child,
        ),
      ),
    );
  }
}
