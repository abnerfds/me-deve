import 'package:fake_async/fake_async.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/orbe_do_teo.dart';
import 'package:medeve/estado/momento_do_teo.dart';

void main() {
  group('t15 — o momento do Téo', () {
    test('`15b` entra uma vez e não repete', () {
      final momento = MomentoDoTeo();
      expect(momento.estado, EstadoDoTeo.chegando);

      momento.terminouAReacao();
      expect(momento.estado, EstadoDoTeo.repouso);

      // A entrada acabou: nada a fazer de novo, e nada a avisar.
      var avisos = 0;
      momento.addListener(() => avisos++);
      momento.terminouAReacao();
      expect(momento.estado, EstadoDoTeo.repouso);
      expect(avisos, 0);
    });

    test('quem já chegou começa em repouso — volta de aba não é chegada', () {
      expect(MomentoDoTeo(jaChegou: true).estado, EstadoDoTeo.repouso);
    });

    test('`15c` e `15d` — ouvir vence pensar, e pensar vence falar', () {
      final momento = MomentoDoTeo(jaChegou: true);

      momento.sincronizar(ouvindo: true, pensando: true, falando: true);
      expect(momento.estado, EstadoDoTeo.ouvindo);

      momento.sincronizar(pensando: true, falando: true);
      expect(momento.estado, EstadoDoTeo.pensando);

      momento.sincronizar(falando: true);
      expect(momento.estado, EstadoDoTeo.falando);

      momento.sincronizar();
      expect(momento.estado, EstadoDoTeo.repouso);
    });

    test('`15e` — passados 2s pensando, ele assume que demorou', () {
      fakeAsync((tempo) {
        final momento = MomentoDoTeo(jaChegou: true)..sincronizar(pensando: true);
        expect(momento.estado, EstadoDoTeo.pensando);

        tempo.elapse(esperaAteDemorar - const Duration(milliseconds: 1));
        expect(momento.estado, EstadoDoTeo.pensando);

        tempo.elapse(const Duration(milliseconds: 1));
        expect(momento.estado, EstadoDoTeo.demorando);
      });
    });

    test('a resposta chegando apaga a demora — o próximo pedido recomeça do zero', () {
      fakeAsync((tempo) {
        final momento = MomentoDoTeo(jaChegou: true)..sincronizar(pensando: true);
        tempo.elapse(esperaAteDemorar);
        expect(momento.estado, EstadoDoTeo.demorando);

        momento.sincronizar();
        momento.sincronizar(pensando: true);
        expect(momento.estado, EstadoDoTeo.pensando);
      });
    });

    test('`15g` e `15h` — a reação interrompe o sinal e termina nele', () {
      final momento = MomentoDoTeo(jaChegou: true)..sincronizar(pensando: true);

      momento.reagir(EstadoDoTeo.anotado);
      expect(momento.estado, EstadoDoTeo.anotado);

      // Uma animação por vez: a nova toma o lugar da anterior, sem fila.
      momento.reagir(EstadoDoTeo.quitou);
      expect(momento.estado, EstadoDoTeo.quitou);

      momento.terminouAReacao();
      expect(momento.estado, EstadoDoTeo.pensando);
    });

    test('só as três reações de evento são reação', () {
      final momento = MomentoDoTeo(jaChegou: true);
      expect(() => momento.reagir(EstadoDoTeo.pensando), throwsA(isA<AssertionError>()));
      expect(() => momento.reagir(EstadoDoTeo.naoEntendi), returnsNormally);
    });

    test('`15j` — sem conexão vence tudo, inclusive a reação', () {
      final momento = MomentoDoTeo(jaChegou: true)
        ..reagir(EstadoDoTeo.quitou)
        ..sincronizar(semConexao: true, ouvindo: true);
      expect(momento.estado, EstadoDoTeo.semConexao);

      momento.sincronizar(ouvindo: true);
      expect(momento.estado, EstadoDoTeo.quitou);
    });

    test('`15k` — quieto para o Téo, mas não apaga o offline nem a reação', () {
      final momento = MomentoDoTeo(jaChegou: true)..sincronizar(ouvindo: true);

      momento.ficarQuieto(quieto: true);
      expect(momento.estado, EstadoDoTeo.repouso);

      momento.reagir(EstadoDoTeo.anotado);
      expect(momento.estado, EstadoDoTeo.anotado);

      momento.terminouAReacao();
      expect(momento.estado, EstadoDoTeo.repouso);

      momento.ficarQuieto(quieto: false);
      expect(momento.estado, EstadoDoTeo.ouvindo);
    });

    test('só a mudança de verdade avisa quem escuta', () {
      final momento = MomentoDoTeo(jaChegou: true);
      var avisos = 0;
      momento.addListener(() => avisos++);

      momento.sincronizar(ouvindo: true);
      momento.sincronizar(ouvindo: true);
      momento.ficarQuieto(quieto: false);
      expect(avisos, 1);
    });

    testWidgets('o aviso que chega durante o layout espera o quadro terminar', (tester) async {
      // A rolagem e a mudança de foco chegam nesta fase. Reconstruir aqui é erro do framework,
      // e foi assim que 32 testes caíram antes de a espera existir.
      final momento = MomentoDoTeo(jaChegou: true);
      var avisos = 0;
      momento.escutar(() => avisos++);
      addTearDown(momento.dispose);

      int? avisosNoMeioDoQuadro;
      SchedulerBinding.instance.addPersistentFrameCallback((_) {
        momento.sincronizar(ouvindo: momento.estado != EstadoDoTeo.ouvindo);
        avisosNoMeioDoQuadro ??= avisos;
      });

      await tester.pumpWidget(const SizedBox());

      expect(avisosNoMeioDoQuadro, 0, reason: 'no meio do quadro, ninguém é avisado');
      expect(avisos, greaterThan(0), reason: 'mas o aviso chega, no fim do quadro');
      expect(tester.takeException(), isNull);
    });

    test('o relógio da demora morre junto com o objeto', () {
      fakeAsync((tempo) {
        MomentoDoTeo(jaChegou: true)
          ..sincronizar(pensando: true)
          ..dispose();
        tempo.elapse(const Duration(seconds: 5));
      });
    });
  });
}
