import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medeve_api/api.dart';

import '../../dados/anuncios_do_dispositivo.dart';
import '../../dados/datas.dart';
import '../../dados/dinheiro.dart';
import '../../dados/prazos.dart';
import '../../design/componentes/botoes.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/detalhe.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/formulario.dart';
import '../../design/componentes/inicio.dart';
import '../../design/componentes/inicio_verde.dart';
import '../../design/componentes/menus.dart';
import '../../design/componentes/onboarding.dart' show BotaoVoltar;
import '../../design/componentes/quitados.dart';
import '../../design/componentes/sheet.dart';
import '../../design/componentes/valor.dart';
import '../../design/cores.dart';
import '../../design/icones.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../../estado/avisos.dart';
import '../../estado/chamada.dart';
import '../../estado/provedores.dart';
import '../inicio/sheet_busca.dart';
import '../inicio/tela_inicio.dart' show LinhaDaBusca;

/// "Márcia" acha "marcia": a busca ignora caixa e acento, como a de "Me devem" (`27a`).
String _semAcento(String texto) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const para = 'aaaaaeeeeiiiiooooouuuuc';
  return String.fromCharCodes([
    for (final letra in texto.toLowerCase().split(''))
      if (de.indexOf(letra) case final i when i >= 0) para.codeUnitAt(i) else ...letra.codeUnits,
  ]);
}

/// As dívidas em aberto de quem emprestou: as quitadas vão para "Quitadas" (`50i`).
List<DividaAcompanhada> _abertas(QuemEmprestou quem) => [
  for (final d in quem.dividas)
    if (d.status != 'quitada') d,
];

List<DividaAcompanhada> _quitadas(QuemEmprestou quem) => [
  for (final d in quem.dividas)
    if (d.status == 'quitada') d,
];

String _diaEMes(DateTime data) =>
    '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}';

String _dividas(int n) => n == 1 ? '1 dívida' : '$n dívidas';

/// "Peguei R$ 450,00 em 02/06" — sem a observação de quem emprestou (RN-192), o título é valor e
/// data, na voz de quem deve. Duas do mesmo dia e do mesmo valor: a mais nova ganha "· 2ª do dia".
String _tituloDe(DividaAcompanhada divida, List<DividaAcompanhada> todas) {
  final base = 'Peguei ${divida.valorFormatado} em ${_diaEMes(divida.emprestadoEm)}';
  final iguais = [
    for (final d in todas)
      if (d.valorCentavos == divida.valorCentavos && d.emprestadoEm == divida.emprestadoEm) d,
  ];
  final ordem = iguais.indexOf(divida) + 1;
  return ordem <= 1 ? base : '$base · $ordemª do dia';
}

/// `50f`/`50i` — "Peguei R$ 120,00 em 10/09 · 1 pagamento · quitada em 30/09".
String _contextoDaQuitada(DividaAcompanhada divida, {bool comOQuePeguei = true}) {
  final n = divida.pagamentos.length;
  return [
    if (comOQuePeguei) 'Peguei ${divida.valorFormatado} em ${_diaEMes(divida.emprestadoEm)}',
    if (n > 0) n == 1 ? '1 pagamento' : '$n pagamentos',
    if (divida.quitadaEm case final quando?) 'quitada em ${_diaEMes(quando)}',
  ].join(' · ');
}

/// `50a`, `50e`, `50f`, `50g` e `50j` — "Eu devo", a outra metade do Início. Só leitura.
class FluxoDoEuDevo extends ConsumerStatefulWidget {
  const FluxoDoEuDevo({
    required this.hoje,
    required this.troca,
    required this.aoAbrirQuemEmprestou,
    required this.aoAbrirQuitadas,
    required this.aoAbrirNotificacoes,
    required this.aoTrocarAba,
    required this.aoAbrirTeo,
    super.key,
  });

  /// Injetado pela casca — a tela não lê o relógio (RN-061).
  final DateTime hoje;
  final Widget troca;
  final ValueChanged<String> aoAbrirQuemEmprestou;
  final ValueChanged<List<QuemEmprestou>> aoAbrirQuitadas;
  final VoidCallback aoAbrirNotificacoes;
  final ValueChanged<Aba> aoTrocarAba;
  final VoidCallback aoAbrirTeo;

  @override
  ConsumerState<FluxoDoEuDevo> createState() => _FluxoDoEuDevoState();
}

class _FluxoDoEuDevoState extends ConsumerState<FluxoDoEuDevo> {
  Acompanhamentos? _lidos;
  FalhaNaTela? _falha;
  int _falhasSeguidas = 0;
  int _notificacoesNovas = 0;

  /// `50a` — a lupa procura nesta metade, e só nela.
  String _busca = '';

  @override
  void initState() {
    super.initState();
    unawaited(_ler());
    unawaited(_lerNotificacoes());
  }

  Future<void> _buscar() async {
    final procurado = await abrirSheet<String>(
      context,
      (_) => SheetDeBusca(inicial: _busca, titulo: 'Buscar quem me emprestou'),
    );
    if (procurado == null || !mounted) return;
    setState(() => _busca = procurado);
  }

