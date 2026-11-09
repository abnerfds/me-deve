//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class ConviteAceito {
  /// Returns a new [ConviteAceito] instance.
  ConviteAceito({
    required this.nome,
    required this.quemEmprestouId,
  });

  String nome;

  String quemEmprestouId;

  @override
  bool operator ==(Object other) => identical(this, other) || other is ConviteAceito &&
    other.nome == nome &&
    other.quemEmprestouId == quemEmprestouId;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (nome.hashCode) +
    (quemEmprestouId.hashCode);

  @override
  String toString() => 'ConviteAceito[nome=$nome, quemEmprestouId=$quemEmprestouId]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'nome'] = this.nome;
      json[r'quem_emprestou_id'] = this.quemEmprestouId;
    return json;
  }

  /// Returns a new [ConviteAceito] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static ConviteAceito? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'nome'), 'Required key "ConviteAceito[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "ConviteAceito[nome]" has a null value in JSON.');
        assert(json.containsKey(r'quem_emprestou_id'), 'Required key "ConviteAceito[quem_emprestou_id]" is missing from JSON.');
        assert(json[r'quem_emprestou_id'] != null, 'Required key "ConviteAceito[quem_emprestou_id]" has a null value in JSON.');
        return true;
      }());

      return ConviteAceito(
        nome: mapValueOfType<String>(json, r'nome')!,
        quemEmprestouId: mapValueOfType<String>(json, r'quem_emprestou_id')!,
      );
    }
    return null;
  }

  static List<ConviteAceito> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <ConviteAceito>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = ConviteAceito.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, ConviteAceito> mapFromJson(dynamic json) {
    final map = <String, ConviteAceito>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = ConviteAceito.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of ConviteAceito-objects as value to a dart map
  static Map<String, List<ConviteAceito>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<ConviteAceito>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = ConviteAceito.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'nome',
    'quem_emprestou_id',
  };
}

