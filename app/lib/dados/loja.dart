import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

/// O identificador do produto no Play. Trocado no build com `--dart-define`.
const produtoDoPro = String.fromEnvironment(
  'MEDEVE_PRODUTO_PRO',
  defaultValue: 'pro_mensal',
);

/// O que a loja informa sobre a assinatura (`2a`): o preço vem de lá, não do app — muda por país.
class OfertaDoPro {
  const OfertaDoPro({required this.id, required this.preco});

  final String id;
  final String preco;
}

/// Uma compra concluída no Play. O token é o que o servidor confere (RN-140).
class CompraFeita {
  const CompraFeita({required this.produto, required this.token});

  final String produto;
  final String token;
}

/// A loja do aparelho. Interface porque comprar abre a folha do Google Play.
abstract interface class Loja {
  /// Se dá para comprar neste aparelho.
  Future<bool> disponivel();

  /// A oferta corrente, com o preço já formatado pela loja.
  Future<OfertaDoPro?> oferta();

  /// Abre a compra e devolve o token quando ela se conclui; `null` se a pessoa desistir.
  Future<CompraFeita?> comprar(OfertaDoPro oferta);
}

// Fora da cobertura: adaptador sobre o plugin de compras. Nada aqui é verificável sem o Play
// Console e um build assinado — o que sobra é a validação no servidor, essa sim coberta.
// coverage:ignore-start
class LojaDoPlay implements Loja {
  LojaDoPlay([InAppPurchase? plugin]) : _plugin = plugin ?? InAppPurchase.instance;

  final InAppPurchase _plugin;

  @override
  Future<bool> disponivel() => _plugin.isAvailable();

  @override
  Future<OfertaDoPro?> oferta() async {
    final resposta = await _plugin.queryProductDetails({produtoDoPro});
    if (resposta.productDetails.isEmpty) return null;
    final detalhe = resposta.productDetails.first;
    return OfertaDoPro(id: detalhe.id, preco: detalhe.price);
  }

  @override
  Future<CompraFeita?> comprar(OfertaDoPro oferta) async {
    final resposta = await _plugin.queryProductDetails({oferta.id});
    if (resposta.productDetails.isEmpty) return null;

    final conclusao = Completer<CompraFeita?>();
    late final StreamSubscription<List<PurchaseDetails>> assinatura;
    assinatura = _plugin.purchaseStream.listen((compras) async {
      for (final compra in compras) {
        if (compra.productID != oferta.id) continue;
        if (compra.status == PurchaseStatus.pending) continue;

        if (compra.pendingCompletePurchase) await _plugin.completePurchase(compra);
        if (conclusao.isCompleted) continue;

        conclusao.complete(
          compra.status == PurchaseStatus.purchased ||
                  compra.status == PurchaseStatus.restored
              ? CompraFeita(
                  produto: compra.productID,
                  token: compra.verificationData.serverVerificationData,
                )
              : null,
        );
      }
    });

    await _plugin.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: resposta.productDetails.first),
    );
    final feita = await conclusao.future;
    await assinatura.cancel();
    return feita;
  }
}
// coverage:ignore-end

/// Loja que não vende — o padrão dos testes e de aparelho sem Play.
class LojaIndisponivel implements Loja {
  const LojaIndisponivel();

  @override
  Future<bool> disponivel() async => false;

  @override
  Future<OfertaDoPro?> oferta() async => null;

  @override
  Future<CompraFeita?> comprar(OfertaDoPro oferta) async => null;
}
