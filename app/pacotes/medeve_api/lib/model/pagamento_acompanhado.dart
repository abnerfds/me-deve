//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PagamentoAcompanhado {
  /// Returns a new [PagamentoAcompanhado] instance.
  PagamentoAcompanhado({
    required this.pagoEm,
    required this.valorCentavos,
    required this.valorFormatado,
  });

  DateTime pagoEm;

  int valorCentavos;

  String valorFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PagamentoAcompanhado &&
    other.pagoEm == pagoEm &&
    other.valorCentavos == valorCentavos &&
    other.valorFormatado == valorFormatado;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (pagoEm.hashCode) +
    (valorCentavos.hashCode) +
    (valorFormatado.hashCode);

  @override
  String toString() => 'PagamentoAcompanhado[pagoEm=$pagoEm, valorCentavos=$valorCentavos, valorFormatado=$valorFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'pago_em'] = _dateFormatter.format(this.pagoEm);
      json[r'valor_centavos'] = this.valorCentavos;
      json[r'valor_formatado'] = this.valorFormatado;
    return json;
  }

  /// Returns a new [PagamentoAcompanhado] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PagamentoAcompanhado? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'pago_em'), 'Required key "PagamentoAcompanhado[pago_em]" is missing from JSON.');
        assert(json[r'pago_em'] != null, 'Required key "PagamentoAcompanhado[pago_em]" has a null value in JSON.');
        assert(json.containsKey(r'valor_centavos'), 'Required key "PagamentoAcompanhado[valor_centavos]" is missing from JSON.');
        assert(json[r'valor_centavos'] != null, 'Required key "PagamentoAcompanhado[valor_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'valor_formatado'), 'Required key "PagamentoAcompanhado[valor_formatado]" is missing from JSON.');
        assert(json[r'valor_formatado'] != null, 'Required key "PagamentoAcompanhado[valor_formatado]" has a null value in JSON.');
        return true;
      }());

      return PagamentoAcompanhado(
        pagoEm: mapDateTime(json, r'pago_em', r'')!,
        valorCentavos: mapValueOfType<int>(json, r'valor_centavos')!,
        valorFormatado: mapValueOfType<String>(json, r'valor_formatado')!,
      );
    }
    return null;
  }

  static List<PagamentoAcompanhado> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PagamentoAcompanhado>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PagamentoAcompanhado.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PagamentoAcompanhado> mapFromJson(dynamic json) {
    final map = <String, PagamentoAcompanhado>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PagamentoAcompanhado.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PagamentoAcompanhado-objects as value to a dart map
  static Map<String, List<PagamentoAcompanhado>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PagamentoAcompanhado>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PagamentoAcompanhado.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'pago_em',
    'valor_centavos',
    'valor_formatado',
  };
}

