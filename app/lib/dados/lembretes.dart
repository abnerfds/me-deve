import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as fusos;
import 'package:timezone/timezone.dart' as tz;

/// O que o app tem para lembrar hoje.
class LembreteDeHoje {
  const LembreteDeHoje({required this.atrasados, required this.primeiroNome});

  /// Quantas pessoas estão atrasadas agora.
  final int atrasados;

  /// O primeiro nome de quem está atrasado há mais tempo. Nulo quando não há ninguém.
  final String? primeiroNome;
}

/// Os lembretes de cobrança de `1l`.
///
/// Enquanto o projeto do Firebase não existir, eles são **locais**: agendados na abertura do
/// app, a partir do que a lista trouxe. É uma aproximação honesta — o servidor é quem sabe, a
/// qualquer hora, quem atrasou, e com FCM o lembrete passa a sair de lá (docs/plano.md).
abstract interface class Lembretes {
  /// Pede a permissão de notificação e prepara os canais. `false` se a pessoa recusar.
  Future<bool> preparar();

  /// `true` se o celular não deixa o app notificar: recusado no pedido ou desligado depois, nas
  /// configurações. Não pergunta nada — só lê.
  Future<bool> bloqueadas();

  /// Reagenda tudo a partir do estado de agora. Chamado sempre que a lista carrega.
  Future<void> sincronizar({
    required bool avisarAtraso,
    required bool todoDia,
    required LembreteDeHoje hoje,
  });
}

/// O texto do lembrete diário (`1l`: "Às 9h, só se houver atraso").
///
/// Fica fora do adaptador de propósito: é a única decisão de verdade aqui, e é o que o teste
/// verifica. Nulo quando não há nada a dizer — e aí nada é agendado.
String? textoDoLembrete(LembreteDeHoje hoje) {
  if (hoje.atrasados == 0) return null;
  final nome = hoje.primeiroNome;
  if (hoje.atrasados == 1 && nome != null) {
    return '$nome está te devendo — que tal lembrar hoje?';
  }
  // Sem o nome, sobra a contagem — e ela concorda: uma pessoa atrasada não são "1 pessoas".
  final plural = hoje.atrasados == 1;
  return plural
      ? '1 pessoa está atrasada com você.'
      : '${hoje.atrasados} pessoas estão atrasadas com você.';
}

/// A hora do lembrete diário, em São Paulo. Passou das 9h, fica para amanhã.
tz.TZDateTime proximoHorario(tz.TZDateTime agora, {int hora = 9}) {
  final hoje = tz.TZDateTime(agora.location, agora.year, agora.month, agora.day, hora);
  return hoje.isAfter(agora) ? hoje : hoje.add(const Duration(days: 1));
}

/// O fuso em que o lembrete cai. Fixo em São Paulo: RN-146 fala nas 9h da manhã de quem usa o
/// app, e `tz.local` é UTC até alguém chamar `setLocalLocation` — o que só acontecia dentro de
/// `preparar()`, deixando quem já tinha o interruptor ligado com aviso às 6h.
tz.Location fusoDoLembrete() {
  if (!_fusosCarregados) {
    fusos.initializeTimeZones();
    _fusosCarregados = true;
  }
  return tz.getLocation('America/Sao_Paulo');
}

bool _fusosCarregados = false;

/// O dia civil de São Paulo, que é o "hoje" do produto (RN-060, RN-063).
///
/// `DateTime.now()` devolve o dia do relógio do aparelho: quem está em Fernando de Noronha
/// depois da meia-noite, ou fora do país, mandaria uma data no futuro e levaria 422 num campo
/// que nunca preencheu.
DateTime hojeEmSaoPaulo() => diaEmSaoPaulo(DateTime.now());

/// O dia civil de São Paulo de um instante qualquer.
///
/// Separado de [hojeEmSaoPaulo] para poder ser verificado com um instante escolhido: um teste
/// que compare "agora" com "agora" concorda com o relógio da máquina onde roda, e passaria
/// verde numa máquina que já esteja em São Paulo mesmo se a conversão sumisse.
DateTime diaEmSaoPaulo(DateTime instante) {
  final agora = tz.TZDateTime.from(instante, fusoDoLembrete());
  return DateTime(agora.year, agora.month, agora.day);
}

