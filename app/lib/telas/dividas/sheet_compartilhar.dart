import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/sheet.dart';
import '../../design/cores.dart';
import '../../design/icones.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `25c` (antes `11f`) — o arquivo pronto, de onde quer que ele tenha saído.
///
/// Um componente de resultado só, usado pelos dois caminhos: a exportação geral de `25b` e o
/// PDF do mês que o Téo oferece na conversa. O que muda entre eles é o título e o selo do
/// arquivo.
///
/// Exportar é recurso Pro (RN-145); sem assinatura, quem chama abre o convite do plano (`4f`)
/// em vez deste sheet.
class SheetDeCompartilhar extends StatelessWidget {
  const SheetDeCompartilhar({
    required this.nomeDoArquivo,
    required this.resumo,
    required this.aoCompartilhar,
    required this.aoSalvarNoCelular,
    this.formato = 'PDF',
    this.gerando = false,
    this.titulo = 'Compartilhar histórico',
    super.key,
  });

  /// `25c` — "Planilha pronta" ou "Relatório pronto"; o caminho antigo diz o que vai fazer.
  final String titulo;

  /// "Carlos-Silva-historico.pdf".
  final String nomeDoArquivo;

  /// "2 dívidas · 3 pagamentos · gerado agora".
  final String resumo;

  final VoidCallback aoCompartilhar;
  final VoidCallback aoSalvarNoCelular;

  /// "PDF" ou "CSV" — os dois formatos que o Pro libera (`2a`).
  final String formato;

  final bool gerando;

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Text(titulo, style: Tipos.tituloDoSheet),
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
        const SizedBox(height: Medidas.espaco16),
        // `25c` — o que a pessoa mais precisa saber antes de tocar em "Compartilhar": o arquivo
        // tem o histórico inteiro dela, e não sai daqui por conta própria.
        SizedBox(
          // A largura toda, senão o `textAlign` não tem o que centralizar: o sheet alinha os
          // filhos à esquerda e a caixa do texto fica do tamanho da frase.
          width: double.infinity,
          child: Text(
            'O arquivo fica no seu celular. A gente não envia pra ninguém.',
            style: Tipos.minimo.copyWith(color: context.cores.textoSecundario, height: 1.5),
            textAlign: TextAlign.center,
          ),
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
          _SeloDoFormato(formato: formato),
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
                  Icon(Icones.exportarDados.desenho, size: 20, color: context.cores.sobreAcao),
                  const SizedBox(width: 10),
                ],
                if (carregando) ...[
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      valueColor: AlwaysStoppedAnimation(context.cores.sobreAcao),
                    ),
                  ),
                  const SizedBox(width: Medidas.espaco8),
                ],
                Flexible(
                  child: Text(
                    rotulo,
                    style: Tipos.botao.copyWith(color: context.cores.sobreAcao),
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

/// O selo do formato (`25c`): "CSV" ou "PDF" no retângulo vermelho de 40×48.
///
/// Já foi tocável, para trocar de formato aqui dentro. O formato passou a ser escolhido antes,
/// em `25b`, e um selo que troca sozinho depois de o arquivo estar pronto só faria a pessoa
/// esperar de novo pelo mesmo conteúdo.
class _SeloDoFormato extends StatelessWidget {
  const _SeloDoFormato({required this.formato});

  final String formato;

  @override
  Widget build(BuildContext context) {
    // `25c` — a planilha é verde e o relatório é vermelho, como as duas cores que o app já usa
    // para dizer "dado" e "documento". Um selo só, sempre vermelho, fazia o CSV parecer PDF.
    final planilha = formato == 'CSV';
    return Container(
      width: 40,
      height: 48,
      decoration: BoxDecoration(
        color: planilha ? context.cores.containerVerde : context.cores.containerVermelho,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Text(
        formato,
        style: Tipos.minimoForte.copyWith(
          color: planilha ? context.cores.acaoEscura : context.cores.erro,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
