//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class MensagemDaConversa {
  /// Returns a new [MensagemDaConversa] instance.
  MensagemDaConversa({
    this.blocos = const [],
    required this.id,
    required this.papel,
    required this.texto,
  });

  List<BlocoDaConversa> blocos;

  String id;

  String papel;

  String texto;

  @override
  bool operator ==(Object other) => identical(this, other) || other is MensagemDaConversa &&
    _deepEquality.equals(other.blocos, blocos) &&
    other.id == id &&
    other.papel == papel &&
    other.texto == texto;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (blocos.hashCode) +
    (id.hashCode) +
    (papel.hashCode) +
    (texto.hashCode);

  @override
  String toString() => 'MensagemDaConversa[blocos=$blocos, id=$id, papel=$papel, texto=$texto]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'blocos'] = this.blocos;
      json[r'id'] = this.id;
      json[r'papel'] = this.papel;
      json[r'texto'] = this.texto;
    return json;
  }

  /// Returns a new [MensagemDaConversa] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static MensagemDaConversa? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'id'), 'Required key "MensagemDaConversa[id]" is missing from JSON.');
        assert(json[r'id'] != null, 'Required key "MensagemDaConversa[id]" has a null value in JSON.');
        assert(json.containsKey(r'papel'), 'Required key "MensagemDaConversa[papel]" is missing from JSON.');
        assert(json[r'papel'] != null, 'Required key "MensagemDaConversa[papel]" has a null value in JSON.');
        assert(json.containsKey(r'texto'), 'Required key "MensagemDaConversa[texto]" is missing from JSON.');
        assert(json[r'texto'] != null, 'Required key "MensagemDaConversa[texto]" has a null value in JSON.');
        return true;
      }());

      return MensagemDaConversa(
        blocos: BlocoDaConversa.listFromJson(json[r'blocos']),
        id: mapValueOfType<String>(json, r'id')!,
        papel: mapValueOfType<String>(json, r'papel')!,
        texto: mapValueOfType<String>(json, r'texto')!,
      );
    }
    return null;
  }

  static List<MensagemDaConversa> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <MensagemDaConversa>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = MensagemDaConversa.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, MensagemDaConversa> mapFromJson(dynamic json) {
    final map = <String, MensagemDaConversa>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = MensagemDaConversa.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of MensagemDaConversa-objects as value to a dart map
  static Map<String, List<MensagemDaConversa>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<MensagemDaConversa>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = MensagemDaConversa.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'id',
    'papel',
    'texto',
  };
}

