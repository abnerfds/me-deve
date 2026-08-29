import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import 'tela_nova_divida.dart';

/// Liga `1g`/`7a` à API. Devolve o devedor criado para quem abriu a tela.
///
/// Quem reconhece o nome que já existe é o servidor (RN-011): o app manda o nome digitado e
/// recebe de volta a pessoa com todas as dívidas dela.
class FluxoDeNovaDivida extends ConsumerStatefulWidget {
  const FluxoDeNovaDivida({
    required this.hoje,
    this.nomeInicial = '',
    this.descricaoInicial,
    this.reconhecido,
    super.key,
  });

  final DateTime hoje;

  /// `7a` — o Téo pode chegar aqui com o nome e a observação já preenchidos.
  final String nomeInicial;
  final String? descricaoInicial;
  final DevedorReconhecido? reconhecido;

  @override
  ConsumerState<FluxoDeNovaDivida> createState() => _FluxoDeNovaDividaState();
}

class _FluxoDeNovaDividaState extends ConsumerState<FluxoDeNovaDivida> {
  bool _enviando = false;
  FalhaNaTela? _falha;
  String? _nomeDoContato;

  Future<void> _escolherContato() async {
    final contato = await ref.read(agendaProvider).escolher();
    if (contato == null || !mounted) return;
    setState(() => _nomeDoContato = contato.nome);
  }

  Future<void> _salvar(DadosDaNovaDivida dados) async {
    setState(() {
      _enviando = true;
      _falha = null;
    });
    try {
      final criado = await chamarApi(
        ref,
        () => ref
            .read(devedoresApiProvider)
            .criarDivida(
              PedidoDeDivida(
                nome: dados.nome,
                valorCentavos: dados.valorCentavos,
                emprestadoEm: dados.emprestadoEm,
                venceEm: dados.venceEm,
                descricao: dados.descricao,
              ),
            ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(criado);
    } catch (bruto) {
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _falha = FalhaNaTela.de(bruto);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final falha = _falha;
    return TelaNovaDivida(
      hoje: widget.hoje,
      nomeInicial: _nomeDoContato ?? widget.nomeInicial,
      key: ValueKey(_nomeDoContato),
      descricaoInicial: widget.descricaoInicial,
      reconhecido: widget.reconhecido,
      enviando: _enviando,
      erroDoServidor: falha?.mensagem,
      campoComErro: falha?.campo,
      aoVoltar: () => Navigator.of(context).maybePop(),
      aoSalvar: (dados) => unawaited(_salvar(dados)),
      aoEscolherContato: () => unawaited(_escolherContato()),
      aoEscolherData: (atual, primeira, ultima) => showDatePicker(
        context: context,
        initialDate: atual,
        firstDate: primeira,
        lastDate: ultima,
        locale: const Locale('pt', 'BR'),
      ),
    );
  }
}
