import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/onboarding.dart';
import '../../design/componentes/orbe_do_teo.dart';
import '../../design/componentes/pro.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `12b` — assinatura ativa. Substitui o convite de `2a` em quem já é Pro (RN-141).
///
/// É a **mesma estrutura de `2a`** — selo e chip, manchete, três cards de benefício e a faixa de
/// preço —, com o conteúdo trocado de oferta para confirmação: cada card ganha um dado real da
/// conta, e os dois que não são o Téo ganham o ✓.
///
/// Cancelar e pausar acontecem no Play, não aqui (RN-142): o app só leva a pessoa até lá.
class TelaAssinaturaAtiva extends StatelessWidget {
  const TelaAssinaturaAtiva({
    required this.nome,
    required this.assinanteDesde,
    required this.proximaCobranca,
    required this.relatoriosNoMes,
    required this.aoGerenciarNoPlay,
    required this.aoVoltar,
    this.preco = r'R$ 7,99',
    this.emCarencia = false,
    this.cancelada = false,
    super.key,
  });

  final String nome;

  /// Já formatadas como no desenho: `27/08`, `27/09`.
  ///
  /// `assinanteDesde` é nulo em assinatura antiga, de antes de o servidor guardar a data. Aí a
  /// manchete perde o rabo em vez de dizer "tudo liberado desde —", que não é frase.
  final String? assinanteDesde;
  final String proximaCobranca;

  /// RN-145 — quantos relatórios saíram no mês. O desenho pede um dado real da conta aqui.
  final int relatoriosNoMes;

  final VoidCallback aoGerenciarNoPlay;
  final VoidCallback aoVoltar;
  final String preco;

  /// RN-143 — a cobrança falhou: benefícios seguem por até 7 dias, com a faixa âmbar.
  final bool emCarencia;

  /// RN-142 — cancelada no Play: vale até `proximaCobranca` e não renova.
  final bool cancelada;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cores.superficie,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BotaoVoltar(aoTocar: aoVoltar, circular: true),
              const SizedBox(height: Medidas.espaco16),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    if (emCarencia) ...[
                      FaixaDeCarencia(aoAtualizarPagamento: aoGerenciarNoPlay),
                      const SizedBox(height: Medidas.espaco12),
                    ],
                    _cabecalho(context),
                    // O mesmo 18 de `2a`: 12 do bloco mais os 6 que o desenho abre antes do
                    // primeiro card.
                    const SizedBox(height: 18),
                    _beneficios(context),
                  ],
                ),
              ),
              const SizedBox(height: Medidas.espaco12),
              FaixaDePreco(
                // Na carência não há "próxima cobrança" a prometer: a que havia falhou, e quem
                // explica isso é a faixa âmbar lá em cima. Cancelada, também não: a data é o
                // fim do Pro.
                oferta: emCarencia
                    ? 'TENTAREMOS COBRAR DE NOVO'
                    : cancelada
                    ? 'PRO ATÉ $proximaCobranca'
                    : 'PRÓXIMA COBRANÇA $proximaCobranca',
                condicao: cancelada ? 'não renova' : 'cancele quando quiser',
                valor: preco,
                periodo: '/mês',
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
                style: Tipos.minimo.copyWith(height: 1.5, color: context.cores.dica),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cabecalho(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // `Wrap`, e não `Row` como em `2a`: o chip daqui é mais longo — "ME DEVE PRO · ATIVA"
        // contra "ME DEVE PRO" — e com a fonte do sistema em 1,3× ele estourava 15dp num A25.
        // Encolher o texto cortaria a palavra que diz que a assinatura está viva; descer o chip
        // para a linha de baixo não custa nada.
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Medidas.espaco8,
          runSpacing: Medidas.espaco8,
          children: [
            const SeloDoProduto(),
            // O selo continua "ATIVA" na carência: os benefícios seguem valendo por até 7 dias
            // (RN-143), e quem avisa da cobrança é a faixa âmbar.
            SeloDoPro(
              rotulo: 'ME DEVE PRO · ATIVA',
              fundo: context.cores.containerVerde,
              cor: context.cores.acaoEscura,
            ),
          ],
        ),
        const SizedBox(height: Medidas.espaco8),
        Text(
          assinanteDesde == null
              ? 'Você é Pro, $nome'
              : 'Você é Pro, $nome — tudo liberado desde $assinanteDesde',
          style: Tipos.manchete,
        ),
      ],
    );
  }

  Widget _beneficios(BuildContext context) {
    return Column(
      children: [
        CardDeBeneficio(
          // Como em `2a`, a marca deste benefício é o próprio Téo: o orbe já tem o corpo
          // redondo que os outros dois pedem emprestado.
          marca: const MarcaDeBeneficio(
            fundo: Colors.transparent,
            miolo: OrbeDoTeo(estado: EstadoDoTeo.repouso, lado: 38),
          ),
          titulo: 'Téo, o assistente de voz',
          descricao:
              'Ativo na barra do Início. "Téo, anota que o Carlos pagou 100" — '
              'fale e o app faz.',
          destaque: true,
        ),
        const SizedBox(height: Medidas.espaco8),
        CardDeBeneficio(
          marca: MarcaDeBeneficio(
            fundo: context.cores.containerVermelho,
            miolo: PastilhaDeBeneficio(cor: context.cores.erro, lado: 14),
          ),
          titulo: 'Zero anúncios',
          descricao: 'Banner e intersticial desligados nesta conta',
          confirmado: true,
        ),
        const SizedBox(height: Medidas.espaco8),
        CardDeBeneficio(
          marca: MarcaDeBeneficio(
            fundo: context.cores.containerAviso,
            miolo: PastilhaDeBeneficio(cor: context.cores.aviso, lado: 13, girada: true),
          ),
          titulo: 'CSV e PDF ilimitados',
          descricao: relatoriosNoMes == 1
              ? '1 relatório gerado este mês'
              : '$relatoriosNoMes relatórios gerados este mês',
          confirmado: true,
        ),
      ],
    );
  }
}
