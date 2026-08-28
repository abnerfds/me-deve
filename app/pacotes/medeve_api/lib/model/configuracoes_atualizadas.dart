//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class ConfiguracoesAtualizadas {
  /// Returns a new [ConfiguracoesAtualizadas] instance.
  ConfiguracoesAtualizadas({
    this.journalId,
    required this.perfil,
  });

  /// Presente só quando algum toggle mudou de valor
  String? journalId;

  Perfil perfil;

  @override
  bool operator ==(Object other) => identical(this, other) || other is ConfiguracoesAtualizadas &&
    other.journalId == journalId &&
    other.perfil == perfil;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (journalId == null ? 0 : journalId!.hashCode) +
    (perfil.hashCode);

  @override
  String toString() => 'ConfiguracoesAtualizadas[journalId=$journalId, perfil=$perfil]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.journalId != null) {
      json[r'journal_id'] = this.journalId;
    } else {
      json[r'journal_id'] = null;
    }
      json[r'perfil'] = this.perfil;
    return json;
  }

  /// Returns a new [ConfiguracoesAtualizadas] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static ConfiguracoesAtualizadas? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'perfil'), 'Required key "ConfiguracoesAtualizadas[perfil]" is missing from JSON.');
        assert(json[r'perfil'] != null, 'Required key "ConfiguracoesAtualizadas[perfil]" has a null value in JSON.');
        return true;
      }());

      return ConfiguracoesAtualizadas(
        journalId: mapValueOfType<String>(json, r'journal_id'),
        perfil: Perfil.fromJson(json[r'perfil'])!,
      );
    }
    return null;
  }

  static List<ConfiguracoesAtualizadas> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <ConfiguracoesAtualizadas>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = ConfiguracoesAtualizadas.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, ConfiguracoesAtualizadas> mapFromJson(dynamic json) {
    final map = <String, ConfiguracoesAtualizadas>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = ConfiguracoesAtualizadas.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of ConfiguracoesAtualizadas-objects as value to a dart map
  static Map<String, List<ConfiguracoesAtualizadas>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<ConfiguracoesAtualizadas>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = ConfiguracoesAtualizadas.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'perfil',
  };
}

