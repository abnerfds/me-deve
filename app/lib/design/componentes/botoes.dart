import 'package:flutter/material.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';

/// Anel de foco de `12d`: duplo — **branco colado no componente, verde por fora** — para ficar
/// visível sobre qualquer fundo, inclusive sobre o próprio verde do botão primário.
///
/// O desenho é `box-shadow: 0 0 0 3px #fff, 0 0 0 6px #197A34`: em CSS a primeira sombra é a de
/// dentro, e nenhuma das duas cobre o componente — elas só existem para fora da borda.
///
/// Por isso o anel é pintado como **contorno à frente** e não como sombra atrás. `BoxShadow` fica
/// atrás do filho, e o filho só esconde a sombra se ele mesmo pintar: dentro de um `Material`
/// colorido — que é onde 13 destes anéis moram — a cor está *acima* do anel e o filho é
/// transparente, então o branco de 3dp cobria o botão inteiro. Ao receber foco, o primário ficava
/// branco vazio, sem rótulo. `CustomPaint` desenha os dois traços fora dos limites do filho, sem
/// tocar no miolo e sem empurrar o layout: vizinho nenhum se mexe.
class AnelDeFoco extends StatelessWidget {
  const AnelDeFoco({required this.focado, required this.raio, required this.child, super.key});

  /// Envolve um componente tocável com o anel, cuidando também de escutar o foco (`12d`).
  ///
  /// `12d` pede o anel em **tudo** que recebe foco, não só nos botões: quem navega por teclado
  /// ou por controle precisa ver onde está.
  ///
  /// O `raio` é o do componente envolvido — um anel de canto 8 em volta de um botão redondo de
  /// 48 desenharia um quadrado arredondado em volta de um círculo.
  static Widget aoRedorDe({required double raio, required Widget child}) =>
      _ComAnelDeFoco(raio: raio, child: child);

  final bool focado;
  final double raio;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // O `CustomPaint` está **sempre** na árvore, e o que muda é só o pintor. Trocar a forma da
    // árvore quando o foco chega (`return child` sem foco, `CustomPaint` com foco) faz
    // `Widget.canUpdate` falhar: o Flutter desmonta a subárvore inteira e reinfla, destruindo o
    // `FocusNode` do `InkWell` que **acabou** de receber o foco. O foco caía de volta no escopo
    // da rota, o `onFocusChange(false)` nunca chegava e os anéis ficavam acesos, acumulando —
    // em `8c`, três acesos ao mesmo tempo, com o foco em nenhum deles.
    return CustomPaint(
      foregroundPainter: focado
          ? _PintorDoAnel(raio, context.cores.branco, context.cores.acao)
          : null,
      child: child,
    );
  }
}

/// Os dois traços de `12d`, desenhados para **fora** da borda do componente.
class _PintorDoAnel extends CustomPainter {
  const _PintorDoAnel(this.raio, this.interno, this.externo);

  final double raio;

  /// As duas cores do anel, recebidas prontas: um `CustomPainter` não tem `context`, e a paleta
  /// depende do tema.
  final Color interno;
  final Color externo;

  @override
  void paint(Canvas canvas, Size size) {
    // O traço de `Stroke` é centrado na linha, então cada anel é desenhado no meio da sua faixa:
    // o branco ocupa de 0 a 3 fora da borda (centro em 1,5), o verde de 3 a 6 (centro em 4,5).
    const largura = Medidas.anelDeFoco;
    _anel(canvas, size, interno, largura / 2);
    _anel(canvas, size, externo, largura + largura / 2);
  }

  void _anel(Canvas canvas, Size size, Color cor, double afastamento) {
    final caixa = Rect.fromLTWH(0, 0, size.width, size.height).inflate(afastamento);
    canvas.drawRRect(
      RRect.fromRectAndRadius(caixa, Radius.circular(raio + afastamento)),
      Paint()
        ..color = cor
        ..style = PaintingStyle.stroke
        ..strokeWidth = Medidas.anelDeFoco,
    );
  }

  @override
  bool shouldRepaint(_PintorDoAnel antigo) =>
      antigo.raio != raio || antigo.interno != interno || antigo.externo != externo;
}

/// O anel de `12d` com o `Focus` junto, para quem não tem estado próprio.
class _ComAnelDeFoco extends StatefulWidget {
  const _ComAnelDeFoco({required this.raio, required this.child});

  final double raio;
  final Widget child;

