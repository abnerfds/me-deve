//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class SessaoDaWeb {
  /// Returns a new [SessaoDaWeb] instance.
  SessaoDaWeb({
    required this.expiraEm,
    required this.tokenDeAcesso,
  });

  DateTime expiraEm;

  String tokenDeAcesso;

  @override
  bool operator ==(Object other) => identical(this, other) || other is SessaoDaWeb &&
    other.expiraEm == expiraEm &&
    other.tokenDeAcesso == tokenDeAcesso;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (expiraEm.hashCode) +
    (tokenDeAcesso.hashCode);

  @override
  String toString() => 'SessaoDaWeb[expiraEm=$expiraEm, tokenDeAcesso=$tokenDeAcesso]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'expira_em'] = this.expiraEm.toUtc().toIso8601String();
      json[r'token_de_acesso'] = this.tokenDeAcesso;
    return json;
  }

  /// Returns a new [SessaoDaWeb] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static SessaoDaWeb? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'expira_em'), 'Required key "SessaoDaWeb[expira_em]" is missing from JSON.');
        assert(json[r'expira_em'] != null, 'Required key "SessaoDaWeb[expira_em]" has a null value in JSON.');
        assert(json.containsKey(r'token_de_acesso'), 'Required key "SessaoDaWeb[token_de_acesso]" is missing from JSON.');
        assert(json[r'token_de_acesso'] != null, 'Required key "SessaoDaWeb[token_de_acesso]" has a null value in JSON.');
        return true;
      }());

      return SessaoDaWeb(
        expiraEm: mapDateTime(json, r'expira_em', r'')!,
        tokenDeAcesso: mapValueOfType<String>(json, r'token_de_acesso')!,
      );
    }
    return null;
  }

  static List<SessaoDaWeb> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <SessaoDaWeb>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = SessaoDaWeb.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, SessaoDaWeb> mapFromJson(dynamic json) {
    final map = <String, SessaoDaWeb>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = SessaoDaWeb.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of SessaoDaWeb-objects as value to a dart map
  static Map<String, List<SessaoDaWeb>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<SessaoDaWeb>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = SessaoDaWeb.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'expira_em',
    'token_de_acesso',
  };
}

