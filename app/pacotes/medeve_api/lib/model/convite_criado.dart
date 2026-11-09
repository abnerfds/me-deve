//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class ConviteCriado {
  /// Returns a new [ConviteCriado] instance.
  ConviteCriado({
    this.link,
    required this.por,
    required this.valeAte,
  });

  String? link;

  String por;

  DateTime valeAte;

  @override
  bool operator ==(Object other) => identical(this, other) || other is ConviteCriado &&
    other.link == link &&
    other.por == por &&
    other.valeAte == valeAte;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (link == null ? 0 : link!.hashCode) +
    (por.hashCode) +
    (valeAte.hashCode);

  @override
  String toString() => 'ConviteCriado[link=$link, por=$por, valeAte=$valeAte]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.link != null) {
      json[r'link'] = this.link;
    } else {
      json[r'link'] = null;
    }
      json[r'por'] = this.por;
      json[r'vale_ate'] = this.valeAte.toUtc().toIso8601String();
    return json;
  }

  /// Returns a new [ConviteCriado] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static ConviteCriado? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'por'), 'Required key "ConviteCriado[por]" is missing from JSON.');
        assert(json[r'por'] != null, 'Required key "ConviteCriado[por]" has a null value in JSON.');
        assert(json.containsKey(r'vale_ate'), 'Required key "ConviteCriado[vale_ate]" is missing from JSON.');
        assert(json[r'vale_ate'] != null, 'Required key "ConviteCriado[vale_ate]" has a null value in JSON.');
        return true;
      }());

      return ConviteCriado(
        link: mapValueOfType<String>(json, r'link'),
        por: mapValueOfType<String>(json, r'por')!,
        valeAte: mapDateTime(json, r'vale_ate', r'')!,
      );
    }
    return null;
  }

  static List<ConviteCriado> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <ConviteCriado>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = ConviteCriado.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, ConviteCriado> mapFromJson(dynamic json) {
    final map = <String, ConviteCriado>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = ConviteCriado.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of ConviteCriado-objects as value to a dart map
  static Map<String, List<ConviteCriado>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<ConviteCriado>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = ConviteCriado.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'por',
    'vale_ate',
  };
}

