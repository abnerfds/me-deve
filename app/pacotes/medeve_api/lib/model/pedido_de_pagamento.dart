//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDePagamento {
  /// Returns a new [PedidoDePagamento] instance.
  PedidoDePagamento({
    this.dividaId,
    required this.pagoEm,
    required this.valorCentavos,
  });

  String? dividaId;

  DateTime pagoEm;

  int valorCentavos;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDePagamento &&
    other.dividaId == dividaId &&
    other.pagoEm == pagoEm &&
    other.valorCentavos == valorCentavos;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (dividaId == null ? 0 : dividaId!.hashCode) +
    (pagoEm.hashCode) +
    (valorCentavos.hashCode);

  @override
  String toString() => 'PedidoDePagamento[dividaId=$dividaId, pagoEm=$pagoEm, valorCentavos=$valorCentavos]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.dividaId != null) {
      json[r'divida_id'] = this.dividaId;
    } else {
      json[r'divida_id'] = null;
    }
      json[r'pago_em'] = _dateFormatter.format(this.pagoEm);
      json[r'valor_centavos'] = this.valorCentavos;
    return json;
  }

  /// Returns a new [PedidoDePagamento] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDePagamento? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'pago_em'), 'Required key "PedidoDePagamento[pago_em]" is missing from JSON.');
        assert(json[r'pago_em'] != null, 'Required key "PedidoDePagamento[pago_em]" has a null value in JSON.');
        assert(json.containsKey(r'valor_centavos'), 'Required key "PedidoDePagamento[valor_centavos]" is missing from JSON.');
        assert(json[r'valor_centavos'] != null, 'Required key "PedidoDePagamento[valor_centavos]" has a null value in JSON.');
        return true;
      }());

      return PedidoDePagamento(
        dividaId: mapValueOfType<String>(json, r'divida_id'),
        pagoEm: mapDateTime(json, r'pago_em', r'')!,
        valorCentavos: mapValueOfType<int>(json, r'valor_centavos')!,
      );
    }
    return null;
  }

  static List<PedidoDePagamento> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDePagamento>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDePagamento.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDePagamento> mapFromJson(dynamic json) {
    final map = <String, PedidoDePagamento>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDePagamento.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDePagamento-objects as value to a dart map
  static Map<String, List<PedidoDePagamento>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDePagamento>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDePagamento.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'pago_em',
    'valor_centavos',
  };
}

