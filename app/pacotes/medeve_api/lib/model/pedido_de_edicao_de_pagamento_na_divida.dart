//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDeEdicaoDePagamentoNaDivida {
  /// Returns a new [PedidoDeEdicaoDePagamentoNaDivida] instance.
  PedidoDeEdicaoDePagamentoNaDivida({
    required this.id,
    this.pagoEm,
    this.valorCentavos,
  });

  String id;

  DateTime? pagoEm;

  int? valorCentavos;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDeEdicaoDePagamentoNaDivida &&
    other.id == id &&
    other.pagoEm == pagoEm &&
    other.valorCentavos == valorCentavos;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (id.hashCode) +
    (pagoEm == null ? 0 : pagoEm!.hashCode) +
    (valorCentavos == null ? 0 : valorCentavos!.hashCode);

  @override
  String toString() => 'PedidoDeEdicaoDePagamentoNaDivida[id=$id, pagoEm=$pagoEm, valorCentavos=$valorCentavos]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'id'] = this.id;
    if (this.pagoEm != null) {
      json[r'pago_em'] = _dateFormatter.format(this.pagoEm!);
    } else {
      json[r'pago_em'] = null;
    }
    if (this.valorCentavos != null) {
      json[r'valor_centavos'] = this.valorCentavos;
    } else {
      json[r'valor_centavos'] = null;
    }
    return json;
  }

  /// Returns a new [PedidoDeEdicaoDePagamentoNaDivida] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDeEdicaoDePagamentoNaDivida? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'id'), 'Required key "PedidoDeEdicaoDePagamentoNaDivida[id]" is missing from JSON.');
        assert(json[r'id'] != null, 'Required key "PedidoDeEdicaoDePagamentoNaDivida[id]" has a null value in JSON.');
        return true;
      }());

      return PedidoDeEdicaoDePagamentoNaDivida(
        id: mapValueOfType<String>(json, r'id')!,
        pagoEm: mapDateTime(json, r'pago_em', r''),
        valorCentavos: mapValueOfType<int>(json, r'valor_centavos'),
      );
    }
    return null;
  }

  static List<PedidoDeEdicaoDePagamentoNaDivida> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDeEdicaoDePagamentoNaDivida>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDeEdicaoDePagamentoNaDivida.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDeEdicaoDePagamentoNaDivida> mapFromJson(dynamic json) {
    final map = <String, PedidoDeEdicaoDePagamentoNaDivida>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDeEdicaoDePagamentoNaDivida.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDeEdicaoDePagamentoNaDivida-objects as value to a dart map
  static Map<String, List<PedidoDeEdicaoDePagamentoNaDivida>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDeEdicaoDePagamentoNaDivida>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDeEdicaoDePagamentoNaDivida.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'id',
  };
}

