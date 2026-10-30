import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../design/componentes/sheet.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../dividas/sheet_compartilhar.dart';
import 'sheet_escolher_pessoas.dart';
import 'sheet_exportar.dart';

/// `25b` e `25c` — a exportação inteira, de Ajustes até o arquivo na mão da pessoa.
///
/// A folha fica aberta enquanto o arquivo é gerado, como em `11f`: fechar antes da resposta
/// jogaria fora o recorte que a pessoa montou.
class FluxoDeExportar extends ConsumerStatefulWidget {
  const FluxoDeExportar({
    required this.hoje,
    required this.pro,
    required this.aoPrecisarDoPro,
    super.key,
  });

  /// Injetado pela casca — a tela não lê o relógio (RN-061).

  final DateTime hoje;

  final bool pro;

  /// RN-145 — sem assinatura, o botão leva ao plano (`4f`) em vez de gerar.
  final VoidCallback aoPrecisarDoPro;

  @override
  ConsumerState<FluxoDeExportar> createState() => _FluxoDeExportarState();
}

class _FluxoDeExportarState extends ConsumerState<FluxoDeExportar> {
  RecorteDaExportacao _recorte = const RecorteDaExportacao();
  ({int dividas, int pagamentos, int pessoas, String titulo})? _previa;
  bool _gerando = false;

