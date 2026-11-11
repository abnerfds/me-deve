//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class DetalheDoDevedor {
  /// Returns a new [DetalheDoDevedor] instance.
  DetalheDoDevedor({
    required this.diasDeAtraso,
    this.dividas = const [],
    required this.id,
    required this.inicial,
    required this.mensagemDeCobranca,
    required this.nome,
    required this.percentualPago,
    this.quitacaoRecente,
    required this.status,
    required this.totalAbertoCentavos,
    required this.totalAbertoFormatado,
    required this.totalEmprestadoCentavos,
    required this.totalEmprestadoFormatado,
    required this.totalPagoCentavos,
    required this.totalPagoFormatado,
  });

  int diasDeAtraso;

  List<DividaLida> dividas;

  String id;

  String inicial;

  /// Texto pronto do WhatsApp, editável no app
  String mensagemDeCobranca;

  String nome;

  int percentualPago;

  QuitacaoDesfazivel? quitacaoRecente;

  String status;

  int totalAbertoCentavos;

  String totalAbertoFormatado;

  int totalEmprestadoCentavos;

  String totalEmprestadoFormatado;

  int totalPagoCentavos;

  String totalPagoFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is DetalheDoDevedor &&
    other.diasDeAtraso == diasDeAtraso &&
    _deepEquality.equals(other.dividas, dividas) &&
    other.id == id &&
    other.inicial == inicial &&
    other.mensagemDeCobranca == mensagemDeCobranca &&
    other.nome == nome &&
    other.percentualPago == percentualPago &&
    other.quitacaoRecente == quitacaoRecente &&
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
    (dividas.hashCode) +
    (id.hashCode) +
    (inicial.hashCode) +
    (mensagemDeCobranca.hashCode) +
    (nome.hashCode) +
    (percentualPago.hashCode) +
    (quitacaoRecente == null ? 0 : quitacaoRecente!.hashCode) +
    (status.hashCode) +
    (totalAbertoCentavos.hashCode) +
    (totalAbertoFormatado.hashCode) +
    (totalEmprestadoCentavos.hashCode) +
    (totalEmprestadoFormatado.hashCode) +
    (totalPagoCentavos.hashCode) +
    (totalPagoFormatado.hashCode);

  @override
  String toString() => 'DetalheDoDevedor[diasDeAtraso=$diasDeAtraso, dividas=$dividas, id=$id, inicial=$inicial, mensagemDeCobranca=$mensagemDeCobranca, nome=$nome, percentualPago=$percentualPago, quitacaoRecente=$quitacaoRecente, status=$status, totalAbertoCentavos=$totalAbertoCentavos, totalAbertoFormatado=$totalAbertoFormatado, totalEmprestadoCentavos=$totalEmprestadoCentavos, totalEmprestadoFormatado=$totalEmprestadoFormatado, totalPagoCentavos=$totalPagoCentavos, totalPagoFormatado=$totalPagoFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'dias_de_atraso'] = this.diasDeAtraso;
      json[r'dividas'] = this.dividas;
      json[r'id'] = this.id;
      json[r'inicial'] = this.inicial;
      json[r'mensagem_de_cobranca'] = this.mensagemDeCobranca;
      json[r'nome'] = this.nome;
      json[r'percentual_pago'] = this.percentualPago;
    if (this.quitacaoRecente != null) {
      json[r'quitacao_recente'] = this.quitacaoRecente;
    } else {
      json[r'quitacao_recente'] = null;
    }
      json[r'status'] = this.status;
      json[r'total_aberto_centavos'] = this.totalAbertoCentavos;
      json[r'total_aberto_formatado'] = this.totalAbertoFormatado;
      json[r'total_emprestado_centavos'] = this.totalEmprestadoCentavos;
      json[r'total_emprestado_formatado'] = this.totalEmprestadoFormatado;
      json[r'total_pago_centavos'] = this.totalPagoCentavos;
      json[r'total_pago_formatado'] = this.totalPagoFormatado;
    return json;
  }

  /// Returns a new [DetalheDoDevedor] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static DetalheDoDevedor? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'dias_de_atraso'), 'Required key "DetalheDoDevedor[dias_de_atraso]" is missing from JSON.');
        assert(json[r'dias_de_atraso'] != null, 'Required key "DetalheDoDevedor[dias_de_atraso]" has a null value in JSON.');
        assert(json.containsKey(r'dividas'), 'Required key "DetalheDoDevedor[dividas]" is missing from JSON.');
        assert(json[r'dividas'] != null, 'Required key "DetalheDoDevedor[dividas]" has a null value in JSON.');
        assert(json.containsKey(r'id'), 'Required key "DetalheDoDevedor[id]" is missing from JSON.');
        assert(json[r'id'] != null, 'Required key "DetalheDoDevedor[id]" has a null value in JSON.');
        assert(json.containsKey(r'inicial'), 'Required key "DetalheDoDevedor[inicial]" is missing from JSON.');
        assert(json[r'inicial'] != null, 'Required key "DetalheDoDevedor[inicial]" has a null value in JSON.');
        assert(json.containsKey(r'mensagem_de_cobranca'), 'Required key "DetalheDoDevedor[mensagem_de_cobranca]" is missing from JSON.');
        assert(json[r'mensagem_de_cobranca'] != null, 'Required key "DetalheDoDevedor[mensagem_de_cobranca]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "DetalheDoDevedor[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "DetalheDoDevedor[nome]" has a null value in JSON.');
        assert(json.containsKey(r'percentual_pago'), 'Required key "DetalheDoDevedor[percentual_pago]" is missing from JSON.');
        assert(json[r'percentual_pago'] != null, 'Required key "DetalheDoDevedor[percentual_pago]" has a null value in JSON.');
        assert(json.containsKey(r'status'), 'Required key "DetalheDoDevedor[status]" is missing from JSON.');
        assert(json[r'status'] != null, 'Required key "DetalheDoDevedor[status]" has a null value in JSON.');
        assert(json.containsKey(r'total_aberto_centavos'), 'Required key "DetalheDoDevedor[total_aberto_centavos]" is missing from JSON.');
        assert(json[r'total_aberto_centavos'] != null, 'Required key "DetalheDoDevedor[total_aberto_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_aberto_formatado'), 'Required key "DetalheDoDevedor[total_aberto_formatado]" is missing from JSON.');
        assert(json[r'total_aberto_formatado'] != null, 'Required key "DetalheDoDevedor[total_aberto_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'total_emprestado_centavos'), 'Required key "DetalheDoDevedor[total_emprestado_centavos]" is missing from JSON.');
        assert(json[r'total_emprestado_centavos'] != null, 'Required key "DetalheDoDevedor[total_emprestado_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_emprestado_formatado'), 'Required key "DetalheDoDevedor[total_emprestado_formatado]" is missing from JSON.');
        assert(json[r'total_emprestado_formatado'] != null, 'Required key "DetalheDoDevedor[total_emprestado_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'total_pago_centavos'), 'Required key "DetalheDoDevedor[total_pago_centavos]" is missing from JSON.');
        assert(json[r'total_pago_centavos'] != null, 'Required key "DetalheDoDevedor[total_pago_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_pago_formatado'), 'Required key "DetalheDoDevedor[total_pago_formatado]" is missing from JSON.');
        assert(json[r'total_pago_formatado'] != null, 'Required key "DetalheDoDevedor[total_pago_formatado]" has a null value in JSON.');
        return true;
      }());

      return DetalheDoDevedor(
        diasDeAtraso: mapValueOfType<int>(json, r'dias_de_atraso')!,
        dividas: DividaLida.listFromJson(json[r'dividas']),
        id: mapValueOfType<String>(json, r'id')!,
        inicial: mapValueOfType<String>(json, r'inicial')!,
        mensagemDeCobranca: mapValueOfType<String>(json, r'mensagem_de_cobranca')!,
        nome: mapValueOfType<String>(json, r'nome')!,
        percentualPago: mapValueOfType<int>(json, r'percentual_pago')!,
        quitacaoRecente: QuitacaoDesfazivel.fromJson(json[r'quitacao_recente']),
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

  static List<DetalheDoDevedor> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <DetalheDoDevedor>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = DetalheDoDevedor.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, DetalheDoDevedor> mapFromJson(dynamic json) {
    final map = <String, DetalheDoDevedor>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = DetalheDoDevedor.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of DetalheDoDevedor-objects as value to a dart map
  static Map<String, List<DetalheDoDevedor>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<DetalheDoDevedor>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = DetalheDoDevedor.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'dias_de_atraso',
    'dividas',
    'id',
    'inicial',
    'mensagem_de_cobranca',
    'nome',
    'percentual_pago',
    'status',
    'total_aberto_centavos',
    'total_aberto_formatado',
    'total_emprestado_centavos',
    'total_emprestado_formatado',
    'total_pago_centavos',
    'total_pago_formatado',
  };
}

