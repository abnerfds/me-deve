import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/dinheiro.dart';
import '../../design/componentes/cartoes.dart';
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

  /// Quem já está na lista, para reconhecer o nome enquanto a pessoa digita (`7a`).
  ///
  /// Vem da primeira levada de `5a` — trinta pessoas (RN-072). Quem tiver mais que isso e
  /// digitar o nome de alguém da segunda página não vê o aviso; o servidor anexa à mesma pessoa
  /// do mesmo jeito (RN-011), então o pior caso é a tela deixar de avisar, não errar.
  List<DevedorNaLista> _naLista = const [];
  DevedorReconhecido? _reconhecido;

  @override
  void initState() {
    super.initState();
    _reconhecido = widget.reconhecido;
    unawaited(_carregarQuemJaDeve());
  }

  Future<void> _carregarQuemJaDeve() async {
    try {
      final pagina = await chamarApi(ref, () => ref.read(devedoresApiProvider).listar());
      if (!mounted) return;
      setState(() => _naLista = pagina?.devedores ?? const []);
    } catch (_) {
      // Sem a lista, a tela segue sendo `1g`: o aviso de `7a` é um extra, não um pré-requisito.
    }
  }

  /// `7a` — o mesmo casamento que o servidor faz: nome igual, sem diferenciar maiúsculas.
  void _procurar(String nome) {
    final alvo = nome.trim().toLowerCase();
    final achado = _naLista.where((d) => d.nome.toLowerCase() == alvo).firstOrNull;
    final reconhecido = achado == null ? null : _paraReconhecido(achado);
    if (reconhecido?.id == _reconhecido?.id) return;
    setState(() => _reconhecido = reconhecido);
  }

  DevedorReconhecido _paraReconhecido(DevedorNaLista devedor) {
    final status = statusDoTexto(devedor.status);
    final valor = compactarDinheiro(devedor.saldoFormatado);
    final descricao = devedor.descricao;
    final contexto = [
      if (descricao != null && descricao.isNotEmpty) descricao.toLowerCase(),
      // A lista de `5a` só traz quem ainda deve: quitado vive em `11c` e não chega aqui.
      if (status == StatusVisual.atrasada)
        'atrasada'
      else if (devedor.diasParaVencer == null)
        'sem prazo'
      else
        'em dia',
    ].join(', ');

    return DevedorReconhecido(
      id: devedor.id,
      nome: devedor.nome,
      inicial: devedor.inicial,
      status: status,
      // Sem artigo e sem "dele": o nome vem da agenda de quem usa o app, e nada nele diz
      // o gênero da pessoa — "O Joelma já te deve" era o que a tela escrevia.
      aviso:
          '${devedor.nome.split(' ').first} já te deve $valor '
          '($contexto). A nova entra na mesma lista.',
      destaqueDoAviso: valor,
    );
  }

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
      descricaoInicial: widget.descricaoInicial,
      reconhecido: _reconhecido,
      aoNomeMudar: _procurar,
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
