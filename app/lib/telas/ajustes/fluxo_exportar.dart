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
  const FluxoDeExportar({required this.pro, required this.aoPrecisarDoPro, super.key});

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
    setState(() {
      _recorte = novo;
      // A frase antiga some junto com o recorte antigo: mantida, ela prometeria por um instante
      // a contagem de outro período — e é justamente o número que a pessoa está lendo.
      _previa = null;
    });
    unawaited(_atualizarPrevia());
  }

  /// Dois calendários em sequência, e não o seletor de intervalo do Material: aquele abre em
  /// tela cheia e estoura 98dp na largura de 412 do desenho. O de data única é o mesmo de `1g`
  /// e `11d`, e a pessoa já o conhece.
  Future<void> _escolherDatas() async {
    final agora = DateTime.now();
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

    _mudar(_recorte.com(periodo: 'datas', de: de, ate: ate));
  }

  Future<void> _escolherPessoas() async {
    final pagina = await chamarApi(ref, () => ref.read(devedoresApiProvider).listar());
    if (!mounted) return;
    final escolhidos = await abrirSheet<List<String>>(
      context,
      (_) => SheetDeEscolherPessoas(
        pessoas: [
          for (final devedor in pagina?.devedores ?? const []) (id: devedor.id, nome: devedor.nome),
        ],
        escolhidos: _recorte.pessoas,
      ),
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
  Future<void> _mostrarArquivo(ArquivoExportado arquivo) async {
    final planilha = _recorte.formato == 'csv';
    await abrirSheet<void>(
      context,
      (_) => SheetDeCompartilhar(
        titulo: planilha ? 'Planilha pronta' : 'Relatório pronto',
        nomeDoArquivo: arquivo.nome,
        resumo: '${arquivo.resumo} · ${_tamanho(arquivo.conteudoBase64)}',
        formato: planilha ? 'CSV' : 'PDF',
        aoCompartilhar: () => unawaited(_entregar(arquivo)),
        aoSalvarNoCelular: () => unawaited(_entregar(arquivo)),
      ),
    );
  }

  /// "24 KB" — o tamanho que `25c` mostra, contado sobre os bytes e não sobre o base64, que é
  /// um terço maior.
  String _tamanho(String base64) {
    final bytes = base64Decode(base64).length;
    if (bytes < 1024) return '$bytes B';
    return '${(bytes / 1024).round()} KB';
  }

  Future<void> _entregar(ArquivoExportado arquivo) async {
    await ref
        .read(saidasProvider)
        .compartilharArquivo(
          nome: arquivo.nome,
          conteudo: base64Decode(arquivo.conteudoBase64),
          tipo: arquivo.tipo,
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SheetDeExportar(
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
