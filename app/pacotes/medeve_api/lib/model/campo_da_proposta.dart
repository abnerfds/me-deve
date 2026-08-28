//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class CampoDaProposta {
  /// Returns a new [CampoDaProposta] instance.
  CampoDaProposta({
    this.nota,
    required this.rotulo,
    required this.valor,
  });

  String? nota;

  String rotulo;

  String valor;

  @override
  bool operator ==(Object other) => identical(this, other) || other is CampoDaProposta &&
    other.nota == nota &&
    other.rotulo == rotulo &&
    other.valor == valor;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (nota == null ? 0 : nota!.hashCode) +
    (rotulo.hashCode) +
    (valor.hashCode);

  @override
  String toString() => 'CampoDaProposta[nota=$nota, rotulo=$rotulo, valor=$valor]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.nota != null) {
      json[r'nota'] = this.nota;
    } else {
      json[r'nota'] = null;
    }
      json[r'rotulo'] = this.rotulo;
      json[r'valor'] = this.valor;
    return json;
  }

  /// Returns a new [CampoDaProposta] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static CampoDaProposta? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'rotulo'), 'Required key "CampoDaProposta[rotulo]" is missing from JSON.');
        assert(json[r'rotulo'] != null, 'Required key "CampoDaProposta[rotulo]" has a null value in JSON.');
        assert(json.containsKey(r'valor'), 'Required key "CampoDaProposta[valor]" is missing from JSON.');
        assert(json[r'valor'] != null, 'Required key "CampoDaProposta[valor]" has a null value in JSON.');
        return true;
      }());

      return CampoDaProposta(
        nota: mapValueOfType<String>(json, r'nota'),
        rotulo: mapValueOfType<String>(json, r'rotulo')!,
        valor: mapValueOfType<String>(json, r'valor')!,
      );
    }
    return null;
  }

  static List<CampoDaProposta> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <CampoDaProposta>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = CampoDaProposta.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, CampoDaProposta> mapFromJson(dynamic json) {
    final map = <String, CampoDaProposta>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = CampoDaProposta.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of CampoDaProposta-objects as value to a dart map
  static Map<String, List<CampoDaProposta>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<CampoDaProposta>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = CampoDaProposta.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'rotulo',
    'valor',
  };
}

