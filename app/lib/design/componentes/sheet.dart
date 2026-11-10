import 'package:flutter/material.dart';

import '../../estado/avisos.dart';
import 'package:flutter/services.dart';

import 'botoes.dart';
import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';

/// Bottom sheet da régua de `1u`: raio 28 no topo, alça de 40×4, ações na base.
///
/// Tudo ao alcance do polegar — é o motivo de o app usar sheet em vez de diálogo centralizado.
class SheetMeDeve extends StatelessWidget {
  const SheetMeDeve({
    required this.children,
    this.padding,
    this.alinhamento = CrossAxisAlignment.start,
    this.respiroDaAlca = Medidas.espaco16,
    this.cabecalho,
    super.key,
  });

  /// `47k` — o título que fica parado enquanto o resto da folha rola. Sem ele, a alça e tudo o
  /// mais rolam juntos, como em todo sheet do app.
  final Widget? cabecalho;

  /// O espaço entre a alça e o primeiro filho. 16 em quase todo sheet; `25b` respira 18 entre
  /// todos os blocos, inclusive este.
  final double respiroDaAlca;

  final List<Widget> children;
  final EdgeInsets? padding;

  /// `1t` quitado é o único centralizado inteiro.
  final CrossAxisAlignment alinhamento;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.fromLTRB(24, 14, 24, 28),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: Medidas.raioSheetBorda,
      ),
      // O teclado empurra o sheet para cima em vez de cobri-lo. Sem isto, o campo de `1i` e os
      // botões de confirmação ficam embaixo do teclado.
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          // E rola quando o que sobra da tela não dá para o conteúdo. O campo de valor abre com
          // `autofocus`, então o teclado sobe sempre; com duas dívidas ou mais, `7c` mede 616dp
          // e um teclado de 320 — a altura comum num aparelho de 412 — deixava metade do
          // "Confirmar pagamento" atrás dele, sem como alcançá-lo. O `SingleChildScrollView`
          // mantém a altura do conteúdo enquanto ele couber, que é o desenho de `1i` e `11f`.
          child: switch (cabecalho) {
            null => SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: alinhamento,
                children: [
                  const AlcaDoSheet(),
                  SizedBox(height: respiroDaAlca),
                  ...children,
                ],
              ),
            ),
            final fixo => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: alinhamento,
              children: [
                const AlcaDoSheet(),
                SizedBox(height: respiroDaAlca),
                fixo,
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: alinhamento,
                      children: children,
                    ),
                  ),
                ),
              ],
            ),
          },
        ),
      ),
    );
  }
}