  /// Qual pedido de prévia está valendo. Trocar de chip três vezes seguidas deixa três no ar, e
  /// sem isto a resposta mais lenta escrevia a frase de um recorte que já não é o da tela.
  int _pedido = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_atualizarPrevia());
  }

  Future<void> _atualizarPrevia() async {
    if (!widget.pro || !_recorte.completo) return;
    final meu = ++_pedido;
    try {
      final previa = await chamarApi(
        ref,
        () => ref
            .read(devedoresApiProvider)
            .previaDaExportacao(
              periodo: _recorte.periodo,
              de: _recorte.de,
              ate: _recorte.ate,
              pessoas: _recorte.pessoas,
            ),
      );
      if (!mounted || meu != _pedido || previa == null) return;
      setState(() {
        _previa = (
          dividas: previa.dividas,
          pagamentos: previa.pagamentos,
          pessoas: previa.pessoas,
          titulo: previa.titulo,
        );
      });
    } catch (_) {
      // A frase é um extra: sem ela a folha diz o que vai sair sem prometer número nenhum, e o
      // erro de verdade aparece quando a pessoa tocar em gerar.
      if (mounted && meu == _pedido) setState(() => _previa = null);
    }
  }

  void _mudar(RecorteDaExportacao novo) {
    if (novo == _recorte) return;
    // Só o formato mudou: os números são os mesmos, e refazer a conta faria a frase piscar.
    final mesmaConta = novo.mesmaSelecao(_recorte);
    setState(() {
      _recorte = novo;
      // A frase antiga some junto com o recorte antigo: mantida, ela prometeria por um instante
      // a contagem de outro período — e é justamente o número que a pessoa está lendo.
      if (!mesmaConta) _previa = null;
    });
    if (!mesmaConta) unawaited(_atualizarPrevia());
  }

  /// Dois calendários em sequência, e não o seletor de intervalo do Material: aquele abre em
  /// tela cheia e estoura 98dp na largura de 412 do desenho. O de data única é o mesmo de `1g`
  /// e `11d`, e a pessoa já o conhece.
  Future<void> _escolherDatas() async {
    // O mesmo dia civil de São Paulo que o servidor usa para recortar: o calendário abria no
    // mês do relógio do aparelho, e quem estivesse à frente do fuso escolhia um intervalo que
    // o servidor lê de outro jeito.
    final agora = widget.hoje;
    final de = await showDatePicker(
      context: context,
      initialDate: _recorte.de ?? DateTime(agora.year, agora.month),
      firstDate: DateTime(agora.year - 5),
      lastDate: agora,
      locale: const Locale('pt', 'BR'),
      helpText: 'Exportar de',
    );
    if (de == null || !mounted) return;

    final ate = await showDatePicker(
      context: context,
      initialDate: _recorte.ate != null && !_recorte.ate!.isBefore(de) ? _recorte.ate! : agora,
      // Nunca antes do começo: um intervalo invertido seria recusado pelo servidor (RN-176), e
      // o calendário é o lugar de impedir isso, não a mensagem de erro depois.
      firstDate: de,
      lastDate: agora,
      locale: const Locale('pt', 'BR'),
      helpText: 'Exportar até',
    );
    if (ate == null || !mounted) return;

    // Meia-noite **em UTC**, e não a data local. O client serializa `DateTime` com
    // `toUtc().toIso8601String()`, e a data local de São Paulo vira "T03:00:00.000Z": o
    // parâmetro do servidor é `date`, que só aceita hora zero, e as três rotas respondiam 422.
    // O intervalo era o único período que nunca gerava arquivo nenhum.
    _mudar(
      _recorte.com(
        periodo: 'datas',
        de: DateTime.utc(de.year, de.month, de.day),
        ate: DateTime.utc(ate.year, ate.month, ate.day),
      ),
    );
  }

  /// Todo mundo que a conta tem — as páginas todas, e os quitados junto.
  ///
  /// `/devedores` devolve trinta por vez e deixa de fora quem já acertou (eles vão para `11c`).
  /// Só a primeira página, era isto: quem quitou não aparecia para ser escolhido, e o item que
  /// exportava a pessoa saiu do menu `4e` neste mesmo turno — a única saída seria exportar
  /// "Todo mundo" e mandar o arquivo com todos os outros devedores dentro.
  Future<List<({String id, String nome})>> _todaAGente() async {
    final api = ref.read(devedoresApiProvider);
    final gente = <({String id, String nome})>[];

    String? cursor;
    do {
      final pagina = await chamarApi(ref, () => api.listar(cursor: cursor));
      if (pagina == null) break;
      gente.addAll(pagina.devedores.map((d) => (id: d.id, nome: d.nome)));
      cursor = pagina.proximoCursor;
    } while (cursor != null);

    final quitados = await chamarApi(ref, () => api.listarQuitados());
    gente.addAll(
      (quitados?.devedores ?? const <DevedorNaLista>[]).map((d) => (id: d.id, nome: d.nome)),
    );

    gente.sort((a, b) => a.nome.toLowerCase().compareTo(b.nome.toLowerCase()));
    return gente;
  }

  Future<void> _escolherPessoas() async {
    final pessoas = await _todaAGente();
    if (!mounted) return;
    final escolhidos = await abrirSheet<List<String>>(
      context,
      (_) => SheetDeEscolherPessoas(pessoas: pessoas, escolhidos: _recorte.pessoas),
    );
    if (escolhidos == null || !mounted) return;
    _mudar(_recorte.com(pessoas: escolhidos));
  }

  Future<void> _gerar() async {
    if (!widget.pro) {
      widget.aoPrecisarDoPro();
      return;
    }

    setState(() => _gerando = true);
    try {
      final api = ref.read(devedoresApiProvider);
      final arquivo = await chamarApi(
        ref,
        () => _recorte.formato == 'pdf'
            ? api.exportarDadosEmPdf(
                periodo: _recorte.periodo,
                de: _recorte.de,
                ate: _recorte.ate,
                pessoas: _recorte.pessoas,
              )
            : api.exportarDadosEmCsv(
                periodo: _recorte.periodo,
                de: _recorte.de,
                ate: _recorte.ate,
                pessoas: _recorte.pessoas,
              ),
      );
      if (!mounted || arquivo == null) return;
      // O botão para de girar **antes** de `25c` subir: a folha do arquivo fica aberta até a
      // pessoa entregá-lo, e o spinner atrás dela girava esse tempo todo.
      setState(() => _gerando = false);
      await _mostrarArquivo(arquivo);
    } catch (bruto) {
      if (!mounted) return;
      final falha = FalhaNaTela.de(bruto);
      // RN-145 — o convite do plano no lugar da mensagem de erro.
      if (falha.precisaSerPro) {
        widget.aoPrecisarDoPro();
        return;
      }
      ref.read(avisosProvider).mostrar(context, falha.mensagem);
    } finally {
      if (mounted && _gerando) setState(() => _gerando = false);
    }
  }

  /// `25c` — a mesma folha de saída de `11f`, com o selo do formato trocado.
  ///
  /// O `StatefulBuilder` existe por causa da entrega: escrever o arquivo e chamar a folha do
  /// sistema leva o tempo de um segundo toque, e sem o botão girar nada dizia que o primeiro
  /// tinha sido ouvido.
  Future<void> _mostrarArquivo(ArquivoExportado arquivo) async {
    final planilha = _recorte.formato == 'csv';

    // Uma entrega por vez. Escrever o arquivo e abrir a folha do sistema leva o tempo de um
    // segundo toque, e dois `pop` seguidos fechariam `25c` **e** `25b` — a pessoa voltaria para
    // Ajustes sem entender por quê.
    //
    // A marca é **desta** folha, e não do fluxo: guardada no fluxo, ela ficava ligada depois da
    // primeira entrega, e o segundo arquivo gerado na mesma `25b` abria girando para sempre.
    var entregando = false;
    Future<void> entregar(StateSetter refazer) async {
      if (entregando) return;
      refazer(() => entregando = true);
      await ref
          .read(saidasProvider)
          .compartilharArquivo(
            nome: arquivo.nome,
            conteudo: base64Decode(arquivo.conteudoBase64),
            tipo: arquivo.tipo,
          );
      if (mounted) Navigator.of(context).pop();
    }

    await abrirSheet<void>(
      context,
      (_) => StatefulBuilder(
        builder: (_, refazer) => SheetDeCompartilhar(
          titulo: planilha ? 'Planilha pronta' : 'Relatório pronto',
          nomeDoArquivo: arquivo.nome,
          resumo: '${arquivo.resumo} · ${_tamanho(arquivo.conteudoBase64)}',
          formato: planilha ? 'CSV' : 'PDF',
          gerando: entregando,
          aoCompartilhar: () => unawaited(entregar(refazer)),
          aoSalvarNoCelular: () => unawaited(entregar(refazer)),
        ),
      ),
    );
  }

  /// "24 KB" — o tamanho que `25c` mostra, contado sobre os bytes e não sobre o base64, que é
  /// um terço maior.
  String _tamanho(String base64) {
    final bytes = base64Decode(base64).length;
    if (bytes < 1024) return '$bytes B';
    // Para **baixo** nos dois degraus: arredondando para cima, 2600 bytes viravam "3 KB" — mais
    // do que o arquivo tem. E acima de mil KB o número volta a ser legível em MB.
    if (bytes < 1024 * 1024) return '${bytes ~/ 1024} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return SheetDeExportar(
      hoje: widget.hoje,
      recorte: _recorte,
      previa: _previa,
      pro: widget.pro,
      gerando: _gerando,
      aoMudar: _mudar,
      aoGerar: () => unawaited(_gerar()),
      aoEscolherPessoas: () => unawaited(_escolherPessoas()),
      aoEscolherDatas: () => unawaited(_escolherDatas()),
    );
  }
}