/// O agendamento que sai do estado de agora (RN-146). Nulo quando não há nada a lembrar.
typedef AgendamentoDeLembrete = ({String texto, tz.TZDateTime quando, bool repete});

/// Decide o que agendar. Fora do adaptador porque é a regra, não o plugin: os dois interruptores
/// de `1l` valem juntos — sem "avisar quando alguém atrasar" não há lembrete nenhum, e sem
/// "lembrar todo dia" o aviso não se repete.
AgendamentoDeLembrete? agendamentoDoLembrete({
  required bool avisarAtraso,
  required bool todoDia,
  required LembreteDeHoje hoje,
  required tz.TZDateTime agora,
}) {
  if (!avisarAtraso) return null;
  final texto = textoDoLembrete(hoje);
  if (texto == null) return null;
  return (texto: texto, quando: proximoHorario(agora), repete: todoDia);
}

//: O identificador do lembrete diário. Reagendar com o mesmo id substitui o anterior.
const _idDoDiario = 1;

// Fora da cobertura: adaptador sobre o plugin de notificações. O texto e o horário — que são as
// decisões — moram nas funções acima, com teste.
// coverage:ignore-start
class LembretesDoAndroid implements Lembretes {
  LembretesDoAndroid([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// O `initialize` do plugin, uma vez só. Agendar sem ele não tem ícone padrão nem fuso: quem
  /// abria o app com o lembrete desligado e o ligava em Ajustes ficava sem aviso nenhum.
  Future<void>? _iniciado;

  static const _canal = AndroidNotificationDetails(
    'lembretes',
    'Lembretes de cobrança',
    channelDescription: 'Avisa quando alguém está te devendo há mais tempo do que combinado.',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
    // Só a silhueta: a barra de status pinta o ícone pelo alfa, e o ícone colorido do app vira
    // um quadrado branco. `res/raw/keep.xml` o protege do encolhimento do release.
    icon: 'ic_notificacao',
    color: Color(0xFF197A34),
  );

  Future<void> _iniciar() => _iniciado ??= () async {
    tz.setLocalLocation(fusoDoLembrete());
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notificacao'),
      ),
    );
  }();

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  @override
  Future<bool> preparar() async {
    await _iniciar();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<bool> bloqueadas() async {
    await _iniciar();
    return !(await _android?.areNotificationsEnabled() ?? false);
  }

  @override
  Future<void> sincronizar({
    required bool avisarAtraso,
    required bool todoDia,
    required LembreteDeHoje hoje,
  }) async {
    await _iniciar();
    await _plugin.cancel(id: _idDoDiario);

    final fuso = fusoDoLembrete();
    final agendamento = agendamentoDoLembrete(
      avisarAtraso: avisarAtraso,
      todoDia: todoDia,
      hoje: hoje,
      agora: tz.TZDateTime.now(fuso),
    );
    if (agendamento == null) return;
    // Notificação bloqueada: o alarme dispararia todo dia para nada aparecer.
    if (!(await _android?.areNotificationsEnabled() ?? false)) return;

    await _plugin.zonedSchedule(
      id: _idDoDiario,
      title: 'Me Deve',
      body: agendamento.texto,
      scheduledDate: agendamento.quando,
      notificationDetails: const NotificationDetails(android: _canal),
      // Inexato de propósito: alarme exato exige permissão especial no Android 12+, e um
      // lembrete de cobrança não precisa cair no segundo certo.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: agendamento.repete ? DateTimeComponents.time : null,
    );
  }
}
// coverage:ignore-end

/// Aparelho sem notificação — o padrão dos testes.
class SemLembretes implements Lembretes {
  const SemLembretes();

  @override
  Future<bool> preparar() async => false;

  @override
  Future<bool> bloqueadas() async => false;

  @override
  Future<void> sincronizar({
    required bool avisarAtraso,
    required bool todoDia,
    required LembreteDeHoje hoje,
  }) async {}
}