  Future<void> _ler() async {
    setState(() => _falha = null);
    try {
      final lidos = await chamarApi(
        ref,
        () => ref.read(acompanhamentoApiProvider).listarAcompanhamentos(),
      );
      if (!mounted) return;
      setState(() {
        _lidos = lidos;
        _falhasSeguidas = 0;
      });
    } catch (bruto) {
      if (!mounted) return;
      setState(() {
        _falha = FalhaNaTela.de(bruto);
        _falhasSeguidas++;
      });
    }
  }

  /// O sino desta metade também tem o ponto (`48a`). A falha dele não derruba a tela.
  Future<void> _lerNotificacoes() async {
    try {
      final lidas = await chamarApi(
        ref,
        () => ref.read(acompanhamentoApiProvider).lerNotificacoes(),
      );
      if (!mounted) return;
      setState(() => _notificacoesNovas = lidas?.novas ?? 0);
    } catch (_) {
      // Sem o ponto desta vez.
    }
  }

  /// `50g` — a faixa aparece uma vez, até o ✕.
  Future<void> _dispensar(AvisoDeFimLido aviso) async {
    // A faixa só existe com a lista lida.
    final lidos = _lidos!;
    setState(() {
      _lidos = Acompanhamentos(
        quemEmprestou: lidos.quemEmprestou,
        avisos: [
          for (final a in lidos.avisos)
            if (a.id != aviso.id) a,
        ],
      );
    });
    try {
      await chamarApi(ref, () => ref.read(acompanhamentoApiProvider).dispensarAviso(aviso.id));
    } catch (_) {
      // Volta na próxima abertura, e o ✕ dispensa de novo.
    }
  }

