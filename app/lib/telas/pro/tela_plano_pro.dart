import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/onboarding.dart';
import '../../design/componentes/orbe_do_teo.dart';
import '../../design/componentes/pro.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `2a` — a tela do plano Me Deve Pro.
///
/// A oferta é uma só: 1º mês grátis, depois R$ 7,99/mês. Quem decide se a pessoa é Pro é o
/// servidor (RN-140) — aqui só se abre a compra do Play.
class TelaPlanoPro extends StatelessWidget {
  const TelaPlanoPro({
    required this.aoAssinar,
    required this.aoVoltar,
    this.preco = r'R$ 7,99',
    this.comprando = false,
    this.erro,
    super.key,
  });

  final VoidCallback aoAssinar;
  final VoidCallback aoVoltar;

  /// Vem do Play, não do app: preço e moeda mudam por país.
  final String preco;

  /// A compra está aberta no Play — o botão espera sem travar a tela.
  final bool comprando;

  /// Compra recusada ou Play indisponível. A tela continua inteira: dá para tentar de novo.
  final String? erro;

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
                  // `2a` — 18 entre o título e o primeiro card de benefício (gap 12 do container mais os
                  // 6 do bloco).
                  children: [
                    _cabecalho(context),
                    const SizedBox(height: 18),
                    _beneficios(context),
                    const SizedBox(height: Medidas.espaco12),
                    // Exigência do Play: renovação, cobrança e cancelamento ditos na própria
                    // tela. Fica **dentro** da lista, e não no rodapé fixo: com a fonte grande
                    // do sistema (1,3×) as três linhas empurravam a coluna para fora da tela.
                    // Aqui o texto continua no fim do conteúdo e rola com ele.
                    Text(
                      'Renovação automática mensal, cobrada na sua conta do Google Play. '
                      'Cancele a qualquer momento pelo Google Play.',
                      style: Tipos.minimo.copyWith(height: 1.5),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Medidas.espaco12),
              FaixaDePreco(
                oferta: '1º MÊS GRÁTIS',
                condicao: 'cancele quando quiser',
                valor: preco,
                periodo: '/mês',
              ),
              if (erro != null) ...[
                const SizedBox(height: Medidas.espaco12),
                Text(erro!, style: Tipos.erroDeCampo, textAlign: TextAlign.center),
              ],
              const SizedBox(height: Medidas.espaco12),
              BotaoMeDeve.primario(
                rotulo: 'Experimentar 1 mês grátis',
                carregando: comprando,
                aoTocar: aoAssinar,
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
        Row(
          children: [
            // `2a` — aqui a marca é o selo do produto, não o Téo: quadrado de 34 raio 12 com
            // a cápsula branca. O Téo aparece no card de benefício, logo abaixo.
            const _SeloDoProduto(),
            const SizedBox(width: Medidas.espaco8),
            SeloDoPro(
              rotulo: 'ME DEVE PRO',
              fundo: context.cores.containerVerde,
              cor: context.cores.acaoEscura,
            ),
          ],
        ),
        const SizedBox(height: Medidas.espaco8),
        Text('Sem anúncios, sem limites e com um assistente que ouve você', style: Tipos.manchete),
      ],
    );
  }

  Widget _beneficios(BuildContext context) {
    return Column(
      children: [
        CardDeBeneficio(
          // `2a` — a marca do benefício é o próprio Téo, e não um ícone dentro de um círculo:
          // o orbe já tem o corpo redondo que os outros dois benefícios pedem emprestado.
          marca: const MarcaDeBeneficio(
            fundo: Colors.transparent,
            miolo: OrbeDoTeo(estado: EstadoDoTeo.repouso, lado: 38),
          ),
          titulo: 'Téo, o assistente de voz',
          descricao:
              '"Téo, anota que o Carlos pagou 100" — fale e o app faz. '
              'Incluso na mensalidade.',
          destaque: true,
        ),
        const SizedBox(height: Medidas.espaco8),
        CardDeBeneficio(
          marca: MarcaDeBeneficio(
            fundo: context.cores.containerVermelho,
            miolo: _Pastilha(cor: context.cores.erro, lado: 14),
          ),
          titulo: 'Zero anúncios',
          descricao: 'Banner e intersticial somem na hora',
        ),
        const SizedBox(height: Medidas.espaco8),
        CardDeBeneficio(
          marca: MarcaDeBeneficio(
            fundo: context.cores.containerAviso,
            miolo: _Pastilha(cor: context.cores.aviso, lado: 13, girada: true),
          ),
          titulo: 'CSV e PDF ilimitados',
          descricao: 'Exporte e compartilhe relatórios sem limite',
        ),
      ],
    );
  }
}

/// A pastilha colorida dos outros dois benefícios — losango quando girada (`2a`).
class _Pastilha extends StatelessWidget {
  const _Pastilha({required this.cor, required this.lado, this.girada = false});

  final Color cor;
  final double lado;
  final bool girada;

  @override
  Widget build(BuildContext context) {
    final forma = Container(
      width: lado,
      height: lado,
      decoration: BoxDecoration(
        color: cor,
        borderRadius: BorderRadius.all(Radius.circular(girada ? 4 : 5)),
      ),
    );
    return girada ? Transform.rotate(angle: 0.7853981633974483, child: forma) : forma;
  }
}

/// A marca do topo de `2a`: quadrado verde de 34, raio 12, com a cápsula branca de 9×14.
class _SeloDoProduto extends StatelessWidget {
  const _SeloDoProduto();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: context.cores.acao,
        borderRadius: BorderRadius.circular(Medidas.raioApoio),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 9,
        height: 14,
        decoration: BoxDecoration(
          color: context.cores.sobreAcao,
          borderRadius: const BorderRadius.all(Radius.circular(5)),
        ),
      ),
    );
  }
}
