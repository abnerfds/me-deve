//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDeEdicaoDePagamento {
  /// Returns a new [PedidoDeEdicaoDePagamento] instance.
  PedidoDeEdicaoDePagamento({
    this.pagoEm,
    this.valorCentavos,
  });

  DateTime? pagoEm;

  int? valorCentavos;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDeEdicaoDePagamento &&
    other.pagoEm == pagoEm &&
    other.valorCentavos == valorCentavos;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (pagoEm == null ? 0 : pagoEm!.hashCode) +
    (valorCentavos == null ? 0 : valorCentavos!.hashCode);

  @override
  String toString() => 'PedidoDeEdicaoDePagamento[pagoEm=$pagoEm, valorCentavos=$valorCentavos]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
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

  /// Returns a new [PedidoDeEdicaoDePagamento] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDeEdicaoDePagamento? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        return true;
      }());

      return PedidoDeEdicaoDePagamento(
        pagoEm: mapDateTime(json, r'pago_em', r''),
        valorCentavos: mapValueOfType<int>(json, r'valor_centavos'),
      );
    }
    return null;
  }

  static List<PedidoDeEdicaoDePagamento> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDeEdicaoDePagamento>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDeEdicaoDePagamento.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDeEdicaoDePagamento> mapFromJson(dynamic json) {
    final map = <String, PedidoDeEdicaoDePagamento>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDeEdicaoDePagamento.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDeEdicaoDePagamento-objects as value to a dart map
  static Map<String, List<PedidoDeEdicaoDePagamento>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDeEdicaoDePagamento>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDeEdicaoDePagamento.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
  };
}

