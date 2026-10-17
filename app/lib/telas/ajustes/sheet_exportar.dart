import 'package:flutter/material.dart';

import '../../estado/avisos.dart';
import '../../design/componentes/botoes.dart';
import '../../design/componentes/exportacao.dart';
import '../../design/componentes/sheet.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// O que a folha de `25b` decide: formato, período e quem.
///
/// Imutável de propósito: a folha refaz a prévia a cada mudança, e comparar dois recortes é
/// como ela sabe que precisa perguntar de novo ao servidor.
@immutable
class RecorteDaExportacao {
  const RecorteDaExportacao({
    this.formato = 'csv',
    this.periodo = 'tudo',
    this.de,
    this.ate,
    this.pessoas = const [],
  });

  /// "csv" ou "pdf".
  final String formato;

  /// "tudo", "mes", "ano" ou "datas" — os quatro chips de `25b`.
  final String periodo;

  final DateTime? de;
  final DateTime? ate;

  /// Vazio é todo mundo. Com gente dentro, é o "Escolher pessoas" do desenho — que também cobre
  /// o export de uma pessoa só, no lugar do item que saiu do menu `4e`.
  final List<String> pessoas;

  RecorteDaExportacao com({
    String? formato,
    String? periodo,
    DateTime? de,
    DateTime? ate,
    List<String>? pessoas,
    bool limparDatas = false,
  }) {
    return RecorteDaExportacao(
      formato: formato ?? this.formato,
      periodo: periodo ?? this.periodo,
      de: limparDatas ? null : (de ?? this.de),
      ate: limparDatas ? null : (ate ?? this.ate),
      pessoas: pessoas ?? this.pessoas,
    );
  }

  /// O recorte está pronto para virar arquivo? "Escolher datas" sem as duas datas não está, e
  /// o botão fica desabilitado em vez de mandar um pedido que RN-176 recusaria.
  bool get completo => periodo != 'datas' || (de != null && ate != null);

  /// O que o servidor usa para escolher — tudo menos o formato, que muda o arquivo e não a
  /// seleção. Trocar entre CSV e PDF pedia a prévia de novo, com os mesmos números, e a frase
  /// piscava para o texto genérico a cada toque.
  bool mesmaSelecao(RecorteDaExportacao outro) =>
      outro.periodo == periodo &&
      outro.de == de &&
      outro.ate == ate &&
      outro.pessoas.join(',') == pessoas.join(',');

  @override
  bool operator ==(Object other) =>
      other is RecorteDaExportacao && other.formato == formato && mesmaSelecao(other);

  @override
  int get hashCode => Object.hash(formato, periodo, de, ate, pessoas.join(','));
}

/// `25b` — a folha de exportação: formato, período e quem, com a frase que traduz a escolha.
///
/// Sem Pro o botão vira "Assinar pra exportar" e abre `4f` (RN-145): a folha continua inteira,
/// porque o que ela mostra é o que a assinatura compra.
class SheetDeExportar extends StatelessWidget {
  const SheetDeExportar({
    required this.hoje,
    required this.recorte,
    required this.aoMudar,
    required this.aoGerar,
    required this.aoEscolherPessoas,
    required this.aoEscolherDatas,
    required this.pro,
    this.previa,
    this.gerando = false,
    super.key,
  });

  /// Injetado — a tela não lê o relógio (RN-061). O chip "Este ano" escreve um ano na tela e o
  /// servidor recorta outro: às 22h de 31/12 em São Paulo, um aparelho em Lisboa já virou o ano
  /// e o chip prometia 2027 para um arquivo que sai com 2026.
  final DateTime hoje;

  final RecorteDaExportacao recorte;
  final ValueChanged<RecorteDaExportacao> aoMudar;
  final VoidCallback aoGerar;

  /// Abre a lista de pessoas; volta com os escolhidos, ou com nenhum se a pessoa desistir.
  final VoidCallback aoEscolherPessoas;

  /// Abre o calendário de intervalo.
  final VoidCallback aoEscolherDatas;

  final bool pro;

  /// A contagem que o servidor devolveu para este recorte (RN-177). Nula enquanto ela não
  /// chegou — e aí a frase fala do recorte sem prometer número nenhum.
  final ({int dividas, int pagamentos, int pessoas, String titulo})? previa;

  final bool gerando;

