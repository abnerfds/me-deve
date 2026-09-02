//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDeRenomeacao {
  /// Returns a new [PedidoDeRenomeacao] instance.
  PedidoDeRenomeacao({
    required this.nome,
  });

  String nome;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDeRenomeacao &&
    other.nome == nome;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (nome.hashCode);

  @override
  String toString() => 'PedidoDeRenomeacao[nome=$nome]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'nome'] = this.nome;
    return json;
  }

  /// Returns a new [PedidoDeRenomeacao] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDeRenomeacao? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'nome'), 'Required key "PedidoDeRenomeacao[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "PedidoDeRenomeacao[nome]" has a null value in JSON.');
        return true;
      }());

      return PedidoDeRenomeacao(
        nome: mapValueOfType<String>(json, r'nome')!,
      );
    }
    return null;
  }

  static List<PedidoDeRenomeacao> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDeRenomeacao>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDeRenomeacao.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDeRenomeacao> mapFromJson(dynamic json) {
    final map = <String, PedidoDeRenomeacao>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDeRenomeacao.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDeRenomeacao-objects as value to a dart map
  static Map<String, List<PedidoDeRenomeacao>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDeRenomeacao>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDeRenomeacao.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'nome',
  };
}

