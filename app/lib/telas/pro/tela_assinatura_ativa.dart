import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/formulario.dart';
import '../../design/componentes/pro.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `12b` — assinatura ativa. Substitui o convite de `2a` em quem já é Pro (RN-141).
///
/// Cancelar e pausar acontecem no Play, não aqui (RN-142): o app só leva a pessoa até lá.
class TelaAssinaturaAtiva extends StatelessWidget {
  const TelaAssinaturaAtiva({
    required this.nome,
    required this.assinanteDesde,
    required this.proximaCobranca,
    required this.aoGerenciarNoPlay,
    required this.aoVoltar,
    this.preco = r'R$ 7,99',
    this.emCarencia = false,
    super.key,
  });

  final String nome;

  /// Já formatadas como no desenho: `27/08`, `27/09`.
  final String assinanteDesde;
  final String proximaCobranca;

  final VoidCallback aoGerenciarNoPlay;
  final VoidCallback aoVoltar;
  final String preco;

  /// RN-143 — a cobrança falhou: benefícios seguem por até 7 dias, com a faixa âmbar.
  final bool emCarencia;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cores.fundo,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CabecalhoDeTela(titulo: 'Me Deve Pro', aoVoltar: aoVoltar, circuloBranco: true),
              const SizedBox(height: Medidas.espaco12),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    if (emCarencia) ...[
                      FaixaDeCarencia(aoAtualizarPagamento: aoGerenciarNoPlay),
                      const SizedBox(height: Medidas.espaco12),
                    ],
                    _cartaoDaAssinatura(context),
                    const SizedBox(height: Medidas.espaco12),
                    _beneficios(context),
                  ],
                ),
              ),
              const SizedBox(height: Medidas.espaco12),
              BotaoMeDeve.contornado(
                rotulo: 'Gerenciar no Google Play',
                // `12b` desenha este em 16; o "Cancelar" de `9b` é 17.
                rotuloMenor: true,
                aoTocar: aoGerenciarNoPlay,
              ),
              const SizedBox(height: Medidas.espaco12),
              Text(
                'Pausar ou cancelar acontece no Play. Cancelou? '
                'O Pro segue até o fim do período já pago.',
                style: Tipos.minimo.copyWith(height: 1.5),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cartaoDaAssinatura(BuildContext context) {
    final linha = emCarencia
        ? 'Assinante desde $assinanteDesde · tentaremos cobrar de novo · $preco'
        : 'Assinante desde $assinanteDesde · próxima cobrança $proximaCobranca · $preco';

    return Semantics(
      container: true,
      label:
          'Assinatura ${emCarencia ? "em carência" : "ativa"}. '
          'Você é Pro, $nome. $linha',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: context.cores.containerVerde,
          borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // O selo continua "ATIVA" na carência: os benefícios seguem valendo por até 7
            // dias (RN-143), e quem avisa da cobrança é a faixa âmbar acima do card.
            SeloDoPro(rotulo: 'ATIVA', fundo: context.cores.acao, cor: context.cores.branco),
            const SizedBox(height: Medidas.espaco8),
            Text('Você é Pro, $nome', style: Tipos.tituloDaAssinatura),
            const SizedBox(height: Medidas.espaco8),
            Text(linha, style: Tipos.detalheDaAssinatura),
          ],
        ),
      ),
    );
  }

  Widget _beneficios(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
      ),
      child: const Column(
        children: [
          LinhaDeBeneficioAtivo(rotulo: 'Téo, o assistente de voz'),
          LinhaDeBeneficioAtivo(rotulo: 'Zero anúncios'),
          LinhaDeBeneficioAtivo(rotulo: 'CSV e PDF ilimitados', ultima: true),
        ],
      ),
    );
  }
}
