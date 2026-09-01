import 'package:flutter/material.dart';

import '../cores.dart';
import 'botoes.dart';
import 'inicio.dart';

/// `1m` — o estado de erro, de tela cheia. Sem abas, sem barra do Téo: não há o que fazer
/// nesta tela além de tentar de novo.
///
/// RN-161: **sem internet é diferente de servidor fora**, e cada um tem seu próprio texto.
class TelaDeErro extends StatelessWidget {
  const TelaDeErro({
    required this.aoTentarDeNovo,
    this.semInternet = false,
    this.falhasSeguidas = 0,
    this.aoFalarComSuporte,
    super.key,
  });

  final VoidCallback aoTentarDeNovo;
  final bool semInternet;

  /// "Falar com o suporte" aparece a partir da 2ª falha seguida — ninguém fica preso no
  /// "Tentar de novo".
  final int falhasSeguidas;

  final VoidCallback? aoFalarComSuporte;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cores.superficie,
      body: SafeArea(
        child: EstadoIlustrado(
          titulo: semInternet ? 'Você está sem internet' : 'Ops, algo deu errado',
          descricao: semInternet
              ? 'Suas anotações continuam salvas — a gente sincroniza quando voltar.'
              : 'Não conseguimos falar com a nuvem agora. Suas anotações estão salvas lá — '
                    'nada se perdeu.',
          corDoCirculo: context.cores.containerVermelho,
          corDaForma: context.cores.erro,
          acoes: [
            // `IntrinsicWidth`, e não `Center(widthFactor: 1)`: o desenho não põe `width:100%`
            // aqui — a pílula abraça o texto com 40 de padding de cada lado, no meio da tela
            // vazia. O `Container` do botão tem `alignment`, e um `Container` alinhado se estica
            // até o **máximo** da restrição; `Center` afrouxa a restrição mas não muda esse
            // máximo, então a correção anterior não moveu um pixel (332dp, medidos, com e sem
            // ela). `IntrinsicWidth` aperta a restrição na largura que o conteúdo pede.
            Center(
              child: IntrinsicWidth(
                child: BotaoMeDeve.primario(
                  rotulo: 'Tentar de novo',
                  rotuloMenor: true,
                  paddingLateral: 40,
                  aoTocar: aoTentarDeNovo,
                ),
              ),
            ),
            if (falhasSeguidas >= 2)
              BotaoDeTexto(
                rotulo: 'Falar com o suporte',
                cor: context.cores.textoSecundario,
                aoTocar: aoFalarComSuporte,
              ),
          ],
        ),
      ),
    );
  }
}
