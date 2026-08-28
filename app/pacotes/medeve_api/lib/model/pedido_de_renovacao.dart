//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDeRenovacao {
  /// Returns a new [PedidoDeRenovacao] instance.
  PedidoDeRenovacao({
    required this.tokenDeRenovacao,
  });

  String tokenDeRenovacao;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDeRenovacao &&
    other.tokenDeRenovacao == tokenDeRenovacao;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (tokenDeRenovacao.hashCode);

  @override
  String toString() => 'PedidoDeRenovacao[tokenDeRenovacao=$tokenDeRenovacao]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'token_de_renovacao'] = this.tokenDeRenovacao;
    return json;
  }

  /// Returns a new [PedidoDeRenovacao] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDeRenovacao? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'token_de_renovacao'), 'Required key "PedidoDeRenovacao[token_de_renovacao]" is missing from JSON.');
        assert(json[r'token_de_renovacao'] != null, 'Required key "PedidoDeRenovacao[token_de_renovacao]" has a null value in JSON.');
        return true;
      }());

      return PedidoDeRenovacao(
        tokenDeRenovacao: mapValueOfType<String>(json, r'token_de_renovacao')!,
      );
    }
    return null;
  }

  static List<PedidoDeRenovacao> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDeRenovacao>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDeRenovacao.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDeRenovacao> mapFromJson(dynamic json) {
    final map = <String, PedidoDeRenovacao>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDeRenovacao.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDeRenovacao-objects as value to a dart map
  static Map<String, List<PedidoDeRenovacao>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDeRenovacao>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDeRenovacao.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'token_de_renovacao',
  };
}

