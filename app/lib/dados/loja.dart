import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

/// O identificador do produto no Play. Trocado no build com `--dart-define`.
const produtoDoPro = String.fromEnvironment('MEDEVE_PRODUTO_PRO', defaultValue: 'pro_mensal');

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

/// A leitura de um evento do fluxo de compra (RN-140).
///
/// `minha` separa o evento de outro produto; `encerra` diz que a compra saiu do estado pendente;
/// `aprovada` é o que vira token para o servidor conferir. Fica fora do adaptador porque é
/// decisão, não plugin — e é o filtro que decide se a pessoa virou Pro.
typedef LeituraDaCompra = ({bool minha, bool encerra, bool aprovada});

LeituraDaCompra lerCompra(PurchaseDetails compra, String produto) {
  final minha = compra.productID == produto;
  final encerra = minha && compra.status != PurchaseStatus.pending;
  return (
    minha: minha,
    encerra: encerra,
    aprovada:
        encerra &&
        (compra.status == PurchaseStatus.purchased || compra.status == PurchaseStatus.restored),
  );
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
    final assinatura = _plugin.purchaseStream.listen((compras) async {
      for (final compra in compras) {
        final leitura = lerCompra(compra, oferta.id);
        if (!leitura.encerra) continue;

        if (compra.pendingCompletePurchase) await _plugin.completePurchase(compra);
        if (conclusao.isCompleted) continue;

        conclusao.complete(
          leitura.aprovada
              ? CompraFeita(
                  produto: compra.productID,
                  token: compra.verificationData.serverVerificationData,
                )
              : null,
        );
      }
    });

    // `finally` porque `buyNonConsumable` lança quando o Play recusa abrir a folha: sem ele a
    // inscrição fica viva para sempre e o `await` abaixo nunca volta.
    try {
      await _plugin.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: resposta.productDetails.first),
      );
      return await conclusao.future;
    } finally {
      await assinatura.cancel();
    }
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
