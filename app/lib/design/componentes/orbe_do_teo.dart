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
      EstadoDoTeo.pensando => (duracao: Duration(milliseconds: 1600), emLoop: true),
      EstadoDoTeo.demorando => (duracao: Duration(milliseconds: 2000), emLoop: true),
      EstadoDoTeo.falando => (duracao: Duration(milliseconds: 900), emLoop: true),
      EstadoDoTeo.chegando => (duracao: Duration(milliseconds: 420), emLoop: false),
      EstadoDoTeo.anotado => (duracao: Duration(milliseconds: 380), emLoop: false),
      EstadoDoTeo.quitou => (duracao: Duration(milliseconds: 560), emLoop: false),
      EstadoDoTeo.naoEntendi => (duracao: Duration(milliseconds: 300), emLoop: false),
      EstadoDoTeo.semConexao => (duracao: Duration.zero, emLoop: false),
    };

/// Quanto o anel deixa passar, na pele dada (`16f`).
///
/// No escuro ele sobe de 28% para 32%: o fundo escuro come um pouco do anel, e a 28% ele some.
double opacidadeDoAnel(Paleta paleta) => paleta.comSombra ? 0.28 : 0.32;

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
    super.key,
  });

  final EstadoDoTeo estado;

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
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controle = AnimationController(vsync: this);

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
      _terminarSemMover();
      return;
    }
    _avisaPeloRelogio = true;
    _controle.forward(from: 0);
    if (ritmo.emLoop) _controle.repeat();
  }

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;

    return SizedBox(
      width: widget.lado,
      height: widget.lado,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controle,
          builder: (context, _) => CustomPaint(
            painter: _PintorDoTeo(
              estado: widget.estado,
              avanco: _controle.value,
              nucleo: cores.acao,
              sobreNucleo: cores.sobreAcao,
              container: cores.containerVerde,
              opacidadeDoAnel: opacidadeDoAnel(cores),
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
    required this.nucleo,
    required this.sobreNucleo,
    required this.container,
    required this.opacidadeDoAnel,
  });

  final EstadoDoTeo estado;

  /// 0 a 1 dentro do ciclo. Em `prefers-reduced-motion` chega sempre como 1.
  final double avanco;

  final Color nucleo;
  final Color sobreNucleo;
  final Color container;
  final double opacidadeDoAnel;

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
        _anelPulsante(canvas, centro, 42 * k, 4 * k, (avanco + 0.12) % 1);
        _anelPulsante(canvas, centro, 32 * k, 4 * k, avanco);
        _nucleo(canvas, centro, 23 * k);
        _olhosDeBarra(canvas, centro, k, piscada: _piscada(avanco), defasagem: 0.024);
      case EstadoDoTeo.chegando:
        // 0,55 → 1,1 → 1: o overshoot é o que faz parecer que ele chegou, não que apareceu.
        _emEscala(canvas, centro, _overshoot(avanco));
        _anel(canvas, centro, 38 * k, 4 * k);
        _nucleo(canvas, centro, 23 * k);
        _olhosDeBarra(canvas, centro, k);
      case EstadoDoTeo.ouvindo:
        // Dois anéis pulsando, o de fora atrasado — e os olhos viram onda de som.
        _anelPulsante(canvas, centro, 44 * k, 2 * k, (avanco + 0.25) % 1);
        _anelPulsante(canvas, centro, 34 * k, 2 * k, avanco);
        _nucleo(canvas, centro, 23 * k);
        _ondaDeSom(canvas, centro, k);
      case EstadoDoTeo.pensando:
        _anel(canvas, centro, 38 * k, 4 * k);
        _nucleo(canvas, centro, 23 * k);
        _olhosDeBarra(canvas, centro, k);
        // O satélite dá a volta, e para no canto superior direito quando a resposta chega.
        _satelite(canvas, centro, 38 * k, 7 * k, avanco);
      case EstadoDoTeo.demorando:
        _anel(canvas, centro, 38 * k, 4 * k);
        _nucleo(canvas, centro, 23 * k);
        _olhosDeBarra(canvas, centro, k);
        _arcosAbertos(canvas, centro, 44 * k, 3 * k, avanco);
      case EstadoDoTeo.falando:
        // Cadência: o núcleo pulsa no ritmo da fala, sem o corpo saltar de tamanho.
        _anel(canvas, centro, 38 * k, 4 * k);
        _nucleo(canvas, centro, (23 + 1.5 * _vaiEVolta) * k);
        _olhosDeBarra(canvas, centro, k);
      case EstadoDoTeo.anotado:
        _capsula(canvas, centro, k);
      case EstadoDoTeo.quitou:
        _ondaQueSai(canvas, centro, 30 * k, 4 * k, avanco);
        _emEscala(canvas, centro, _pulo(avanco));
        _anel(canvas, centro, 38 * k, 4 * k);
        _nucleo(canvas, centro, 23 * k);
        _olhosDeArco(canvas, centro, k);
      case EstadoDoTeo.naoEntendi:
        canvas.translate(_tremida(avanco) * 3 * k, 0);
        _anel(canvas, centro, 38 * k, 4 * k);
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

  /// 0,55 → 1,1 → 1, com a volta mais lenta que a ida.
  double _overshoot(double t) => t < 0.7 ? 0.55 + 0.55 * (t / 0.7) : 1.1 - 0.1 * ((t - 0.7) / 0.3);

  /// Sobe e desce uma vez, sem saltar no fim.
  double _pulo(double t) => 1 + 0.12 * math.sin(t * math.pi);

  /// Vai e volta rápido, três vezes, e para no lugar.
  double _tremida(double t) => math.sin(t * 3 * 2 * math.pi) * (1 - t);

  /// A piscada acontece num instante do ciclo, não o tempo todo.
  double _piscada(double t) => t > 0.9 ? 1 - ((t - 0.9) / 0.1 - 0.5).abs() * 2 : 0;

  // --- peças ------------------------------------------------------------------

  void _nucleo(Canvas canvas, Offset centro, double raio) {
    canvas.drawCircle(centro, raio, Paint()..color = nucleo);
  }

  void _anel(Canvas canvas, Offset centro, double raio, double traco) {
    canvas.drawCircle(
      centro,
      raio,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = traco
        ..color = nucleo.withValues(alpha: opacidadeDoAnel),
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
      ..color = nucleo.withValues(alpha: 0.18);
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

  void _satelite(Canvas canvas, Offset centro, double raio, double lado, double t) {
    final angulo = t * 2 * math.pi;
    final onde = centro + Offset(math.cos(angulo) * raio, math.sin(angulo) * raio);
    canvas.drawCircle(onde, lado, Paint()..color = nucleo);
  }

  void _arcosAbertos(Canvas canvas, Offset centro, double raio, double traco, double t) {
    final tinta = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = traco
      ..strokeCap = StrokeCap.round
      ..color = nucleo.withValues(alpha: 0.5);
    final giro = t * 2 * math.pi;
    for (final lado in [0.0, math.pi]) {
      canvas.drawArc(
        Rect.fromCircle(center: centro, radius: raio),
        giro + lado,
        math.pi * 0.45,
        false,
        tinta,
      );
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

  void _capsula(Canvas canvas, Offset centro, double k) {
    // O anel também achata junto, senão a cápsula pareceria ter trocado de corpo (`15g`).
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: centro, width: 84 * k, height: 56 * k),
        Radius.circular(28 * k),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * k
        ..color = nucleo.withValues(alpha: 0.22),
    );

    // Encolhe e vira ✓: o corpo achata de propósito, que é o "squash" de `14g`.
    final largura = 56 * k * (1 + 0.08 * math.sin(avanco * math.pi));
    final altura = 36 * k * (1 - 0.08 * math.sin(avanco * math.pi));
    final caixa = Rect.fromCenter(center: centro, width: largura, height: altura);
    canvas.drawRRect(
      RRect.fromRectAndRadius(caixa, Radius.circular(18 * k)),
      Paint()..color = nucleo,
    );
    // O ✓ se desenha conforme a reação avança.
    final risco = Path()
      ..moveTo(centro.dx - 10 * k, centro.dy)
      ..lineTo(centro.dx - 3 * k, centro.dy + 8 * k)
      ..lineTo(centro.dx + 12 * k, centro.dy - 8 * k);
    canvas.drawPath(
      _ateOnde(risco, avanco),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5 * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = sobreNucleo,
    );
  }

  /// O pedaço do caminho que já foi desenhado — é assim que o ✓ "se escreve".
  Path _ateOnde(Path caminho, double t) {
    final saida = Path();
    for (final trecho in caminho.computeMetrics()) {
      saida.addPath(trecho.extractPath(0, trecho.length * t), Offset.zero);
    }
    return saida;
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
