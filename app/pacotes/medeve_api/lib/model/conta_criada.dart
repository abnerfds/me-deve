//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class ContaCriada {
  /// Returns a new [ContaCriada] instance.
  ContaCriada({
    required this.perfil,
    required this.sessao,
  });

  Perfil perfil;

  Sessao sessao;

  @override
  bool operator ==(Object other) => identical(this, other) || other is ContaCriada &&
    other.perfil == perfil &&
    other.sessao == sessao;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (perfil.hashCode) +
    (sessao.hashCode);

  @override
  String toString() => 'ContaCriada[perfil=$perfil, sessao=$sessao]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'perfil'] = this.perfil;
      json[r'sessao'] = this.sessao;
    return json;
  }

  /// Returns a new [ContaCriada] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static ContaCriada? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'perfil'), 'Required key "ContaCriada[perfil]" is missing from JSON.');
        assert(json[r'perfil'] != null, 'Required key "ContaCriada[perfil]" has a null value in JSON.');
        assert(json.containsKey(r'sessao'), 'Required key "ContaCriada[sessao]" is missing from JSON.');
        assert(json[r'sessao'] != null, 'Required key "ContaCriada[sessao]" has a null value in JSON.');
        return true;
      }());

      return ContaCriada(
        perfil: Perfil.fromJson(json[r'perfil'])!,
        sessao: Sessao.fromJson(json[r'sessao'])!,
      );
    }
    return null;
  }

  static List<ContaCriada> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <ContaCriada>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = ContaCriada.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, ContaCriada> mapFromJson(dynamic json) {
    final map = <String, ContaCriada>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = ContaCriada.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of ContaCriada-objects as value to a dart map
  static Map<String, List<ContaCriada>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<ContaCriada>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = ContaCriada.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'perfil',
    'sessao',
  };
}

