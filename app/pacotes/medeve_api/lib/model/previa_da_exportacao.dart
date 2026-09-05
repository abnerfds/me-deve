//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PreviaDaExportacao {
  /// Returns a new [PreviaDaExportacao] instance.
  PreviaDaExportacao({
    required this.dividas,
    required this.pagamentos,
    required this.pessoas,
    required this.titulo,
  });

  int dividas;

  int pagamentos;

  int pessoas;

  String titulo;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PreviaDaExportacao &&
    other.dividas == dividas &&
    other.pagamentos == pagamentos &&
    other.pessoas == pessoas &&
    other.titulo == titulo;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (dividas.hashCode) +
    (pagamentos.hashCode) +
    (pessoas.hashCode) +
    (titulo.hashCode);

  @override
  String toString() => 'PreviaDaExportacao[dividas=$dividas, pagamentos=$pagamentos, pessoas=$pessoas, titulo=$titulo]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'dividas'] = this.dividas;
      json[r'pagamentos'] = this.pagamentos;
      json[r'pessoas'] = this.pessoas;
      json[r'titulo'] = this.titulo;
    return json;
  }

  /// Returns a new [PreviaDaExportacao] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PreviaDaExportacao? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'dividas'), 'Required key "PreviaDaExportacao[dividas]" is missing from JSON.');
        assert(json[r'dividas'] != null, 'Required key "PreviaDaExportacao[dividas]" has a null value in JSON.');
        assert(json.containsKey(r'pagamentos'), 'Required key "PreviaDaExportacao[pagamentos]" is missing from JSON.');
        assert(json[r'pagamentos'] != null, 'Required key "PreviaDaExportacao[pagamentos]" has a null value in JSON.');
        assert(json.containsKey(r'pessoas'), 'Required key "PreviaDaExportacao[pessoas]" is missing from JSON.');
        assert(json[r'pessoas'] != null, 'Required key "PreviaDaExportacao[pessoas]" has a null value in JSON.');
        assert(json.containsKey(r'titulo'), 'Required key "PreviaDaExportacao[titulo]" is missing from JSON.');
        assert(json[r'titulo'] != null, 'Required key "PreviaDaExportacao[titulo]" has a null value in JSON.');
        return true;
      }());

      return PreviaDaExportacao(
        dividas: mapValueOfType<int>(json, r'dividas')!,
        pagamentos: mapValueOfType<int>(json, r'pagamentos')!,
        pessoas: mapValueOfType<int>(json, r'pessoas')!,
        titulo: mapValueOfType<String>(json, r'titulo')!,
      );
    }
    return null;
  }

  static List<PreviaDaExportacao> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PreviaDaExportacao>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PreviaDaExportacao.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PreviaDaExportacao> mapFromJson(dynamic json) {
    final map = <String, PreviaDaExportacao>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PreviaDaExportacao.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PreviaDaExportacao-objects as value to a dart map
  static Map<String, List<PreviaDaExportacao>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PreviaDaExportacao>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PreviaDaExportacao.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'dividas',
    'pagamentos',
    'pessoas',
    'titulo',
  };
}

