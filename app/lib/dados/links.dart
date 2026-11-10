import 'dart:async';

import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Tudo que sai do app: WhatsApp, Google Play, Termos e Privacidade.
///
/// A interface existe para o teste não precisar de plugin de plataforma — abrir um app externo
/// não é verificável num teste de widget, e simular o canal nativo testaria o simulador.
abstract interface class Saidas {
  /// `1h` — abre a conversa com a mensagem pronta, que a pessoa revisa antes de enviar.
  Future<bool> abrirWhatsApp(String mensagem);

  /// Termos, Privacidade e a página da assinatura no Play (`1l`, `12b`).
  Future<bool> abrirEndereco(String endereco);

  /// `11f` — entrega o arquivo: a folha do sistema é quem oferece WhatsApp, Drive ou salvar.
  Future<bool> compartilharArquivo({
    required String nome,
    required List<int> conteudo,
    required String tipo,
    String? texto,
  });

  /// `47c` — o link do convite pela folha de compartilhar do sistema (WhatsApp, SMS, e-mail).
  Future<bool> compartilharTexto(String texto);
}

/// Monta a URL do WhatsApp de `1h`.
///
/// Fora do adaptador de propósito: a URL é a única decisão aqui, e a estratégia manda verificá-la
/// em teste em vez de abrir o aplicativo de verdade.
Uri urlDoWhatsApp(String mensagem) =>
    Uri.parse('https://wa.me/?text=${Uri.encodeComponent(mensagem)}');

/// Endereços que o app abre. Ficam juntos para não se perderem no meio das telas.
abstract final class Enderecos {
  static const termos = 'https://medeve.atoslogos.com/termos';
  static const privacidade = 'https://medeve.atoslogos.com/privacidade';
  static const assinaturaNoPlay =
      'https://play.google.com/store/account/subscriptions?package=br.com.medeve.app';
  static const suporte = 'https://medeve.atoslogos.com/suporte';

  /// Exigência do Play: a exclusão de conta também tem de existir fora do app (`12f`).
  static const exclusaoNaWeb = 'https://medeve.atoslogos.com/excluir-conta';
}

// Fora da cobertura: adaptador sobre o plugin que abre apps de fora. Não há decisão para
// verificar — o comportamento observável é o de outro aplicativo, e o teste em emulador é quem
// confere que o WhatsApp abre com o texto certo.
// coverage:ignore-start
class SaidasDoAndroid implements Saidas {
  const SaidasDoAndroid();

  @override
  Future<bool> abrirWhatsApp(String mensagem) =>
      launchUrl(urlDoWhatsApp(mensagem), mode: LaunchMode.externalApplication);

  @override
  Future<bool> abrirEndereco(String endereco) =>
      launchUrl(Uri.parse(endereco), mode: LaunchMode.externalApplication);

  @override
  Future<bool> compartilharArquivo({
    required String nome,
    required List<int> conteudo,
    required String tipo,
    String? texto,
  }) async {
    // O arquivo passa pelo diretório temporário porque a folha de compartilhamento do Android
    // recebe caminho, não bytes.
    final pasta = await getTemporaryDirectory();
    final arquivo = File('${pasta.path}/$nome');
    await arquivo.writeAsBytes(conteudo, flush: true);

    final resultado = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(arquivo.path, mimeType: tipo, name: nome)],
        text: texto,
        subject: nome,
      ),
    );
    return resultado.status != ShareResultStatus.unavailable;
  }

  @override
  Future<bool> compartilharTexto(String texto) async {
    final resultado = await SharePlus.instance.share(ShareParams(text: texto));
    return resultado.status != ShareResultStatus.unavailable;
  }
}
// coverage:ignore-end

/// Registra o que teria sido aberto. Usado nos testes e enquanto não há plugin disponível.
class SaidasAnotadas implements Saidas {
  final List<String> mensagens = [];
  final List<String> enderecos = [];
  final List<({String nome, List<int> conteudo, String tipo, String? texto})> arquivos = [];
  final List<String> textos = [];

  @override
  Future<bool> abrirWhatsApp(String mensagem) async {
    mensagens.add(mensagem);
    return true;
  }

  @override
  Future<bool> abrirEndereco(String endereco) async {
    enderecos.add(endereco);
    return true;
  }

  /// Segura a entrega até o teste soltar. É o que deixa observar a tela **durante** a escrita
  /// do arquivo — a janela em que um segundo toque cabe, no aparelho.
  Completer<void>? segurada;

  @override
  Future<bool> compartilharArquivo({
    required String nome,
    required List<int> conteudo,
    required String tipo,
    String? texto,
  }) async {
    await segurada?.future;
    arquivos.add((nome: nome, conteudo: conteudo, tipo: tipo, texto: texto));
    return true;
  }

  @override
  Future<bool> compartilharTexto(String texto) async {
    textos.add(texto);
    return true;
  }
}
