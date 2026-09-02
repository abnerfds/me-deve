import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/sheet.dart';
import '../../design/cores.dart';
import '../../design/icones.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `11f` — Compartilhar histórico. Item do menu `4e`.
///
/// Exportar é recurso Pro (RN-145); sem assinatura, quem chama abre o convite do plano (`4f`)
/// em vez deste sheet.
class SheetDeCompartilhar extends StatelessWidget {
  const SheetDeCompartilhar({
    required this.nomeDoArquivo,
    required this.resumo,
    required this.aoCompartilhar,
    required this.aoSalvarNoCelular,
    this.aoTrocarFormato,
    this.formato = 'PDF',
    this.gerando = false,
    super.key,
  });

  /// "Carlos-Silva-historico.pdf".
  final String nomeDoArquivo;

  /// "2 dívidas · 3 pagamentos · gerado agora".
  final String resumo;

  final VoidCallback aoCompartilhar;
  final VoidCallback aoSalvarNoCelular;

  /// "PDF" ou "CSV" — os dois formatos que o Pro libera (`2a`).
  final String formato;

  /// Toca no selo do formato para trocar. O desenho mostra o PDF, que é o caso do WhatsApp; o
  /// CSV é a outra metade da promessa do Pro e não teria por onde sair.
  final ValueChanged<String>? aoTrocarFormato;

  final bool gerando;

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Text('Compartilhar histórico', style: Tipos.tituloDoSheet),
        const SizedBox(height: Medidas.espaco16),
        _arquivo(context),
        const SizedBox(height: Medidas.espaco16),
        // `11f` — "Compartilhar", e não mais "Mandar no WhatsApp": a folha do sistema deixa a
        // pessoa escolher para onde vai, e o WhatsApp é só um dos destinos.
        _BotaoDeEnvio(rotulo: 'Compartilhar', carregando: gerando, aoTocar: aoCompartilhar),
        // `11f` — o sheet respira 16 entre todos os blocos, inclusive entre os dois botões.
        const SizedBox(height: Medidas.espaco16),
        BotaoMeDeve.secundario(
          rotulo: 'Salvar no celular',
          aoTocar: gerando ? null : aoSalvarNoCelular,
        ),
      ],
    );
  }

  Widget _arquivo(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: context.cores.fundo, borderRadius: Medidas.raioCampoBorda),
      child: Row(
        children: [
          _SeloDoFormato(formato: formato, aoTrocar: aoTrocarFormato),
          const SizedBox(width: Medidas.espaco12),
          Expanded(
            // O arquivo é anunciado inteiro, mas o selo tem nó próprio: ele é botão, e um
            // `excludeSemantics` em volta de tudo o tornaria invisível ao leitor de tela.
            child: Semantics(
              container: true,
              label: '$formato: $nomeDoArquivo. $resumo',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    nomeDoArquivo,
                    style: Tipos.tituloDaDivida,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    resumo,
                    style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// O botão de envio de `11f`: 56dp, verde de ação, com o ícone de compartilhar.
class _BotaoDeEnvio extends StatelessWidget {
  const _BotaoDeEnvio({required this.rotulo, required this.aoTocar, required this.carregando});

  final String rotulo;
  final VoidCallback aoTocar;
  final bool carregando;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cores.acao,
      borderRadius: Medidas.raioPillBorda,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioPill,
        child: InkWell(
          onTap: carregando ? null : aoTocar,
          borderRadius: Medidas.raioPillBorda,
          child: Container(
            height: Medidas.alturaBotaoPrimario,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16),
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                // `11b` — o spinner vem **antes** do rótulo, 20 com traço 3, como em todo botão
                // do app. Aqui ele vinha depois e menor, e o mesmo estado ficava com duas caras.
                if (!carregando) ...[
                  Icon(Icones.compartilhar.desenho, size: 20, color: context.cores.sobreAcao),
                  const SizedBox(width: Medidas.espaco8),
                ],
                if (carregando) ...[
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      valueColor: AlwaysStoppedAnimation(context.cores.branco),
                    ),
                  ),
                  const SizedBox(width: Medidas.espaco8),
                ],
                Flexible(
                  child: Text(
                    rotulo,
                    style: Tipos.botao.copyWith(color: context.cores.branco),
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

/// O selo do formato. Tocável quando há para onde trocar (`11f`).
class _SeloDoFormato extends StatelessWidget {
  const _SeloDoFormato({required this.formato, this.aoTrocar});

  final String formato;
  final ValueChanged<String>? aoTrocar;

  @override
  Widget build(BuildContext context) {
    final selo = Container(
      width: 40,
      height: 48,
      decoration: BoxDecoration(
        color: context.cores.containerVermelho,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Text(
        formato,
        style: Tipos.minimoForte.copyWith(color: context.cores.erro, fontWeight: FontWeight.w800),
      ),
    );

    final trocar = aoTrocar;
    if (trocar == null) return selo;

    final outro = formato == 'PDF' ? 'CSV' : 'PDF';
    return Semantics(
      container: true,
      button: true,
      label: 'Formato $formato. Trocar para $outro',
      // A ação vive no nó anunciado; sem ela o duplo-toque do TalkBack não troca formato.
      onTap: () => trocar(outro),
      excludeSemantics: true,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco8,
        // O selo é 40×48 no desenho (`11f`); o alvo, 48 nos dois lados. `SizedBox` em volta
        // cresce só a área — o retângulo vermelho continua com a largura desenhada.
        child: InkResponse(
          onTap: () => trocar(outro),
          radius: Medidas.alvoMinimo / 2,
          child: SizedBox(
            width: Medidas.alvoMinimo,
            height: Medidas.alvoMinimo,
            child: Center(child: selo),
          ),
        ),
      ),
    );
  }
}
