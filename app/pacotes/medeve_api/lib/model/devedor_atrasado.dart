//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class DevedorAtrasado {
  /// Returns a new [DevedorAtrasado] instance.
  DevedorAtrasado({
    required this.diasDeAtraso,
    required this.id,
    required this.inicial,
    required this.nome,
    required this.saldoCentavos,
    required this.saldoFormatado,
  });

  int diasDeAtraso;

  String id;

  String inicial;

  String nome;

  int saldoCentavos;

  String saldoFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is DevedorAtrasado &&
    other.diasDeAtraso == diasDeAtraso &&
    other.id == id &&
    other.inicial == inicial &&
    other.nome == nome &&
    other.saldoCentavos == saldoCentavos &&
    other.saldoFormatado == saldoFormatado;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (diasDeAtraso.hashCode) +
    (id.hashCode) +
    (inicial.hashCode) +
    (nome.hashCode) +
    (saldoCentavos.hashCode) +
    (saldoFormatado.hashCode);

  @override
  String toString() => 'DevedorAtrasado[diasDeAtraso=$diasDeAtraso, id=$id, inicial=$inicial, nome=$nome, saldoCentavos=$saldoCentavos, saldoFormatado=$saldoFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'dias_de_atraso'] = this.diasDeAtraso;
      json[r'id'] = this.id;
      json[r'inicial'] = this.inicial;
      json[r'nome'] = this.nome;
      json[r'saldo_centavos'] = this.saldoCentavos;
      json[r'saldo_formatado'] = this.saldoFormatado;
    return json;
  }

  /// Returns a new [DevedorAtrasado] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static DevedorAtrasado? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'dias_de_atraso'), 'Required key "DevedorAtrasado[dias_de_atraso]" is missing from JSON.');
        assert(json[r'dias_de_atraso'] != null, 'Required key "DevedorAtrasado[dias_de_atraso]" has a null value in JSON.');
        assert(json.containsKey(r'id'), 'Required key "DevedorAtrasado[id]" is missing from JSON.');
        assert(json[r'id'] != null, 'Required key "DevedorAtrasado[id]" has a null value in JSON.');
        assert(json.containsKey(r'inicial'), 'Required key "DevedorAtrasado[inicial]" is missing from JSON.');
        assert(json[r'inicial'] != null, 'Required key "DevedorAtrasado[inicial]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "DevedorAtrasado[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "DevedorAtrasado[nome]" has a null value in JSON.');
        assert(json.containsKey(r'saldo_centavos'), 'Required key "DevedorAtrasado[saldo_centavos]" is missing from JSON.');
        assert(json[r'saldo_centavos'] != null, 'Required key "DevedorAtrasado[saldo_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'saldo_formatado'), 'Required key "DevedorAtrasado[saldo_formatado]" is missing from JSON.');
        assert(json[r'saldo_formatado'] != null, 'Required key "DevedorAtrasado[saldo_formatado]" has a null value in JSON.');
        return true;
      }());

      return DevedorAtrasado(
        diasDeAtraso: mapValueOfType<int>(json, r'dias_de_atraso')!,
        id: mapValueOfType<String>(json, r'id')!,
        inicial: mapValueOfType<String>(json, r'inicial')!,
        nome: mapValueOfType<String>(json, r'nome')!,
        saldoCentavos: mapValueOfType<int>(json, r'saldo_centavos')!,
        saldoFormatado: mapValueOfType<String>(json, r'saldo_formatado')!,
      );
    }
    return null;
  }

  static List<DevedorAtrasado> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <DevedorAtrasado>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = DevedorAtrasado.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, DevedorAtrasado> mapFromJson(dynamic json) {
    final map = <String, DevedorAtrasado>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = DevedorAtrasado.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of DevedorAtrasado-objects as value to a dart map
  static Map<String, List<DevedorAtrasado>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<DevedorAtrasado>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = DevedorAtrasado.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'dias_de_atraso',
    'id',
    'inicial',
    'nome',
    'saldo_centavos',
    'saldo_formatado',
  };
}

