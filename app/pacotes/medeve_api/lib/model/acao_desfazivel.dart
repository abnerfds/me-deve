//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class AcaoDesfazivel {
  /// Returns a new [AcaoDesfazivel] instance.
  AcaoDesfazivel({
    required this.expiraEm,
    required this.journalId,
  });

  DateTime expiraEm;

  String journalId;

  @override
  bool operator ==(Object other) => identical(this, other) || other is AcaoDesfazivel &&
    other.expiraEm == expiraEm &&
    other.journalId == journalId;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (expiraEm.hashCode) +
    (journalId.hashCode);

  @override
  String toString() => 'AcaoDesfazivel[expiraEm=$expiraEm, journalId=$journalId]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'expira_em'] = this.expiraEm.toUtc().toIso8601String();
      json[r'journal_id'] = this.journalId;
    return json;
  }

  /// Returns a new [AcaoDesfazivel] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static AcaoDesfazivel? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'expira_em'), 'Required key "AcaoDesfazivel[expira_em]" is missing from JSON.');
        assert(json[r'expira_em'] != null, 'Required key "AcaoDesfazivel[expira_em]" has a null value in JSON.');
        assert(json.containsKey(r'journal_id'), 'Required key "AcaoDesfazivel[journal_id]" is missing from JSON.');
        assert(json[r'journal_id'] != null, 'Required key "AcaoDesfazivel[journal_id]" has a null value in JSON.');
        return true;
      }());

      return AcaoDesfazivel(
        expiraEm: mapDateTime(json, r'expira_em', r'')!,
        journalId: mapValueOfType<String>(json, r'journal_id')!,
      );
    }
    return null;
  }

  static List<AcaoDesfazivel> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <AcaoDesfazivel>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = AcaoDesfazivel.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, AcaoDesfazivel> mapFromJson(dynamic json) {
    final map = <String, AcaoDesfazivel>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = AcaoDesfazivel.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of AcaoDesfazivel-objects as value to a dart map
  static Map<String, List<AcaoDesfazivel>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<AcaoDesfazivel>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = AcaoDesfazivel.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'expira_em',
    'journal_id',
  };
}

