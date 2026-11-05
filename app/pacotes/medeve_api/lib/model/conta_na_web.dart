//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class ContaNaWeb {
  /// Returns a new [ContaNaWeb] instance.
  ContaNaWeb({
    required this.perfil,
    required this.sessao,
  });

  Perfil perfil;

  SessaoDaWeb sessao;

  @override
  bool operator ==(Object other) => identical(this, other) || other is ContaNaWeb &&
    other.perfil == perfil &&
    other.sessao == sessao;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (perfil.hashCode) +
    (sessao.hashCode);

  @override
  String toString() => 'ContaNaWeb[perfil=$perfil, sessao=$sessao]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'perfil'] = this.perfil;
      json[r'sessao'] = this.sessao;
    return json;
  }

  /// Returns a new [ContaNaWeb] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static ContaNaWeb? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'perfil'), 'Required key "ContaNaWeb[perfil]" is missing from JSON.');
        assert(json[r'perfil'] != null, 'Required key "ContaNaWeb[perfil]" has a null value in JSON.');
        assert(json.containsKey(r'sessao'), 'Required key "ContaNaWeb[sessao]" is missing from JSON.');
        assert(json[r'sessao'] != null, 'Required key "ContaNaWeb[sessao]" has a null value in JSON.');
        return true;
      }());

      return ContaNaWeb(
        perfil: Perfil.fromJson(json[r'perfil'])!,
        sessao: SessaoDaWeb.fromJson(json[r'sessao'])!,
      );
    }
    return null;
  }

  static List<ContaNaWeb> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <ContaNaWeb>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = ContaNaWeb.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, ContaNaWeb> mapFromJson(dynamic json) {
    final map = <String, ContaNaWeb>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = ContaNaWeb.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of ContaNaWeb-objects as value to a dart map
  static Map<String, List<ContaNaWeb>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<ContaNaWeb>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = ContaNaWeb.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'perfil',
    'sessao',
  };
}