  @override
  Widget build(BuildContext context) {
    final perfil = ref.watch(perfilProvider);
    final lidos = _lidos;
    final temDivida = lidos != null && lidos.quemEmprestou.isNotEmpty;
    // RN-198 — "Eu devo" é parte do Início: a mesma faixa para quem não é Pro, e nunca no vazio.
    final comAnuncio = temDivida && !(perfil?.pro ?? false);
    return Scaffold(
      backgroundColor: CoresDaMarca.verde,
      body: Column(
        children: [
          Expanded(
            child: SafeArea(
              bottom: false,
              child: switch ((_falha, lidos)) {
                // A troca fica: sem ela, uma falha só desta rota prendia a pessoa longe do "Me devem".
                (final falha?, _) => Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
                      child: widget.troca,
                    ),
                    Expanded(
                      child: TelaDeErro(
                        semInternet: falha.semInternet,
                        falhasSeguidas: _falhasSeguidas,
                        aoTentarDeNovo: () => unawaited(_ler()),
                        aoFalarComSuporte: () => abrirSuporte(ref),
                      ),
                    ),
                  ],
                ),
                (_, null) => TelaEuDevo.carregando(
                  troca: widget.troca,
                  aoNotificacoes: widget.aoAbrirNotificacoes,
                  notificacoesNovas: _notificacoesNovas,
                ),
                (_, final lidos?) => TelaEuDevo(
                  lidos: lidos,
                  hoje: widget.hoje,
                  troca: widget.troca,
                  aoNotificacoes: widget.aoAbrirNotificacoes,
                  notificacoesNovas: _notificacoesNovas,
                  aoAbrirQuemEmprestou: widget.aoAbrirQuemEmprestou,
                  aoAbrirQuitadas: () => widget.aoAbrirQuitadas(lidos.quemEmprestou),
                  aoDispensarAviso: (aviso) => unawaited(_dispensar(aviso)),
                  // Como no `38a`, a lupa some no vazio (`50e`): não há o que buscar.
                  aoBuscar: temDivida ? () => unawaited(_buscar()) : null,
                  busca: _busca,
                  aoLimparBusca: () => setState(() => _busca = ''),
                ),
              },
            ),
          ),
          ReservaDoAviso(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (comAnuncio)
                  BannerDeAnuncio(criativo: ref.watch(anunciosProvider).faixa(LugarDaFaixa.inicio)),
                BarraDeAbas(
                  ativa: Aba.inicio,
                  aoTrocar: widget.aoTrocarAba,
                  aoAbrirTeo: widget.aoAbrirTeo,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// O que "Eu devo" desenha a partir do que a API mandou.
class TelaEuDevo extends StatelessWidget {
  const TelaEuDevo({
    required Acompanhamentos this.lidos,
    required this.hoje,
    required this.troca,
    required this.aoNotificacoes,
    required this.aoAbrirQuemEmprestou,
    required this.aoAbrirQuitadas,
    required this.aoDispensarAviso,
    this.notificacoesNovas = 0,
    this.aoBuscar,
    this.busca = '',
    this.aoLimparBusca,
    super.key,
  });

  const TelaEuDevo.carregando({
    required this.troca,
    required this.aoNotificacoes,
    this.notificacoesNovas = 0,
    super.key,
  }) : lidos = null,
       hoje = null,
       aoAbrirQuemEmprestou = null,
       aoAbrirQuitadas = null,
       aoDispensarAviso = null,
       aoBuscar = null,
       busca = '',
       aoLimparBusca = null;

  /// `50a` — nula no vazio (`50e`).
  final VoidCallback? aoBuscar;

  /// O que a lupa procura agora: com ela ativa, a folha mostra o recorte.
  final String busca;
  final VoidCallback? aoLimparBusca;

  final Acompanhamentos? lidos;
  final DateTime? hoje;
  final Widget troca;
  final VoidCallback aoNotificacoes;
  final int notificacoesNovas;
  final ValueChanged<String>? aoAbrirQuemEmprestou;
  final VoidCallback? aoAbrirQuitadas;
  final ValueChanged<AvisoDeFimLido>? aoDispensarAviso;

  @override
  Widget build(BuildContext context) {
    final lidos = this.lidos;
    final quem = lidos?.quemEmprestou ?? const <QuemEmprestou>[];
    final comAberta = [
      for (final q in quem)
        if (_abertas(q).isNotEmpty) q,
    ];
    final abertas = [for (final q in comAberta) ..._abertas(q)];
    final atrasadas = abertas.where((d) => d.status == 'atrasada').length;
    final quitadas = [for (final q in quem) ..._quitadas(q)];
    final soQuitadas = quem.isNotEmpty && comAberta.isEmpty;

    final Widget heroi;
    if (lidos == null) {
      heroi = const SizedBox(height: 60);
    } else if (quem.isEmpty) {
      heroi = const _Heroi(rotulo: 'Eu devo', frase: 'Nada pra acompanhar');
    } else if (soQuitadas) {
      heroi = const _Heroi(frase: 'Tudo pago', apoio: 'Nada em aberto com quem você acompanha');
    } else {
      heroi = _Heroi(
        contagem: _dividas(abertas.length),
        partes: [
          if (atrasadas > 0) atrasadas == 1 ? '1 atrasada' : '$atrasadas atrasadas',
          if (abertas.length > atrasadas) '${abertas.length - atrasadas} em dia',
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 44,
                child: Row(
                  children: [
                    const SeloDaMarca(),
                    const SizedBox(width: 10),
                    Text(
                      'Me Deve',
                      style: Tipos.nomeDaMarca.copyWith(color: CoresDaMarca.sobreVerde),
                    ),
                    const Spacer(),
                    Transform.translate(
                      offset: const Offset(12, 0),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SinoNoVerde(aoTocar: aoNotificacoes, novas: notificacoesNovas),
                          if (aoBuscar case final aoBuscar?) BuscaNoVerde(aoTocar: aoBuscar),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              troca,
              const SizedBox(height: 22),
              heroi,
            ],
          ),
        ),
        Expanded(
          child: _Folha(
            children: switch (lidos) {
              null => const [EsqueletoDeCard()],
              // `50g` — o caso mais comum: o único vínculo acabou, e a faixa vem antes do vazio.
              _ when quem.isEmpty => [
                for (final aviso in lidos.avisos)
                  _AvisoDeFim(aviso: aviso, aoDispensar: () => aoDispensarAviso!(aviso)),
                _Vazio(aoVerNotificacoes: aoNotificacoes),
              ],
              _ => [
                for (final aviso in lidos.avisos)
                  _AvisoDeFim(aviso: aviso, aoDispensar: () => aoDispensarAviso!(aviso)),
                if (busca.isNotEmpty)
                  ..._resultado(context, quem)
                else if (soQuitadas)
                  ..._soQuitadas(context, quem)
                else
                  ..._lista(context, comAberta, quitadas.length),
              ],
            },
          ),
        ),
      ],
    );
  }

  /// `50a` — uma linha por conta de quem emprestou (RN-199), atraso primeiro.
  List<Widget> _lista(BuildContext context, List<QuemEmprestou> comAberta, int quitadas) {
    final cores = context.cores;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 12, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Quem anota pra mim',
                style: Tipos.tituloDaLista.copyWith(color: cores.texto),
              ),
            ),
            if (quitadas > 0)
              BotaoDeTexto(
                rotulo: 'Quitadas · $quitadas →',
                cor: cores.textoSecundario,
                aoTocar: aoAbrirQuitadas!,
              ),
          ],
        ),
      ),
      for (final quem in comAberta) _linhaDe(quem),
      const _SoAcompanho(),
    ];
  }

  Widget _linhaDe(QuemEmprestou quem) => LinhaDeDevedor(
    nome: quem.nome,
    inicial: quem.inicial,
    valorFormatado: quem.totalAbertoFormatado,
    prazo: prazoDaLinha(
      diasDeAtraso: quem.diasDeAtraso,
      diasParaVencer: quem.diasParaVencer,
      // O desenho não troca o prazo por "N% pago" aqui: quem deve lê o prazo.
      pagouAlgo: false,
      percentualPago: quem.percentualPago,
      hoje: hoje!,
    ),
    apoio: '${_dividas(_abertas(quem).length)} · falta pagar',
    aoTocar: () => aoAbrirQuemEmprestou!(quem.id),
  );

  /// `50a` — a busca pelo nome da conta de quem emprestou, com as quitadas: quem só tem
  /// quitadas aparece na linha de "Quitadas".
  List<Widget> _resultado(BuildContext context, List<QuemEmprestou> quem) {
    final alvo = _semAcento(busca);
    final achados = [
      for (final q in quem)
        if (_semAcento(q.nome).contains(alvo)) q,
    ];
    final soQuitadas = [
      for (final q in achados)
        if (_abertas(q).isEmpty) q,
    ];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
        child: LinhaDaBusca(termo: busca, aoLimpar: aoLimparBusca),
      ),
      if (achados.isEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, Medidas.espaco16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ninguém com "$busca"', style: Tipos.tituloDaLista),
              const SizedBox(height: Medidas.espaco8),
              BotaoDeTexto(rotulo: 'Mostrar todo mundo', aoTocar: aoLimparBusca),
            ],
          ),
        ),
      for (final q in achados)
        if (_abertas(q).isNotEmpty) _linhaDe(q),
      if (soQuitadas.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
          child: Text('Quitadas', style: Tipos.tituloDaLista.copyWith(color: context.cores.texto)),
        ),
        for (final q in soQuitadas)
          Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: _linhaQuitadaDe(q)),
      ],
    ];
  }

  /// `50f` — sem nada em aberto, as quitadas aparecem direto: esconder deixaria a tela vazia.
  List<Widget> _soQuitadas(BuildContext context, List<QuemEmprestou> quem) {
    final cores = context.cores;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
        child: Text('Quitadas', style: Tipos.tituloDaLista.copyWith(color: cores.texto)),
      ),
      for (final q in quem)
        Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: _linhaQuitadaDe(q)),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
        child: Text(
          'Elas continuam aqui enquanto você acompanhar quem te emprestou.',
          style: Tipos.fraseDoRecorte.copyWith(color: cores.textoSecundario),
          textAlign: TextAlign.center,
        ),
      ),
    ];
  }

  /// `50f` — "2 dívidas · 4 pagamentos · quitadas em 28/10": a contagem de pagamentos nunca some,
  /// porque toda quitação gera pelo menos um.
  Widget _linhaQuitadaDe(QuemEmprestou q) {
    final quitadas = _quitadas(q);
    final pagamentos = quitadas.fold(0, (soma, d) => soma + d.pagamentos.length);
    return _LinhaQuitada(
      nome: q.nome,
      valorFormatado: q.totalPagoFormatado,
      contexto: switch (quitadas) {
        [final uma] => _contextoDaQuitada(uma),
        final todas => [
          _dividas(todas.length),
          // Duas ou mais quitadas têm pelo menos dois pagamentos: o plural basta.
          '$pagamentos pagamentos',
          if (_ultimaQuitacao(todas) case final quando?) 'quitadas em ${_diaEMes(quando)}',
        ].join(' · '),
      },
      aoTocar: () => aoAbrirQuemEmprestou!(q.id),
    );
  }

  DateTime? _ultimaQuitacao(List<DividaAcompanhada> quitadas) {
    DateTime? ultima;
    for (final d in quitadas) {
      final quando = d.quitadaEm;
      if (quando != null && (ultima == null || quando.isAfter(ultima))) ultima = quando;
    }
    return ultima;
  }
}

