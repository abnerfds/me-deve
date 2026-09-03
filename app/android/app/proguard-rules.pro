# Regras do R8 para o release.
#
# O R8 apaga o que ninguém chama e renomeia o resto. Quem procura classe — ou **constante de
# enum** — pelo nome em tempo de execução quebra **em silêncio**: não há erro de compilação, e o
# teste não pega, porque a suíte roda sobre código não minificado. Só aparece no aparelho.
#
# Cada regra abaixo existe por um mecanismo concreto, verificado no código da biblioteca. Regra
# larga custa: o que é preservado não encolhe nem é ofuscado.

# --- flutter_secure_storage: onde mora o token de sessão -------------------------------------
#
# É o pior caso do lote, e o menos óbvio. `StorageCipherFactory` grava o **nome** do enum nas
# SharedPreferences e o lê de volta com `valueOf(String)`:
#
#     savedKeyAlgorithm = KeyCipherAlgorithm.valueOf(source.getString(..., ...name()));
#
# Sem esta regra, quem já tem o app instalado atualiza para a primeira build minificada, o nome
# gravado antes não casa com o nome ofuscado agora, e a leitura levanta `IllegalArgumentException`
# — token irrecuperável, sessão perdida ou crash na abertura. E o pacote não traz regras de
# consumidor nenhuma (conferido em 9.2.4: sem `.pro`, sem `consumerProguardFiles`).
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# E a trava geral do mesmo mecanismo, para qualquer enum que faça ida e volta por texto.
# `proguard-android-optimize.txt` preserva `values()` e `valueOf()`, mas **não** os nomes das
# constantes, que é justamente o que `valueOf` recebe.
-keepclassmembers class * extends java.lang.Enum {
    <fields>;
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# --- flutter_local_notifications ---------------------------------------------------------------
#
# Serializa o agendamento com Gson e o lê de volta na volta do boot. Gson resolve o tipo por
# reflexão: campo renomeado é lembrete que nunca sai.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-dontwarn com.dexterous.**

# --- Flutter e os canais de plataforma ---------------------------------------------------------
#
# O registro de plugins é gerado e instancia cada um **por nome**. Só as classes de registro
# precisam sobreviver com o nome intacto — o corpo dos plugins o R8 pode encolher.
-keep class io.flutter.embedding.engine.plugins.util.** { *; }
-keep class * implements io.flutter.embedding.engine.plugins.FlutterPlugin { <init>(); }
-keep class * implements io.flutter.plugin.common.PluginRegistry$Registrar { <init>(); }

# O Play Billing (`in_app_purchase`) responde por callbacks que ele mesmo instancia por reflexão.
-keep class com.android.billingclient.api.** { *; }

# O SDK de anúncios traz as próprias regras de consumidor no AAR; aqui só se silencia o aviso de
# classe ausente das partes opcionais que o app não usa.
-dontwarn com.google.android.gms.ads.**
