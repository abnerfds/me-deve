//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class DividaAcompanhada {
  /// Returns a new [DividaAcompanhada] instance.
  DividaAcompanhada({
    required this.diasDeAtraso,
    required this.emprestadoEm,
    required this.id,
    this.pagamentos = const [],
    required this.percentualPago,
    required this.quitadaEm,
    required this.saldoCentavos,
    required this.saldoFormatado,
    required this.status,
    required this.totalPagoCentavos,
    required this.totalPagoFormatado,
    required this.valorCentavos,
    required this.valorFormatado,
    required this.venceEm,
  });

  int diasDeAtraso;

  DateTime emprestadoEm;

  String id;

  List<PagamentoAcompanhado> pagamentos;

  int percentualPago;

  DateTime? quitadaEm;

  int saldoCentavos;

  String saldoFormatado;

  String status;

  int totalPagoCentavos;

  String totalPagoFormatado;

  int valorCentavos;

  String valorFormatado;

  DateTime? venceEm;

  @override
  bool operator ==(Object other) => identical(this, other) || other is DividaAcompanhada &&
    other.diasDeAtraso == diasDeAtraso &&
    other.emprestadoEm == emprestadoEm &&
    other.id == id &&
    _deepEquality.equals(other.pagamentos, pagamentos) &&
    other.percentualPago == percentualPago &&
    other.quitadaEm == quitadaEm &&
    other.saldoCentavos == saldoCentavos &&
    other.saldoFormatado == saldoFormatado &&
    other.status == status &&
    other.totalPagoCentavos == totalPagoCentavos &&
    other.totalPagoFormatado == totalPagoFormatado &&
    other.valorCentavos == valorCentavos &&
    other.valorFormatado == valorFormatado &&
    other.venceEm == venceEm;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (diasDeAtraso.hashCode) +
    (emprestadoEm.hashCode) +
    (id.hashCode) +
    (pagamentos.hashCode) +
    (percentualPago.hashCode) +
    (quitadaEm == null ? 0 : quitadaEm!.hashCode) +
    (saldoCentavos.hashCode) +
    (saldoFormatado.hashCode) +
    (status.hashCode) +
    (totalPagoCentavos.hashCode) +
    (totalPagoFormatado.hashCode) +
    (valorCentavos.hashCode) +
    (valorFormatado.hashCode) +
    (venceEm == null ? 0 : venceEm!.hashCode);

  @override
  String toString() => 'DividaAcompanhada[diasDeAtraso=$diasDeAtraso, emprestadoEm=$emprestadoEm, id=$id, pagamentos=$pagamentos, percentualPago=$percentualPago, quitadaEm=$quitadaEm, saldoCentavos=$saldoCentavos, saldoFormatado=$saldoFormatado, status=$status, totalPagoCentavos=$totalPagoCentavos, totalPagoFormatado=$totalPagoFormatado, valorCentavos=$valorCentavos, valorFormatado=$valorFormatado, venceEm=$venceEm]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'dias_de_atraso'] = this.diasDeAtraso;
      json[r'emprestado_em'] = _dateFormatter.format(this.emprestadoEm);
      json[r'id'] = this.id;
      json[r'pagamentos'] = this.pagamentos;
      json[r'percentual_pago'] = this.percentualPago;
    if (this.quitadaEm != null) {
      json[r'quitada_em'] = _dateFormatter.format(this.quitadaEm!);
    } else {
      json[r'quitada_em'] = null;
    }
      json[r'saldo_centavos'] = this.saldoCentavos;
      json[r'saldo_formatado'] = this.saldoFormatado;
      json[r'status'] = this.status;
      json[r'total_pago_centavos'] = this.totalPagoCentavos;
      json[r'total_pago_formatado'] = this.totalPagoFormatado;
      json[r'valor_centavos'] = this.valorCentavos;
      json[r'valor_formatado'] = this.valorFormatado;
    if (this.venceEm != null) {
      json[r'vence_em'] = _dateFormatter.format(this.venceEm!);
    } else {
      json[r'vence_em'] = null;
    }
    return json;
  }

  /// Returns a new [DividaAcompanhada] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static DividaAcompanhada? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'dias_de_atraso'), 'Required key "DividaAcompanhada[dias_de_atraso]" is missing from JSON.');
        assert(json[r'dias_de_atraso'] != null, 'Required key "DividaAcompanhada[dias_de_atraso]" has a null value in JSON.');
        assert(json.containsKey(r'emprestado_em'), 'Required key "DividaAcompanhada[emprestado_em]" is missing from JSON.');
        assert(json[r'emprestado_em'] != null, 'Required key "DividaAcompanhada[emprestado_em]" has a null value in JSON.');
        assert(json.containsKey(r'id'), 'Required key "DividaAcompanhada[id]" is missing from JSON.');
        assert(json[r'id'] != null, 'Required key "DividaAcompanhada[id]" has a null value in JSON.');
        assert(json.containsKey(r'pagamentos'), 'Required key "DividaAcompanhada[pagamentos]" is missing from JSON.');
        assert(json[r'pagamentos'] != null, 'Required key "DividaAcompanhada[pagamentos]" has a null value in JSON.');
        assert(json.containsKey(r'percentual_pago'), 'Required key "DividaAcompanhada[percentual_pago]" is missing from JSON.');
        assert(json[r'percentual_pago'] != null, 'Required key "DividaAcompanhada[percentual_pago]" has a null value in JSON.');
        assert(json.containsKey(r'quitada_em'), 'Required key "DividaAcompanhada[quitada_em]" is missing from JSON.');
        assert(json.containsKey(r'saldo_centavos'), 'Required key "DividaAcompanhada[saldo_centavos]" is missing from JSON.');
        assert(json[r'saldo_centavos'] != null, 'Required key "DividaAcompanhada[saldo_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'saldo_formatado'), 'Required key "DividaAcompanhada[saldo_formatado]" is missing from JSON.');
        assert(json[r'saldo_formatado'] != null, 'Required key "DividaAcompanhada[saldo_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'status'), 'Required key "DividaAcompanhada[status]" is missing from JSON.');
        assert(json[r'status'] != null, 'Required key "DividaAcompanhada[status]" has a null value in JSON.');
        assert(json.containsKey(r'total_pago_centavos'), 'Required key "DividaAcompanhada[total_pago_centavos]" is missing from JSON.');
        assert(json[r'total_pago_centavos'] != null, 'Required key "DividaAcompanhada[total_pago_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_pago_formatado'), 'Required key "DividaAcompanhada[total_pago_formatado]" is missing from JSON.');
        assert(json[r'total_pago_formatado'] != null, 'Required key "DividaAcompanhada[total_pago_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'valor_centavos'), 'Required key "DividaAcompanhada[valor_centavos]" is missing from JSON.');
        assert(json[r'valor_centavos'] != null, 'Required key "DividaAcompanhada[valor_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'valor_formatado'), 'Required key "DividaAcompanhada[valor_formatado]" is missing from JSON.');
        assert(json[r'valor_formatado'] != null, 'Required key "DividaAcompanhada[valor_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'vence_em'), 'Required key "DividaAcompanhada[vence_em]" is missing from JSON.');
        return true;
      }());

      return DividaAcompanhada(
        diasDeAtraso: mapValueOfType<int>(json, r'dias_de_atraso')!,
        emprestadoEm: mapDateTime(json, r'emprestado_em', r'')!,
        id: mapValueOfType<String>(json, r'id')!,
        pagamentos: PagamentoAcompanhado.listFromJson(json[r'pagamentos']),
        percentualPago: mapValueOfType<int>(json, r'percentual_pago')!,
        quitadaEm: mapDateTime(json, r'quitada_em', r''),
        saldoCentavos: mapValueOfType<int>(json, r'saldo_centavos')!,
        saldoFormatado: mapValueOfType<String>(json, r'saldo_formatado')!,
        status: mapValueOfType<String>(json, r'status')!,
        totalPagoCentavos: mapValueOfType<int>(json, r'total_pago_centavos')!,
        totalPagoFormatado: mapValueOfType<String>(json, r'total_pago_formatado')!,
        valorCentavos: mapValueOfType<int>(json, r'valor_centavos')!,
        valorFormatado: mapValueOfType<String>(json, r'valor_formatado')!,
        venceEm: mapDateTime(json, r'vence_em', r''),
      );
    }
    return null;
  }

  static List<DividaAcompanhada> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <DividaAcompanhada>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = DividaAcompanhada.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, DividaAcompanhada> mapFromJson(dynamic json) {
    final map = <String, DividaAcompanhada>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = DividaAcompanhada.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of DividaAcompanhada-objects as value to a dart map
  static Map<String, List<DividaAcompanhada>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<DividaAcompanhada>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = DividaAcompanhada.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'dias_de_atraso',
    'emprestado_em',
    'id',
    'pagamentos',
    'percentual_pago',
    'quitada_em',
    'saldo_centavos',
    'saldo_formatado',
    'status',
    'total_pago_centavos',
    'total_pago_formatado',
    'valor_centavos',
    'valor_formatado',
    'vence_em',
  };
}

