//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PreviaDoConvite {
  /// Returns a new [PreviaDoConvite] instance.
  PreviaDoConvite({
    required this.jaAcompanha,
    required this.quantidadeDeDividas,
    required this.quemConvidou,
    required this.valeAte,
  });

  bool jaAcompanha;

  int quantidadeDeDividas;

  String quemConvidou;

  DateTime valeAte;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PreviaDoConvite &&
    other.jaAcompanha == jaAcompanha &&
    other.quantidadeDeDividas == quantidadeDeDividas &&
    other.quemConvidou == quemConvidou &&
    other.valeAte == valeAte;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (jaAcompanha.hashCode) +
    (quantidadeDeDividas.hashCode) +
    (quemConvidou.hashCode) +
    (valeAte.hashCode);

  @override
  String toString() => 'PreviaDoConvite[jaAcompanha=$jaAcompanha, quantidadeDeDividas=$quantidadeDeDividas, quemConvidou=$quemConvidou, valeAte=$valeAte]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'ja_acompanha'] = this.jaAcompanha;
      json[r'quantidade_de_dividas'] = this.quantidadeDeDividas;
      json[r'quem_convidou'] = this.quemConvidou;
      json[r'vale_ate'] = this.valeAte.toUtc().toIso8601String();
    return json;
  }

  /// Returns a new [PreviaDoConvite] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PreviaDoConvite? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'ja_acompanha'), 'Required key "PreviaDoConvite[ja_acompanha]" is missing from JSON.');
        assert(json[r'ja_acompanha'] != null, 'Required key "PreviaDoConvite[ja_acompanha]" has a null value in JSON.');
        assert(json.containsKey(r'quantidade_de_dividas'), 'Required key "PreviaDoConvite[quantidade_de_dividas]" is missing from JSON.');
        assert(json[r'quantidade_de_dividas'] != null, 'Required key "PreviaDoConvite[quantidade_de_dividas]" has a null value in JSON.');
        assert(json.containsKey(r'quem_convidou'), 'Required key "PreviaDoConvite[quem_convidou]" is missing from JSON.');
        assert(json[r'quem_convidou'] != null, 'Required key "PreviaDoConvite[quem_convidou]" has a null value in JSON.');
        assert(json.containsKey(r'vale_ate'), 'Required key "PreviaDoConvite[vale_ate]" is missing from JSON.');
        assert(json[r'vale_ate'] != null, 'Required key "PreviaDoConvite[vale_ate]" has a null value in JSON.');
        return true;
      }());

      return PreviaDoConvite(
        jaAcompanha: mapValueOfType<bool>(json, r'ja_acompanha')!,
        quantidadeDeDividas: mapValueOfType<int>(json, r'quantidade_de_dividas')!,
        quemConvidou: mapValueOfType<String>(json, r'quem_convidou')!,
        valeAte: mapDateTime(json, r'vale_ate', r'')!,
      );
    }
    return null;
  }

  static List<PreviaDoConvite> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PreviaDoConvite>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PreviaDoConvite.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PreviaDoConvite> mapFromJson(dynamic json) {
    final map = <String, PreviaDoConvite>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PreviaDoConvite.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PreviaDoConvite-objects as value to a dart map
  static Map<String, List<PreviaDoConvite>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PreviaDoConvite>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PreviaDoConvite.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'ja_acompanha',
    'quantidade_de_dividas',
    'quem_convidou',
    'vale_ate',
  };
}

