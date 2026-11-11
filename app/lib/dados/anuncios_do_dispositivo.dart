import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../design/medidas.dart';

/// Os anúncios do app (RN-150 a RN-152).
///
/// Fronteira porque anúncio é rede e SDK: em teste, o que precisa ser verificado é *quando* ele
/// aparece — e isso é decisão do app, não do AdMob.
///
/// É um `ChangeNotifier` porque o anúncio chega depois: quando a faixa carrega, quem estiver na
/// tela precisa redesenhar, ou o espaço fica cinza até a próxima navegação.
abstract class Anuncios extends ChangeNotifier {
  /// Prepara o SDK. Chamado uma vez, na abertura.
  Future<void> preparar();

  /// A faixa de 50dp de `5a` e `1k` daquele [lugar], ou nulo enquanto não há anúncio carregado.
  Widget? faixa(LugarDaFaixa lugar);

  /// Pede um intersticial à rede para ter um pronto quando a hora chegar (RN-151).
  Future<void> prepararIntersticial();

  /// Mostra o intersticial já carregado e só termina quando ele **fecha** (`52a`). `false`
  /// quando não havia nenhum.
  Future<bool> mostrarIntersticial();

  /// Libera o que estiver carregado — quem virou Pro não vê mais nada (RN-152).
  Future<void> descartar();
}

/// Cada tela com faixa tem o seu anúncio. Um `BannerAd` só cabe em um `AdWidget` por vez, e na
/// troca de aba (o fade de 150ms de `12f`) o Início e o Resumo estão montados juntos: com um
/// anúncio só, a segunda tela quebrava com "This AdWidget is already in the Widget tree", e a
/// faixa ficava cinza até o app reabrir.
enum LugarDaFaixa { inicio, resumo }

/// Quanto esperar para pedir de novo uma faixa que não veio. `NO_FILL` é comum em bloco novo e
/// passa sozinho; sem a nova tentativa, uma falha na abertura valia pela sessão inteira.
const _esperaParaTentarDeNovo = Duration(seconds: 60);

/// Identificadores oficiais de teste do AdMob. Os reais entram no lugar destes quando a conta
/// do Play existir; até lá, qualquer build mostra o anúncio de teste do Google — nunca um
/// anúncio real, que geraria impressão inválida.
const idDoAppDeTeste = 'ca-app-pub-3940256099942544~3347511713';
const faixaDeTeste = 'ca-app-pub-3940256099942544/6300978111';
const intersticialDeTeste = 'ca-app-pub-3940256099942544/1033173712';

const idDaFaixa = String.fromEnvironment('MEDEVE_ADMOB_FAIXA', defaultValue: faixaDeTeste);
const idDoIntersticial = String.fromEnvironment(
  'MEDEVE_ADMOB_INTERSTICIAL',
  defaultValue: intersticialDeTeste,
);

// Fora da cobertura: adaptador sobre o SDK de anúncios. Não há decisão aqui — a decisão de
// quando mostrar mora em `PoliticaDeIntersticial` e nas telas, e essas têm teste.
// coverage:ignore-start
class AnunciosDoAdMob extends Anuncios {
  final _faixas = <LugarDaFaixa, BannerAd>{};
  final _prontas = <LugarDaFaixa>{};
  final _novasTentativas = <LugarDaFaixa, Timer>{};
  InterstitialAd? _intersticial;

  @override
  Future<void> preparar() async {
    await MobileAds.instance.initialize();
    LugarDaFaixa.values.forEach(_carregarFaixa);
  }