/// O herói de "Eu devo": conta dívidas, não soma dinheiro (t51).
class _Heroi extends StatelessWidget {
  const _Heroi({
    this.rotulo = 'Acompanho · anotado por quem me emprestou',
    this.contagem,
    this.partes = const [],
    this.frase,
    this.apoio,
  });

  final String rotulo;
  final String? contagem;
  final List<String> partes;
  final String? frase;
  final String? apoio;

  @override
  Widget build(BuildContext context) {
    final branco = Tipos.contaSobreVerde.copyWith(color: CoresDaMarca.sobreVerde);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rotulo, style: Tipos.rotuloSobreVerde.copyWith(color: CoresDaMarca.apoioSobreVerde)),
        const SizedBox(height: 6),
        if (contagem case final contagem?) ...[
          Text(contagem, style: Tipos.contagemDoEuDevo.copyWith(color: CoresDaMarca.sobreVerde)),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                for (final (i, parte) in partes.indexed) ...[
                  if (i > 0)
                    TextSpan(
                      text: '   ·   ',
                      style: branco.copyWith(color: CoresDaMarca.sobreVerde.withValues(alpha: 0.6)),
                    ),
                  TextSpan(text: parte),
                ],
              ],
            ),
            style: branco,
          ),
        ],
        if (frase case final frase?)
          Text(frase, style: Tipos.fraseDoEuDevo.copyWith(color: CoresDaMarca.sobreVerde)),
        if (apoio case final apoio?) ...[
          const SizedBox(height: 6),
          Text(apoio, style: branco.copyWith(color: CoresDaMarca.apoioSobreVerde)),
        ],
      ],
    );
  }
}

