import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:medeve_api/api.dart';

import '../dados/erros.dart';
import '../dados/loja.dart';
import 'chamada.dart';
import 'provedores.dart';

/// Em que ponto está a compra do Pro — o que `2a` mostra.
enum EtapaDaCompra {
  /// Nada em andamento.
  parada,

  /// A folha do Play está aberta.
  naLoja,

  /// O Google aceitou o pedido e ainda não cobrou (boleto, Pix, cartão em análise).
  pendente,

  /// O servidor está conferindo a compra com o Google (RN-140).
  validando,
}

/// RN-140 — o único ouvinte do fluxo de compras do Play, vivo desde a abertura do app.
///
/// A compra que só se resolve com a tela fechada chega aqui: o pendente que o Google aprova dias
/// depois, e a do app morto entre a cobrança e a resposta, que [iniciar] traz de volta pedindo
/// ao Play as compras da conta. Antes, o fluxo só era ouvido com `2a` aberta — e a compra que o
/// app nunca confirmava, o Google reembolsava em três dias.
///
/// E o Play só fica sabendo da entrega **depois** do servidor: confirmar antes deixava a pessoa
/// cobrada e sem Pro quando a validação falhava, já sem o reembolso automático para socorrê-la.
class VigiaDeCompras extends ChangeNotifier {
  VigiaDeCompras(this._ref);

  final Ref _ref;
  StreamSubscription<List<PurchaseDetails>>? _inscricao;

  /// Sair da conta descarta o vigia. Uma validação que ainda estava no ar não pode, ao voltar,
  /// gravar o perfil de quem saiu por cima da tela de quem entrou.
  bool _descartado = false;

  /// A pessoa tocou em "Assinar" e a resposta ainda não chegou. Só essa compra explica uma
  /// recusa na tela — a que a restauração traz sozinha falha calada.
  bool _pediu = false;

  EtapaDaCompra etapa = EtapaDaCompra.parada;

  /// A última falha, para `2a` dizer o que houve — inclusive depois de reaberta.
  String? erro;

  Loja get _loja => _ref.read(lojaProvider);

  /// Começa a ouvir e pede ao Play o que a conta já comprou. Chamar de novo não faz nada.
  Future<void> iniciar() async {
    if (_inscricao != null) return;
    _inscricao = _loja.eventos.listen((compras) => unawaited(_tratarTodas(compras)));
    await _restaurar();
  }

  /// Aparelho sem conta Google, Billing fora: o plugin lança. Não há o que restaurar — e a
  /// próxima abertura tenta de novo. Sem isto, era uma falha não tratada a cada abertura.
  Future<void> _restaurar() async {
    try {
      await _loja.restaurar();
    } catch (_) {}
  }

  /// Abre a folha do Play. O resultado chega pelo fluxo, não por aqui.
  Future<void> assinar(OfertaDoPro oferta) async {
    // Uma compra por vez: um segundo toque enquanto a primeira está aberta, em análise ou sendo
    // validada abriria uma segunda folha do Play por cima.
    if (etapa != EtapaDaCompra.parada) return;
    // A compra leva a conta: aprovada com outra pessoa logada no aparelho, o servidor a recusa
    // em vez de dar o Pro a quem não pagou (RN-140). Sem perfil carregado, ela sairia sem dono.
    final conta = _ref.read(perfilProvider)?.id;
    if (conta == null) {
      _mudar(EtapaDaCompra.parada, erro: 'Não conseguimos carregar a sua conta. Tente de novo.');
      return;
    }
    // `naLoja` antes de qualquer espera: é o que segura o segundo toque.
    _pediu = true;
    _mudar(EtapaDaCompra.naLoja);
    await iniciar();
    try {
      await _loja.abrirCompra(oferta, conta: conta);
    } catch (bruto) {
      _mudar(EtapaDaCompra.parada, erro: FalhaNaTela.de(bruto).mensagem);
    }
  }

  Future<void> _tratarTodas(List<PurchaseDetails> compras) async {
    for (final compra in compras) {
      await _tratar(compra);
    }
  }

