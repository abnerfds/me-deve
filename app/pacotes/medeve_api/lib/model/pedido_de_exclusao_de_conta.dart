//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDeExclusaoDeConta {
  /// Returns a new [PedidoDeExclusaoDeConta] instance.
  PedidoDeExclusaoDeConta({
    required this.senha,
  });

  String senha;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDeExclusaoDeConta &&
    other.senha == senha;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (senha.hashCode);

  @override
  String toString() => 'PedidoDeExclusaoDeConta[senha=$senha]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'senha'] = this.senha;
    return json;
  }

  /// Returns a new [PedidoDeExclusaoDeConta] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDeExclusaoDeConta? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'senha'), 'Required key "PedidoDeExclusaoDeConta[senha]" is missing from JSON.');
        assert(json[r'senha'] != null, 'Required key "PedidoDeExclusaoDeConta[senha]" has a null value in JSON.');
        return true;
      }());

      return PedidoDeExclusaoDeConta(
        senha: mapValueOfType<String>(json, r'senha')!,
      );
    }
    return null;
  }

  static List<PedidoDeExclusaoDeConta> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDeExclusaoDeConta>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDeExclusaoDeConta.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDeExclusaoDeConta> mapFromJson(dynamic json) {
    final map = <String, PedidoDeExclusaoDeConta>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDeExclusaoDeConta.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDeExclusaoDeConta-objects as value to a dart map
  static Map<String, List<PedidoDeExclusaoDeConta>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDeExclusaoDeConta>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDeExclusaoDeConta.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'senha',
  };
}