  @override
  State<_ComAnelDeFoco> createState() => _ComAnelDeFocoState();
}

class _ComAnelDeFocoState extends State<_ComAnelDeFoco> {
  bool _focado = false;

  /// O anel escuta o **foco primário**, e não o `hasFocus` de um `Focus` próprio.
  ///
  /// Duas razões, as duas medidas em tela. `hasFocus` é verdadeiro para a subárvore inteira: a
  /// barra do Téo, que é tocável e contém o botão de microfone, ficava acesa junto com o mic —
  /// e, pior, não era avisada quando o foco andava lá dentro, porque para ela nada mudou. E um
  /// `Focus` a mais é um nó a mais na travessia, que foi o defeito que `12d` já teve.
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_reavaliar);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_reavaliar);
    super.dispose();
  }

  void _reavaliar() {
    if (!mounted) return;
    final agora = _euSouODono();
    if (agora != _focado) setState(() => _focado = agora);
  }

  /// O foco está no tocável **deste** anel, e não num aninhado mais abaixo nem num vizinho.
  ///
  /// O dono é o `_ComAnelDeFoco` mais próximo do nó focado: subindo a partir do contexto dele,
  /// o primeiro que aparece. Assim o card não rouba o anel do botão que mora dentro dele.
  bool _euSouODono() {
    final contexto = FocusManager.instance.primaryFocus?.context;
    final dono = contexto?.findAncestorStateOfType<_ComAnelDeFocoState>();
    // `identical(null, this)` é falso, que é a resposta certa quando nada está com o foco.
    return identical(dono, this);
  }

  @override
  Widget build(BuildContext context) {
    return AnelDeFoco(focado: _focado, raio: widget.raio, child: widget.child);
  }
}

/// Garante o alvo mínimo de 48dp mesmo quando o desenho é menor (`1b`, `1u`).
class AlvoDeToque extends StatelessWidget {
  const AlvoDeToque({
    required this.child,
    required this.aoTocar,
    required this.rotuloSemantico,
    this.lado = Medidas.alvoMinimo,
    super.key,
  });

