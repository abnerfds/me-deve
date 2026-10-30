import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../cores.dart';

/// Os dez momentos do Téo (`t15`).
///
/// Cada gesto tem um significado só, em todo o app — é o vocabulário que `t15` fixa:
/// respirar é presença, anel é espera e escuta, satélite é processamento, pulo é conquista,
/// tremida é falha.
enum EstadoDoTeo {
  /// Respira e pisca. O padrão na barra do Início.
  repouso,

  /// Entra com overshoot, uma vez por sessão.
  chegando,

  /// Anéis pulsando e olhos virando onda: está captando voz.
  ouvindo,

  /// O satélite dá a volta: está processando.
  pensando,

  /// Passou de 2s — os arcos abrem para dizer que ainda está trabalhando.
  demorando,

  /// Cadência no núcleo enquanto o texto aparece.
  falando,

  /// Anotou: encolhe e vira ✓. Vem junto do toast, nunca no lugar dele.
  anotado,

  /// A única comemoração do app, reservada para dívida quitada por completo.
  quitou,

  /// Tremida curta e boca reta. Continua verde — vermelho é atraso, não erro do Téo.
  naoEntendi,

  /// Offline ou sem assinatura: invertido, anel tracejado, **zero** movimento.
  /// A ausência de vida é a mensagem.
  semConexao,
}

/// Quanto tempo cada momento dura, e se ele se repete.
///
/// `t15` fixa dois limites: loop só nos estados de espera e nunca acima de 2,5s; reação a evento
/// é one-shot de 200 a 600ms e termina no repouso.
({Duration duracao, bool emLoop}) _ritmo(EstadoDoTeo estado, {bool apressado = false}) =>
    switch (estado) {
      EstadoDoTeo.repouso => (
        // `22b` — com alguém atrasado ele respira a 1,4s. Nada muda de forma: é o sinal mais
        // barato possível, sem selo, sem pulo, sem elemento novo.
        duracao: Duration(milliseconds: apressado ? 1400 : 3400),
        emLoop: true,
      ),
      EstadoDoTeo.ouvindo => (duracao: Duration(milliseconds: 1400), emLoop: true),
      EstadoDoTeo.pensando => (duracao: Duration(milliseconds: 1100), emLoop: true),
      EstadoDoTeo.demorando => (duracao: Duration(milliseconds: 1800), emLoop: true),
      EstadoDoTeo.falando => (duracao: Duration(milliseconds: 900), emLoop: true),
      EstadoDoTeo.chegando => (duracao: Duration(milliseconds: 420), emLoop: false),
      EstadoDoTeo.anotado => (duracao: Duration(milliseconds: 380), emLoop: false),
      EstadoDoTeo.quitou => (duracao: Duration(milliseconds: 560), emLoop: false),
      EstadoDoTeo.naoEntendi => (duracao: Duration(milliseconds: 300), emLoop: false),
      EstadoDoTeo.semConexao => (duracao: Duration.zero, emLoop: false),
    };

/// O Téo, desenhado e animado (`t13g`, `t15`).
///
/// Três regras de `t15` moram aqui, e não em quem usa o componente:
///
/// * **uma animação por vez** — o estado novo interrompe o anterior, sem fila;
/// * **reação termina no repouso** — os one-shot voltam sozinhos, para o app não ter de lembrar;
/// * **`prefers-reduced-motion` desliga tudo** — o estado final aparece direto, e o que o Téo
///   diz por movimento o app também diz em texto.
class OrbeDoTeo extends StatefulWidget {
  const OrbeDoTeo({
    required this.estado,
    this.lado = 40,
    this.apressado = false,
    this.aoTerminar,
    this.sobreVerde = false,
    super.key,
  });

  final EstadoDoTeo estado;

  /// `29c` — sobre o verde da marca o Téo fica branco, com olhos #197A34. É o único lugar do
  /// app onde isso acontece.
  final bool sobreVerde;

  /// `22b` — respira a 1,4s em vez de 3,4s, porque há alguém atrasado esperando conversa.
  /// Volta ao normal depois. Para quem desliga animação os dois são o mesmo desenho parado, e
  /// o aviso continua onde sempre esteve: no card do devedor.
  final bool apressado;

  /// 40 na barra do Início, 96 na conversa (`15k`) — é o mesmo elemento, crescendo.
  final double lado;

