import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'dados/falhas.dart';
import 'dados/versao.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // O que quebra no aparelho precisa chegar a algum lugar, com a versão marcada (estratégia de
  // testes, seção 09). Ligado antes do `runApp`: falha na primeira tela também conta.
  await ligarRelatorioDeFalhas(const RelatorNoLog(), const VersaoDoPacote());
  runApp(const ProviderScope(child: AppMeDeve()));
}
