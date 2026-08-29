import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/links.dart';
import '../../dados/loja.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import 'tela_assinatura_ativa.dart';
import 'tela_plano_pro.dart';

/// `2a` e `12b`: o convite para quem não assina e o cartão de quem já assina.
///
/// A compra acontece no Play; quem decide se a pessoa virou Pro é o servidor, conferindo o token
/// com o Google (RN-140). O app nunca liga o Pro sozinho.
class FluxoDoPro extends ConsumerStatefulWidget {
  const FluxoDoPro({super.key});

  @override
  ConsumerState<FluxoDoPro> createState() => _FluxoDoProState();
}

class _FluxoDoProState extends ConsumerState<FluxoDoPro> {
  OfertaDoPro? _oferta;
  bool _comprando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    unawaited(_carregarOferta());
  }

  Future<void> _carregarOferta() async {
    final oferta = await ref.read(lojaProvider).oferta();
    if (mounted) setState(() => _oferta = oferta);
  }

  Future<void> _assinar() async {
    final oferta = _oferta;
    setState(() {
      _comprando = true;
      _erro = null;
    });

    try {
      if (oferta == null) {
        setState(() => _erro = 'A loja do Google Play não está disponível neste aparelho.');
        return;
      }

      final compra = await ref.read(lojaProvider).comprar(oferta);
      if (compra == null) return;
      if (!mounted) return;

      // RN-140 — o token só vale depois que o servidor conferir com o Google.
      final perfil = await chamarApi(
        ref,
        () => ref
            .read(contaApiProvider)
            .validarAssinatura(
              PedidoDeCompra(tokenDeCompra: compra.token, produto: compra.produto),
            ),
      );
      if (!mounted) return;
      ref.read(perfilProvider.notifier).state = perfil;
    } catch (bruto) {
      if (!mounted) return;
      setState(() => _erro = FalhaNaTela.de(bruto).mensagem);
    } finally {
      if (mounted) setState(() => _comprando = false);
    }
  }

  String _data(DateTime? quando) {
    if (quando == null) return '—';
    final local = quando.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(perfilProvider);

    if (perfil != null && perfil.pro) {
      return TelaAssinaturaAtiva(
        nome: perfil.nome.trim().split(' ').first,
        // A data vem do servidor (`Assinatura.inicia_em`): calcular "pro_ate menos 30 dias" aqui
        // dava uma data inventada, errada em quem renovou ou trocou de plano.
        assinanteDesde: _data(perfil.assinanteDesde),
        proximaCobranca: _data(perfil.proAte),
        preco: _oferta?.preco ?? r'R$ 7,99',
        emCarencia: perfil.emCarencia,
        aoGerenciarNoPlay: () =>
            unawaited(ref.read(saidasProvider).abrirEndereco(Enderecos.assinaturaNoPlay)),
        aoVoltar: () => Navigator.of(context).maybePop(),
      );
    }

    return TelaPlanoPro(
      preco: _oferta?.preco ?? r'R$ 7,99',
      comprando: _comprando,
      erro: _erro,
      aoAssinar: () => unawaited(_assinar()),
      aoVoltar: () => Navigator.of(context).maybePop(),
    );
  }
}
