import 'package:flutter/material.dart';

import '../../dados/dinheiro.dart';
import '../../design/componentes/orbe_do_teo.dart';
import '../../design/componentes/botoes.dart';
import '../../design/componentes/sheet.dart';
import '../../design/cores.dart';
import '../../design/icones.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `3c` — o Téo ouvindo, com a transcrição ao vivo.
///
/// Toque simples abre e toque envia (WCAG 2.5.1): segurar é atalho, nunca obrigação. Tudo na
/// metade de baixo, na zona do polegar.
class SheetDeEscuta extends StatelessWidget {
  const SheetDeEscuta({
    required this.transcricao,
    required this.aoEnviar,
    required this.aoCancelar,
    required this.aoDigitar,
    super.key,
  });

  /// O que o reconhecimento entendeu até agora. Vazio no primeiro instante.
  final String transcricao;

  final VoidCallback aoEnviar;
  final VoidCallback aoCancelar;

  /// O "Aa" troca para o teclado sem perder o que já foi dito.
  final VoidCallback aoDigitar;

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      // `3c` fecha com 24, não com os 28 do padrão: a fileira de botões já dá o respiro.
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
      children: [
        Center(child: Text('TÉO ESTÁ OUVINDO…', style: Tipos.estadoDeEscuta)),
        const SizedBox(height: Medidas.espaco16),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Semantics(
            liveRegion: true,
            label: transcricao.isEmpty ? 'Ouvindo' : transcricao,
            excludeSemantics: true,
            child: transcricao.isEmpty
                ? Text(
                    'Pode falar…',
                    style: Tipos.transcricao.copyWith(color: context.cores.dica),
                    textAlign: TextAlign.center,
                  )
                : Text.rich(
                    // `3c` — o valor falado sai em verde no meio da frase.
                    TextSpan(
                      style: Tipos.transcricao,
                      children: [
                        const TextSpan(text: '"'),
                        for (final pedaco in pedacosDeDinheiro(transcricao))
                          TextSpan(
                            text: pedaco.texto,
                            style: pedaco.valor ? TextStyle(color: context.cores.acao) : null,
                          ),
                        const TextSpan(text: '"'),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
          ),
        ),
        const SizedBox(height: Medidas.espaco16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _BotaoRedondo(
              rotulo: 'Cancelar',
              aoTocar: aoCancelar,
              child: Icon(Icones.fechar.desenho, size: 20, color: context.cores.textoSecundario),
            ),
            const SizedBox(width: Medidas.espaco24),
            _BotaoDeEnviarPorVoz(aoTocar: aoEnviar),
            const SizedBox(width: Medidas.espaco24),
            _BotaoRedondo(
              rotulo: Icones.teclado.nome,
              aoTocar: aoDigitar,
              // `3c` — o "Aa" é 15/800.
              child: Text(
                'Aa',
                style: Tipos.rotuloDoAa.copyWith(color: context.cores.textoSecundario),
              ),
            ),
          ],
        ),
        const SizedBox(height: Medidas.espaco16),
        Center(
          // O `✕` é ícone, não texto: a Figtree não tem o glifo e ele sairia como caixa vazia.
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Toque no verde pra enviar · '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  // O ✕ herda a cor da linha: ele é parte da frase, não um ícone à parte.
                  child: Icon(Icones.fechar.desenho, size: 13, color: context.cores.dica),
                ),
                const TextSpan(text: ' cancela · "Aa" muda pra teclado'),
              ],
            ),
            style: Tipos.status.copyWith(color: context.cores.dica),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

/// Os dois botões de 52dp das pontas (`3c`).
class _BotaoRedondo extends StatelessWidget {
  const _BotaoRedondo({required this.rotulo, required this.aoTocar, required this.child});

  final String rotulo;
  final VoidCallback aoTocar;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: rotulo,
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: 26,
        child: InkResponse(
          onTap: aoTocar,
          radius: 26,
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(color: context.cores.superficieApoio, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// O botão verde grande do meio: 88dp com o anel de 12dp do desenho.
class _BotaoDeEnviarPorVoz extends StatelessWidget {
  const _BotaoDeEnviarPorVoz({required this.aoTocar});

  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Enviar o que eu falei',
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      child: Container(
        // O anel de 12 é sombra, não padding: no desenho ele fica **fora** do layout, e a
        // fileira de botões mede 240. Como container, empurrava tudo para 264.
        decoration: BoxDecoration(
          color: context.cores.acao,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: context.cores.containerVerde, spreadRadius: 12)],
        ),
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: 44,
          child: InkResponse(
            onTap: aoTocar,
            radius: 44,
            child: Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(color: context.cores.acao, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Icon(Icones.microfone.desenho, size: 40, color: context.cores.sobreAcao),
            ),
          ),
        ),
      ),
    );
  }
}

/// `12c` — o pedido de permissão do microfone, quando a pessoa toca no mic sem ter concedido.
///
/// Sem permissão o Téo continua inteiro por texto: isto é um convite, não um bloqueio.
class SheetDePermissaoDeMicrofone extends StatelessWidget {
  const SheetDePermissaoDeMicrofone({
    required this.aoPermitir,
    required this.aoDigitar,
    this.negadaDeVez = false,
    super.key,
  });

  final VoidCallback aoPermitir;
  final VoidCallback aoDigitar;

  /// "Não perguntar de novo": o sistema não mostra mais o pedido; o caminho é os Ajustes.
  final bool negadaDeVez;

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      children: [
        const Center(child: OrbeDoTeo(estado: EstadoDoTeo.repouso, lado: 72)),
        const SizedBox(height: Medidas.espaco16),
        Text(
          negadaDeVez ? 'Ative o microfone nos Ajustes do Android' : 'Deixa o Téo ouvir você?',
          style: Tipos.tituloDoSheet,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: Medidas.espaco8),
        Text(
          'Sem microfone, o Téo continua inteiro por texto — é só digitar.',
          style: Tipos.corpoLongo,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: Medidas.espaco24),
        _AcaoDaPermissao(rotulo: negadaDeVez ? 'Abrir ajustes' : 'Permitir', aoTocar: aoPermitir),
        const SizedBox(height: Medidas.espaco8),
        Center(
          // `12d` — o anel de foco vale para todo componente que recebe foco.
          child: AnelDeFoco.aoRedorDe(
            raio: Medidas.espaco8,
            child: InkWell(
              onTap: aoDigitar,
              // `1u` — 48 de alvo; o texto continua do mesmo tamanho.
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14, horizontal: Medidas.espaco8),
                  child: Center(
                    widthFactor: 1,
                    child: Text('Prefiro digitar', style: Tipos.acaoTexto),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AcaoDaPermissao extends StatelessWidget {
  const _AcaoDaPermissao({required this.rotulo, required this.aoTocar});

  final String rotulo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: rotulo,
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      child: Material(
        color: context.cores.acao,
        borderRadius: Medidas.raioPillBorda,
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.raioPill,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioPillBorda,
            child: Container(
              height: Medidas.alturaBotaoPrimario,
              width: double.infinity,
              alignment: Alignment.center,
              child: Text(rotulo, style: Tipos.botao.copyWith(color: context.cores.sobreAcao)),
            ),
          ),
        ),
      ),
    );
  }
}
