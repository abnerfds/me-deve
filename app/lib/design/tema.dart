import 'package:flutter/material.dart';

import 'cores.dart';
import 'medidas.dart';
import 'tipografia.dart';

/// Tema do Me Deve, montado a partir dos tokens de `1b` e `1u`.
///
/// Tema escuro está fora do v1 — decisão consciente registrada em `12f`.
ThemeData construirTema() {
  final base = ThemeData(useMaterial3: true, brightness: Brightness.light);

  return base.copyWith(
    scaffoldBackgroundColor: Cores.fundo,
    canvasColor: Cores.fundo,
    splashColor: Cores.containerVerde,
    highlightColor: Cores.containerVerde,
    colorScheme: base.colorScheme.copyWith(
      primary: Cores.acao,
      onPrimary: Cores.branco,
      primaryContainer: Cores.containerVerde,
      onPrimaryContainer: Cores.acaoEscura,
      error: Cores.erro,
      onError: Cores.branco,
      errorContainer: Cores.containerVermelho,
      surface: Cores.superficie,
      onSurface: Cores.texto,
      outline: Cores.borda,
      outlineVariant: Cores.divisor,
    ),
    textTheme: base.textTheme.apply(fontFamily: Tipos.familia),
    appBarTheme: const AppBarTheme(
      backgroundColor: Cores.fundo,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: Cores.texto),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Cores.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: Medidas.raioSheetBorda),
      showDragHandle: false,
    ),
    dividerTheme: const DividerThemeData(color: Cores.divisor, thickness: 1, space: 1),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}
