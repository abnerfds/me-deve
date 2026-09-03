import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// O que o Android recebe — que nenhuma outra camada de teste alcança.
///
/// A suíte inteira roda sobre a árvore de widgets, e o manifesto vive fora dela: permissão a
/// mais, `exported` a mais ou backup ligado não deixam nenhum teste vermelho. São exatamente as
/// decisões que ninguém revisita depois de tomadas.
///
/// São **dois** arquivos, e a diferença importa. O de `android/app/src/main` é o que este
/// projeto escreve; o mesclado, em `build/`, é o que vai no `.aab` — com tudo que os plugins
/// acrescentam por conta própria. Conferir só o primeiro deixa passar uma permissão que o Play
/// exige declarar e que ninguém aqui pediu.
void main() {
  final declarado = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  final mesclado = File(
    'build/app/intermediates/merged_manifests/release/processReleaseManifest/AndroidManifest.xml',
  );
  // O mesclado só existe depois de um build de release. Fora dele não há o que ler — e reprovar
  // aí puniria quem só rodou a suíte.
  final semBuild = mesclado.existsSync() ? null : 'sem build de release: rode scripts/build_app.sh';

  Set<String?> permissoesDe(String manifesto) => RegExp(
    r'<uses-permission android:name="([\w.]+)"',
  ).allMatches(manifesto).map((m) => m.group(1)).toSet();

  group('o que este projeto declara', () {
    test('o backup do sistema não leva os dados do app', () {
      // As anotações vivem no servidor e voltam com o login. O que o backup copiaria é o cache
      // local e a sessão guardada — o que não se quer na nuvem do Google, e o que não serviria
      // de nada na volta.
      expect(declarado, contains('android:allowBackup="false"'));
      expect(declarado, contains('android:fullBackupContent="false"'));
      // Android 12+ separou a transferência entre aparelhos do backup em nuvem; sem a regra
      // própria, `allowBackup="false"` deixaria a transferência aberta.
      expect(declarado, contains('android:dataExtractionRules="@xml/regras_de_extracao"'));
    });

    test('os dois blocos das regras de extração excluem tudo', () {
      // Contar as ocorrências no arquivo inteiro passaria com as duas dentro de `cloud-backup`
      // e nenhuma em `device-transfer` — que é o erro que estas regras existem para evitar.
      final regras = File('android/app/src/main/res/xml/regras_de_extracao.xml').readAsStringSync();
      for (final bloco in ['cloud-backup', 'device-transfer']) {
        final dentro = RegExp('<$bloco>(.*?)</$bloco>', dotAll: true).firstMatch(regras)?.group(1);
        expect(dentro, isNotNull, reason: 'falta o bloco <$bloco>');
        for (final dominio in ['root', 'file', 'database', 'sharedpref', 'external']) {
          expect(
            dentro,
            contains('<exclude domain="$dominio" />'),
            reason: '$dominio ficou de fora de <$bloco>',
          );
        }
      }
    });

    test('só a MainActivity é exportada por nossa conta', () {
      // `String` é um `Pattern`: `allMatches` conta as ocorrências literais do texto.
      expect('android:exported="true"'.allMatches(declarado).length, 1);
    });

    test('pedimos cinco permissões, e nenhuma a mais', () {
      expect(permissoesDe(declarado), {
        'android.permission.INTERNET',
        'android.permission.RECORD_AUDIO',
        'com.android.vending.BILLING',
        'android.permission.POST_NOTIFICATIONS',
        'android.permission.RECEIVE_BOOT_COMPLETED',
      });
    });

    test('o ícone é o adaptativo, e não o do template', () {
      expect(declarado, contains('android:icon="@mipmap/ic_launcher"'));
      expect(
        File('android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml').existsSync(),
        isTrue,
      );
    });
  });

  group('o que vai no .aab', () {
    test('as permissões que os plugins acrescentam são estas, e a lista é congelada', () {
      // Cada uma tem dono, e três precisam ser declaradas na ficha do Play: `AD_ID` e as duas de
      // anúncio. Uma permissão nova aparecendo aqui é uma atualização de plugin pedindo acesso
      // novo — e a hora de decidir se ele fica é esta, não a da revisão da loja.
      expect(permissoesDe(mesclado.readAsStringSync()), {
        // Nossas.
        'android.permission.INTERNET',
        'android.permission.RECORD_AUDIO',
        'com.android.vending.BILLING',
        'android.permission.POST_NOTIFICATIONS',
        'android.permission.RECEIVE_BOOT_COMPLETED',
        // `google_mobile_ads`.
        'android.permission.ACCESS_NETWORK_STATE',
        'com.google.android.gms.permission.AD_ID',
        'android.permission.ACCESS_ADSERVICES_AD_ID',
        'android.permission.ACCESS_ADSERVICES_ATTRIBUTION',
        'android.permission.ACCESS_ADSERVICES_TOPICS',
        // `flutter_local_notifications`.
        'android.permission.VIBRATE',
        'android.permission.WAKE_LOCK',
        'android.permission.FOREGROUND_SERVICE',
        // Do próprio Flutter, para receiver interno.
        'br.com.medeve.app.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION',
      });
    }, skip: semBuild);

    test('o backup continua fechado depois da mesclagem', () {
      // Um plugin com `allowBackup="true"` venceria o nosso se o merger resolvesse o conflito a
      // favor da biblioteca.
      expect(mesclado.readAsStringSync(), contains('android:allowBackup="false"'));
    }, skip: semBuild);

    test('quatro componentes exportados, e todos com dono conhecido', () {
      // A nossa `MainActivity`, mais o que os plugins de anúncio e de notificação trazem. O
      // número congelado é o gate: um exportado a mais é uma porta que qualquer app do aparelho
      // pode bater, aberta por uma atualização de dependência.
      expect('android:exported="true"'.allMatches(mesclado.readAsStringSync()).length, 4);
    }, skip: semBuild);
  });
}
