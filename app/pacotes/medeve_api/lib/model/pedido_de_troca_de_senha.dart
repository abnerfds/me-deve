//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDeTrocaDeSenha {
  /// Returns a new [PedidoDeTrocaDeSenha] instance.
  PedidoDeTrocaDeSenha({
    required this.novaSenha,
    required this.senhaAtual,
  });

  String novaSenha;

  String senhaAtual;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDeTrocaDeSenha &&
    other.novaSenha == novaSenha &&
    other.senhaAtual == senhaAtual;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (novaSenha.hashCode) +
    (senhaAtual.hashCode);

  @override
  String toString() => 'PedidoDeTrocaDeSenha[novaSenha=$novaSenha, senhaAtual=$senhaAtual]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'nova_senha'] = this.novaSenha;
      json[r'senha_atual'] = this.senhaAtual;
    return json;
  }

  /// Returns a new [PedidoDeTrocaDeSenha] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDeTrocaDeSenha? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'nova_senha'), 'Required key "PedidoDeTrocaDeSenha[nova_senha]" is missing from JSON.');
        assert(json[r'nova_senha'] != null, 'Required key "PedidoDeTrocaDeSenha[nova_senha]" has a null value in JSON.');
        assert(json.containsKey(r'senha_atual'), 'Required key "PedidoDeTrocaDeSenha[senha_atual]" is missing from JSON.');
        assert(json[r'senha_atual'] != null, 'Required key "PedidoDeTrocaDeSenha[senha_atual]" has a null value in JSON.');
        return true;
      }());

      return PedidoDeTrocaDeSenha(
        novaSenha: mapValueOfType<String>(json, r'nova_senha')!,
        senhaAtual: mapValueOfType<String>(json, r'senha_atual')!,
      );
    }
    return null;
  }

  static List<PedidoDeTrocaDeSenha> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDeTrocaDeSenha>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDeTrocaDeSenha.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDeTrocaDeSenha> mapFromJson(dynamic json) {
    final map = <String, PedidoDeTrocaDeSenha>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDeTrocaDeSenha.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDeTrocaDeSenha-objects as value to a dart map
  static Map<String, List<PedidoDeTrocaDeSenha>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDeTrocaDeSenha>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDeTrocaDeSenha.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'nova_senha',
    'senha_atual',
  };
}

