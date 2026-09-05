import 'package:flutter/material.dart';

import 'cores.dart';
import 'medidas.dart';
import 'tipografia.dart';

/// Tema do Me Deve, montado a partir dos tokens de `1b` (claro) e `16e` (escuro).
///
/// A mesma função serve às duas peles: o que muda é a [Paleta] que ela recebe e anexa ao tema.
/// Nenhum widget decide cor por conta própria — todos leem `context.cores`, e é por isso que o
/// app inteiro troca de pele sem um único `if`.
ThemeData construirTema({Paleta paleta = paletaClara}) {
  final base = ThemeData(
    useMaterial3: true,
    brightness: paleta.comSombra ? Brightness.light : Brightness.dark,
  );

  return base.copyWith(
    extensions: [paleta],
    scaffoldBackgroundColor: paleta.fundo,
    canvasColor: paleta.fundo,
    splashColor: paleta.containerVerde,
    highlightColor: paleta.containerVerde,
    colorScheme: base.colorScheme.copyWith(
      primary: paleta.acao,
      onPrimary: paleta.sobreAcao,
      primaryContainer: paleta.containerVerde,
      onPrimaryContainer: paleta.acaoEscura,
      error: paleta.erro,
      onError: paleta.sobreDestrutiva,
      errorContainer: paleta.containerVermelho,
      surface: paleta.superficie,
      onSurface: paleta.texto,
      outline: paleta.borda,
      outlineVariant: paleta.divisor,
    ),
    textTheme: base.textTheme.apply(
      fontFamily: Tipos.familia,
      bodyColor: paleta.texto,
      displayColor: paleta.texto,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: paleta.fundo,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: paleta.texto),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: paleta.superficie,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: Medidas.raioSheetBorda),
      showDragHandle: false,
    ),
    dividerTheme: DividerThemeData(color: paleta.divisor, thickness: 1, space: 1),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}

/// O tema escuro "Verde Noite" (`t16`).
ThemeData construirTemaEscuro() => construirTema(paleta: paletaEscura);
