//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class QuemEmprestou {
  /// Returns a new [QuemEmprestou] instance.
  QuemEmprestou({
    required this.diasDeAtraso,
    required this.diasParaVencer,
    this.dividas = const [],
    required this.id,
    required this.inicial,
    required this.nome,
    required this.percentualPago,
    required this.quantidadeAtrasadas,
    required this.quantidadeDeDividas,
    required this.status,
    required this.totalAbertoCentavos,
    required this.totalAbertoFormatado,
    required this.totalEmprestadoCentavos,
    required this.totalEmprestadoFormatado,
    required this.totalPagoCentavos,
    required this.totalPagoFormatado,
  });

  int diasDeAtraso;

  int? diasParaVencer;

  List<DividaAcompanhada> dividas;

  String id;

  String inicial;

  String nome;

  int percentualPago;

  int quantidadeAtrasadas;

  int quantidadeDeDividas;

  String status;

  int totalAbertoCentavos;

  String totalAbertoFormatado;

  int totalEmprestadoCentavos;

  String totalEmprestadoFormatado;

  int totalPagoCentavos;

  String totalPagoFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is QuemEmprestou &&
    other.diasDeAtraso == diasDeAtraso &&
    other.diasParaVencer == diasParaVencer &&
    _deepEquality.equals(other.dividas, dividas) &&
    other.id == id &&
    other.inicial == inicial &&
    other.nome == nome &&
    other.percentualPago == percentualPago &&
    other.quantidadeAtrasadas == quantidadeAtrasadas &&
    other.quantidadeDeDividas == quantidadeDeDividas &&
    other.status == status &&
    other.totalAbertoCentavos == totalAbertoCentavos &&
    other.totalAbertoFormatado == totalAbertoFormatado &&
    other.totalEmprestadoCentavos == totalEmprestadoCentavos &&
    other.totalEmprestadoFormatado == totalEmprestadoFormatado &&
    other.totalPagoCentavos == totalPagoCentavos &&
    other.totalPagoFormatado == totalPagoFormatado;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (diasDeAtraso.hashCode) +
    (diasParaVencer == null ? 0 : diasParaVencer!.hashCode) +
    (dividas.hashCode) +
    (id.hashCode) +
    (inicial.hashCode) +
    (nome.hashCode) +
    (percentualPago.hashCode) +
    (quantidadeAtrasadas.hashCode) +
    (quantidadeDeDividas.hashCode) +
    (status.hashCode) +
    (totalAbertoCentavos.hashCode) +
    (totalAbertoFormatado.hashCode) +
    (totalEmprestadoCentavos.hashCode) +
    (totalEmprestadoFormatado.hashCode) +
    (totalPagoCentavos.hashCode) +
    (totalPagoFormatado.hashCode);

  @override
  String toString() => 'QuemEmprestou[diasDeAtraso=$diasDeAtraso, diasParaVencer=$diasParaVencer, dividas=$dividas, id=$id, inicial=$inicial, nome=$nome, percentualPago=$percentualPago, quantidadeAtrasadas=$quantidadeAtrasadas, quantidadeDeDividas=$quantidadeDeDividas, status=$status, totalAbertoCentavos=$totalAbertoCentavos, totalAbertoFormatado=$totalAbertoFormatado, totalEmprestadoCentavos=$totalEmprestadoCentavos, totalEmprestadoFormatado=$totalEmprestadoFormatado, totalPagoCentavos=$totalPagoCentavos, totalPagoFormatado=$totalPagoFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'dias_de_atraso'] = this.diasDeAtraso;
    if (this.diasParaVencer != null) {
      json[r'dias_para_vencer'] = this.diasParaVencer;
    } else {
      json[r'dias_para_vencer'] = null;
    }
      json[r'dividas'] = this.dividas;
      json[r'id'] = this.id;
      json[r'inicial'] = this.inicial;
      json[r'nome'] = this.nome;
      json[r'percentual_pago'] = this.percentualPago;
      json[r'quantidade_atrasadas'] = this.quantidadeAtrasadas;
      json[r'quantidade_de_dividas'] = this.quantidadeDeDividas;
      json[r'status'] = this.status;
      json[r'total_aberto_centavos'] = this.totalAbertoCentavos;
      json[r'total_aberto_formatado'] = this.totalAbertoFormatado;
      json[r'total_emprestado_centavos'] = this.totalEmprestadoCentavos;
      json[r'total_emprestado_formatado'] = this.totalEmprestadoFormatado;
      json[r'total_pago_centavos'] = this.totalPagoCentavos;
      json[r'total_pago_formatado'] = this.totalPagoFormatado;
    return json;
  }

  /// Returns a new [QuemEmprestou] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static QuemEmprestou? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'dias_de_atraso'), 'Required key "QuemEmprestou[dias_de_atraso]" is missing from JSON.');
        assert(json[r'dias_de_atraso'] != null, 'Required key "QuemEmprestou[dias_de_atraso]" has a null value in JSON.');
        assert(json.containsKey(r'dias_para_vencer'), 'Required key "QuemEmprestou[dias_para_vencer]" is missing from JSON.');
        assert(json.containsKey(r'dividas'), 'Required key "QuemEmprestou[dividas]" is missing from JSON.');
        assert(json[r'dividas'] != null, 'Required key "QuemEmprestou[dividas]" has a null value in JSON.');
        assert(json.containsKey(r'id'), 'Required key "QuemEmprestou[id]" is missing from JSON.');
        assert(json[r'id'] != null, 'Required key "QuemEmprestou[id]" has a null value in JSON.');
        assert(json.containsKey(r'inicial'), 'Required key "QuemEmprestou[inicial]" is missing from JSON.');
        assert(json[r'inicial'] != null, 'Required key "QuemEmprestou[inicial]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "QuemEmprestou[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "QuemEmprestou[nome]" has a null value in JSON.');
        assert(json.containsKey(r'percentual_pago'), 'Required key "QuemEmprestou[percentual_pago]" is missing from JSON.');
        assert(json[r'percentual_pago'] != null, 'Required key "QuemEmprestou[percentual_pago]" has a null value in JSON.');
        assert(json.containsKey(r'quantidade_atrasadas'), 'Required key "QuemEmprestou[quantidade_atrasadas]" is missing from JSON.');
        assert(json[r'quantidade_atrasadas'] != null, 'Required key "QuemEmprestou[quantidade_atrasadas]" has a null value in JSON.');
        assert(json.containsKey(r'quantidade_de_dividas'), 'Required key "QuemEmprestou[quantidade_de_dividas]" is missing from JSON.');
        assert(json[r'quantidade_de_dividas'] != null, 'Required key "QuemEmprestou[quantidade_de_dividas]" has a null value in JSON.');
        assert(json.containsKey(r'status'), 'Required key "QuemEmprestou[status]" is missing from JSON.');
        assert(json[r'status'] != null, 'Required key "QuemEmprestou[status]" has a null value in JSON.');
        assert(json.containsKey(r'total_aberto_centavos'), 'Required key "QuemEmprestou[total_aberto_centavos]" is missing from JSON.');
        assert(json[r'total_aberto_centavos'] != null, 'Required key "QuemEmprestou[total_aberto_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_aberto_formatado'), 'Required key "QuemEmprestou[total_aberto_formatado]" is missing from JSON.');
        assert(json[r'total_aberto_formatado'] != null, 'Required key "QuemEmprestou[total_aberto_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'total_emprestado_centavos'), 'Required key "QuemEmprestou[total_emprestado_centavos]" is missing from JSON.');
        assert(json[r'total_emprestado_centavos'] != null, 'Required key "QuemEmprestou[total_emprestado_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_emprestado_formatado'), 'Required key "QuemEmprestou[total_emprestado_formatado]" is missing from JSON.');
        assert(json[r'total_emprestado_formatado'] != null, 'Required key "QuemEmprestou[total_emprestado_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'total_pago_centavos'), 'Required key "QuemEmprestou[total_pago_centavos]" is missing from JSON.');
        assert(json[r'total_pago_centavos'] != null, 'Required key "QuemEmprestou[total_pago_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_pago_formatado'), 'Required key "QuemEmprestou[total_pago_formatado]" is missing from JSON.');
        assert(json[r'total_pago_formatado'] != null, 'Required key "QuemEmprestou[total_pago_formatado]" has a null value in JSON.');
        return true;
      }());

      return QuemEmprestou(
        diasDeAtraso: mapValueOfType<int>(json, r'dias_de_atraso')!,
        diasParaVencer: mapValueOfType<int>(json, r'dias_para_vencer'),
        dividas: DividaAcompanhada.listFromJson(json[r'dividas']),
        id: mapValueOfType<String>(json, r'id')!,
        inicial: mapValueOfType<String>(json, r'inicial')!,
        nome: mapValueOfType<String>(json, r'nome')!,
        percentualPago: mapValueOfType<int>(json, r'percentual_pago')!,
        quantidadeAtrasadas: mapValueOfType<int>(json, r'quantidade_atrasadas')!,
        quantidadeDeDividas: mapValueOfType<int>(json, r'quantidade_de_dividas')!,
        status: mapValueOfType<String>(json, r'status')!,
        totalAbertoCentavos: mapValueOfType<int>(json, r'total_aberto_centavos')!,
        totalAbertoFormatado: mapValueOfType<String>(json, r'total_aberto_formatado')!,
        totalEmprestadoCentavos: mapValueOfType<int>(json, r'total_emprestado_centavos')!,
        totalEmprestadoFormatado: mapValueOfType<String>(json, r'total_emprestado_formatado')!,
        totalPagoCentavos: mapValueOfType<int>(json, r'total_pago_centavos')!,
        totalPagoFormatado: mapValueOfType<String>(json, r'total_pago_formatado')!,
      );
    }
    return null;
  }

  static List<QuemEmprestou> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <QuemEmprestou>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = QuemEmprestou.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, QuemEmprestou> mapFromJson(dynamic json) {
    final map = <String, QuemEmprestou>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = QuemEmprestou.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of QuemEmprestou-objects as value to a dart map
  static Map<String, List<QuemEmprestou>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<QuemEmprestou>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = QuemEmprestou.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'dias_de_atraso',
    'dias_para_vencer',
    'dividas',
    'id',
    'inicial',
    'nome',
    'percentual_pago',
    'quantidade_atrasadas',
    'quantidade_de_dividas',
    'status',
    'total_aberto_centavos',
    'total_aberto_formatado',
    'total_emprestado_centavos',
    'total_emprestado_formatado',
    'total_pago_centavos',
    'total_pago_formatado',
  };
}

