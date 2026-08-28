//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDeCadastro {
  /// Returns a new [PedidoDeCadastro] instance.
  PedidoDeCadastro({
    required this.email,
    required this.nome,
    required this.senha,
  });

  String email;

  String nome;

  String senha;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDeCadastro &&
    other.email == email &&
    other.nome == nome &&
    other.senha == senha;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (email.hashCode) +
    (nome.hashCode) +
    (senha.hashCode);

  @override
  String toString() => 'PedidoDeCadastro[email=$email, nome=$nome, senha=$senha]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'email'] = this.email;
      json[r'nome'] = this.nome;
      json[r'senha'] = this.senha;
    return json;
  }

  /// Returns a new [PedidoDeCadastro] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDeCadastro? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'email'), 'Required key "PedidoDeCadastro[email]" is missing from JSON.');
        assert(json[r'email'] != null, 'Required key "PedidoDeCadastro[email]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "PedidoDeCadastro[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "PedidoDeCadastro[nome]" has a null value in JSON.');
        assert(json.containsKey(r'senha'), 'Required key "PedidoDeCadastro[senha]" is missing from JSON.');
        assert(json[r'senha'] != null, 'Required key "PedidoDeCadastro[senha]" has a null value in JSON.');
        return true;
      }());

      return PedidoDeCadastro(
        email: mapValueOfType<String>(json, r'email')!,
        nome: mapValueOfType<String>(json, r'nome')!,
        senha: mapValueOfType<String>(json, r'senha')!,
      );
    }
    return null;
  }

  static List<PedidoDeCadastro> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDeCadastro>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDeCadastro.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDeCadastro> mapFromJson(dynamic json) {
    final map = <String, PedidoDeCadastro>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDeCadastro.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDeCadastro-objects as value to a dart map
  static Map<String, List<PedidoDeCadastro>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDeCadastro>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDeCadastro.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'email',
    'nome',
    'senha',
  };
}

