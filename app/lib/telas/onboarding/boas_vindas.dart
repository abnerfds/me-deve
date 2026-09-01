import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/onboarding.dart';
import '../../design/componentes/rolagem.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../../design/icones.dart';

/// `1b` — Onboarding 1: o que o app faz.
///
/// Única tela do onboarding sem campo: a ilustração e o texto ocupam o meio, e o indicador de
/// passo fica centralizado logo acima do botão.
class TelaBoasVindas extends StatelessWidget {
  const TelaBoasVindas({required this.aoContinuar, super.key});

  final VoidCallback aoContinuar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cores.superficie,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: MioloQueRola(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _Ilustracao(),
                      const SizedBox(height: Medidas.espaco24),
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
              ),
              const PassosDoOnboarding(passo: 1, centralizado: true),
              const SizedBox(height: Medidas.espaco16),
              BotaoMeDeve.primario(rotulo: 'Continuar', aoTocar: aoContinuar),
            ],
          ),
        ),
      ),
    );
  }
}

/// Faixa listada de 220dp com raio 20 — o lugar da ilustração "amigos + dinheiro".
class _Ilustracao extends StatelessWidget {
  const _Ilustracao();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Ilustração de amigos e dinheiro',
      image: true,
      child: Container(
        height: 220,
        decoration: BoxDecoration(
          color: context.cores.containerVerde,
          borderRadius: BorderRadius.circular(Medidas.raioCardGrande),
        ),
        alignment: Alignment.center,
        child: Icon(Icones.pessoas.desenho, size: 84, color: context.cores.acaoEscura),
      ),
    );
  }
}