/// A folha branca que sobe sobre o verde, com a alça.
class _Folha extends StatelessWidget {
  const _Folha({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      decoration: BoxDecoration(
        color: cores.folha,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 5,
            decoration: BoxDecoration(
              color: cores.contorno,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.only(bottom: 16), children: children),
          ),
        ],
      ),
    );
  }
}

/// `50a` — o cadeado no fim da lista: por que não há botão nenhum.
class _SoAcompanho extends StatelessWidget {
  const _SoAcompanho();

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: cores.superficieApoio,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icones.soLeitura.desenho, size: 18, color: cores.textoSecundario),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Aqui você só acompanha. Quem anota as dívidas e os pagamentos é quem te '
                'emprestou.',
                style: Tipos.textoDaQuitacao.copyWith(color: cores.textoDeApoio),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `50g` — o vínculo acabou do outro lado. O texto é o mesmo para os três motivos.
class _AvisoDeFim extends StatelessWidget {
  const _AvisoDeFim({required this.aviso, required this.aoDispensar});

  final AvisoDeFimLido aviso;
  final VoidCallback aoDispensar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final corpo = Tipos.avisoDaConfirmacao.copyWith(fontSize: 14, color: cores.texto);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        decoration: BoxDecoration(
          color: cores.superficieApoio,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icones.informacao.desenho, size: 20, color: cores.textoSecundario),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: 'Você não acompanha mais as dívidas de ',
                  children: [
                    TextSpan(
                      text: aviso.nome,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const TextSpan(
                      text: '. Quem anotava parou de compartilhar ou não usa mais o Me Deve.',
                    ),
                  ],
                ),
                style: corpo,
              ),
            ),
            AlvoDeToque(
              aoTocar: aoDispensar,
              rotuloSemantico: 'Fechar o aviso',
              child: Icon(Icones.fechar.desenho, size: 18, color: cores.textoSecundario),
            ),
          ],
        ),
      ),
    );
  }
}

/// `50f`/`50i` — uma quitada como linha, com fio: ✓ no disco verde, valor verde, sem barra.
class _LinhaQuitada extends StatelessWidget {
  const _LinhaQuitada({
    required this.nome,
    required this.valorFormatado,
    required this.contexto,
    this.aoTocar,
  });

  final String nome;
  final String valorFormatado;
  final String contexto;

  /// Nulo no detalhe (`50b`), onde a linha não leva a lugar nenhum.
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final linha = Container(
      padding: const EdgeInsets.symmetric(vertical: Medidas.espaco12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: cores.divisorDaLista)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: cores.containerVerde, shape: BoxShape.circle),
            child: Icon(Icones.confirmado.desenho, size: 18, color: cores.acaoEscura),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        nome,
                        style: Tipos.nomeDaLinha.copyWith(color: cores.texto),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: Medidas.espaco12),
                    ValorGrande(
                      formatado: valorFormatado,
                      tamanho: 17,
                      peso: FontWeight.w600,
                      cor: cores.acao,
                      proporcaoDosCentavos: 0.67,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(contexto, style: Tipos.minimo.copyWith(color: cores.textoSecundario)),
              ],
            ),
          ),
        ],
      ),
    );
    final aoTocar = this.aoTocar;
    return Semantics(
      container: true,
      button: aoTocar != null,
      label: '$nome, $valorFormatado, $contexto',
      excludeSemantics: true,
      onTap: aoTocar,
      child: aoTocar == null ? linha : InkWell(onTap: aoTocar, child: linha),
    );
  }
}

/// `50e` — quem nunca foi convidado: a feature em uma frase.
class _Vazio extends StatelessWidget {
  const _Vazio({required this.aoVerNotificacoes});

  final VoidCallback aoVerNotificacoes;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Padding(
      padding: const EdgeInsets.fromLTRB(44, 80, 44, 60),
      child: Column(
        children: [
          Icon(Icones.acompanhar.desenho, size: 44, color: cores.acao),
          const SizedBox(height: 10),
          Text(
            'Ninguém compartilhou dívidas com você',
            style: Tipos.tituloSecao,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          Text(
            'Quando alguém que te emprestou te convidar, as dívidas que forem anotadas aparecem '
            'aqui. Você só acompanha, sem anotar nada.',
            style: Tipos.corpoLongo.copyWith(color: cores.textoSecundario),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          BotaoDeTexto(rotulo: 'Ver notificações', cor: cores.acao, aoTocar: aoVerNotificacoes),
        ],
      ),
    );
  }
}

/// `50b`, `50c` e `50h` — o detalhe de quem emprestou, só para ver.
class FluxoDoAcompanhado extends ConsumerStatefulWidget {
  const FluxoDoAcompanhado({required this.quemEmprestouId, required this.hoje, super.key});

  final String quemEmprestouId;
  final DateTime hoje;

