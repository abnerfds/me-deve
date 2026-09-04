import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:medeve_api/api.dart';

import '../../design/componentes/orbe_do_teo.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/resumo.dart' as componentes;
import '../../design/componentes/teo.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../inicio/tela_inicio.dart';

/// `3b` — a conversa com o Téo, e com ela `4b`, `4c`, `4d` e o cabeçalho sem Pro de `12c`.
///
/// A tela só desenha o que o servidor mandou: cada bloco vira um card. Nenhuma regra de negócio
/// mora aqui — nem a de duas fases, que é decidida no servidor (RN-171).
class TelaDaConversa extends StatefulWidget {
  const TelaDaConversa({
    required this.estado,
    required this.mensagens,
    required this.aoEnviar,
    required this.aoFalar,
    required this.aoVoltar,
    required this.aoTentarDeNovo,
    required this.aoDesfazer,
    required this.aoConfirmarProposta,
    required this.aoCancelarProposta,
    required this.aoCobrarNoWhatsApp,
    required this.aoVerDetalhe,
    required this.aoVerResumo,
    required this.aoCompartilharMes,
    this.pro = false,
    this.comandosGratisRestantes,
    this.comandosGratisPorDia = 3,
    this.aoAssinar,
    this.enviando = false,
    this.microfoneDisponivel = true,
    this.semInternet = false,
    this.falhasSeguidas = 0,
    this.estadoDoTeo = EstadoDoTeo.repouso,
    this.aoTerminarAReacao,
    this.falaQueChega,
    this.aoTerminarDeFalar,
    this.aoFicarQuieto,
    this.aoFalarComSuporte,
    super.key,
  });

  final EstadoDoInicio estado;
  final List<MensagemDaConversa> mensagens;

  final ValueChanged<String> aoEnviar;
  final VoidCallback aoFalar;
  final VoidCallback aoVoltar;
  final VoidCallback aoTentarDeNovo;

  /// RN-173 — o "Desfazer" do card verde é o mesmo journal das telas.
  final ValueChanged<String> aoDesfazer;

  /// A segunda fase (RN-171): só o toque executa.
  final ValueChanged<String> aoConfirmarProposta;
  final ValueChanged<String> aoCancelarProposta;

  final ValueChanged<DevedorNaLista> aoCobrarNoWhatsApp;
  final ValueChanged<DevedorNaLista> aoVerDetalhe;
  final VoidCallback aoVerResumo;

  /// `4d` — o "Compartilhar" do card verde busca o PDF do mês e abre a folha do sistema.
  final ValueChanged<MesExportado> aoCompartilharMes;

  final bool pro;

  /// `12c` — o contador substitui o "incluído no Pro" em quem ainda não assina.
  final int? comandosGratisRestantes;

  /// A cota do dia, dita pelo servidor (RN-144).
  final int comandosGratisPorDia;
  final VoidCallback? aoAssinar;

  final bool enviando;
  final bool microfoneDisponivel;
  final bool semInternet;
  final int falhasSeguidas;

  /// `t15` — o momento do Téo, desenhado no orbe do cabeçalho.
  final EstadoDoTeo estadoDoTeo;

  /// Uma reação de evento acabou (`15g`, `15h`, `15i`).
  final VoidCallback? aoTerminarAReacao;

  /// `15f` — o id da fala que acabou de chegar e ainda aparece palavra por palavra.
  final String? falaQueChega;

  /// Essa fala terminou de aparecer.
  final VoidCallback? aoTerminarDeFalar;

  /// `15k` — o usuário está digitando ou rolando, e o Téo deve parar.
  final ValueChanged<bool>? aoFicarQuieto;
  final VoidCallback? aoFalarComSuporte;

  @override
  State<TelaDaConversa> createState() => _TelaDaConversaState();
}

class _TelaDaConversaState extends State<TelaDaConversa> {
  final _texto = TextEditingController();
  final _rolagem = ScrollController();

  @override
  void initState() {
    super.initState();
    // Quem abre a conversa quer ver o fim dela, não o começo.
    _irParaOFim();
  }

