//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class Notificacoes {
  /// Returns a new [Notificacoes] instance.
  Notificacoes({
    this.convites = const [],
    required this.emailConfirmado,
    required this.novas,
  });

  List<ConviteRecebido> convites;

  bool emailConfirmado;

  int novas;

  @override
  bool operator ==(Object other) => identical(this, other) || other is Notificacoes &&
    _deepEquality.equals(other.convites, convites) &&
    other.emailConfirmado == emailConfirmado &&
    other.novas == novas;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (convites.hashCode) +
    (emailConfirmado.hashCode) +
    (novas.hashCode);

  @override
  String toString() => 'Notificacoes[convites=$convites, emailConfirmado=$emailConfirmado, novas=$novas]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'convites'] = this.convites;
      json[r'email_confirmado'] = this.emailConfirmado;
      json[r'novas'] = this.novas;
    return json;
  }

  /// Returns a new [Notificacoes] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static Notificacoes? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'convites'), 'Required key "Notificacoes[convites]" is missing from JSON.');
        assert(json[r'convites'] != null, 'Required key "Notificacoes[convites]" has a null value in JSON.');
        assert(json.containsKey(r'email_confirmado'), 'Required key "Notificacoes[email_confirmado]" is missing from JSON.');
        assert(json[r'email_confirmado'] != null, 'Required key "Notificacoes[email_confirmado]" has a null value in JSON.');
        assert(json.containsKey(r'novas'), 'Required key "Notificacoes[novas]" is missing from JSON.');
        assert(json[r'novas'] != null, 'Required key "Notificacoes[novas]" has a null value in JSON.');
        return true;
      }());

      return Notificacoes(
        convites: ConviteRecebido.listFromJson(json[r'convites']),
        emailConfirmado: mapValueOfType<bool>(json, r'email_confirmado')!,
        novas: mapValueOfType<int>(json, r'novas')!,
      );
    }
    return null;
  }

  static List<Notificacoes> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <Notificacoes>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = Notificacoes.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, Notificacoes> mapFromJson(dynamic json) {
    final map = <String, Notificacoes>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = Notificacoes.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of Notificacoes-objects as value to a dart map
  static Map<String, List<Notificacoes>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<Notificacoes>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = Notificacoes.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'convites',
    'email_confirmado',
    'novas',
  };
}