  @override
  ConsumerState<FluxoDoAcompanhado> createState() => _FluxoDoAcompanhadoState();
}

class _FluxoDoAcompanhadoState extends ConsumerState<FluxoDoAcompanhado> {
  /// `50h` — "com a tela aberta": quem volta ao app no detalhe relê, e o vínculo que acabou no
  /// meio tempo tira os valores da tela.
  late final AppLifecycleListener _vigia;

  @override
  void dispose() {
    _vigia.dispose();
    super.dispose();
  }

  QuemEmprestou? _quem;
  bool _acabou = false;
  FalhaNaTela? _falha;
  int _falhasSeguidas = 0;
  String? _aberta;

  @override
  void initState() {
    super.initState();
    _vigia = AppLifecycleListener(onResume: () => unawaited(_ler()));
    unawaited(_ler());
  }

  Future<void> _ler() async {
    setState(() => _falha = null);
    try {
      final lidos = await chamarApi(
        ref,
        () => ref.read(acompanhamentoApiProvider).listarAcompanhamentos(),
      );
      if (!mounted) return;
      final quem = [
        for (final q in lidos?.quemEmprestou ?? const <QuemEmprestou>[])
          if (q.id == widget.quemEmprestouId) q,
      ];
      setState(() {
        // `50h` — o último vínculo acabou: os valores não continuam visíveis em cache.
        _quem = quem.firstOrNull;
        _acabou = quem.isEmpty;
        _falhasSeguidas = 0;
      });
    } catch (bruto) {
      if (!mounted) return;
      setState(() {
        _falha = FalhaNaTela.de(bruto);
        _falhasSeguidas++;
      });
    }
  }

  Future<void> _abrirMenu(QuemEmprestou quem) async {
    await abrirSheet<void>(
      context,
      // `50d` — a folha do `47h`, com o mesmo cabeçalho e uma linha só: quem deve não edita nada.
      (contexto) => MenuDoDevedor(
        nome: quem.nome,
        inicial: quem.inicial,
        resumo: 'você deve ${quem.totalAbertoFormatado}',
        status: statusDoTexto(quem.status),
        itens: [
          // Em cinza, como as linhas do `4e`: o vermelho fica para o botão da confirmação.
          ItemDeMenu(
            titulo: 'Parar de acompanhar',
            descricao: 'você deixa de ver estas dívidas',
            icone: Icones.naoVe.desenho,
            neutro: true,
            aoTocar: () {
              Navigator.of(contexto).pop();
              unawaited(_parar(quem));
            },
          ),
        ],
      ),
    );
  }

  /// `50c` — encerra todos os vínculos com aquela conta (RN-199), e Marina fica sabendo.
  Future<void> _parar(QuemEmprestou quem) async {
    final primeiro = quem.nome.split(' ').first;
    final confirmou = await abrirSheet<bool>(
      context,
      (contexto) => ConfirmacaoDestrutiva(
        titulo: 'Parar de acompanhar ${quem.nome}?',
        mensagem:
            'Você deixa de ver todas as dívidas que $primeiro anota pra você. Nada é apagado, e '
            '$primeiro vai ver que você não acompanha mais. Pra voltar, é preciso um convite novo.',
        rotuloDaAcao: 'Parar de acompanhar',
        aoConfirmar: () => Navigator.of(contexto).pop(true),
        aoCancelar: () => Navigator.of(contexto).pop(false),
      ),
    );
    if (confirmou != true || !mounted) return;
    try {
      await chamarApi(ref, () => ref.read(acompanhamentoApiProvider).pararDeAcompanhar(quem.id));
      if (!mounted) return;
      ref.read(avisosProvider).mostrar(context, 'Você não acompanha mais ${quem.nome}');
      Navigator.of(context).pop();
    } catch (bruto) {
      if (!mounted) return;
      // Quem emprestou pode ter encerrado antes: relida, a tela vira `50h` em vez de um aviso.
      await _ler();
      if (!mounted || _acabou) return;
      ref.read(avisosProvider).mostrar(context, FalhaNaTela.de(bruto).mensagem);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_falha case final falha?) {
      return TelaDeErro(
        semInternet: falha.semInternet,
        falhasSeguidas: _falhasSeguidas,
        aoTentarDeNovo: () => unawaited(_ler()),
        aoFalarComSuporte: () => abrirSuporte(ref),
      );
    }
    if (_acabou) {
      return TelaDoAcompanhamentoEncerrado(aoVoltar: () => Navigator.of(context).pop());
    }
    return TelaDoAcompanhado(
      quem: _quem,
      hoje: widget.hoje,
      aberta: _aberta,
      aoTocarDivida: (id) => setState(() => _aberta = _aberta == id ? null : id),
      aoVoltar: () => Navigator.of(context).pop(),
      aoAbrirMenu: () {
        if (_quem case final quem?) unawaited(_abrirMenu(quem));
      },
    );
  }
}

/// "2 dívidas · 1 atrasada".
String _resumo(QuemEmprestou quem) {
  final n = _abertas(quem).length;
  final atrasadas = quem.quantidadeAtrasadas;
  if (n == 0) return _dividas(quem.dividas.length);
  return atrasadas == 0
      ? _dividas(n)
      : '${_dividas(n)} · ${atrasadas == 1 ? '1 atrasada' : '$atrasadas atrasadas'}';
}

/// `50b` — o detalhe de quem emprestou (`27b`/`7b`), peça por peça, na voz de quem deve e sem o
/// rodapé de ações. Como no `47j`, só a barra de topo fica fixa.
class TelaDoAcompanhado extends StatelessWidget {
  const TelaDoAcompanhado({
    required this.quem,
    required this.hoje,
    required this.aoTocarDivida,
    required this.aoVoltar,
    required this.aoAbrirMenu,
    this.aberta,
    super.key,
  });

