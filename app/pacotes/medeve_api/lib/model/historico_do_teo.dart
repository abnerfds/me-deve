//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class HistoricoDoTeo {
  /// Returns a new [HistoricoDoTeo] instance.
  HistoricoDoTeo({
    required this.comandosGratisPorDia,
    this.comandosGratisRestantes,
    this.mensagens = const [],
    required this.pro,
  });

  int comandosGratisPorDia;

  int? comandosGratisRestantes;

  List<MensagemDaConversa> mensagens;

  bool pro;

  @override
  bool operator ==(Object other) => identical(this, other) || other is HistoricoDoTeo &&
    other.comandosGratisPorDia == comandosGratisPorDia &&
    other.comandosGratisRestantes == comandosGratisRestantes &&
    _deepEquality.equals(other.mensagens, mensagens) &&
    other.pro == pro;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (comandosGratisPorDia.hashCode) +
    (comandosGratisRestantes == null ? 0 : comandosGratisRestantes!.hashCode) +
    (mensagens.hashCode) +
    (pro.hashCode);

  @override
  String toString() => 'HistoricoDoTeo[comandosGratisPorDia=$comandosGratisPorDia, comandosGratisRestantes=$comandosGratisRestantes, mensagens=$mensagens, pro=$pro]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'comandos_gratis_por_dia'] = this.comandosGratisPorDia;
    if (this.comandosGratisRestantes != null) {
      json[r'comandos_gratis_restantes'] = this.comandosGratisRestantes;
    } else {
      json[r'comandos_gratis_restantes'] = null;
    }
      json[r'mensagens'] = this.mensagens;
      json[r'pro'] = this.pro;
    return json;
  }

  /// Returns a new [HistoricoDoTeo] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static HistoricoDoTeo? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'comandos_gratis_por_dia'), 'Required key "HistoricoDoTeo[comandos_gratis_por_dia]" is missing from JSON.');
        assert(json[r'comandos_gratis_por_dia'] != null, 'Required key "HistoricoDoTeo[comandos_gratis_por_dia]" has a null value in JSON.');
        assert(json.containsKey(r'mensagens'), 'Required key "HistoricoDoTeo[mensagens]" is missing from JSON.');
        assert(json[r'mensagens'] != null, 'Required key "HistoricoDoTeo[mensagens]" has a null value in JSON.');
        assert(json.containsKey(r'pro'), 'Required key "HistoricoDoTeo[pro]" is missing from JSON.');
        assert(json[r'pro'] != null, 'Required key "HistoricoDoTeo[pro]" has a null value in JSON.');
        return true;
      }());

      return HistoricoDoTeo(
        comandosGratisPorDia: mapValueOfType<int>(json, r'comandos_gratis_por_dia')!,
        comandosGratisRestantes: mapValueOfType<int>(json, r'comandos_gratis_restantes'),
        mensagens: MensagemDaConversa.listFromJson(json[r'mensagens']),
        pro: mapValueOfType<bool>(json, r'pro')!,
      );
    }
    return null;
  }

  static List<HistoricoDoTeo> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <HistoricoDoTeo>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = HistoricoDoTeo.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, HistoricoDoTeo> mapFromJson(dynamic json) {
    final map = <String, HistoricoDoTeo>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = HistoricoDoTeo.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of HistoricoDoTeo-objects as value to a dart map
  static Map<String, List<HistoricoDoTeo>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<HistoricoDoTeo>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = HistoricoDoTeo.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'comandos_gratis_por_dia',
    'mensagens',
    'pro',
  };
}

