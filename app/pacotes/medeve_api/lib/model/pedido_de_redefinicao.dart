//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDeRedefinicao {
  /// Returns a new [PedidoDeRedefinicao] instance.
  PedidoDeRedefinicao({
    required this.novaSenha,
    required this.token,
  });

  String novaSenha;

  String token;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDeRedefinicao &&
    other.novaSenha == novaSenha &&
    other.token == token;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (novaSenha.hashCode) +
    (token.hashCode);

  @override
  String toString() => 'PedidoDeRedefinicao[novaSenha=$novaSenha, token=$token]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'nova_senha'] = this.novaSenha;
      json[r'token'] = this.token;
    return json;
  }

  /// Returns a new [PedidoDeRedefinicao] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDeRedefinicao? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'nova_senha'), 'Required key "PedidoDeRedefinicao[nova_senha]" is missing from JSON.');
        assert(json[r'nova_senha'] != null, 'Required key "PedidoDeRedefinicao[nova_senha]" has a null value in JSON.');
        assert(json.containsKey(r'token'), 'Required key "PedidoDeRedefinicao[token]" is missing from JSON.');
        assert(json[r'token'] != null, 'Required key "PedidoDeRedefinicao[token]" has a null value in JSON.');
        return true;
      }());

      return PedidoDeRedefinicao(
        novaSenha: mapValueOfType<String>(json, r'nova_senha')!,
        token: mapValueOfType<String>(json, r'token')!,
      );
    }
    return null;
  }

  static List<PedidoDeRedefinicao> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDeRedefinicao>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDeRedefinicao.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDeRedefinicao> mapFromJson(dynamic json) {
    final map = <String, PedidoDeRedefinicao>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDeRedefinicao.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDeRedefinicao-objects as value to a dart map
  static Map<String, List<PedidoDeRedefinicao>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDeRedefinicao>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDeRedefinicao.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'nova_senha',
    'token',
  };
}