  @override
  void didUpdateWidget(TelaDaConversa anterior) {
    super.didUpdateWidget(anterior);
    // `3b` — a conversa fica ancorada embaixo: a resposta nova nasce colada na barra de
    // escrever, e não fora da tela. Depois da dobra, sem isto ninguém via o que o Téo
    // respondeu sem rolar à mão.
    //
    // O histórico chegando conta tanto quanto uma resposta nova: entrar na conversa e cair no
    // topo, na mensagem mais velha, é o mesmo defeito visto de outro ângulo.
    //
    // A contagem sozinha não bastava: o fluxo entregava sempre a **mesma** lista, então
    // `anterior.mensagens` e `widget.mensagens` eram o mesmo objeto e os dois comprimentos
    // nunca diferiam. Hoje ele entrega uma cópia a cada quadro, e a comparação volta a valer.
    if (widget.mensagens.length != anterior.mensagens.length ||
        widget.estado != anterior.estado ||
        widget.falaQueChega != anterior.falaQueChega) {
      _irParaOFim();
    }
  }

  /// Quantos quadros o fim continua sendo perseguido depois que a mensagem entra.
  ///
  /// Um pulo só não bastava: no quadro em que a mensagem nasce a lista ainda não tem a altura
  /// final — os cards do bloco chegam junto e a fala do Téo cresce palavra por palavra
  /// (`15f`) por até 2,5s. O pulo pousava numa extensão que logo aumentava, e a resposta
  /// terminava fora da tela.
  static const _quadrosAtePararDePerseguir = 8;

  /// Uma perseguição por vez: duas cadeias em paralelo brigariam pelo mesmo controlador.
  bool _perseguindoOFim = false;

  void _irParaOFim({int tentativa = 0}) {
    if (tentativa == 0 && _perseguindoOFim) return;
    _perseguindoOFim = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_rolagem.hasClients) {
        _perseguindoOFim = false;
        return;
      }

      // Se a pessoa começou a rolar, a vontade dela vence: ninguém quer ser puxado de volta
      // para o fim no meio de uma leitura.
      if (_rolagem.position.userScrollDirection != ScrollDirection.idle) {
        _perseguindoOFim = false;
        return;
      }

      final fim = _rolagem.position.maxScrollExtent;
      if (_rolagem.position.pixels != fim) _rolagem.jumpTo(fim);

