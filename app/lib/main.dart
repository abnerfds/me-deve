import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'design/cores.dart';
import 'dados/falhas.dart';
import 'dados/versao.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // O que quebra no aparelho precisa chegar a algum lugar, com a versão marcada (estratégia de
  // testes, seção 09). Ligado antes do `runApp`: falha na primeira tela também conta.
  await ligarRelatorioDeFalhas(const RelatorNoLog(), const VersaoDoPacote());

  // Só retrato: o desenho inteiro é retrato — os 45 frames de `design/Me Deve.dc.html` são
  // 412×880 — e não existe layout de paisagem para nenhuma tela. Sem travar, `5a` e `1f`
  // estouram deitadas. Registrado em `docs/decisoes.md`.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // A barra de status fica sobre o cabeçalho claro de todas as telas, então os ícones dela
  // precisam ser escuros. Sem isto o Android deixa os ícones claros e eles somem no branco.
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: paletaClara.superficie,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(const ProviderScope(child: AppMeDeve()));
}