  Future<void> _tratar(PurchaseDetails compra) async {
    final leitura = lerCompra(compra, produtoDoPro);
    if (!leitura.minha) return;
    if (!leitura.encerra) {
      _mudar(EtapaDaCompra.pendente);
      return;
    }
    if (!leitura.aprovada) {
      if (compra.pendingCompletePurchase) await _loja.concluir(compra);
      // A conta do Google já assina — em outro aparelho, ou antes de reinstalar. O Play recusa
      // a compra nova; as que a conta tem chegam como `restored` e são validadas aqui mesmo,
      // ainda como pedido da pessoa (`_pediu` segue ligado). O botão para de girar já: a
      // restauração pode voltar vazia, ou nem responder.
      if (_jaAssina(compra)) {
        await _restaurar();
      } else {
        _pediu = false;
      }
      _mudar(EtapaDaCompra.parada);
      return;
    }

    // Assinante em dia, com a entrega já confirmada ao Play: o servidor já sabe — e a
    // restauração de toda abertura não vira uma pergunta ao Google por abertura.
    final jaPro = _ref.read(perfilProvider)?.pro ?? false;
    if (jaPro && !compra.pendingCompletePurchase) return;

    // Só a compra que a pessoa pediu agora explica a recusa na tela. A que a restauração traz
    // sozinha — a conta Google do aparelho assina para outra conta do Me Deve — falha calada:
    // senão `2a` abria com um erro sobre algo que ninguém tentou.
    final pediu = _pediu;
    _pediu = false;
    _mudar(EtapaDaCompra.validando);
    final conta = _ref.read(contaApiProvider);
    try {
      // O que `chamarApi` faz, com o `Ref` do provedor no lugar do da tela.
      final perfil = await _ref
          .read(sessaoProvider)
          .comRenovacao(
            () => conta.validarAssinatura(
              PedidoDeCompra(
                tokenDeCompra: compra.verificationData.serverVerificationData,
                produto: compra.productID,
              ),
            ),
            conta,
          );
      // Sem confirmar ao Play: a compra volta na próxima abertura, com a conta certa dentro.
      if (_descartado) return;
      _ref.read(perfilProvider.notifier).state = perfil;
      if (compra.pendingCompletePurchase) await _loja.concluir(compra);
      _mudar(EtapaDaCompra.parada);
    } catch (bruto) {
      if (_descartado) return;
      // Recusa definitiva (RN-140: token que o Google não reconhece, compra de outra conta):
      // confirmar ao Play é só dizer que a resposta foi dada. Servidor fora ou sem rede, não —
      // a compra fica sem confirmação e volta na próxima abertura, dentro dos três dias.
      final falha = traduzirFalha(bruto);
      final recusada = falha is ErroDaApiLocal && falha.status == 422;
      // Recusa do token (o Google não o reconhece, já é de outra conta): confirmar é só dizer
      // que a resposta foi dada. Recusa da **conta** não: a compra é de quem a abriu, e só ela
      // pode confirmá-la — senão quem pagou perde o reembolso automático.
      final daConta = falha is ErroDaApiLocal && falha.campo == 'conta';
      if (recusada && !daConta && compra.pendingCompletePurchase) await _loja.concluir(compra);
      final explicar = pediu || !recusada;
      _mudar(EtapaDaCompra.parada, erro: explicar ? FalhaNaTela.de(bruto).mensagem : null);
    }
  }

  /// `ITEM_ALREADY_OWNED` do Billing, que o plugin entrega como erro sem produto.
  bool _jaAssina(PurchaseDetails compra) =>
      compra.status == PurchaseStatus.error &&
      (compra.error?.message.contains('itemAlreadyOwned') ?? false);

  void _mudar(EtapaDaCompra nova, {String? erro}) {
    etapa = nova;
    this.erro = erro;
    notifyListeners();
  }

  @override
  void dispose() {
    _descartado = true;
    unawaited(_inscricao?.cancel());
    super.dispose();
  }
}

/// Vive enquanto a sessão: a compra pode se resolver em qualquer tela. Sair da conta o recria
/// (`app.dart`), para o estado de uma pessoa não aparecer na tela da próxima.
final vigiaDeComprasProvider = ChangeNotifierProvider<VigiaDeCompras>(VigiaDeCompras.new);
