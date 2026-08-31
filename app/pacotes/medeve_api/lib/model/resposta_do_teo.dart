//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class RespostaDoTeo {
  /// Returns a new [RespostaDoTeo] instance.
  RespostaDoTeo({
    this.blocos = const [],
    required this.comandosGratisPorDia,
    this.comandosGratisRestantes,
    required this.mensagemId,
    required this.pro,
  });

  List<BlocoDaConversa> blocos;

  int comandosGratisPorDia;

  int? comandosGratisRestantes;

  String mensagemId;

  bool pro;

  @override
  bool operator ==(Object other) => identical(this, other) || other is RespostaDoTeo &&
    _deepEquality.equals(other.blocos, blocos) &&
    other.comandosGratisPorDia == comandosGratisPorDia &&
    other.comandosGratisRestantes == comandosGratisRestantes &&
    other.mensagemId == mensagemId &&
    other.pro == pro;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (blocos.hashCode) +
    (comandosGratisPorDia.hashCode) +
    (comandosGratisRestantes == null ? 0 : comandosGratisRestantes!.hashCode) +
    (mensagemId.hashCode) +
    (pro.hashCode);

  @override
  String toString() => 'RespostaDoTeo[blocos=$blocos, comandosGratisPorDia=$comandosGratisPorDia, comandosGratisRestantes=$comandosGratisRestantes, mensagemId=$mensagemId, pro=$pro]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'blocos'] = this.blocos;
      json[r'comandos_gratis_por_dia'] = this.comandosGratisPorDia;
    if (this.comandosGratisRestantes != null) {
      json[r'comandos_gratis_restantes'] = this.comandosGratisRestantes;
    } else {
      json[r'comandos_gratis_restantes'] = null;
    }
      json[r'mensagem_id'] = this.mensagemId;
      json[r'pro'] = this.pro;
    return json;
  }

  /// Returns a new [RespostaDoTeo] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static RespostaDoTeo? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'blocos'), 'Required key "RespostaDoTeo[blocos]" is missing from JSON.');
        assert(json[r'blocos'] != null, 'Required key "RespostaDoTeo[blocos]" has a null value in JSON.');
        assert(json.containsKey(r'comandos_gratis_por_dia'), 'Required key "RespostaDoTeo[comandos_gratis_por_dia]" is missing from JSON.');
        assert(json[r'comandos_gratis_por_dia'] != null, 'Required key "RespostaDoTeo[comandos_gratis_por_dia]" has a null value in JSON.');
        assert(json.containsKey(r'mensagem_id'), 'Required key "RespostaDoTeo[mensagem_id]" is missing from JSON.');
        assert(json[r'mensagem_id'] != null, 'Required key "RespostaDoTeo[mensagem_id]" has a null value in JSON.');
        assert(json.containsKey(r'pro'), 'Required key "RespostaDoTeo[pro]" is missing from JSON.');
        assert(json[r'pro'] != null, 'Required key "RespostaDoTeo[pro]" has a null value in JSON.');
        return true;
      }());

      return RespostaDoTeo(
        blocos: BlocoDaConversa.listFromJson(json[r'blocos']),
        comandosGratisPorDia: mapValueOfType<int>(json, r'comandos_gratis_por_dia')!,
        comandosGratisRestantes: mapValueOfType<int>(json, r'comandos_gratis_restantes'),
        mensagemId: mapValueOfType<String>(json, r'mensagem_id')!,
        pro: mapValueOfType<bool>(json, r'pro')!,
      );
    }
    return null;
  }

  static List<RespostaDoTeo> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <RespostaDoTeo>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = RespostaDoTeo.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, RespostaDoTeo> mapFromJson(dynamic json) {
    final map = <String, RespostaDoTeo>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = RespostaDoTeo.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of RespostaDoTeo-objects as value to a dart map
  static Map<String, List<RespostaDoTeo>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<RespostaDoTeo>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = RespostaDoTeo.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'blocos',
    'comandos_gratis_por_dia',
    'mensagem_id',
    'pro',
  };
}

