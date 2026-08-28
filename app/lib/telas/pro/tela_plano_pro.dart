import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/onboarding.dart';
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
      backgroundColor: Cores.superficie,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BotaoVoltar(aoTocar: aoVoltar, circular: true),
              const SizedBox(height: Medidas.espaco4),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    _cabecalho(),
                    const SizedBox(height: 14),
                    _beneficios(),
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
              const SizedBox(height: Medidas.espaco12),
              // Exigência do Play: renovação, cobrança e cancelamento ditos na própria tela.
              Text(
                'Renovação automática mensal, cobrada na sua conta do Google Play. '
                'Cancele a qualquer momento pelo Google Play.',
                style: Tipos.minimo.copyWith(height: 1.5),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cabecalho() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const _MarcaDoTeo(lado: 34, raio: Medidas.raioApoio, fundo: Cores.acao),
            const SizedBox(width: Medidas.espaco8),
            const SeloDoPro(
              rotulo: 'ME DEVE PRO',
              fundo: Cores.containerVerde,
              cor: Cores.acaoEscura,
            ),
          ],
        ),
        const SizedBox(height: Medidas.espaco8),
        Text(
          'Sem anúncios, sem limites e com um assistente que ouve você',
          style: Tipos.manchete,
        ),
      ],
    );
  }

  Widget _beneficios() {
    return Column(
      children: [
        const CardDeBeneficio(
          marca: MarcaDeBeneficio(
            fundo: Cores.acao,
            miolo: _MarcaDoTeo(lado: 38, raio: 19, fundo: Cores.acao),
          ),
          titulo: 'Téo, o assistente de voz',
          descricao: '"Téo, anota que o Carlos pagou 100" — fale e o app faz. '
              'Incluso na mensalidade.',
          destaque: true,
        ),
        const SizedBox(height: Medidas.espaco8),
        const CardDeBeneficio(
          marca: MarcaDeBeneficio(
            fundo: Cores.containerVermelho,
            miolo: _Pastilha(cor: Cores.erro, lado: 14),
          ),
          titulo: 'Zero anúncios',
          descricao: 'Banner e intersticial somem na hora',
        ),
        const SizedBox(height: Medidas.espaco8),
        const CardDeBeneficio(
          marca: MarcaDeBeneficio(
            fundo: Cores.containerAviso,
            miolo: _Pastilha(cor: Cores.aviso, lado: 13, girada: true),
          ),
          titulo: 'CSV e PDF ilimitados',
          descricao: 'Exporte e compartilhe relatórios sem limite',
        ),
      ],
    );
  }
}

/// O microfone do Téo desenhado a forma, sem asset: cápsula branca sobre o verde.
class _MarcaDoTeo extends StatelessWidget {
  const _MarcaDoTeo({required this.lado, required this.raio, required this.fundo});

  final double lado;
  final double raio;
  final Color fundo;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: lado,
      height: lado,
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.all(Radius.circular(raio)),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 9,
        height: 14,
        decoration: const BoxDecoration(
          color: Cores.branco,
          borderRadius: BorderRadius.all(Radius.circular(5)),
        ),
      ),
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