  /// Nulo enquanto carrega.
  final QuemEmprestou? quem;
  final DateTime hoje;
  final String? aberta;
  final ValueChanged<String> aoTocarDivida;
  final VoidCallback aoVoltar;
  final VoidCallback aoAbrirMenu;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final quem = this.quem;
    return Scaffold(
      backgroundColor: cores.fundo,
      body: SafeArea(
        child: quem == null
            ? ListView(
                padding: const EdgeInsets.all(20),
                children: const [EsqueletoDeCard(), SizedBox(height: 12), EsqueletoDeCard()],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    // Os 10 do `27b`: a linha do cabeçalho mede 48 para o alvo de toque.
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: CabecalhoDoDevedor(
                      nome: quem.nome,
                      inicial: quem.inicial,
                      resumo: _resumo(quem),
                      status: statusDoTexto(quem.status),
                      aoVoltar: aoVoltar,
                      aoAbrirMenu: aoAbrirMenu,
                    ),
                  ),
                  Expanded(
                    child: Stack(
                      children: [
                        ListView(
                          // No fim, 48 livres: o degradê não cobre o último item.
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 48),
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: _SeloSoLeitura(primeiroNome: quem.nome.split(' ').first),
                            ),
                            const SizedBox(height: Medidas.espaco12),
                            _saldo(quem),
                            if (_abertas(quem) case final abertas when abertas.isNotEmpty) ...[
                              const SizedBox(height: Medidas.espaco12),
                              Text('Dívidas (${abertas.length})', style: Tipos.tituloDaLista),
                              for (final divida in abertas) ...[
                                const SizedBox(height: Medidas.espaco8),
                                _divida(divida, quem.dividas),
                              ],
                              const SizedBox(height: Medidas.espaco8),
                              Text(
                                'Toque numa dívida para ver os pagamentos dela',
                                style: Tipos.minimo.copyWith(color: cores.textoSecundario),
                              ),
                            ],
                            if (_quitadas(quem) case final quitadas when quitadas.isNotEmpty) ...[
                              const SizedBox(height: 18),
                              const RotuloDeBloco(texto: 'QUITADAS'),
                              for (final divida in quitadas) ...[
                                const SizedBox(height: Medidas.espaco8),
                                // O título já diz "Peguei…": a linha de baixo traz só o resto.
                                _LinhaQuitada(
                                  nome: _tituloDe(divida, quem.dividas),
                                  valorFormatado: divida.valorFormatado,
                                  contexto: _contextoDaQuitada(divida, comOQuePeguei: false),
                                ),
                              ],
                            ],
                          ],
                        ),
                        // `47j` — o degradê no fim avisa que há mais embaixo.
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: 48,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [cores.fundo.withValues(alpha: 0), cores.fundo],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// O cartão de saldo do `27b`, na voz de quem deve.
  Widget _saldo(QuemEmprestou quem) => CartaoDeSaldo(
    rotulo: 'Falta pagar no total',
    respiroDaBarra: 14,
    valorFormatado: quem.totalAbertoFormatado,
    centavos: quem.totalAbertoCentavos,
    percentual: quem.percentualPago,
    status: statusDoTexto(quem.status),
    linhas: [
      (
        rotulo: 'Já paguei (${quem.percentualPago}%)',
        valor: quem.totalPagoFormatado,
        destaque: true,
      ),
      (rotulo: 'Peguei', valor: quem.totalEmprestadoFormatado, destaque: false),
    ],
    rotuloDaBarra:
        'Já paguei ${quem.totalPagoFormatado} de ${quem.totalEmprestadoFormatado}, '
        '${quem.percentualPago} por cento',
  );

  /// O cartão do `7b`: as datas estão no título ("em 02/06") e na linha de baixo ("era pra 15/08").
  Widget _divida(DividaAcompanhada divida, List<DividaAcompanhada> todas) {
    final status = statusDoTexto(divida.status);
    final dias = divida.diasDeAtraso;
    final prazo = divida.venceEm;
    return LinhaDeDivida(
      titulo: _tituloDe(divida, todas),
      valorFormatado: divida.saldoFormatado,
      datas: prazo == null ? 'sem prazo' : 'era pra ${_diaEMes(prazo)}',
      textoDeStatus: switch (status) {
        StatusVisual.atrasada => dias == 1 ? 'atrasada há 1 dia' : 'atrasada há $dias dias',
        // Só as abertas chegam aqui: as quitadas vão para "QUITADAS".
        _ => 'em dia',
      },
      percentual: divida.percentualPago,
      status: status,
      aberta: aberta == divida.id,
      pagamentos: _pagamentos(divida),
      aoTocar: () => aoTocarDivida(divida.id),
    );
  }

  /// "28/09 · sobrou R$ 300,00": o saldo depois de cada pagamento, do mais antigo ao mais novo.
  List<PagamentoDaDivida> _pagamentos(DividaAcompanhada divida) {
    // A API manda do mais novo para o mais antigo.
    var saldo = divida.valorCentavos;
    final sobrou = <String>[];
    for (final p in divida.pagamentos.reversed) {
      saldo -= p.valorCentavos;
      sobrou.add(formatarDinheiro(saldo));
    }
    final emOrdem = sobrou.reversed.toList();
    return [
      for (final (i, p) in divida.pagamentos.indexed)
        (
          valor: p.valorFormatado,
          detalhe: '${_diaEMes(p.pagoEm)} · sobrou ${emOrdem[i]}',
          aoDesfazer: null,
          realce: false,
          chave: null,
        ),
    ];
  }
}

/// "Só acompanho · quem anota é Marina": por que não há botão nenhum.
class _SeloSoLeitura extends StatelessWidget {
  const _SeloSoLeitura({required this.primeiroNome});

  final String primeiroNome;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: cores.superficieApoio,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icones.soLeitura.desenho, size: 14, color: cores.textoSecundario),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Só acompanho · quem anota é $primeiroNome',
              style: Tipos.minimoForte.copyWith(color: cores.textoDeApoio),
            ),
          ),
        ],
      ),
    );
  }
}

