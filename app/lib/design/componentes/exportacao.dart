import 'package:flutter/material.dart';

import 'botoes.dart';
import '../cores.dart';
import '../icones.dart';
import '../medidas.dart';
import '../tipografia.dart';

/// `25b` — um dos dois cartões de formato: CSV ou PDF.
///
/// Escolhido, ganha a borda de 2 e o fundo verde do container, com a marca à direita; solto,
/// fica na borda de 1,5 do repouso. A borda muda de espessura, e não de existência: sem os 1,5
/// no repouso o cartão pulava meio ponto ao ser escolhido.
class CartaoDeFormato extends StatelessWidget {
  const CartaoDeFormato({
    required this.formato,
    required this.descricao,
    required this.escolhido,
    required this.aoTocar,
    super.key,
  });

  /// "CSV" ou "PDF".
  final String formato;

  /// "Abre no Excel e no Google Planilhas".
  final String descricao;

  final bool escolhido;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: escolhido,
      label: '$formato. $descricao',
      onTap: aoTocar,
      excludeSemantics: true,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco16,
        child: Material(
          color: escolhido ? context.cores.containerVerde : Colors.transparent,
          borderRadius: const BorderRadius.all(Radius.circular(Medidas.espaco16)),
          child: InkWell(
            onTap: aoTocar,
            excludeFromSemantics: true,
            borderRadius: const BorderRadius.all(Radius.circular(Medidas.espaco16)),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(Radius.circular(Medidas.espaco16)),
                border: Border.all(
                  color: escolhido ? context.cores.acao : context.cores.borda,
                  width: escolhido ? 2 : Medidas.bordaCampoRepouso,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          formato,
                          style: Tipos.nomeDoFormato.copyWith(
                            color: escolhido ? context.cores.acaoEscura : context.cores.texto,
                          ),
                        ),
                      ),
                      // O ✓ vem do set de ícones: a Figtree não desenha U+2713, e escrevê-lo
                      // daria um quadrado vazio no aparelho.
                      if (escolhido)
                        Icon(Icones.confirmado.desenho, size: 18, color: context.cores.acao),
                    ],
                  ),
                  const SizedBox(height: Medidas.espaco4),
                  Text(
                    descricao,
                    style: Tipos.descricaoDoFormato.copyWith(
                      color: escolhido ? context.cores.acaoEscura : context.cores.textoSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `25b` — o chip de período e de "quem": chapado quando escolhido, contornado quando não.
///
/// É o chip de `2a`, e não o de `1u`: aqui a escolha é única dentro do grupo, e o verde cheio
/// diz qual é a que vale sem precisar de marca nenhuma.
class ChipDeRecorte extends StatelessWidget {
  const ChipDeRecorte({
    required this.rotulo,
    required this.escolhido,
    required this.aoTocar,
    super.key,
  });

  final String rotulo;
  final bool escolhido;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: escolhido,
      label: rotulo,
      onTap: aoTocar,
      excludeSemantics: true,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioPill,
        child: Material(
          color: escolhido ? context.cores.acao : Colors.transparent,
          borderRadius: Medidas.raioPillBorda,
          child: InkWell(
            onTap: aoTocar,
            excludeFromSemantics: true,
            borderRadius: Medidas.raioPillBorda,
            child: ConstrainedBox(
              // Os 48 do Material com a pílula de 40 do desenho dentro: a folga é o que sobra, e
              // se refaz sozinha quando a fonte do sistema cresce ou encolhe.
              constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
              child: Center(
                widthFactor: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16, vertical: 10),
                  decoration: BoxDecoration(
                    borderRadius: Medidas.raioPillBorda,
                    border: escolhido
                        ? null
                        : Border.all(color: context.cores.borda, width: Medidas.bordaCampoRepouso),
                  ),
                  child: Text(
                    rotulo,
                    style: Tipos.chipDoRecorte.copyWith(
                      color: escolhido ? context.cores.sobreAcao : context.cores.texto,
                      fontWeight: escolhido ? FontWeight.w700 : FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `25b` — a frase acima do botão, que traduz o recorte em português antes de gerar.
///
/// Quem é leigo não sabe o que é CSV, mas sabe o que é "uma planilha com 38 dívidas". O miolo
/// vai em negrito e na cor do texto principal, porque é ele que a pessoa lê.
class FraseDoRecorte extends StatelessWidget {
  const FraseDoRecorte({required this.comeco, required this.miolo, required this.fim, super.key});

  final String comeco;
  final String miolo;
  final String fim;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16, vertical: 14),
      decoration: BoxDecoration(
        color: context.cores.fundo,
        borderRadius: const BorderRadius.all(Radius.circular(Medidas.espaco16)),
      ),
      child: Text.rich(
        TextSpan(
          style: Tipos.fraseDoRecorte.copyWith(color: context.cores.textoSecundario),
          children: [
            TextSpan(text: comeco),
            TextSpan(
              text: miolo,
              style: Tipos.fraseDoRecorte.copyWith(
                color: context.cores.texto,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextSpan(text: fim),
          ],
        ),
      ),
    );
  }
}

/// `25a` — o rótulo de um grupo de Ajustes: "SEUS DADOS", em caixa alta.
///
/// Ele separa "o que o app faz" de "o que é meu" — sem essa linha, exportar virava mais um
/// interruptor no meio dos lembretes.
class RotuloDoGrupo extends StatelessWidget {
  const RotuloDoGrupo({required this.texto, super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 2),
      child: Text(texto, style: Tipos.rotuloDoGrupo.copyWith(color: context.cores.textoSecundario)),
    );
  }
}

/// `25a` — a linha "Exportar dados", com o quadrado do ícone e o selo do Pro.
///
/// O selo aparece só para quem não assina: para o assinante, a linha já é dele e o selo seria
/// ruído (RN-145).
class LinhaDeExportar extends StatelessWidget {
  const LinhaDeExportar({required this.aoTocar, required this.pro, super.key});

  final VoidCallback aoTocar;
  final bool pro;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: pro
          ? 'Exportar dados. Planilha CSV ou relatório PDF'
          : 'Exportar dados. Planilha CSV ou relatório PDF. Recurso do Pro',
      onTap: aoTocar,
      excludeSemantics: true,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco8,
        child: InkWell(
          onTap: aoTocar,
          excludeFromSemantics: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Medidas.alturaLinhaDeAjuste),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: context.cores.containerVerde,
                      borderRadius: BorderRadius.circular(Medidas.raioApoio),
                    ),
                    alignment: Alignment.center,
                    child: Icon(Icones.exportarDados.desenho, size: 20, color: context.cores.acao),
                  ),
                  const SizedBox(width: Medidas.espaco12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Exportar dados', style: Tipos.linhaDeAjuste),
                        Text(
                          'Planilha CSV ou relatório PDF',
                          style: Tipos.status.copyWith(color: context.cores.textoSecundario),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (!pro) ...[
                    const SizedBox(width: Medidas.espaco8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco8, vertical: 4),
                      decoration: BoxDecoration(
                        color: context.cores.containerVerde,
                        borderRadius: Medidas.raioPillBorda,
                      ),
                      child: Text(
                        'PRO',
                        style: Tipos.minimoForte.copyWith(color: context.cores.acaoEscura),
                      ),
                    ),
                  ],
                  const SizedBox(width: Medidas.espaco8),
                  Icon(Icones.abrir.desenho, size: 18, color: context.cores.dica),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
