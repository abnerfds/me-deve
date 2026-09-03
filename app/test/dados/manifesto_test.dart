import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// O que o `AndroidManifest.xml` declara — que nenhuma outra camada de teste alcança.
///
/// A suíte inteira roda sobre a árvore de widgets, e o manifesto vive fora dela: permissão a
/// mais, `exported` a mais ou backup ligado não deixam nenhum teste vermelho. São exatamente as
/// decisões que ninguém revisita depois de tomadas.
void main() {
  final manifesto = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

  group('AndroidManifest', () {
    test('o backup do sistema não leva os dados do app', () {
      // As anotações vivem no servidor e voltam com o login. O que o backup copiaria é o cache
      // local e a sessão guardada — o que não se quer na nuvem do Google, e o que não serviria
      // de nada na volta.
      expect(manifesto, contains('android:allowBackup="false"'));
      expect(manifesto, contains('android:fullBackupContent="false"'));
      // Android 12+ separou a transferência entre aparelhos do backup em nuvem; sem a regra
      // própria, `allowBackup="false"` deixaria a transferência aberta.
      expect(manifesto, contains('android:dataExtractionRules="@xml/regras_de_extracao"'));

      final regras = File('android/app/src/main/res/xml/regras_de_extracao.xml').readAsStringSync();
      for (final dominio in ['root', 'file', 'database', 'sharedpref', 'external']) {
        expect(
          RegExp('<exclude domain="$dominio" />').allMatches(regras).length,
          2,
          reason: '$dominio precisa estar fora do backup e da transferência',
        );
      }
    });

    test('só a MainActivity é exportada', () {
      // Todo componente exportado é uma porta que qualquer app do aparelho pode bater. A do
      // lançador é a única que precisa existir.
      expect('android:exported="true"'.allMatches(manifesto).length, 1);
    });

    test('as permissões são as cinco que o app usa, e nenhuma a mais', () {
      final pedidas = RegExp(
        r'<uses-permission android:name="([\w.]+)"',
      ).allMatches(manifesto).map((m) => m.group(1)).toSet();
      expect(pedidas, {
        'android.permission.INTERNET',
        'android.permission.RECORD_AUDIO',
        'com.android.vending.BILLING',
        'android.permission.POST_NOTIFICATIONS',
        'android.permission.RECEIVE_BOOT_COMPLETED',
      });
    });

    test('o ícone é o adaptativo, e não o do template', () {
      expect(manifesto, contains('android:icon="@mipmap/ic_launcher"'));
      expect(
        File('android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml').existsSync(),
        isTrue,
      );
    });
  });
}

extension on String {
  Iterable<Match> allMatches(String texto) => RegExp(RegExp.escape(this)).allMatches(texto);
}
