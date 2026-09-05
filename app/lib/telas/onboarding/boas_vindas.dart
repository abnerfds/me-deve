import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/onboarding.dart';
import '../../design/componentes/rolagem.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `1b` — Onboarding 1: o que o app faz.
///
/// Única tela do onboarding sem campo. A ilustração é **capa sangrada**: largura toda, 404dp,
/// cantos de baixo em 28, e um degradê branco na base para o título nascer da imagem em vez de
/// disputar com ela.
class TelaBoasVindas extends StatelessWidget {
  const TelaBoasVindas({required this.aoContinuar, super.key});

  final VoidCallback aoContinuar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cores.superficie,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // A capa e o texto rolam juntos; os passos e o botão ficam onde estão. Num aparelho
          // curto com a fonte grande, a capa rígida e o texto empurravam o botão para fora da
          // tela — e o botão é a única saída desta tela.
          Expanded(
            child: MioloQueRola(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Capa(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Lembre quem te deve, sem constrangimento',
                          style: Tipos.tituloBoasVindas,
                        ),
                        const SizedBox(height: Medidas.espaco12),
                        Text(
                          'Anote empréstimos para amigos e família, acompanhe os pagamentos '
                          'e cobre pelo WhatsApp com uma mensagem pronta.',
                          style: Tipos.corpoOnboarding,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, Medidas.espaco16, 24, 24),
              child: Column(
                children: [
                  const PassosDoOnboarding(passo: 1, centralizado: true),
                  const SizedBox(height: Medidas.espaco16),
                  BotaoMeDeve.primario(rotulo: 'Continuar', aoTocar: aoContinuar),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A capa de `1b`: 404dp de altura, cantos de baixo em 28, recorte em 46%.
class _Capa extends StatelessWidget {
  const _Capa();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label:
          'Duas pessoas numa mesa de praça, cada uma com o app na mão confirmando '
          'um pagamento de R\$ 35,00',
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        child: Container(
          // 404 no frame do desenho, e nunca mais que 46% da tela: num aparelho curto a capa
          // rígida empurrava o botão para fora.
          height: math.min(404, MediaQuery.sizeOf(context).height * 0.46),
          width: double.infinity,
          // O laranja do céu da ilustração, enquanto ela carrega: o branco por baixo dava um
          // flash claro no primeiro quadro do app.
          color: const Color(0xFFF5C572),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/onboarding-amigos.png',
                fit: BoxFit.cover,
                // 46% da altura: é o recorte que mantém os dois rostos e as duas telas de
                // "R$ 35,00" dentro do enquadramento, que é o que a tela promete.
                alignment: const Alignment(0, -0.08),
              ),
              // O degradê de 120dp faz o título nascer da imagem.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 120,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        context.cores.superficie.withValues(alpha: 0),
                        context.cores.superficie.withValues(alpha: 0.82),
                        context.cores.superficie,
                      ],
                      stops: const [0, 0.62, 1],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
