//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class DevedorNaLista {
  /// Returns a new [DevedorNaLista] instance.
  DevedorNaLista({
    required this.dataDeReferencia,
    required this.descricao,
    required this.diasDeAtraso,
    this.diasParaVencer,
    required this.id,
    required this.inicial,
    required this.nome,
    required this.percentualPago,
    required this.quantidadeAtrasadas,
    required this.quantidadeDeDividas,
    this.quantidadeDePagamentos = 0,
    required this.saldoCentavos,
    required this.saldoFormatado,
    required this.status,
    required this.totalEmprestadoCentavos,
    this.totalEmprestadoFormatado = '',
    required this.totalPagoCentavos,
    required this.totalPagoFormatado,
  });

  /// Empréstimo mais recente, ou quitação
  DateTime dataDeReferencia;

  /// Observação da dívida mais recente, como em `5a`
  String? descricao;

  int diasDeAtraso;

  int? diasParaVencer;

  String id;

  /// Primeira letra do nome, para o avatar. Quem está quitado ganha um ✓ no lugar dela, mas quem desenha isso é o app: o glifo não cabe num campo de dados.
  String inicial;

  String nome;

  int percentualPago;

  int quantidadeAtrasadas;

  int quantidadeDeDividas;

  int quantidadeDePagamentos;

  int saldoCentavos;

  String saldoFormatado;

  String status;

  int totalEmprestadoCentavos;

  String totalEmprestadoFormatado;

  int totalPagoCentavos;

  String totalPagoFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is DevedorNaLista &&
    other.dataDeReferencia == dataDeReferencia &&
    other.descricao == descricao &&
    other.diasDeAtraso == diasDeAtraso &&
    other.diasParaVencer == diasParaVencer &&
    other.id == id &&
    other.inicial == inicial &&
    other.nome == nome &&
    other.percentualPago == percentualPago &&
    other.quantidadeAtrasadas == quantidadeAtrasadas &&
    other.quantidadeDeDividas == quantidadeDeDividas &&
    other.quantidadeDePagamentos == quantidadeDePagamentos &&
    other.saldoCentavos == saldoCentavos &&
    other.saldoFormatado == saldoFormatado &&
    other.status == status &&
    other.totalEmprestadoCentavos == totalEmprestadoCentavos &&
    other.totalEmprestadoFormatado == totalEmprestadoFormatado &&
    other.totalPagoCentavos == totalPagoCentavos &&
    other.totalPagoFormatado == totalPagoFormatado;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (dataDeReferencia.hashCode) +
    (descricao == null ? 0 : descricao!.hashCode) +
    (diasDeAtraso.hashCode) +
    (diasParaVencer == null ? 0 : diasParaVencer!.hashCode) +
    (id.hashCode) +
    (inicial.hashCode) +
    (nome.hashCode) +
    (percentualPago.hashCode) +
    (quantidadeAtrasadas.hashCode) +
    (quantidadeDeDividas.hashCode) +
    (quantidadeDePagamentos.hashCode) +
    (saldoCentavos.hashCode) +
    (saldoFormatado.hashCode) +
    (status.hashCode) +
    (totalEmprestadoCentavos.hashCode) +
    (totalEmprestadoFormatado.hashCode) +
    (totalPagoCentavos.hashCode) +
    (totalPagoFormatado.hashCode);

  @override
  String toString() => 'DevedorNaLista[dataDeReferencia=$dataDeReferencia, descricao=$descricao, diasDeAtraso=$diasDeAtraso, diasParaVencer=$diasParaVencer, id=$id, inicial=$inicial, nome=$nome, percentualPago=$percentualPago, quantidadeAtrasadas=$quantidadeAtrasadas, quantidadeDeDividas=$quantidadeDeDividas, quantidadeDePagamentos=$quantidadeDePagamentos, saldoCentavos=$saldoCentavos, saldoFormatado=$saldoFormatado, status=$status, totalEmprestadoCentavos=$totalEmprestadoCentavos, totalEmprestadoFormatado=$totalEmprestadoFormatado, totalPagoCentavos=$totalPagoCentavos, totalPagoFormatado=$totalPagoFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'data_de_referencia'] = _dateFormatter.format(this.dataDeReferencia);
    if (this.descricao != null) {
      json[r'descricao'] = this.descricao;
    } else {
      json[r'descricao'] = null;
    }
      json[r'dias_de_atraso'] = this.diasDeAtraso;
    if (this.diasParaVencer != null) {
      json[r'dias_para_vencer'] = this.diasParaVencer;
    } else {
      json[r'dias_para_vencer'] = null;
    }
      json[r'id'] = this.id;
      json[r'inicial'] = this.inicial;
      json[r'nome'] = this.nome;
      json[r'percentual_pago'] = this.percentualPago;
      json[r'quantidade_atrasadas'] = this.quantidadeAtrasadas;
      json[r'quantidade_de_dividas'] = this.quantidadeDeDividas;
      json[r'quantidade_de_pagamentos'] = this.quantidadeDePagamentos;
      json[r'saldo_centavos'] = this.saldoCentavos;
      json[r'saldo_formatado'] = this.saldoFormatado;
      json[r'status'] = this.status;
      json[r'total_emprestado_centavos'] = this.totalEmprestadoCentavos;
      json[r'total_emprestado_formatado'] = this.totalEmprestadoFormatado;
      json[r'total_pago_centavos'] = this.totalPagoCentavos;
      json[r'total_pago_formatado'] = this.totalPagoFormatado;
    return json;
  }

  /// Returns a new [DevedorNaLista] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static DevedorNaLista? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'data_de_referencia'), 'Required key "DevedorNaLista[data_de_referencia]" is missing from JSON.');
        assert(json[r'data_de_referencia'] != null, 'Required key "DevedorNaLista[data_de_referencia]" has a null value in JSON.');
        assert(json.containsKey(r'descricao'), 'Required key "DevedorNaLista[descricao]" is missing from JSON.');
        assert(json.containsKey(r'dias_de_atraso'), 'Required key "DevedorNaLista[dias_de_atraso]" is missing from JSON.');
        assert(json[r'dias_de_atraso'] != null, 'Required key "DevedorNaLista[dias_de_atraso]" has a null value in JSON.');
        assert(json.containsKey(r'id'), 'Required key "DevedorNaLista[id]" is missing from JSON.');
        assert(json[r'id'] != null, 'Required key "DevedorNaLista[id]" has a null value in JSON.');
        assert(json.containsKey(r'inicial'), 'Required key "DevedorNaLista[inicial]" is missing from JSON.');
        assert(json[r'inicial'] != null, 'Required key "DevedorNaLista[inicial]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "DevedorNaLista[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "DevedorNaLista[nome]" has a null value in JSON.');
        assert(json.containsKey(r'percentual_pago'), 'Required key "DevedorNaLista[percentual_pago]" is missing from JSON.');
        assert(json[r'percentual_pago'] != null, 'Required key "DevedorNaLista[percentual_pago]" has a null value in JSON.');
        assert(json.containsKey(r'quantidade_atrasadas'), 'Required key "DevedorNaLista[quantidade_atrasadas]" is missing from JSON.');
        assert(json[r'quantidade_atrasadas'] != null, 'Required key "DevedorNaLista[quantidade_atrasadas]" has a null value in JSON.');
        assert(json.containsKey(r'quantidade_de_dividas'), 'Required key "DevedorNaLista[quantidade_de_dividas]" is missing from JSON.');
        assert(json[r'quantidade_de_dividas'] != null, 'Required key "DevedorNaLista[quantidade_de_dividas]" has a null value in JSON.');
        assert(json.containsKey(r'saldo_centavos'), 'Required key "DevedorNaLista[saldo_centavos]" is missing from JSON.');
        assert(json[r'saldo_centavos'] != null, 'Required key "DevedorNaLista[saldo_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'saldo_formatado'), 'Required key "DevedorNaLista[saldo_formatado]" is missing from JSON.');
        assert(json[r'saldo_formatado'] != null, 'Required key "DevedorNaLista[saldo_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'status'), 'Required key "DevedorNaLista[status]" is missing from JSON.');
        assert(json[r'status'] != null, 'Required key "DevedorNaLista[status]" has a null value in JSON.');
        assert(json.containsKey(r'total_emprestado_centavos'), 'Required key "DevedorNaLista[total_emprestado_centavos]" is missing from JSON.');
        assert(json[r'total_emprestado_centavos'] != null, 'Required key "DevedorNaLista[total_emprestado_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_pago_centavos'), 'Required key "DevedorNaLista[total_pago_centavos]" is missing from JSON.');
        assert(json[r'total_pago_centavos'] != null, 'Required key "DevedorNaLista[total_pago_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_pago_formatado'), 'Required key "DevedorNaLista[total_pago_formatado]" is missing from JSON.');
        assert(json[r'total_pago_formatado'] != null, 'Required key "DevedorNaLista[total_pago_formatado]" has a null value in JSON.');
        return true;
      }());

      return DevedorNaLista(
        dataDeReferencia: mapDateTime(json, r'data_de_referencia', r'')!,
        descricao: mapValueOfType<String>(json, r'descricao'),
        diasDeAtraso: mapValueOfType<int>(json, r'dias_de_atraso')!,
        diasParaVencer: mapValueOfType<int>(json, r'dias_para_vencer'),
        id: mapValueOfType<String>(json, r'id')!,
        inicial: mapValueOfType<String>(json, r'inicial')!,
        nome: mapValueOfType<String>(json, r'nome')!,
        percentualPago: mapValueOfType<int>(json, r'percentual_pago')!,
        quantidadeAtrasadas: mapValueOfType<int>(json, r'quantidade_atrasadas')!,
        quantidadeDeDividas: mapValueOfType<int>(json, r'quantidade_de_dividas')!,
        quantidadeDePagamentos: mapValueOfType<int>(json, r'quantidade_de_pagamentos') ?? 0,
        saldoCentavos: mapValueOfType<int>(json, r'saldo_centavos')!,
        saldoFormatado: mapValueOfType<String>(json, r'saldo_formatado')!,
        status: mapValueOfType<String>(json, r'status')!,
        totalEmprestadoCentavos: mapValueOfType<int>(json, r'total_emprestado_centavos')!,
        totalEmprestadoFormatado: mapValueOfType<String>(json, r'total_emprestado_formatado') ?? '',
        totalPagoCentavos: mapValueOfType<int>(json, r'total_pago_centavos')!,
        totalPagoFormatado: mapValueOfType<String>(json, r'total_pago_formatado')!,
      );
    }
    return null;
  }

  static List<DevedorNaLista> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <DevedorNaLista>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = DevedorNaLista.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, DevedorNaLista> mapFromJson(dynamic json) {
    final map = <String, DevedorNaLista>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = DevedorNaLista.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of DevedorNaLista-objects as value to a dart map
  static Map<String, List<DevedorNaLista>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<DevedorNaLista>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = DevedorNaLista.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'data_de_referencia',
    'descricao',
    'dias_de_atraso',
    'id',
    'inicial',
    'nome',
    'percentual_pago',
    'quantidade_atrasadas',
    'quantidade_de_dividas',
    'saldo_centavos',
    'saldo_formatado',
    'status',
    'total_emprestado_centavos',
    'total_pago_centavos',
    'total_pago_formatado',
  };
}