  final Widget child;
  final VoidCallback? aoTocar;
  final String rotuloSemantico;
  final double lado;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: rotuloSemantico,
      // A ação fica no nó anunciado: sem ela o TalkBack lê o botão e o
      // duplo-toque não chama nada.
      onTap: aoTocar,
      // `excludeSemantics`: sem ele o `InkResponse` publica um segundo nó tocável dentro deste,
      // e o TalkBack lê o mesmo botão duas vezes — uma delas muda.
      excludeSemantics: true,
      // `12d` — o anel de foco vale para todo componente que recebe foco. O alvo é redondo, e o
      // anel acompanha: raio 8 desenharia um quadrado arredondado em volta de um círculo.
      child: AnelDeFoco.aoRedorDe(
        raio: lado / 2,
        child: InkResponse(
          onTap: aoTocar,
          radius: lado / 2,
          child: SizedBox(
            width: lado,
            height: lado,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

enum _Variante { primario, secundario, destrutivo, contornado }

/// Botão da régua de `1u`.
///
/// Primário: 56dp, raio 999, 17/700 sobre verde — 800 nas telas que o pedem (`rotuloForte`), e
/// no `sobreAcao` de `16e`, que é branco no claro e quase preto no escuro.
/// Secundário: 48dp, raio 999, borda 1,5 cinza, 15/700.
/// Destrutivo: 56dp, vermelho, rótulo sempre com o verbo ("Apagar dívida", "Excluir minha conta").
class BotaoMeDeve extends StatefulWidget {
  const BotaoMeDeve.primario({
    required this.rotulo,
    required this.aoTocar,
    this.carregando = false,
    this.icone,
    this.altura,
    this.rotuloMenor = false,
    this.rotuloForte = false,
    this.paddingLateral = Medidas.espaco16,
    this.rotuloNoEnvio,
    this.tamanhoDoRotulo,
    super.key,
  }) : _variante = _Variante.primario;

  const BotaoMeDeve.secundario({
    required this.rotulo,
    required this.aoTocar,
    this.carregando = false,
    this.icone,
    super.key,
  }) : altura = null,
       rotuloMenor = false,
       rotuloForte = false,
       paddingLateral = Medidas.espaco16,
       rotuloNoEnvio = null,
       tamanhoDoRotulo = null,
       _variante = _Variante.secundario;

  const BotaoMeDeve.destrutivo({
    required this.rotulo,
    required this.aoTocar,
    this.carregando = false,
    this.icone,
    super.key,
  }) : altura = null,
       rotuloMenor = false,
       rotuloForte = false,
       paddingLateral = Medidas.espaco16,
       rotuloNoEnvio = null,
       tamanhoDoRotulo = null,
       _variante = _Variante.destrutivo;

  /// Contornado: a altura do primário, mas branco e com borda — "Gerenciar no Google Play"
  /// (`12b`), uma saída importante que não compete com nenhuma ação verde na tela.
  ///
  /// O corpo do rótulo muda com o peso da tela: 17/700 no "Cancelar" de `9b`, que fica logo
  /// abaixo do primário e tem de parecer do mesmo tamanho, e 16 em `12b` (`rotuloMenor`), dentro
  /// do card do Pro.
  const BotaoMeDeve.contornado({
    required this.rotulo,
    required this.aoTocar,
    this.carregando = false,
    this.icone,
    this.rotuloMenor = false,
    super.key,
  }) : altura = null,
       rotuloForte = false,
       paddingLateral = Medidas.espaco16,
       rotuloNoEnvio = null,
       tamanhoDoRotulo = null,
       _variante = _Variante.contornado;

  final String rotulo;

  /// Nulo desabilita o botão — o estado "até o campo obrigatório ser preenchido" de `12d`.
  final VoidCallback? aoTocar;

  /// `11b` — no envio, o rótulo ganha um spinner ao lado. Nunca tela cheia de loading.
  final bool carregando;

  final IconData? icone;

  /// A ação principal do detalhe (`1h`, `7b`) tem 58 em vez de 56 — é o botão que a pessoa
  /// procura com o polegar sem olhar.
  final double? altura;

  /// 16/700 em vez de 17/700: os botões de `1m` e `4f`, onde o rótulo é uma frase.
  final bool rotuloMenor;

  /// 17/**800** — o peso que `27b`, `27d` e `28a` escrevem na ação principal da tela. `9b`,
  /// `9c`, `2a` e `1i` desenham o mesmo botão em 700, então quem sabe é quem chama.
  final bool rotuloForte;

  /// O corpo do rótulo quando a tela pede um que não é 17 nem 16: 15 no "Tentar de novo" do
  /// erro do Resumo (`45g`). Nulo segue [rotuloMenor].
  final double? tamanhoDoRotulo;

  /// `1m` desenha "Tentar de novo" com 40 de cada lado — o botão fica mais largo que o texto,
  /// no meio de uma tela que não tem mais nada.
  final double paddingLateral;

  /// `11b` — o rótulo enquanto envia: "Entrando…" no lugar de "Entrar". Nulo mantém o mesmo.
  final String? rotuloNoEnvio;

  final _Variante _variante;

  @override
  State<BotaoMeDeve> createState() => _BotaoMeDeveState();
}

class _BotaoMeDeveState extends State<BotaoMeDeve> {
  /// Sem ação: o repouso esmaecido de `12d`, cinza e sem toque.
  bool get _desabilitado => widget.aoTocar == null;

  /// Enviando: o botão segue com a cor cheia e ganha o spinner (`11b`); só não responde.
  bool get _bloqueado => _desabilitado || widget.carregando;

  @override
  Widget build(BuildContext context) {
    final secundario = widget._variante == _Variante.secundario;
    final contornado = widget._variante == _Variante.contornado;
    final comBorda = secundario || contornado;
    final altura =
        widget.altura ?? (secundario ? Medidas.alturaBotaoSecundario : Medidas.alturaBotaoPrimario);

    // `12d` — desabilitado é cinza chapado com texto legível, não o botão colorido a meio tom.
    final fundo = _desabilitado && !comBorda
        ? context.cores.divisor
        : switch (widget._variante) {
            _Variante.primario => context.cores.acao,
            _Variante.destrutivo => context.cores.destrutiva,
            _Variante.secundario => Colors.transparent,
            _Variante.contornado => context.cores.superficie,
          };
    // `16e` — o texto sobre o cheio acompanha o fundo: no escuro o verde e o vermelho clareiam,
    // e o branco em cima deles cai para 2:1 e 2,4:1. Cada um tem o seu par de contraste.
    final corDoTexto = _desabilitado
        ? context.cores.dica
        : comBorda
        ? context.cores.texto
        : widget._variante == _Variante.destrutivo
        ? context.cores.sobreDestrutiva
        : context.cores.sobreAcao;
    final estilo =
        switch (widget._variante) {
          _Variante.secundario => Tipos.botaoSecundario,
          _Variante.contornado => Tipos.botao,
          _ => Tipos.botao,
        }.copyWith(
          color: corDoTexto,
          fontSize: widget.tamanhoDoRotulo ?? (widget.rotuloMenor ? 16 : null),
          fontWeight: widget.rotuloForte ? FontWeight.w800 : null,
        );

    // O anel escuta o foco do `InkWell` lá de baixo, sem virar um destino de travessia próprio:
    // um `Focus` focável aqui em cima daria duas paradas por botão, e na primeira o Enter não
    // acionaria nada.
    return AnelDeFoco.aoRedorDe(
      raio: Medidas.raioPill,
      child: Semantics(
        // O papel, que faltava: o TalkBack lia "Entrar", "Apagar dívida", "Excluir minha conta"
        // sem dizer que são botões — e nos destrutivos o papel **é** o aviso.
        //
        // `container` e `excludeSemantics` junto, como todo o resto do app faz: sem eles este nó
        // fica vazio e o `InkWell` publica **outro** nó, com o rótulo e sem o papel — o TalkBack
        // pousa no de dentro e o `button: true` não chega a ser lido. O rótulo passa a ser
        // declarado aqui, porque o filho deixa de ser anunciado.
        container: true,
        button: true,
        label: widget.carregando ? (widget.rotuloNoEnvio ?? widget.rotulo) : widget.rotulo,
        excludeSemantics: true,
        enabled: !_bloqueado,
        // A ação fica no nó anunciado: sem ela o TalkBack lê o botão e o
        // duplo-toque não chama nada.
        onTap: _bloqueado ? null : widget.aoTocar,
        child: Material(
          // O verde cheio, inclusive enquanto envia: `11b` desenha `opacity:.85` no estado de
          // envio, e o verde clareado punha o rótulo em 4,1:1 no tema claro — abaixo de AA
          // justamente quando "Salvando…" é o único texto da tela. Quem diz que a ação está em
          // curso é o spinner ao lado (ver `docs/decisoes.md`).
          color: fundo,
          borderRadius: Medidas.raioPillBorda,
          // Sem `AnelDeFoco.aoRedorDe` aqui: o anel de `12d` já está lá em cima, envolvendo
          // este `Material`. Os dois juntos somavam os halos e o foco saía com 12dp em vez
          // dos 3 brancos e 3 verdes do desenho.
          child: InkWell(
            // Enviando, o botão **continua** focável: só ignora o toque. Com `onTap: null` o
            // `InkWell` sai da travessia, o foco cai no escopo da rota e não volta quando o
            // envio termina — quem navega por teclado perdia o anel de `12d` no meio da ação e
            // recomeçava do topo da tela. Desabilitado de verdade (sem `aoTocar`) continua fora
            // da travessia, que é o que `12d` desenha: cinza e sem toque.
            onTap: _desabilitado ? null : () => widget.carregando ? null : widget.aoTocar!(),
            borderRadius: Medidas.raioPillBorda,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: widget.paddingLateral),
              height: altura,
              decoration: BoxDecoration(
                borderRadius: Medidas.raioPillBorda,
                border: comBorda
                    ? Border.all(
                        color: _desabilitado ? context.cores.divisor : context.cores.borda,
                        width: Medidas.bordaCampoRepouso,
                      )
                    : null,
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icone != null) ...[
                    Icon(widget.icone, size: 20, color: corDoTexto),
                    const SizedBox(width: Medidas.espaco8),
                  ],
                  // `11b` — o spinner vem antes do rótulo, com a mesma folga do ícone.
                  if (widget.carregando) ...[
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation(corDoTexto),
                        // `11b` — a trilha existe: o anel é branco a 35% e só o topo é sólido.
                        // Sem ela o spinner some no verde e vira um risco girando.
                        backgroundColor: corDoTexto.withValues(alpha: 0.35),
                      ),
                    ),
                    const SizedBox(width: Medidas.espaco8),
                  ],
                  // Rótulos longos — "Adicionar às dívidas de Carlos" — encolhem em vez de
                  // estourar a linha numa tela estreita.
                  Flexible(
                    child: Text(
                      widget.carregando ? (widget.rotuloNoEnvio ?? widget.rotulo) : widget.rotulo,
                      style: estilo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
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

/// Botão de texto — alvo de 48dp, 14/700, verde (`1u`).
class BotaoDeTexto extends StatelessWidget {
  const BotaoDeTexto({
    required this.rotulo,
    required this.aoTocar,
    this.cor,
    this.peso = FontWeight.w700,
    this.paddingLateral = Medidas.espaco12,
    super.key,
  });

  final String rotulo;
  final VoidCallback? aoTocar;
  final Color? cor;

  /// 24 no "Falar com o suporte" do erro do Resumo (`45g`), alinhado ao rótulo do botão de cima.
  final double paddingLateral;

  /// "Marcar como quitado" (`1h`, `7b`) é o único em 600 — os outros botões de texto são 700.
  final FontWeight peso;

  @override
  Widget build(BuildContext context) {
    return AnelDeFoco.aoRedorDe(
      raio: Medidas.raioPill,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
        child: TextButton(
          onPressed: aoTocar,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, Medidas.alvoMinimo),
            padding: EdgeInsets.symmetric(horizontal: paddingLateral),
            shape: const RoundedRectangleBorder(borderRadius: Medidas.raioPillBorda),
          ),
          child: Text(
            rotulo,
            style: Tipos.acaoTexto.copyWith(color: cor ?? context.cores.acao, fontWeight: peso),
          ),
        ),
      ),
    );
  }
}

/// Botão "Cobrar pelo WhatsApp" (`27b`): contornado — o fundo da tela passa através dele, com
/// borda 1,5 verde-WhatsApp. O ícone verde-claro só existe aqui dentro.
class BotaoWhatsApp extends StatelessWidget {
  const BotaoWhatsApp({required this.aoTocar, super.key});

  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    return Material(
      // Transparente: `27b` desenha o botão sem preenchimento, e o fundo da tela passa através.
      // Chapado de `superficie`, ele virava um bloco claro dentro do fundo escuro.
      color: Colors.transparent,
      borderRadius: Medidas.raioPillBorda,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioPill,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: Medidas.raioPillBorda,
          child: Container(
            height: Medidas.alturaBotaoWhatsApp,
            // Largura cheia, como "Registrar pagamento" logo acima: em `1h` os dois são blocos da
            // mesma coluna. Encolhido até o texto, ele virava uma pílula solta no meio.
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16),
            decoration: BoxDecoration(
              borderRadius: Medidas.raioPillBorda,
              border: Border.all(color: context.cores.whatsapp, width: Medidas.bordaCampoRepouso),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: context.cores.whatsappIcone,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Cobrar pelo WhatsApp',
                    style: Tipos.botaoWhatsApp.copyWith(color: context.cores.whatsapp),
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

/// Dá ao filho a largura que ele pede — **até** o que a linha tem para dar.
///
/// `IntrinsicWidth` pede a largura natural e ignora o que sobrou: com a fonte grande do
/// sistema, "+ Registrar" empurrava a linha para fora da tela em vez de encolher.
/// A ação toma a largura do próprio rótulo, e o resto da linha fica com o dado ao lado.
///
/// `Flexible` ao lado de um `Expanded` divide o espaço livre **meio a meio**, e o que a ação não
/// usa não volta para o vizinho: "Editar" reservava 142dp para um rótulo de 44 enquanto a data
/// do pagamento ao lado saía "10/07/20…". Quem cede largura é o rótulo, nunca o dado (RN-180).
///
/// O mínimo de 48 do alvo vem do `ConstrainedBox` de dentro, e não daqui — a caixa fecha na
/// largura do texto, que é o que a ação pede.
class _LarguraDoTexto extends StatelessWidget {
  const _LarguraDoTexto({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => IntrinsicWidth(child: child);
}

/// Uma ação de texto dentro de uma linha: "Trocar", "Editar", "Remover", "+ Registrar".
///
/// O alvo tem 48 de altura **medidos**, e não desenhados por fora: com `OverflowBox` a caixa
/// media a altura do texto e só pintava 48, e o toque para no que o pai mede — o dedo acertava
/// 20dp enquanto o TalkBack e o gate liam 48. Numa linha que já tem 48 ou mais, isto não muda a
/// altura dela; numa mais baixa, ela cresce, que é o preço de o alvo existir.
class AcaoDeLinha extends StatelessWidget {
  const AcaoDeLinha({
    required this.rotulo,
    required this.aoTocar,
    this.destrutiva = false,
    this.desabilitada = false,
    super.key,
  });

  final String rotulo;
  final VoidCallback aoTocar;

  /// Enquanto o "Salvar" está em voo, nenhuma ação da tela responde: duas escritas sobre a
  /// mesma dívida chegariam ao servidor fora de ordem.
  final bool desabilitada;

  /// "Remover" é vermelho: ela tira um registro de dinheiro do histórico.
  final bool destrutiva;

  @override
  Widget build(BuildContext context) {
    final cor = desabilitada
        ? context.cores.dica
        : (destrutiva ? context.cores.erro : context.cores.acao);
    // O alvo tem 48 de altura de verdade, e não por fora da caixa: com `OverflowBox` o filho
    // era **desenhado** maior, mas o toque parava no que o pai media — o dedo acertava 20dp
    // enquanto o TalkBack e o gate liam 48. Numa linha que já tem 48 ou mais isto não muda
    // nada; numa mais baixa, ela cresce, que é o preço de o alvo existir.
    return _LarguraDoTexto(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
        child: Builder(
          builder: (context) => Semantics(
            container: true,
            button: true,
            enabled: !desabilitada,
            label: rotulo,
            excludeSemantics: true,
            // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o
            // TalkBack anuncia o botão e o duplo-toque não chama nada.
            onTap: desabilitada ? null : aoTocar,
            child: AnelDeFoco.aoRedorDe(
              raio: Medidas.espaco8,
              child: InkWell(
                onTap: desabilitada ? null : aoTocar,
                // O mínimo do Material vale para os dois lados do alvo: "Editar" na fonte
                // "Pequeno" do Android mede 47 de largura, e o `IntrinsicWidth` que envolvia
                // tudo escrevia essa medida como largura final — o alvo ficava preso nela.
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: Medidas.alvoMinimo),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        rotulo,
                        style: Tipos.acaoDeLinha.copyWith(color: cor),
                        maxLines: 1,
                      ),
                    ),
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

/// `52c` — a pílula de contorno de uma ação dentro de uma linha: o "Desfazer" do pagamento.
///
/// [altura] desenhada, e 48 de alvo de verdade (`12d`): o desenho pode ser menor; a área, não.
/// Os 48 recebem toque — não só o `Semantics` — porque um `InkWell` sem tinta cobre a caixa
/// inteira; antes o dedo só acertava os 32 do desenho, e no `7b` o toque logo abaixo caía na
/// dívida e a fechava.
class PilulaDeAcao extends StatelessWidget {
  const PilulaDeAcao({
    required this.rotulo,
    required this.rotuloSemantico,
    required this.aoTocar,
    super.key,
  });

  final String rotulo;

  /// O que o TalkBack lê: "Desfazer" sozinho não diz o que desfaz.
  final String rotuloSemantico;
  final VoidCallback aoTocar;

  /// `52c` — `height:32` com a borda de 1,5 por fora (o artboard é `content-box`): 35.
  static const altura = 32 + 2 * Medidas.bordaCampoRepouso;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Semantics(
      container: true,
      button: true,
      label: rotuloSemantico,
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho.
      onTap: aoTocar,
      // `Material` próprio: a tinta deste `InkWell` não cai no cartão de `7b`. E ele é um
      // `InkWell`, não um `GestureDetector`, porque só um `InkWell` filho avisa o de fora que o
      // toque é dele — senão, o dedo na faixa fora do desenho acendia a dívida inteira e quem
      // disparava era o "Desfazer".
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: aoTocar,
          excludeFromSemantics: true,
          canRequestFocus: false,
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
            child: Center(
              widthFactor: 1,
              child: AnelDeFoco.aoRedorDe(
                raio: Medidas.raioPill,
                child: Material(
                  color: Colors.transparent,
                  shape: StadiumBorder(
                    side: BorderSide(color: cores.borda, width: Medidas.bordaCampoRepouso),
                  ),
                  child: InkWell(
                    onTap: aoTocar,
                    customBorder: const StadiumBorder(),
                    child: SizedBox(
                      height: altura,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12 + Medidas.bordaCampoRepouso,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            rotulo,
                            style: Tipos.rotuloDaPilula.copyWith(color: cores.texto),
                          ),
                        ),
                      ),
                    ),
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
