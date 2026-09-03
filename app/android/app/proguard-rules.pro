# Regras do R8 para o release.
#
# O R8 apaga o que ninguém chama e renomeia o resto. Quem procura classe pelo nome em tempo de
# execução quebra **em silêncio** — não há erro de compilação, e o teste não pega: só aparece no
# aparelho. Cada regra abaixo existe por uma dessas três bibliotecas.

# `flutter_local_notifications` serializa o agendamento com Gson e o lê de volta na volta do
# boot. Gson resolve o tipo por reflexão, e um campo renomeado vira lembrete que nunca sai.
-keep class com.dexterous.** { *; }
-keep class * extends com.google.gson.TypeAdapter
-keepattributes Signature
-keepattributes *Annotation*
-dontwarn com.dexterous.**

# O Play Billing (`in_app_purchase`) responde por callbacks que ele mesmo instancia.
-keep class com.android.vending.billing.** { *; }
-keep class com.android.billingclient.api.** { *; }

# O SDK de anúncios carrega adaptadores de mediação por nome.
-keep class com.google.android.gms.ads.** { *; }
-dontwarn com.google.android.gms.**

# O Flutter conversa com os plugins pelo canal de plataforma, por nome de classe.
-keep class io.flutter.plugins.** { *; }
-keep class io.flutter.plugin.** { *; }
