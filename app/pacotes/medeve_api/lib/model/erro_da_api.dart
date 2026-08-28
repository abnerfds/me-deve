//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class ErroDaApi {
  /// Returns a new [ErroDaApi] instance.
  ErroDaApi({
    this.campo,
    required this.mensagem,
    this.regra,
  });

  /// Campo do formulário ao qual a mensagem se prende
  String? campo;

  /// Texto exibido ao usuário, já em português
  String mensagem;

  /// Campo do formulário ao qual a mensagem se prende
  String? regra;

  @override
  bool operator ==(Object other) => identical(this, other) || other is ErroDaApi &&
    other.campo == campo &&
    other.mensagem == mensagem &&
    other.regra == regra;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (campo == null ? 0 : campo!.hashCode) +
    (mensagem.hashCode) +
    (regra == null ? 0 : regra!.hashCode);

  @override
  String toString() => 'ErroDaApi[campo=$campo, mensagem=$mensagem, regra=$regra]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.campo != null) {
      json[r'campo'] = this.campo;
    } else {
      json[r'campo'] = null;
    }
      json[r'mensagem'] = this.mensagem;
    if (this.regra != null) {
      json[r'regra'] = this.regra;
    } else {
      json[r'regra'] = null;
    }
    return json;
  }

  /// Returns a new [ErroDaApi] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static ErroDaApi? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'mensagem'), 'Required key "ErroDaApi[mensagem]" is missing from JSON.');
        assert(json[r'mensagem'] != null, 'Required key "ErroDaApi[mensagem]" has a null value in JSON.');
        return true;
      }());

      return ErroDaApi(
        campo: mapValueOfType<String>(json, r'campo'),
        mensagem: mapValueOfType<String>(json, r'mensagem')!,
        regra: mapValueOfType<String>(json, r'regra'),
      );
    }
    return null;
  }

  static List<ErroDaApi> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <ErroDaApi>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = ErroDaApi.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, ErroDaApi> mapFromJson(dynamic json) {
    final map = <String, ErroDaApi>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = ErroDaApi.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of ErroDaApi-objects as value to a dart map
  static Map<String, List<ErroDaApi>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<ErroDaApi>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = ErroDaApi.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'mensagem',
  };
}