  /// Avisa quando uma reação de evento acabou. Quem escuta pode voltar ao repouso.
  final VoidCallback? aoTerminar;

  @override
  State<OrbeDoTeo> createState() => _OrbeDoTeoState();
}

class _OrbeDoTeoState extends State<OrbeDoTeo>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controle = AnimationController(vsync: this);

  /// `teoBlink` tem 6s próprios em todas as variantes do desenho. Preso ao relógio da
  /// respiração, ele piscava a cada 3,4s — e a cada 1,4s com o Téo apressado, virando um tique.
  late final AnimationController _piscar = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controle.addStatusListener(_aoMudarDeStatus);
  }

  /// `prefers-reduced-motion` chega pelo `MediaQuery`, que só existe a partir daqui.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final semMovimento = MediaQuery.disableAnimationsOf(context);
    if (semMovimento == _semMovimento && _semMovimento != null) return;
    _semMovimento = semMovimento;
    _tocar();
  }

  /// Nulo até a primeira leitura do `MediaQuery`.
  bool? _semMovimento;

  /// `t15` — em segundo plano o loop pausa: ninguém está vendo, e o relógio custa bateria.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) {
      if (!_controle.isAnimating) _tocar();
    } else {
      _controle.stop();
      _piscar.stop();
    }
  }

  @override
  void didUpdateWidget(OrbeDoTeo anterior) {
    super.didUpdateWidget(anterior);
    // Uma animação por vez: a nova interrompe a anterior, sem fila.
    if (anterior.estado != widget.estado || anterior.apressado != widget.apressado) _tocar();
  }

  /// Com o movimento desligado, o estado final aparece direto — e quem espera o fim de uma
  /// reação precisa ser avisado assim mesmo, senão o Téo ficaria preso naquele quadro.
  void _terminarSemMover() {
    _avisaPeloRelogio = false;
    _controle.value = 1;
    if (_ritmo(widget.estado, apressado: widget.apressado).emLoop) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.aoTerminar?.call();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _piscar.dispose();
    _controle.dispose();
    super.dispose();
  }

  /// Só o gesto que rodou até o fim avisa. Pousar o relógio no último quadro à mão — que é o
  /// que o movimento desligado faz — também marca "completo", e avisaria duas vezes.
  bool _avisaPeloRelogio = false;

  void _aoMudarDeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _avisaPeloRelogio) widget.aoTerminar?.call();
  }

  void _tocar() {
    final ritmo = _ritmo(widget.estado, apressado: widget.apressado);
    _controle.stop();
    _controle.duration = ritmo.duracao;
    if (ritmo.duracao == Duration.zero) {
      // `15j` é estático: não há gesto a terminar, e ninguém a avisar.
      _avisaPeloRelogio = false;
      _controle.value = 1;
      return;
    }
    // Movimento desligado: nada de relógio correndo em segundo plano por um quadro parado.
    if (_semMovimento ?? false) {
      _piscar.stop();
      _terminarSemMover();
      return;
    }
    if (!_piscar.isAnimating) _piscar.repeat();
    _avisaPeloRelogio = true;
    _controle.forward(from: 0);
    if (ritmo.emLoop) _controle.repeat();
  }

  /// `t15` — a troca de momento é um crossfade de 160ms: o corpo não salta, só o conteúdo
  /// interno troca. Com o movimento desligado não há travessia nenhuma — o estado novo aparece
  /// direto, e envolver o desenho num `AnimatedSwitcher` de duração zero o deixava invisível.
  Widget _comCrossfade(Widget desenho) {
    if (_semMovimento ?? false) return desenho;
    return AnimatedSwitcher(duration: const Duration(milliseconds: 160), child: desenho);
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;

    return SizedBox(
      width: widget.lado,
      height: widget.lado,
      child: RepaintBoundary(
        child: _comCrossfade(
          AnimatedBuilder(
            key: ValueKey(widget.estado),
            animation: _controle,
            builder: (context, _) => CustomPaint(
              // O tamanho vai explícito: o `AnimatedSwitcher` do crossfade empilha os filhos
              // com restrições **frouxas**, e um `CustomPaint` sem `size` colapsa para zero.
              // Com o movimento desligado nada disso acontece, e foi por isso que o Téo sumiu
              // no aparelho sem nenhum teste ficar vermelho.
              size: Size.square(widget.lado),
              painter: _PintorDoTeo(
                estado: widget.estado,
                avanco: _controle.value,
                avancoDaPiscada: _piscar.value,
                nucleo: widget.sobreVerde ? CoresDaMarca.sobreVerde : cores.acao,
                sobreNucleo: widget.sobreVerde ? CoresDaMarca.verde : cores.sobreAcao,
                container: cores.containerVerde,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Desenha o orbe no momento pedido. As proporções são as do `viewBox` 100×100 de `t15`.
class _PintorDoTeo extends CustomPainter {
  const _PintorDoTeo({
    required this.estado,
    required this.avanco,
    required this.avancoDaPiscada,
    required this.nucleo,
    required this.sobreNucleo,
    required this.container,
  });

  final EstadoDoTeo estado;

  /// 0 a 1 dentro do ciclo. Em `prefers-reduced-motion` chega sempre como 1.
  final double avanco;

  /// 0 a 1 dentro dos 6s da piscada, que corre em ciclo próprio.
  ///
  /// `teoBlink` é 6s em todas as variantes do desenho. Amarrada ao relógio da respiração, ela
  /// piscava a cada 3,4s — e a cada 1,4s quando o Téo está apressado, o que virava um tique.
  final double avancoDaPiscada;

  final Color nucleo;
  final Color sobreNucleo;
  final Color container;

  /// Uma volta de seno, para os movimentos que vão e voltam sem salto.
  double get _vaiEVolta => math.sin(avanco * 2 * math.pi);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 100;
    final centro = Offset(size.width / 2, size.height / 2);
    canvas.save();

    switch (estado) {
      case EstadoDoTeo.repouso:
        // Respira: 1 → 1,05. E pisca a cada volta, com os olhos fora de sincronia.
        _emEscala(canvas, centro, 1 + 0.05 * (0.5 + 0.5 * _vaiEVolta));
        // `22b` — dois anéis concêntricos pulsando junto com o corpo. É o que mais parece
        // respiração de verdade: os anéis expandem no mesmo compasso, não contra ele.
        _aneis(canvas, centro, k, avanco);
        _nucleo(canvas, centro, 23 * k);
        // A defasagem de 80ms entre os dois olhos, sobre os 6s do ciclo da piscada.
        _olhosDeBarra(canvas, centro, k, piscada: _piscada(avancoDaPiscada), defasagem: 0.0133);
      case EstadoDoTeo.chegando:
        // `teoAppear` — 0,55 → 1,1 → 1, aparecendo junto: o overshoot é o que faz parecer que
        // ele chegou, e não que já estava ali.
        canvas.saveLayer(
          null,
          Paint()..color = Color.fromRGBO(0, 0, 0, (avanco / 0.14).clamp(0.0, 1.0)),
        );
        _emEscala(canvas, centro, _overshoot(avanco));
        _aneisParados(canvas, centro, k);
        _nucleo(canvas, centro, 23 * k);
        _olhosDeBarra(canvas, centro, k);
        canvas.restore();
      case EstadoDoTeo.ouvindo:
        // Dois anéis pulsando, o de fora atrasado — e os olhos viram onda de som.
        _aneis(canvas, centro, k, avanco);
        _nucleo(canvas, centro, 23 * k);
        _ondaDeSom(canvas, centro, k);
      // Pensando e demorando são o mesmo desenho: só o ritmo muda, como o vocabulário manda.
      case EstadoDoTeo.pensando:
      case EstadoDoTeo.demorando:
        _aneis(canvas, centro, k, avanco);
        _nucleo(canvas, centro, 23 * k);
        _tresPontos(canvas, centro, k);
      case EstadoDoTeo.falando:
        // O corpo inteiro dá a cadência da fala, e os olhos acompanham — sem o corpo saltar.
        _emEscala(canvas, centro, 1 + 0.03 * (0.5 - 0.5 * math.cos(avanco * 2 * math.pi)));
        _aneis(canvas, centro, k, avanco);
        _nucleo(canvas, centro, 23 * k);
        _olhosQueFalam(canvas, centro, k);
      case EstadoDoTeo.anotado:
        // O corpo achata e volta (`teoSquash`), e o ✓ se escreve por cima. É o mesmo orbe:
        // nenhuma forma nova entra em cena para dizer que ficou registrado.
        _aneisParados(canvas, centro, k);
        _comSquash(canvas, centro, avanco);
        _nucleo(canvas, centro, 23 * k);
        _check(canvas, centro, k);
      case EstadoDoTeo.quitou:
        _ondaQueSai(canvas, centro, 30 * k, 4 * k, avanco);
        final salto = _pulo(avanco);
        canvas.translate(0, salto.subiu * k);
        canvas.translate(centro.dx, centro.dy);
        canvas.scale(salto.largura, salto.altura);
        canvas.translate(-centro.dx, -centro.dy);
        _aneisParados(canvas, centro, k);
        _nucleo(canvas, centro, 23 * k);
        _olhosDeArco(canvas, centro, k);
      case EstadoDoTeo.naoEntendi:
        canvas.translate(_tremida(avanco) * 4 * k, 0);
        _aneisParados(canvas, centro, k);
        _nucleo(canvas, centro, 23 * k);
        _olhosRedondos(canvas, centro, k);
        _bocaReta(canvas, centro, k);
      case EstadoDoTeo.semConexao:
        // Invertido e parado. A ausência de vida é a mensagem.
        _anelTracejado(canvas, centro, 43 * k, 4 * k);
        canvas.drawCircle(centro, 27 * k, Paint()..color = container);
        canvas.drawCircle(
          centro,
          27 * k,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4 * k
            ..color = nucleo,
        );
        _olhosDeBarra(canvas, centro, k, cor: nucleo);
    }

    canvas.restore();
  }

  // --- gestos -----------------------------------------------------------------

  void _emEscala(Canvas canvas, Offset centro, double escala) {
    canvas.translate(centro.dx, centro.dy);
    canvas.scale(escala);
    canvas.translate(-centro.dx, -centro.dy);
  }

  /// `teoAppear` — 0,55 aos 0%, 1,1 aos 14%, 1 aos 26%, e parado daí em diante.
  double _overshoot(double t) {
    if (t < 0.14) return 0.55 + 0.55 * (t / 0.14);
    if (t < 0.26) return 1.1 - 0.1 * ((t - 0.14) / 0.12);
    return 1;
  }

  /// `teoJump` — o corpo sai do chão. Sem a translação, "pulo" era só um inchaço.
  ({double subiu, double largura, double altura}) _pulo(double t) {
    if (t < 0.52) return (subiu: 0, largura: 1, altura: 1);
    if (t < 0.6) {
      final f = (t - 0.52) / 0.08;
      return (subiu: 3 * f, largura: 1 + 0.12 * f, altura: 1 - 0.12 * f);
    }
    if (t < 0.74) {
      final f = (t - 0.6) / 0.14;
      return (subiu: 3 - 16 * f, largura: 1.12 - 0.19 * f, altura: 0.88 + 0.21 * f);
    }
    if (t < 0.88) {
      final f = (t - 0.74) / 0.14;
      return (subiu: -13 + 13 * f, largura: 0.93 + 0.12 * f, altura: 1.09 - 0.14 * f);
    }
    final f = (t - 0.88) / 0.12;
    return (subiu: 0, largura: 1.05 - 0.05 * f, altura: 0.95 + 0.05 * f);
  }

  /// Vai e volta rápido, três vezes, e para no lugar.
  double _tremida(double t) => math.sin(t * 3 * 2 * math.pi) * (1 - t);

  /// A piscada acontece num instante do ciclo, não o tempo todo.
  double _piscada(double t) => t > 0.9 ? 1 - ((t - 0.9) / 0.1 - 0.5).abs() * 2 : 0;

  // --- peças ------------------------------------------------------------------

  void _nucleo(Canvas canvas, Offset centro, double raio) {
    canvas.drawCircle(centro, raio, Paint()..color = nucleo);
  }

  /// Os dois anéis de `13g`, pulsando no compasso dado. O de fora vai atrás.
  ///
  /// São os mesmos em todos os momentos: `t15` diz que o corpo nunca salta de tamanho entre
  /// estados, só o conteúdo interno troca.
  void _aneis(Canvas canvas, Offset centro, double k, double t) {
    _anelPulsante(canvas, centro, 42 * k, 4 * k, (t + 0.12) % 1);
    _anelPulsante(canvas, centro, 32 * k, 4 * k, t);
  }

  /// Os mesmos dois anéis, parados: nos momentos de reação eles não pulsam, e o desenho fixa
  /// 30% no de fora e 55% no de dentro — o de dentro mais forte, e não o contrário.
  void _aneisParados(Canvas canvas, Offset centro, double k) {
    _anel(canvas, centro, 42 * k, 4 * k, 0.3);
    _anel(canvas, centro, 32 * k, 4 * k, 0.55);
  }

  void _anel(Canvas canvas, Offset centro, double raio, double traco, double opacidade) {
    canvas.drawCircle(
      centro,
      raio,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = traco
        ..color = nucleo.withValues(alpha: opacidade),
    );
  }

  void _anelPulsante(Canvas canvas, Offset centro, double raio, double traco, double t) {
    final onda = 0.5 - 0.5 * math.cos(t * 2 * math.pi);
    canvas.drawCircle(
      centro,
      raio * (0.9 + 0.18 * onda),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = traco
        ..color = nucleo.withValues(alpha: 0.22 + 0.38 * onda),
    );
  }

  void _anelTracejado(Canvas canvas, Offset centro, double raio, double traco) {
    final tinta = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = traco
      ..strokeCap = StrokeCap.round
      ..color = nucleo.withValues(alpha: 0.22);
    // 7 de traço e 9 de espaço, como `15j` desenha.
    const passo = 16 / 100 * 2 * math.pi;
    for (var a = 0.0; a < 2 * math.pi; a += passo) {
      canvas.drawArc(
        Rect.fromCircle(center: centro, radius: raio),
        a,
        passo * 7 / 16,
        false,
        tinta,
      );
    }
  }

  /// Os três pontos de "pensando": a mesma onda dos olhos de escuta, aplicada a bolinhas.
  void _tresPontos(Canvas canvas, Offset centro, double k) {
    final tinta = Paint()..color = sobreNucleo;
    for (final (i, dx) in [-9.0, 0.0, 9.0].indexed) {
      final fase = (avanco + i * 0.15) % 1;
      final onda = 0.3 + 0.7 * (0.5 - 0.5 * math.cos(fase * 2 * math.pi));
      canvas.drawCircle(centro + Offset(dx * k, 0), 3.4 * k * onda, tinta);
    }
  }

  /// Os olhos durante a fala: apertam e abrem um pouco mais que o normal, fora de sincronia.
  void _olhosQueFalam(Canvas canvas, Offset centro, double k) {
    final tinta = Paint()..color = sobreNucleo;
    for (final (i, dx) in [-6.5, 6.5].indexed) {
      final fase = (avanco + (i == 1 ? 0.13 : 0)) % 1;
      final escala = fase < 0.4
          ? 1 - 0.5 * (fase / 0.4)
          : fase < 0.7
          ? 0.5 + 0.65 * ((fase - 0.4) / 0.3)
          : 1.15 - 0.15 * ((fase - 0.7) / 0.3);
      final caixa = Rect.fromCenter(
        center: centro + Offset(dx * k, 0),
        width: 5 * k,
        height: 14 * k * escala,
      );
      canvas.drawRRect(RRect.fromRectAndRadius(caixa, Radius.circular(2.5 * k)), tinta);
    }
  }

  void _ondaQueSai(Canvas canvas, Offset centro, double raio, double traco, double t) {
    canvas.drawCircle(
      centro,
      raio * (1 + 0.6 * t),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = traco
        ..color = nucleo.withValues(alpha: (1 - t) * 0.6),
    );
  }

  /// `teoSquash` — achata e volta, sem o corpo mudar de tamanho no fim.
  void _comSquash(Canvas canvas, Offset centro, double t) {
    final aperto = t < 0.58
        ? 0.0
        : t < 0.78
        ? (t - 0.58) / 0.2
        : (1 - t) / 0.22;
    canvas.translate(centro.dx, centro.dy);
    canvas.scale(1 + 0.12 * aperto, 1 - 0.14 * aperto);
    canvas.translate(-centro.dx, -centro.dy);
  }

  /// O ✓ de `15g`, escrevendo-se conforme a reação avança.
  ///
  /// Os dois segmentos são medidos à mão em vez de fatiados por `computeMetrics`: um traço de
  /// comprimento zero — que é como o ✓ começa — não tem contorno a medir, e o caminho que
  /// tratava esse caso nunca chegava a ser desenhado.
  void _check(Canvas canvas, Offset centro, double k) {
    final comeco = centro + Offset(-9 * k, 0);
    final cotovelo = centro + Offset(-3 * k, 7 * k);
    final fim = centro + Offset(10 * k, -7 * k);
    final descida = (cotovelo - comeco).distance;
    final subida = (fim - cotovelo).distance;

    // `teoCheck` — o traço só começa depois da metade da reação.
    final andado = ((avanco - 0.55) / 0.23).clamp(0.0, 1.0) * (descida + subida);

    // Os dois segmentos entram sempre, cada um com o quanto já andou dele: o segundo com zero
    // é um ponto sobre o cotovelo, que não acrescenta traço nenhum.
    final naDescida = (andado / descida).clamp(0.0, 1.0);
    final naSubida = ((andado - descida) / subida).clamp(0.0, 1.0);
    final risco = Path()..moveTo(comeco.dx, comeco.dy);
    _ate(risco, comeco, cotovelo, naDescida);
    _ate(risco, cotovelo, fim, naSubida);

    canvas.drawPath(
      risco,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = sobreNucleo,
    );
  }

  /// Leva o traço de [de] até [ate] na fração [quanto], sem sair do caminho.
  void _ate(Path risco, Offset de, Offset ate, double quanto) {
    risco.lineTo(de.dx + (ate.dx - de.dx) * quanto, de.dy + (ate.dy - de.dy) * quanto);
  }

  void _olhosDeBarra(
    Canvas canvas,
    Offset centro,
    double k, {
    double piscada = 0,
    double defasagem = 0,
    Color? cor,
  }) {
    final tinta = Paint()..color = cor ?? sobreNucleo;
    for (final (i, dx) in [-6.5, 6.5].indexed) {
      // Os dois olhos piscam fora de sincronia por 80ms — é o que tira o ar de robô.
      final propria = (piscada - (i == 1 ? defasagem : 0)).clamp(0.0, 1.0);
      final altura = 14 * k * (1 - propria * 0.88);
      final caixa = Rect.fromCenter(
        center: centro + Offset(dx * k, 0),
        width: 5 * k,
        height: math.max(altura, 1),
      );
      canvas.drawRRect(RRect.fromRectAndRadius(caixa, Radius.circular(2.5 * k)), tinta);
    }
  }

  void _ondaDeSom(Canvas canvas, Offset centro, double k) {
    final tinta = Paint()..color = sobreNucleo;
    for (final (i, dx) in [-10.5, -3.5, 3.5, 10.5].indexed) {
      final fase = (avanco + i * 0.18) % 1;
      final altura = 14 * k * (0.45 + 0.55 * (0.5 + 0.5 * math.sin(fase * 2 * math.pi)));
      final caixa = Rect.fromCenter(
        center: centro + Offset(dx * k, 0),
        width: 4.5 * k,
        height: altura,
      );
      canvas.drawRRect(RRect.fromRectAndRadius(caixa, Radius.circular(2.25 * k)), tinta);
    }
  }

  void _olhosRedondos(Canvas canvas, Offset centro, double k) {
    final tinta = Paint()..color = sobreNucleo;
    for (final dx in [-7.0, 7.0]) {
      canvas.drawCircle(centro + Offset(dx * k, -4 * k), 3.4 * k, tinta);
    }
  }

  void _olhosDeArco(Canvas canvas, Offset centro, double k) {
    final tinta = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * k
      ..strokeCap = StrokeCap.round
      ..color = sobreNucleo;
    for (final dx in [-7.5, 7.5]) {
      final caixa = Rect.fromCenter(
        center: centro + Offset(dx * k, 0),
        width: 9 * k,
        height: 8 * k,
      );
      canvas.drawArc(caixa, math.pi, math.pi, false, tinta);
    }
  }

  void _bocaReta(Canvas canvas, Offset centro, double k) {
    canvas.drawLine(
      centro + Offset(-8 * k, 9 * k),
      centro + Offset(8 * k, 9 * k),
      Paint()
        ..strokeWidth = 4 * k
        ..strokeCap = StrokeCap.round
        ..color = sobreNucleo,
    );
  }

  @override
  bool shouldRepaint(_PintorDoTeo anterior) =>
      anterior.estado != estado ||
      anterior.avanco != avanco ||
      anterior.nucleo != nucleo ||
      anterior.sobreNucleo != sobreNucleo;
}
