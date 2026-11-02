import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../dados/links.dart';
import '../../dados/loja.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../../estado/vigia_de_compras.dart';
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
  String? _erro;

  /// O toque foi aceito e o perfil ainda está chegando: o botão gira e não aceita outro.
  bool _preparando = false;

  @override
  void initState() {
    super.initState();
    unawaited(_carregarOferta());
    unawaited(_carregarPerfilSeFaltar());
    // A casca já liga o vigia; aqui é só a garantia de que ele ouve antes da folha abrir.
    unawaited(ref.read(vigiaDeComprasProvider).iniciar());
  }

  /// O perfil que a casca não conseguiu ler na abertura. Sem ele, a compra não abre (ela leva a
  /// conta, RN-140) e quem já é Pro via o convite de assinar — e nada em `2a` o buscava.
  Future<void> _carregarPerfilSeFaltar() async {
    if (ref.read(perfilProvider) != null) return;
    try {
      final perfil = await chamarApi(ref, () => ref.read(contaApiProvider).lerConfiguracoes());
      if (mounted) ref.read(perfilProvider.notifier).state = perfil;
    } catch (_) {
      // Continua sem perfil: "Assinar" diz que não carregou, e tocar de novo tenta outra vez.
    }
  }

  Future<void> _carregarOferta() async {
    final oferta = await ref.read(lojaProvider).oferta();
    if (mounted) setState(() => _oferta = oferta);
  }

  /// RN-140 — abre a folha do Play. Quem valida no servidor e confirma ao Play é o vigia.
  Future<void> _assinar() async {
    final oferta = _oferta;
    if (oferta == null) {
      setState(() => _erro = 'A loja do Google Play não está disponível neste aparelho.');
      return;
    }
    // O segundo toque não chega aqui: com `_preparando`, o botão gira e não aceita toque.
    setState(() {
      _erro = null;
      _preparando = true;
    });
    await _carregarPerfilSeFaltar();
    if (!mounted) return;
    setState(() => _preparando = false);
    await ref.read(vigiaDeComprasProvider).assinar(oferta);
  }

  String? _data(DateTime? quando) {
    if (quando == null) return null;
    final local = quando.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(perfilProvider);
    final vigia = ref.watch(vigiaDeComprasProvider);

    if (perfil != null && perfil.pro) {
      return TelaAssinaturaAtiva(
        nome: perfil.nome.trim().split(' ').first,
        // A data vem do servidor (`Assinatura.inicia_em`): calcular "pro_ate menos 30 dias" aqui
        // dava uma data inventada, errada em quem renovou ou trocou de plano.
        assinanteDesde: _data(perfil.assinanteDesde),
        proximaCobranca: _data(perfil.proAte) ?? '—',
        relatoriosNoMes: perfil.relatoriosNoMes,
        preco: _oferta?.preco ?? r'R$ 7,99',
        emCarencia: perfil.emCarencia,
        cancelada: perfil.assinaturaCancelada,
        aoGerenciarNoPlay: () =>
            unawaited(ref.read(saidasProvider).abrirEndereco(Enderecos.assinaturaNoPlay)),
        aoVoltar: () => Navigator.of(context).maybePop(),
      );
    }

    return TelaPlanoPro(
      preco: _oferta?.preco ?? r'R$ 7,99',
      mesGratis: _oferta?.mesGratis ?? true,
      comprando:
          _preparando ||
          vigia.etapa == EtapaDaCompra.naLoja ||
          vigia.etapa == EtapaDaCompra.validando,
      pendente: vigia.etapa == EtapaDaCompra.pendente,
      erro: _erro ?? vigia.erro,
      aoAssinar: () => unawaited(_assinar()),
      aoVoltar: () => Navigator.of(context).maybePop(),
    );
  }
}
