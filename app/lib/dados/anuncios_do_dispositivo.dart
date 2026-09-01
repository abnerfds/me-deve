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

  /// A faixa de 50dp de `5a` e `1k`, ou nulo enquanto não há anúncio carregado.
  Widget? faixa();

  /// Pede um intersticial à rede para ter um pronto quando a hora chegar (RN-151).
  Future<void> prepararIntersticial();

  /// Mostra o intersticial já carregado. `false` quando não havia nenhum.
  Future<bool> mostrarIntersticial();

  /// Libera o que estiver carregado — quem virou Pro não vê mais nada (RN-152).
  Future<void> descartar();
}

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
  BannerAd? _faixa;
  bool _faixaPronta = false;
  InterstitialAd? _intersticial;

  @override
  Future<void> preparar() async {
    await MobileAds.instance.initialize();
    await _carregarFaixa();
  }

  Future<void> _carregarFaixa() async {
    unawaited(_faixa?.dispose() ?? Future<void>.value());
    _faixaPronta = false;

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

    _faixa = BannerAd(
      adUnitId: idDaFaixa,
      size: tamanho,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          _faixaPronta = true;
          notifyListeners();
        },
        onAdFailedToLoad: (anuncio, _) {
          anuncio.dispose();
          _faixa = null;
          notifyListeners();
        },
      ),
    );
    unawaited(_faixa!.load());
  }

  @override
  Widget? faixa() {
    final anuncio = _faixa;
    if (anuncio == null || !_faixaPronta) return null;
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
    if (anuncio == null) return false;

    _intersticial = null;
    anuncio.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        // Já deixa o próximo a caminho: carregar na hora H atrasaria a volta para a lista.
        unawaited(prepararIntersticial());
      },
      onAdFailedToShowFullScreenContent: (a, _) => a.dispose(),
    );
    await anuncio.show();
    return true;
  }

  @override
  Future<void> descartar() async {
    await _faixa?.dispose();
    _faixa = null;
    _faixaPronta = false;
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
  Widget? faixa() => null;

  @override
  Future<void> prepararIntersticial() async {}

  @override
  Future<bool> mostrarIntersticial() async => false;

  @override
  Future<void> descartar() async {}
}
