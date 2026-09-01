import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../design/componentes/orbe_do_teo.dart';

/// Depois de 2s pensando, o Téo assume que demorou (`15e`).
const esperaAteDemorar = Duration(seconds: 2);

/// Quem decide em que momento o Téo está (`t15`).
///
/// Existe para que a regra "uma animação por vez, a nova interrompe a anterior" fique num lugar
/// só. As telas contam o que está acontecendo — chegou resposta, o microfone abriu, a rede caiu —
/// e não escolhem gesto; a escolha é aqui, senão duas telas discordariam sobre o que o Téo faz.
class MomentoDoTeo extends ChangeNotifier {
  MomentoDoTeo({bool jaChegou = false}) : _entrando = !jaChegou {
    _estado = _decidir();
  }

  /// `15b` — a entrada com overshoot é uma vez por sessão, não a cada troca de aba.
  bool _entrando;

  late EstadoDoTeo _estado;
  EstadoDoTeo? _reacao;
  bool _quieto = false;
  Timer? _relogioDaDemora;

  /// Sinais que a tela mantém atualizados.
  bool _ouvindo = false;
  bool _pensando = false;
  bool _falando = false;
  bool _semConexao = false;
  bool _demorou = false;

  /// O que desenhar agora.
  EstadoDoTeo get estado => _estado;

  /// Escuta as mudanças de gesto de dentro de um `State`, sem risco de reconstruir no meio de
  /// um quadro.
  ///
  /// Existe porque dois dos sinais chegam durante o layout: a rolagem da lista e a mudança de
  /// foco do campo. Reconstruir ali é erro do framework, então o aviso espera o quadro terminar.
  void escutar(VoidCallback aoMudar) {
    addListener(() {
      if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
        SchedulerBinding.instance.addPostFrameCallback((_) => aoMudar());
        return;
      }
      aoMudar();
    });
  }

  /// Uma reação de evento (`15g`, `15h`, `15i`). Interrompe o que estiver tocando.
  void reagir(EstadoDoTeo reacao) {
    assert(
      reacao == EstadoDoTeo.anotado ||
          reacao == EstadoDoTeo.quitou ||
          reacao == EstadoDoTeo.naoEntendi,
      'Só anotado, quitou e não entendi são reações de evento.',
    );
    _reacao = reacao;
    _recalcular();
  }

  /// A reação acabou — o Téo volta ao que os sinais disserem (`t15`: termina no repouso).
  ///
  /// A entrada de `15b` termina pela mesma porta: para quem desenha, as duas são um movimento
  /// que acabou.
  void terminouAReacao() {
    if (_entrando) {
      _entrando = false;
    } else if (_reacao != null) {
      _reacao = null;
    } else {
      return;
    }
    _recalcular();
  }

  /// `15k` — enquanto o usuário digita ou rola, o Téo fica quieto: movimento periférico
  /// atrapalha a leitura de valores. Vale também para diálogo destrutivo, onde simpatia não cabe.
  void ficarQuieto({required bool quieto}) {
    if (_quieto == quieto) return;
    _quieto = quieto;
    _recalcular();
  }

  /// O que a tela sabe. Só o que muda chega como mudança de gesto.
  void sincronizar({
    bool ouvindo = false,
    bool pensando = false,
    bool falando = false,
    bool semConexao = false,
  }) {
    if (_ouvindo == ouvindo &&
        _pensando == pensando &&
        _falando == falando &&
        _semConexao == semConexao) {
      return;
    }
    _ouvindo = ouvindo;
    _falando = falando;
    _semConexao = semConexao;

    if (_pensando != pensando) {
      _pensando = pensando;
      _relogioDaDemora?.cancel();
      _demorou = false;
      if (pensando) {
        _relogioDaDemora = Timer(esperaAteDemorar, () {
          _demorou = true;
          _recalcular();
        });
      }
    }
    _recalcular();
  }

  void _recalcular() {
    final novo = _decidir();
    if (novo == _estado) return;
    _estado = novo;
    notifyListeners();
  }

  /// A ordem importa: a reação vence o sinal, e o offline vence tudo — não há gesto amigável
  /// para dizer que o Téo não está lá.
  EstadoDoTeo _decidir() {
    if (_semConexao) return EstadoDoTeo.semConexao;
    if (_reacao != null) return _reacao!;
    if (_entrando) return EstadoDoTeo.chegando;
    if (_quieto) return EstadoDoTeo.repouso;
    if (_ouvindo) return EstadoDoTeo.ouvindo;
    if (_pensando) return _demorou ? EstadoDoTeo.demorando : EstadoDoTeo.pensando;
    if (_falando) return EstadoDoTeo.falando;
    return EstadoDoTeo.repouso;
  }

  @override
  void dispose() {
    _relogioDaDemora?.cancel();
    super.dispose();
  }
}