  void _carregarFaixa(LugarDaFaixa lugar) {
    _novasTentativas.remove(lugar)?.cancel();
    unawaited(_faixas.remove(lugar)?.dispose() ?? Future<void>.value());
    _prontas.remove(lugar);

    // `12f` — a faixa é adaptativa: a largura da tela, não os 320 fixos. Num aparelho de 412dp
    // o formato fixo renderiza estreito e centralizado, com falha dos dois lados.
    final largura = MediaQueryData.fromView(
      WidgetsBinding.instance.platformDispatcher.views.first,
    ).size.width.truncate();
    // Largura da tela × 50dp, que é o que `12f` reserva — e não o tamanho adaptativo "large",
    // que pede até 15% da altura da tela: num aparelho de 851dp isso é mais que o dobro da
    // faixa. O anúncio saía espremido dentro dela, e o FAB, posicionado a partir da mesma
    // altura, ficava no lugar errado. Aqui o tamanho pedido é o tamanho desenhado.
    final tamanho = AdSize(width: largura, height: Medidas.alturaBanner.toInt());

    final faixa = BannerAd(
      adUnitId: idDaFaixa,
      size: tamanho,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (anuncio) {
          // Uma faixa que já foi trocada por outra (um `preparar` novo) não manda mais nada.
          if (!identical(_faixas[lugar], anuncio)) return;
          _prontas.add(lugar);
          notifyListeners();
        },
        onAdFailedToLoad: (anuncio, _) {
          if (!identical(_faixas[lugar], anuncio)) return;
          // Falha na troca automática (o AdMob troca a faixa a cada 60s): o SDK mantém o
          // anúncio anterior na tela e tenta de novo na próxima troca. Descartar aqui apagava
          // uma faixa que estava funcionando.
          if (_prontas.contains(lugar)) return;
          anuncio.dispose();
          _faixas.remove(lugar);
          _novasTentativas[lugar] = Timer(_esperaParaTentarDeNovo, () => _carregarFaixa(lugar));
          notifyListeners();
        },
      ),
    );
    _faixas[lugar] = faixa;
    unawaited(faixa.load());
  }

  @override
  Widget? faixa(LugarDaFaixa lugar) {
    final anuncio = _faixas[lugar];
    if (anuncio == null || !_prontas.contains(lugar)) return null;
    return AdWidget(ad: anuncio);
  }

  @override
  Future<void> prepararIntersticial() async {
    if (_intersticial != null) return;
    await InterstitialAd.load(
      adUnitId: idDoIntersticial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (anuncio) => _intersticial = anuncio,
        onAdFailedToLoad: (_) => _intersticial = null,
      ),
    );
  }

  @override
  Future<bool> mostrarIntersticial() async {
    final anuncio = _intersticial;
    if (anuncio == null) {
      // O pedido da abertura pode ter falhado: este é o momento de pedir de novo, para o
      // próximo pagamento que chegar à vez já encontrar um pronto.
      unawaited(prepararIntersticial());
      return false;
    }

    _intersticial = null;
    // `52a` — quem chamou espera o anúncio **fechar**, não só abrir: o toast "Pagamento anotado ·
    // Desfazer" vem depois, à vista, e não por baixo do anúncio.
    final fechou = Completer<void>();
    anuncio.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        fechou.complete();
        // Já deixa o próximo a caminho: carregar na hora H atrasaria a volta para a lista.
        unawaited(prepararIntersticial());
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        fechou.complete();
      },
    );
    await anuncio.show();
    await fechou.future;
    return true;
  }

  @override
  Future<void> descartar() async {
    for (final tentativa in _novasTentativas.values) {
      tentativa.cancel();
    }
    _novasTentativas.clear();
    // Esvazia antes do primeiro `await`: um callback que chegasse no meio mexeria no mapa
    // durante a volta — e, com o mapa vazio, a guarda de `identical` o ignora.
    final faixas = [..._faixas.values];
    _faixas.clear();
    _prontas.clear();
    for (final faixa in faixas) {
      await faixa.dispose();
    }
    await _intersticial?.dispose();
    _intersticial = null;
  }
}
// coverage:ignore-end

/// Sem anúncio nenhum: é o que assinante vê (RN-152) e o que os testes usam.
class SemAnuncios extends Anuncios {
  @override
  Future<void> preparar() async {}

  @override
  Widget? faixa(LugarDaFaixa lugar) => null;

  @override
  Future<void> prepararIntersticial() async {}

  @override
  Future<bool> mostrarIntersticial() async => false;

  @override
  Future<void> descartar() async {}
}
