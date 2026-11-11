//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class AvisoDeFimLido {
  /// Returns a new [AvisoDeFimLido] instance.
  AvisoDeFimLido({
    required this.id,
    required this.nome,
  });

  String id;

  String nome;

  @override
  bool operator ==(Object other) => identical(this, other) || other is AvisoDeFimLido &&
    other.id == id &&
    other.nome == nome;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (id.hashCode) +
    (nome.hashCode);

  @override
  String toString() => 'AvisoDeFimLido[id=$id, nome=$nome]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'id'] = this.id;
      json[r'nome'] = this.nome;
    return json;
  }

  /// Returns a new [AvisoDeFimLido] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static AvisoDeFimLido? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'id'), 'Required key "AvisoDeFimLido[id]" is missing from JSON.');
        assert(json[r'id'] != null, 'Required key "AvisoDeFimLido[id]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "AvisoDeFimLido[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "AvisoDeFimLido[nome]" has a null value in JSON.');
        return true;
      }());

      return AvisoDeFimLido(
        id: mapValueOfType<String>(json, r'id')!,
        nome: mapValueOfType<String>(json, r'nome')!,
      );
    }
    return null;
  }

  static List<AvisoDeFimLido> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <AvisoDeFimLido>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = AvisoDeFimLido.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, AvisoDeFimLido> mapFromJson(dynamic json) {
    final map = <String, AvisoDeFimLido>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = AvisoDeFimLido.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of AvisoDeFimLido-objects as value to a dart map
  static Map<String, List<AvisoDeFimLido>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<AvisoDeFimLido>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = AvisoDeFimLido.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'id',
    'nome',
  };
}