  bool get _planilha => recorte.formato == 'csv';

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      // `25b` respira 18 entre **todos** os blocos, e a alça é o primeiro deles.
      respiroDaAlca: 18,
      children: [
        Text('Exportar dados', style: Tipos.tituloDoSheet),
        const SizedBox(height: 18),
        _secao(
          context,
          'Formato',
          Row(
            children: [
              Expanded(
                child: CartaoDeFormato(
                  formato: 'CSV',
                  descricao: 'Abre no Excel e no Google Planilhas',
                  escolhido: _planilha,
                  aoTocar: () => aoMudar(recorte.com(formato: 'csv')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CartaoDeFormato(
                  formato: 'PDF',
                  descricao: 'Relatório pronto pra imprimir',
                  escolhido: !_planilha,
                  aoTocar: () => aoMudar(recorte.com(formato: 'pdf')),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _secao(context, 'Período', _periodos(context)),
        const SizedBox(height: 18),
        _secao(context, 'Quem', _quem()),
        const SizedBox(height: 18),
        _frase(),
        const SizedBox(height: 18),
        // O aviso de falha fica acima do botão: quem quer tentar de novo toca nele, e não no aviso.
        ReservaDoAviso(
          child: BotaoMeDeve.primario(
            rotulo: _rotuloDoBotao,
            carregando: gerando,
            // "Escolher datas" sem as duas datas não gera nada: o servidor recusaria (RN-176), e
            // um erro depois do toque seria pior do que o botão parado.
            aoTocar: recorte.completo ? aoGerar : null,
          ),
        ),
      ],
    );
  }

  String get _rotuloDoBotao {
    if (!pro) return 'Assinar pra exportar';
    return _planilha ? 'Gerar planilha' : 'Gerar relatório';
  }

  Widget _secao(BuildContext context, String titulo, Widget corpo) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(titulo, style: Tipos.rotuloDaSecao.copyWith(color: context.cores.textoSecundario)),
        const SizedBox(height: 10),
        corpo,
      ],
    );
  }

  Widget _periodos(BuildContext context) {
    final agora = hoje;
    return Wrap(
      spacing: Medidas.espaco8,
      runSpacing: Medidas.espaco8,
      children: [
        ChipDeRecorte(
          rotulo: 'Tudo',
          escolhido: recorte.periodo == 'tudo',
          aoTocar: () => aoMudar(recorte.com(periodo: 'tudo', limparDatas: true)),
        ),
        ChipDeRecorte(
          rotulo: 'Este mês',
          escolhido: recorte.periodo == 'mes',
          aoTocar: () => aoMudar(recorte.com(periodo: 'mes', limparDatas: true)),
        ),
        ChipDeRecorte(
          rotulo: '${agora.year}',
          escolhido: recorte.periodo == 'ano',
          aoTocar: () => aoMudar(recorte.com(periodo: 'ano', limparDatas: true)),
        ),
        ChipDeRecorte(
          rotulo: _rotuloDasDatas,
          escolhido: recorte.periodo == 'datas',
          aoTocar: aoEscolherDatas,
        ),
      ],
    );
  }

  String get _rotuloDasDatas {
    final de = recorte.de;
    final ate = recorte.ate;
    if (de == null || ate == null) return 'Escolher datas';
    String dia(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    return '${dia(de)} a ${dia(ate)}';
  }

  Widget _quem() {
    final escolhidas = recorte.pessoas.length;
    return Wrap(
      spacing: Medidas.espaco8,
      runSpacing: Medidas.espaco8,
      children: [
        ChipDeRecorte(
          rotulo: 'Todo mundo',
          escolhido: escolhidas == 0,
          aoTocar: () => aoMudar(recorte.com(pessoas: const [])),
        ),
        ChipDeRecorte(
          rotulo: escolhidas == 0
              ? 'Escolher pessoas'
              : '$escolhidas ${escolhidas == 1 ? 'pessoa' : 'pessoas'}',
          escolhido: escolhidas > 0,
          aoTocar: aoEscolherPessoas,
        ),
      ],
    );
  }

  Widget _frase() {
    final previa = this.previa;
    if (previa == null) {
      return const FraseDoRecorte(
        comeco: 'Vai sair ',
        miolo: 'o histórico do recorte escolhido',
        fim: ' — nome, valor, data, o que foi pago, o que falta e sua observação.',
      );
    }
    final dividas = '${previa.dividas} ${previa.dividas == 1 ? 'dívida' : 'dívidas'}';
    final pagamentos =
        '${previa.pagamentos} ${previa.pagamentos == 1 ? 'pagamento' : 'pagamentos'}';
    return FraseDoRecorte(
      comeco: 'Vai sair ',
      miolo: '1 ${_planilha ? 'planilha' : 'relatório'} com $dividas e $pagamentos',
      fim: ' — nome, valor, data, o que foi pago, o que falta e sua observação.',
    );
  }
}