/// `50h` — o último vínculo acabou com a tela aberta: o conteúdo dá lugar a isto.
class TelaDoAcompanhamentoEncerrado extends StatelessWidget {
  const TelaDoAcompanhamentoEncerrado({required this.aoVoltar, super.key});

  final VoidCallback aoVoltar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Scaffold(
      backgroundColor: cores.superficie,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: BotaoVoltar(aoTocar: aoVoltar, circular: true),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(36, 0, 36, 80),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: cores.superficieApoio,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icones.naoVe.desenho, size: 34, color: cores.textoSecundario),
                    ),
                    const SizedBox(height: Medidas.espaco12),
                    Text(
                      'Você não acompanha mais estas dívidas',
                      style: Tipos.tituloDoConvite,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: Medidas.espaco12),
                    Text(
                      'Quem anotava parou de compartilhar ou não usa mais o Me Deve.',
                      style: Tipos.corpoLongo.copyWith(color: cores.textoSecundario),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: BotaoMeDeve.primario(
                rotulo: 'Voltar pra Eu devo',
                altura: 54,
                rotuloForte: true,
                aoTocar: aoVoltar,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `50i` — as quitadas, agrupadas por mês, na voz de quem deve. Sem total em dinheiro (t51).
class TelaQuitadasDoEuDevo extends StatelessWidget {
  const TelaQuitadasDoEuDevo({
    required this.quemEmprestou,
    required this.hoje,
    required this.aoAbrirQuemEmprestou,
    required this.aoVoltar,
    super.key,
  });

  final List<QuemEmprestou> quemEmprestou;
  final DateTime hoje;
  final ValueChanged<String> aoAbrirQuemEmprestou;
  final VoidCallback aoVoltar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final quitadas = [
      for (final q in quemEmprestou)
        for (final d in _quitadas(q)) (quem: q, divida: d),
    ]..sort((a, b) => (b.divida.quitadaEm ?? hoje).compareTo(a.divida.quitadaEm ?? hoje));
    final itens = <Widget>[];
    String? mesAberto;
    for (final (:quem, :divida) in quitadas) {
      final data = divida.quitadaEm ?? hoje;
      final nome = nomeDoMes(data.month);
      final mes = (data.year == hoje.year ? nome : '$nome de ${data.year}').toUpperCase();
      if (mes != mesAberto) {
        itens
          ..add(SizedBox(height: mesAberto == null ? 14 : 18))
          ..add(MesDaLista(texto: mes))
          ..add(const SizedBox(height: 4));
        mesAberto = mes;
      }
      itens.add(
        _LinhaQuitada(
          nome: quem.nome,
          valorFormatado: divida.valorFormatado,
          contexto: _contextoDaQuitada(divida),
          aoTocar: () => aoAbrirQuemEmprestou(quem.id),
        ),
      );
    }
    return Scaffold(
      // `50i` — branco, com linhas, como "Eu devo".
      backgroundColor: cores.superficie,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          children: [
            CabecalhoDeTela(titulo: 'Quitadas', aoVoltar: aoVoltar),
            const SizedBox(height: 18),
            Text(
              'Dívidas que quem te emprestou marcou como pagas. As que ainda estão em aberto '
              'ficam em "Eu devo".',
              style: Tipos.corpoLongo.copyWith(color: cores.textoSecundario),
            ),
            ...itens,
          ],
        ),
      ),
    );
  }
}
