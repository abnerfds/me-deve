import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// A chave de publicação nunca entra no repositório: perder a keystore significa não conseguir
// mais atualizar o app publicado, e uma que vaza permite assinar um APK em nome do produto.
// O caminho é lido de `key.properties`, procurado primeiro em `android/` (onde a documentação
// do Flutter o coloca) e depois em `~/.keystores/me-deve/`, que é onde ele mora nesta máquina.
val arquivoDaChave = listOf(
    rootProject.file("key.properties"),
    File(System.getProperty("user.home"), ".keystores/me-deve/key.properties"),
).firstOrNull { it.exists() }

val chave = Properties().apply { arquivoDaChave?.inputStream()?.use { load(it) } }

android {
    namespace = "br.com.medeve.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Exigido pelo agendamento de lembretes: o plugin usa java.time, que só existe a
        // partir do Android 8 sem isto.
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "br.com.medeve.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (arquivoDaChave != null) {
            create("publicacao") {
                storeFile = file(chave.getProperty("storeFile"))
                storePassword = chave.getProperty("storePassword")
                keyAlias = chave.getProperty("keyAlias")
                keyPassword = chave.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // O R8 apaga o que ninguém chama e renomeia o resto: APK menor e código difícil de
            // ler em quem baixar o arquivo. As regras de `proguard-rules.pro` protegem as três
            // bibliotecas que resolvem classe por nome em tempo de execução — sem elas, anúncio,
            // compra e lembrete quebram sem erro nenhum.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )

            // Os símbolos do código nativo (motor do Flutter e o Dart compilado) vão dentro do
            // `.aab`: sem eles, o Play avisa no envio, e o relatório de travamento nativo no
            // Console mostra endereços em vez de nomes de função. A tabela de símbolos basta para
            // isso; `FULL` traria as informações de depuração inteiras, bem maiores.
            ndk {
                debugSymbolLevel = "SYMBOL_TABLE"
            }

            // Sem `key.properties` — numa máquina que só roda o app, ou no CI que só constrói
            // debug — o release volta a assinar com a chave de debug, para `flutter run
            // --release` continuar funcionando. O que o Play recebe é sempre o outro caminho.
            signingConfig = if (arquivoDaChave != null) {
                signingConfigs.getByName("publicacao")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // `49a` — o convite guardado para a primeira abertura depois de instalar pela Play Store.
    implementation("com.android.installreferrer:installreferrer:2.2")
}

flutter {
    source = "../.."
}
