import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

/// O identificador do produto no Play. Trocado no build com `--dart-define`.
const produtoDoPro = String.fromEnvironment('MEDEVE_PRODUTO_PRO', defaultValue: 'pro_mensal');

/// O que a loja informa sobre a assinatura (`2a`): o preço vem de lá, não do app — muda por país.
class OfertaDoPro {
  const OfertaDoPro({required this.id, required this.preco});

  final String id;
  final String preco;
}

/// A loja do aparelho. Interface porque comprar abre a folha do Google Play.
///
/// O fluxo de compras é **um só**, ouvido desde a abertura do app (`VigiaDeCompras`): a compra
/// que termina com a folha fechada — pagamento pendente que o Google aprova dias depois, app
/// morto entre a cobrança e a resposta — chega por ele, e não pela tela que a abriu.
abstract interface class Loja {
  /// Se dá para comprar neste aparelho.
  Future<bool> disponivel();

  /// A oferta corrente, com o preço já formatado pela loja.
  Future<OfertaDoPro?> oferta();

  /// Tudo o que o Play informa sobre compras, da abertura do app em diante.
  Stream<List<PurchaseDetails>> get eventos;

  /// Abre a folha de compra em nome de [conta] — o id da conta do Me Deve, que o Google devolve
  /// ao servidor (RN-140). O resultado não volta daqui: chega por [eventos].
  Future<void> abrirCompra(OfertaDoPro oferta, {required String conta});

  /// Pede ao Play as compras que a conta já tem — chegam por [eventos] como `restored`.
  Future<void> restaurar();

  /// Avisa ao Play que a compra foi entregue. Sem isso em 3 dias, o Google a reembolsa.
  Future<void> concluir(PurchaseDetails compra);
}

/// A leitura de um evento do fluxo de compra (RN-140).
///
/// `minha` separa o evento de outro produto; `encerra` diz que a compra saiu do estado pendente;
/// `aprovada` é o que vira token para o servidor conferir. Fica fora do adaptador porque é
/// decisão, não plugin — e é o filtro que decide se a pessoa virou Pro.
typedef LeituraDaCompra = ({bool minha, bool encerra, bool aprovada});

LeituraDaCompra lerCompra(PurchaseDetails compra, String produto) {
  // Cancelada ou recusada, a folha do Play responde **sem** produto: no Android não há compra
  // nenhuma para nomear. Ignorar esse evento como "de outro produto" deixava o botão de `2a`
  // girando para sempre.
  //
  // O mesmo vale para a resposta OK com a lista vazia, que o plugin entrega como `purchased`
  // sem produto: não há compra a validar, mas a folha fechou.
  final semProduto = compra.productID.isEmpty && compra.status != PurchaseStatus.pending;
  final minha = compra.productID == produto || semProduto;
  final encerra = minha && compra.status != PurchaseStatus.pending;
  return (
    minha: minha,
    encerra: encerra,
    aprovada:
        encerra &&
        !semProduto &&
        (compra.status == PurchaseStatus.purchased || compra.status == PurchaseStatus.restored),
  );
}

// Fora da cobertura: adaptador sobre o plugin de compras. Nada aqui é verificável sem o Play
// Console e um build assinado — o que sobra é a decisão em `VigiaDeCompras`, essa sim coberta.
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
  Stream<List<PurchaseDetails>> get eventos =>
      _plugin.purchaseStream.map((compras) => compras.map(_comOEstadoReal).toList());

  /// A restauração reescreve o status de **toda** compra para `restored` — inclusive a que o
  /// Google ainda não cobrou (boleto, Pix). Lida assim, ela ia ao servidor, voltava recusada e
  /// era confirmada ao Play ainda pendente; e `2a` trocava "em análise" por um erro em vermelho.
  PurchaseDetails _comOEstadoReal(PurchaseDetails compra) {
    if (compra is GooglePlayPurchaseDetails &&
        compra.billingClientPurchase.purchaseState == PurchaseStateWrapper.pending) {
      compra.status = PurchaseStatus.pending;
    }
    return compra;
  }

  @override
  Future<void> abrirCompra(OfertaDoPro oferta, {required String conta}) async {
    final resposta = await _plugin.queryProductDetails({oferta.id});
    if (resposta.productDetails.isEmpty) {
      throw StateError('o Google Play não devolveu o produto ${oferta.id}');
    }
    await _plugin.buyNonConsumable(
      purchaseParam: PurchaseParam(
        productDetails: resposta.productDetails.first,
        applicationUserName: conta,
      ),
    );
  }

  @override
  Future<void> restaurar() => _plugin.restorePurchases();

  @override
  Future<void> concluir(PurchaseDetails compra) => _plugin.completePurchase(compra);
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
  Stream<List<PurchaseDetails>> get eventos => const Stream.empty();

  @override
  Future<void> abrirCompra(OfertaDoPro oferta, {required String conta}) async {}

  @override
  Future<void> restaurar() async {}

  @override
  Future<void> concluir(PurchaseDetails compra) async {}
}
