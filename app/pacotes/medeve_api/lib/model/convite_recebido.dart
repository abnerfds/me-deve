//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class ConviteRecebido {
  /// Returns a new [ConviteRecebido] instance.
  ConviteRecebido({
    required this.criadoEm,
    required this.estado,
    required this.id,
    required this.quemConvidou,
    this.resolvidoEm,
    required this.valeAte,
  });

  DateTime criadoEm;

  String estado;

  String id;

  String quemConvidou;

  DateTime? resolvidoEm;

  DateTime valeAte;

  @override
  bool operator ==(Object other) => identical(this, other) || other is ConviteRecebido &&
    other.criadoEm == criadoEm &&
    other.estado == estado &&
    other.id == id &&
    other.quemConvidou == quemConvidou &&
    other.resolvidoEm == resolvidoEm &&
    other.valeAte == valeAte;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (criadoEm.hashCode) +
    (estado.hashCode) +
    (id.hashCode) +
    (quemConvidou.hashCode) +
    (resolvidoEm == null ? 0 : resolvidoEm!.hashCode) +
    (valeAte.hashCode);

  @override
  String toString() => 'ConviteRecebido[criadoEm=$criadoEm, estado=$estado, id=$id, quemConvidou=$quemConvidou, resolvidoEm=$resolvidoEm, valeAte=$valeAte]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'criado_em'] = this.criadoEm.toUtc().toIso8601String();
      json[r'estado'] = this.estado;
      json[r'id'] = this.id;
      json[r'quem_convidou'] = this.quemConvidou;
    if (this.resolvidoEm != null) {
      json[r'resolvido_em'] = this.resolvidoEm!.toUtc().toIso8601String();
    } else {
      json[r'resolvido_em'] = null;
    }
      json[r'vale_ate'] = this.valeAte.toUtc().toIso8601String();
    return json;
  }

  /// Returns a new [ConviteRecebido] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static ConviteRecebido? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'criado_em'), 'Required key "ConviteRecebido[criado_em]" is missing from JSON.');
        assert(json[r'criado_em'] != null, 'Required key "ConviteRecebido[criado_em]" has a null value in JSON.');
        assert(json.containsKey(r'estado'), 'Required key "ConviteRecebido[estado]" is missing from JSON.');
        assert(json[r'estado'] != null, 'Required key "ConviteRecebido[estado]" has a null value in JSON.');
        assert(json.containsKey(r'id'), 'Required key "ConviteRecebido[id]" is missing from JSON.');
        assert(json[r'id'] != null, 'Required key "ConviteRecebido[id]" has a null value in JSON.');
        assert(json.containsKey(r'quem_convidou'), 'Required key "ConviteRecebido[quem_convidou]" is missing from JSON.');
        assert(json[r'quem_convidou'] != null, 'Required key "ConviteRecebido[quem_convidou]" has a null value in JSON.');
        assert(json.containsKey(r'vale_ate'), 'Required key "ConviteRecebido[vale_ate]" is missing from JSON.');
        assert(json[r'vale_ate'] != null, 'Required key "ConviteRecebido[vale_ate]" has a null value in JSON.');
        return true;
      }());

      return ConviteRecebido(
        criadoEm: mapDateTime(json, r'criado_em', r'')!,
        estado: mapValueOfType<String>(json, r'estado')!,
        id: mapValueOfType<String>(json, r'id')!,
        quemConvidou: mapValueOfType<String>(json, r'quem_convidou')!,
        resolvidoEm: mapDateTime(json, r'resolvido_em', r''),
        valeAte: mapDateTime(json, r'vale_ate', r'')!,
      );
    }
    return null;
  }

  static List<ConviteRecebido> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <ConviteRecebido>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = ConviteRecebido.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, ConviteRecebido> mapFromJson(dynamic json) {
    final map = <String, ConviteRecebido>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = ConviteRecebido.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of ConviteRecebido-objects as value to a dart map
  static Map<String, List<ConviteRecebido>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<ConviteRecebido>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = ConviteRecebido.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'criado_em',
    'estado',
    'id',
    'quem_convidou',
    'vale_ate',
  };
}