      // Enquanto a fala aparece, o fim se move a cada quadro; depois dela, alguns quadros
      // bastam para o layout assentar.
      final crescendo = widget.falaQueChega != null;
      if (crescendo || tentativa < _quadrosAtePararDePerseguir) {
        _irParaOFim(tentativa: tentativa + 1);
        return;
      }
      _perseguindoOFim = false;
    });
  }

  @override
  void dispose() {
    _texto.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  void _enviar() {
    final texto = _texto.text.trim();
    if (texto.isEmpty || widget.enviando) return;
    _texto.clear();
    widget.aoEnviar(texto);
  }

  String get _situacao {
    final restantes = widget.comandosGratisRestantes;
    if (widget.pro || restantes == null) return 'incluído no Pro';
    final usados = widget.comandosGratisPorDia - restantes;
    return '$usados de ${widget.comandosGratisPorDia} comandos grátis hoje';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.estado == EstadoDoInicio.erro) {
      return TelaDeErro(
        semInternet: widget.semInternet,
        falhasSeguidas: widget.falhasSeguidas,
        aoTentarDeNovo: widget.aoTentarDeNovo,
        aoFalarComSuporte: widget.aoFalarComSuporte,
      );
    }

    return Scaffold(
      backgroundColor: context.cores.superficie,
      body: SafeArea(
        child: Column(
          children: [
            CabecalhoDoTeo(
              situacao: _situacao,
              situacaoNeutra: !widget.pro && widget.comandosGratisRestantes != null,
              aoVoltar: widget.aoVoltar,
              aoAssinar: widget.pro ? null : widget.aoAssinar,
              estadoDoTeo: widget.estadoDoTeo,
              aoTerminarAReacao: widget.aoTerminarAReacao,
            ),
            // `15k` — o Téo não se move enquanto o usuário digita ou rola: movimento periférico
            // atrapalha a leitura, e é durante a rolagem que se leem os valores.
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: _aoRolar,
                child: _miolo(),
              ),
            ),
            // O campo com foco quer dizer teclado aberto e olhos na escrita: o Téo para
            // (`15k`). `skipTraversal` mantém a travessia de TAB como estava — isto observa
            // o foco dos filhos, não é uma parada a mais.
            Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (temFoco) => widget.aoFicarQuieto?.call(temFoco),
              child: CampoDaConversa(
                controlador: _texto,
                aoEnviar: _enviar,
                aoFalar: widget.aoFalar,
                microfoneDisponivel: widget.microfoneDisponivel,
                enviando: widget.enviando,
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _aoRolar(ScrollNotification aviso) {
    if (aviso is ScrollStartNotification) widget.aoFicarQuieto?.call(true);
    if (aviso is ScrollEndNotification) widget.aoFicarQuieto?.call(false);
    return false;
  }

  Widget _miolo() {
    if (widget.estado == EstadoDoInicio.carregando) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        children: const [
          EsqueletoDeCard(),
          SizedBox(height: Medidas.espaco12),
          EsqueletoDeCard(),
        ],
      );
    }

    if (widget.mensagens.isEmpty) {
      return _primeiraVez();
    }

    return ListView.separated(
      controller: _rolagem,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      itemCount: widget.mensagens.length,
      separatorBuilder: (_, __) => const SizedBox(height: Medidas.espaco12),
      itemBuilder: (contexto, indice) => _mensagem(widget.mensagens[indice]),
    );
  }

  /// Conversa vazia: a frase que ensina o primeiro comando, sem parecer erro.
  Widget _primeiraVez() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      children: [
        RespostaDoTeoNaConversa(
          filhos: [
            const BalaoDoTeo(
              texto:
                  'Oi! Diga o que aconteceu — por exemplo: '
                  '"Anota que o Carlos pagou 100".',
            ),
          ],
        ),
      ],
    );
  }

  Widget _mensagem(MensagemDaConversa mensagem) {
    if (mensagem.papel == 'usuario') {
      return BalaoDaPessoa(texto: mensagem.texto);
    }

    // `4d` — quando a resposta vem com o resumo do mês, o valor no balão é a resposta em si, e
    // o desenho o pinta de verde. Nas outras (`3b`), o mesmo negrito sai em preto.
    final comResumo = mensagem.blocos.any((b) => b.tipo == 'resumo');
    return RespostaDoTeoNaConversa(
      larga: mensagem.blocos.any((b) => b.tipo != 'devedor'),
      // `4b` — a proposta tem largura própria e para nos 252 do desenho; o gráfico e a
      // confirmação preenchem o teto.
      aoConteudo: mensagem.blocos.every((b) => b.tipo == 'proposta'),
      filhos: [
        if (mensagem.texto.isNotEmpty)
          BalaoDoTeo(
            texto: mensagem.texto,
            valorEmDestaque: comResumo,
            chegando: mensagem.id == widget.falaQueChega,
            aoTerminar: widget.aoTerminarDeFalar,
          ),
        for (final bloco in mensagem.blocos) ..._bloco(bloco),
      ],
    );
  }

  /// O card verde e a ação da direita, que muda com o caso.
  ///
  /// Quem traz devedor veio de uma criação e leva à pessoa na lista (`4b`); quem traz mês veio
  /// de uma exportação e compartilha o PDF (`4d`); o resto é o que dá para desfazer (RN-173).
  Widget _feito(BlocoDaConversa bloco) {
    final devedor = bloco.devedor;
    if (devedor != null) {
      return FeitoNaConversa(
        titulo: bloco.titulo ?? '',
        detalhe: bloco.detalhe ?? '',
        rotuloDaAcao: bloco.rotuloDaAcao,
        aoTocarNaAcao: () => widget.aoVerDetalhe(devedor),
      );
    }
    final exportacao = bloco.exportacao;
    if (exportacao != null) {
      return FeitoNaConversa(
        titulo: bloco.titulo ?? '',
        detalhe: bloco.detalhe ?? '',
        rotuloDaAcao: bloco.rotuloDaAcao,
        aoTocarNaAcao: () => widget.aoCompartilharMes(exportacao),
      );
    }
    final journalId = bloco.journalId;
    return FeitoNaConversa(
      titulo: bloco.titulo ?? '',
      detalhe: bloco.detalhe ?? '',
      rotuloDaAcao: journalId == null ? null : 'Desfazer',
      aoTocarNaAcao: journalId == null ? null : () => widget.aoDesfazer(journalId),
    );
  }

  List<Widget> _bloco(BlocoDaConversa bloco) {
    switch (bloco.tipo) {
      case 'texto':
        return [BalaoDoTeo(texto: bloco.texto ?? '')];
      case 'devedor':
        return _devedor(bloco);
      case 'resumo':
        return _resumo(bloco);
      case 'feito':
        return [_feito(bloco)];
      case 'proposta':
        return _proposta(bloco);
      case 'confirmacao':
        return _confirmacao(bloco);
    }
    // Bloco de um tipo que este app ainda não conhece: melhor não desenhar nada do que
    // desenhar errado. O texto da resposta já explicou o que aconteceu.
    return const [];
  }

  List<Widget> _devedor(BlocoDaConversa bloco) {
    final devedor = bloco.devedor;
    if (devedor == null) return const [];

    return [
      DevedorNaConversa(
        nome: devedor.nome,
        inicial: devedor.inicial,
        saldo: devedor.saldoFormatado,
        percentualPago: devedor.percentualPago,
        atrasado: devedor.status == 'atrasada',
      ),
      AcoesDaConversa(
        chips: [
          ChipDaConversa(
            rotulo: 'Cobrar no WhatsApp',
            cor: context.cores.whatsapp,
            corDaBorda: context.cores.whatsapp,
            aoTocar: () => widget.aoCobrarNoWhatsApp(devedor),
          ),
          ChipDaConversa(rotulo: 'Ver detalhe', aoTocar: () => widget.aoVerDetalhe(devedor)),
        ],
      ),
    ];
  }

  List<Widget> _resumo(BlocoDaConversa bloco) {
    final resumo = bloco.resumo;
    if (resumo == null) return const [];

    return [
      componentes.GraficoDeMeses(
        compacto: true,
        // Os três últimos, e não os seis: `4d` desenha três colunas largas. O "últimos 6" é do
        // Resumo, onde a tela é a tela toda; aqui a resposta é sobre o mês e os vizinhos dele,
        // e seis colunas de 42dp deixavam os meses fracos em fio de tinta.
        meses: [
          for (final mes in resumo.grafico.sublist(max(0, resumo.grafico.length - 3)))
            componentes.MesDoGrafico(
              rotulo: mes.rotulo,
              valorFormatado: mes.recebidoFormatado,
              centavos: mes.recebidoCentavos,
              corrente: mes.rotulo == resumo.mesCorrente,
            ),
        ],
      ),
      AcoesDaConversa(
        chips: [ChipDaConversa(rotulo: 'Ver resumo completo', aoTocar: widget.aoVerResumo)],
      ),
    ];
  }

  /// O toque que executa a proposta, uma vez só.
  ///
  /// Enquanto a chamada está em voo o card continua na tela — e sem esta guarda dois toques
  /// rápidos mandavam duas confirmações (RN-171).
  VoidCallback? _umToqueSo(String id) =>
      widget.enviando ? null : () => widget.aoConfirmarProposta(id);

  List<Widget> _proposta(BlocoDaConversa bloco) {
    final id = bloco.propostaId;
    if (id == null) return const [];

    return [
      PropostaNaConversa(
        nome: bloco.detalhe ?? '',
        inicial: _inicial(bloco.detalhe ?? ''),
        nota: bloco.aviso,
        linhas: [
          for (final campo in bloco.campos)
            LinhaDaProposta(rotulo: campo.rotulo, valor: campo.valor, nota: campo.nota),
        ],
      ),
      AcoesDaConversa(
        chips: [
          ChipDaConversa(rotulo: 'Corrigir', aoTocar: () => widget.aoCancelarProposta(id)),
          ChipDaConversa(
            rotulo: bloco.rotuloDaAcao ?? 'Confirmar',
            cor: context.cores.acao,
            preenchido: true,
            aoTocar: _umToqueSo(id),
          ),
        ],
      ),
    ];
  }

  List<Widget> _confirmacao(BlocoDaConversa bloco) {
    final id = bloco.propostaId;
    if (id == null) return const [];

    return [
      ConfirmacaoNaConversa(titulo: bloco.titulo ?? '', aviso: bloco.aviso ?? ''),
      AcoesDaConversa(
        chips: [
          // `4c` — o "Cancelar" ao lado do destrutivo é o único com o texto em preto.
          ChipDaConversa(
            rotulo: 'Cancelar',
            cor: context.cores.texto,
            folgaLateral: 20,
            aoTocar: () => widget.aoCancelarProposta(id),
          ),
          ChipDaConversa(
            rotulo: bloco.rotuloDaAcao ?? 'Apagar',
            cor: context.cores.destrutiva,
            preenchido: true,
            folgaLateral: 20,
            aoTocar: _umToqueSo(id),
          ),
        ],
      ),
    ];
  }

  String _inicial(String nome) {
    final limpo = nome.trim();
    return limpo.isEmpty ? '?' : limpo[0].toUpperCase();
  }
}
