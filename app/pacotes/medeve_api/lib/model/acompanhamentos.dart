//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class Acompanhamentos {
  /// Returns a new [Acompanhamentos] instance.
  Acompanhamentos({
    this.avisos = const [],
    this.quemEmprestou = const [],
  });

  List<AvisoDeFimLido> avisos;

  List<QuemEmprestou> quemEmprestou;

  @override
  bool operator ==(Object other) => identical(this, other) || other is Acompanhamentos &&
    _deepEquality.equals(other.avisos, avisos) &&
    _deepEquality.equals(other.quemEmprestou, quemEmprestou);

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (avisos.hashCode) +
    (quemEmprestou.hashCode);

  @override
  String toString() => 'Acompanhamentos[avisos=$avisos, quemEmprestou=$quemEmprestou]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'avisos'] = this.avisos;
      json[r'quem_emprestou'] = this.quemEmprestou;
    return json;
  }

  /// Returns a new [Acompanhamentos] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static Acompanhamentos? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'avisos'), 'Required key "Acompanhamentos[avisos]" is missing from JSON.');
        assert(json[r'avisos'] != null, 'Required key "Acompanhamentos[avisos]" has a null value in JSON.');
        assert(json.containsKey(r'quem_emprestou'), 'Required key "Acompanhamentos[quem_emprestou]" is missing from JSON.');
        assert(json[r'quem_emprestou'] != null, 'Required key "Acompanhamentos[quem_emprestou]" has a null value in JSON.');
        return true;
      }());

      return Acompanhamentos(
        avisos: AvisoDeFimLido.listFromJson(json[r'avisos']),
        quemEmprestou: QuemEmprestou.listFromJson(json[r'quem_emprestou']),
      );
    }
    return null;
  }

  static List<Acompanhamentos> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <Acompanhamentos>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = Acompanhamentos.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, Acompanhamentos> mapFromJson(dynamic json) {
    final map = <String, Acompanhamentos>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = Acompanhamentos.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of Acompanhamentos-objects as value to a dart map
  static Map<String, List<Acompanhamentos>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<Acompanhamentos>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = Acompanhamentos.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'avisos',
    'quem_emprestou',
  };
}

