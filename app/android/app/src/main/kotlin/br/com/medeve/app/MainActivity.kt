package br.com.medeve.app

import android.content.Intent
import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * `49a` — o convite chega ao app por dois caminhos, e os dois passam por este canal:
 *
 * - o link (`https://medeve.atoslogos.com/convite#…` ou `/convite/…`, App Link), na abertura
 *   (`linkInicial`) ou com o app já aberto (`link`, empurrado ao Dart);
 * - o `referrer` da Play Store (Play Install Referrer), quando a pessoa instalou pelo botão da
 *   página do convite. Só a primeira abertura depois da instalação tem o que ler; quem decide se
 *   já leu é o Dart.
 *
 * O Flutter não recebe o link pelo deep linking dele (`flutter_deeplinking_enabled` desligado no
 * manifest): o token mora no fragmento, e o app não tem rotas nomeadas para receber.
 */
class MainActivity : FlutterActivity() {
    private var canal: MethodChannel? = null
    private var linkInicial: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        linkInicial = intent?.takeUnless(::reabertoDosRecentes)?.dataString
        canal = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "medeve/convite").apply {
            setMethodCallHandler { chamada, resultado ->
                when (chamada.method) {
                    // Entregue uma vez: reabrir o app pela tarefa recente não repete o convite.
                    "linkInicial" -> resultado.success(linkInicial).also { linkInicial = null }
                    "referrer" -> lerReferrer(resultado)
                    else -> resultado.notImplemented()
                }
            }
        }
    }

    /**
     * Reaberto pelos Recentes, depois de o Android matar a atividade, o app recebe de novo a intent
     * VIEW original: o convite que a pessoa já decidiu voltaria a abrir, agora como `49d`.
     */
    private fun reabertoDosRecentes(intent: Intent) =
        intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.dataString?.let { canal?.invokeMethod("link", it) }
    }

    private fun lerReferrer(resultado: MethodChannel.Result) {
        val cliente = InstallReferrerClient.newBuilder(this).build()
        var respondido = false
        fun responder(valor: String?) {
            if (respondido) return
            respondido = true
            resultado.success(valor)
            cliente.endConnection()
        }
        try {
            cliente.startConnection(object : InstallReferrerStateListener {
                override fun onInstallReferrerSetupFinished(codigo: Int) {
                    responder(
                        if (codigo == InstallReferrerClient.InstallReferrerResponse.OK) {
                            runCatching { cliente.installReferrer.installReferrer }.getOrNull()
                        } else {
                            null
                        },
                    )
                }

                // A Play Store caiu no meio: sem referrer desta vez, e o link continua valendo.
                override fun onInstallReferrerServiceDisconnected() = responder(null)
            })
        } catch (_: Exception) {
            responder(null)
        }
    }
}