/// A alça de 40×4 no topo do sheet (`1u`, `11f`).
class AlcaDoSheet extends StatelessWidget {
  const AlcaDoSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Center(
        child: Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: context.cores.pontoInativo,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

/// Abre o sheet do jeito de `12f`: véu `#202124` a 55%, subida de 240ms em decelerate.
///
/// **Toda** abertura de sheet do app passa por aqui. Chamar `showModalBottomSheet` direto dá o
/// véu preto padrão do Material e 250ms — parecido o bastante para ninguém notar num print, e
/// diferente o bastante para o app não ser o desenho.
///
/// A curva não precisa ser dita: a do modal já é `Easing.legacyDecelerate`, que é a decelerate
/// que o desenho pede. O que muda é a duração e a cor do véu.
Future<T?> abrirSheet<T>(BuildContext context, WidgetBuilder construtor) {
  // O aviso que estava na tela sai antes: ele vive no `Overlay` da raiz, acima de tudo, e
  // pairar sobre um sheet cobriria justamente a faixa dos botões dele.
  const Avisos().esconder();
  return showModalBottomSheet<T>(
    context: context,
    // Sempre rolável: é o que deixa o sheet passar de 9/16 da tela quando o teclado sobe.
    isScrollControlled: true,
    // E nunca encosta no topo: com o campo de valor em `autofocus`, o teclado sobe sempre, e
    // `7c` com duas dívidas mede mais que a tela — o sheet era clampado à altura cheia e a alça
    // de 40×4 ia parar debaixo da barra de status, junto com os cantos arredondados de raio 28
    // que o desenho mostra.
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: context.cores.veuDoSheet,
    sheetAnimationStyle: const AnimationStyle(
      duration: Tempos.sheet,
      reverseDuration: Tempos.sheet,
    ),
    builder: construtor,
  );
}

/// Campo grande e centralizado do sheet de pagamento (`1i`): 30/800, raio 18, borda 2 verde.
class ValorDoSheet extends StatelessWidget {
  const ValorDoSheet({required this.controlador, required this.formatar, this.erro, super.key});

  final TextEditingController controlador;

  /// Monta "R$ 100,00" a partir do que está digitado. É função, e não texto pronto, para o
  /// valor pintado acompanhar cada tecla — o `TextField` se redesenha sozinho e congelaria.
  final String Function() formatar;

  /// `12d` — "Maior que os R$ 450 em aberto — confere o valor?".
  final String? erro;

  @override
  Widget build(BuildContext context) {
    final temErro = erro != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          // 16 é o que a régua de `1t` e o `7c` mostram; só o retrato de `1i` desenha 18.
          padding: const EdgeInsets.all(Medidas.espaco16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Medidas.raioCard),
            border: Border.all(
              color: temErro ? context.cores.erro : context.cores.acao,
              width: Medidas.bordaCampoFoco,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            // O campo transparente responde por 48dp de altura sem empurrar o layout: a área
            // que sobra cai sobre o padding do próprio container, como a auditoria de toque
            // pede ("o que é menor visualmente ganha hit area de 48dp na implementação").
            clipBehavior: Clip.none,
            children: [
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: controlador,
                builder: (context, _, __) {
                  final texto = formatar();
                  final virgula = texto.lastIndexOf(',');
                  return Text.rich(
                    textAlign: TextAlign.center,
                    TextSpan(
                      children: [
                        TextSpan(text: texto.substring(0, virgula), style: Tipos.valorDoSheet),
                        TextSpan(
                          text: texto.substring(virgula),
                          style: Tipos.valorDoSheet.copyWith(
                            color: context.cores.dica,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              Positioned.fill(
                child: OverflowBox(
                  minHeight: Medidas.alvoMinimo,
                  maxHeight: Medidas.alvoMinimo,
                  child: TextField(
                    controller: controlador,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.center,
                    style: Tipos.valorDoSheet.copyWith(color: Colors.transparent),
                    // Sem cursor: o campo guarda os dígitos crus (`50000`) e quem aparece é o
                    // `Text.rich` formatado (`R$ 500,00`), de largura diferente. Os dois são
                    // centrados, então o caret parava **dentro** do número — riscando o glifo.
                    // O valor pintado é a interface; o campo aqui só captura as teclas.
                    showCursor: false,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (temErro) ...[
          const SizedBox(height: Medidas.espaco8),
          // `11b` — a mensagem alinha com o texto de dentro do campo, não com a borda dele.
          Padding(
            padding: const EdgeInsets.only(left: Medidas.espaco4),
            child: Text(erro!, style: Tipos.erroDeCampo.copyWith(color: context.cores.erro)),
          ),
        ],
      ],
    );
  }
}

/// A linha "Quando?" do sheet de pagamento (`1i`).
class LinhaDeQuando extends StatelessWidget {
  const LinhaDeQuando({required this.texto, required this.aoTocar, super.key});

  final String texto;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Quando? $texto',
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioCampo,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: Medidas.raioCampoBorda,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: Medidas.raioCampoBorda,
              border: Border.all(color: context.cores.borda, width: Medidas.bordaCampoRepouso),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Quando?', style: Tipos.rotuloDeQuando),
                Flexible(
                  child: Text(
                    texto,
                    style: Tipos.dataDeQuando,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
