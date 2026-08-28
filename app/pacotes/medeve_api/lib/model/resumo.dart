//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class Resumo {
  /// Returns a new [Resumo] instance.
  Resumo({
    this.atrasados = const [],
    required this.devedoresAtivos,
    required this.devedoresAtrasados,
    this.grafico = const [],
    required this.melhorMes,
    required this.mesCorrente,
    required this.percentualAtrasadoDoAberto,
    required this.percentualRecebido,
    required this.recebidoNoMesCentavos,
    required this.recebidoNoMesFormatado,
    required this.totalAbertoCentavos,
    required this.totalAbertoFormatado,
    required this.totalAtrasadoCentavos,
    required this.totalEmprestadoCentavos,
    required this.totalEmprestadoFormatado,
    required this.totalRecebidoCentavos,
    required this.totalRecebidoFormatado,
  });

  List<DevedorAtrasado> atrasados;

  int devedoresAtivos;

  int devedoresAtrasados;

  List<MesDoGrafico> grafico;

  bool melhorMes;

  String mesCorrente;

  int percentualAtrasadoDoAberto;

  int percentualRecebido;

  int recebidoNoMesCentavos;

  String recebidoNoMesFormatado;

  int totalAbertoCentavos;

  String totalAbertoFormatado;

  int totalAtrasadoCentavos;

  int totalEmprestadoCentavos;

  String totalEmprestadoFormatado;

  int totalRecebidoCentavos;

  String totalRecebidoFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is Resumo &&
    _deepEquality.equals(other.atrasados, atrasados) &&
    other.devedoresAtivos == devedoresAtivos &&
    other.devedoresAtrasados == devedoresAtrasados &&
    _deepEquality.equals(other.grafico, grafico) &&
    other.melhorMes == melhorMes &&
    other.mesCorrente == mesCorrente &&
    other.percentualAtrasadoDoAberto == percentualAtrasadoDoAberto &&
    other.percentualRecebido == percentualRecebido &&
    other.recebidoNoMesCentavos == recebidoNoMesCentavos &&
    other.recebidoNoMesFormatado == recebidoNoMesFormatado &&
    other.totalAbertoCentavos == totalAbertoCentavos &&
    other.totalAbertoFormatado == totalAbertoFormatado &&
    other.totalAtrasadoCentavos == totalAtrasadoCentavos &&
    other.totalEmprestadoCentavos == totalEmprestadoCentavos &&
    other.totalEmprestadoFormatado == totalEmprestadoFormatado &&
    other.totalRecebidoCentavos == totalRecebidoCentavos &&
    other.totalRecebidoFormatado == totalRecebidoFormatado;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (atrasados.hashCode) +
    (devedoresAtivos.hashCode) +
    (devedoresAtrasados.hashCode) +
    (grafico.hashCode) +
    (melhorMes.hashCode) +
    (mesCorrente.hashCode) +
    (percentualAtrasadoDoAberto.hashCode) +
    (percentualRecebido.hashCode) +
    (recebidoNoMesCentavos.hashCode) +
    (recebidoNoMesFormatado.hashCode) +
    (totalAbertoCentavos.hashCode) +
    (totalAbertoFormatado.hashCode) +
    (totalAtrasadoCentavos.hashCode) +
    (totalEmprestadoCentavos.hashCode) +
    (totalEmprestadoFormatado.hashCode) +
    (totalRecebidoCentavos.hashCode) +
    (totalRecebidoFormatado.hashCode);

  @override
  String toString() => 'Resumo[atrasados=$atrasados, devedoresAtivos=$devedoresAtivos, devedoresAtrasados=$devedoresAtrasados, grafico=$grafico, melhorMes=$melhorMes, mesCorrente=$mesCorrente, percentualAtrasadoDoAberto=$percentualAtrasadoDoAberto, percentualRecebido=$percentualRecebido, recebidoNoMesCentavos=$recebidoNoMesCentavos, recebidoNoMesFormatado=$recebidoNoMesFormatado, totalAbertoCentavos=$totalAbertoCentavos, totalAbertoFormatado=$totalAbertoFormatado, totalAtrasadoCentavos=$totalAtrasadoCentavos, totalEmprestadoCentavos=$totalEmprestadoCentavos, totalEmprestadoFormatado=$totalEmprestadoFormatado, totalRecebidoCentavos=$totalRecebidoCentavos, totalRecebidoFormatado=$totalRecebidoFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'atrasados'] = this.atrasados;
      json[r'devedores_ativos'] = this.devedoresAtivos;
      json[r'devedores_atrasados'] = this.devedoresAtrasados;
      json[r'grafico'] = this.grafico;
      json[r'melhor_mes'] = this.melhorMes;
      json[r'mes_corrente'] = this.mesCorrente;
      json[r'percentual_atrasado_do_aberto'] = this.percentualAtrasadoDoAberto;
      json[r'percentual_recebido'] = this.percentualRecebido;
      json[r'recebido_no_mes_centavos'] = this.recebidoNoMesCentavos;
      json[r'recebido_no_mes_formatado'] = this.recebidoNoMesFormatado;
      json[r'total_aberto_centavos'] = this.totalAbertoCentavos;
      json[r'total_aberto_formatado'] = this.totalAbertoFormatado;
      json[r'total_atrasado_centavos'] = this.totalAtrasadoCentavos;
      json[r'total_emprestado_centavos'] = this.totalEmprestadoCentavos;
      json[r'total_emprestado_formatado'] = this.totalEmprestadoFormatado;
      json[r'total_recebido_centavos'] = this.totalRecebidoCentavos;
      json[r'total_recebido_formatado'] = this.totalRecebidoFormatado;
    return json;
  }

  /// Returns a new [Resumo] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static Resumo? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'atrasados'), 'Required key "Resumo[atrasados]" is missing from JSON.');
        assert(json[r'atrasados'] != null, 'Required key "Resumo[atrasados]" has a null value in JSON.');
        assert(json.containsKey(r'devedores_ativos'), 'Required key "Resumo[devedores_ativos]" is missing from JSON.');
        assert(json[r'devedores_ativos'] != null, 'Required key "Resumo[devedores_ativos]" has a null value in JSON.');
        assert(json.containsKey(r'devedores_atrasados'), 'Required key "Resumo[devedores_atrasados]" is missing from JSON.');
        assert(json[r'devedores_atrasados'] != null, 'Required key "Resumo[devedores_atrasados]" has a null value in JSON.');
        assert(json.containsKey(r'grafico'), 'Required key "Resumo[grafico]" is missing from JSON.');
        assert(json[r'grafico'] != null, 'Required key "Resumo[grafico]" has a null value in JSON.');
        assert(json.containsKey(r'melhor_mes'), 'Required key "Resumo[melhor_mes]" is missing from JSON.');
        assert(json[r'melhor_mes'] != null, 'Required key "Resumo[melhor_mes]" has a null value in JSON.');
        assert(json.containsKey(r'mes_corrente'), 'Required key "Resumo[mes_corrente]" is missing from JSON.');
        assert(json[r'mes_corrente'] != null, 'Required key "Resumo[mes_corrente]" has a null value in JSON.');
        assert(json.containsKey(r'percentual_atrasado_do_aberto'), 'Required key "Resumo[percentual_atrasado_do_aberto]" is missing from JSON.');
        assert(json[r'percentual_atrasado_do_aberto'] != null, 'Required key "Resumo[percentual_atrasado_do_aberto]" has a null value in JSON.');
        assert(json.containsKey(r'percentual_recebido'), 'Required key "Resumo[percentual_recebido]" is missing from JSON.');
        assert(json[r'percentual_recebido'] != null, 'Required key "Resumo[percentual_recebido]" has a null value in JSON.');
        assert(json.containsKey(r'recebido_no_mes_centavos'), 'Required key "Resumo[recebido_no_mes_centavos]" is missing from JSON.');
        assert(json[r'recebido_no_mes_centavos'] != null, 'Required key "Resumo[recebido_no_mes_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'recebido_no_mes_formatado'), 'Required key "Resumo[recebido_no_mes_formatado]" is missing from JSON.');
        assert(json[r'recebido_no_mes_formatado'] != null, 'Required key "Resumo[recebido_no_mes_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'total_aberto_centavos'), 'Required key "Resumo[total_aberto_centavos]" is missing from JSON.');
        assert(json[r'total_aberto_centavos'] != null, 'Required key "Resumo[total_aberto_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_aberto_formatado'), 'Required key "Resumo[total_aberto_formatado]" is missing from JSON.');
        assert(json[r'total_aberto_formatado'] != null, 'Required key "Resumo[total_aberto_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'total_atrasado_centavos'), 'Required key "Resumo[total_atrasado_centavos]" is missing from JSON.');
        assert(json[r'total_atrasado_centavos'] != null, 'Required key "Resumo[total_atrasado_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_emprestado_centavos'), 'Required key "Resumo[total_emprestado_centavos]" is missing from JSON.');
        assert(json[r'total_emprestado_centavos'] != null, 'Required key "Resumo[total_emprestado_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_emprestado_formatado'), 'Required key "Resumo[total_emprestado_formatado]" is missing from JSON.');
        assert(json[r'total_emprestado_formatado'] != null, 'Required key "Resumo[total_emprestado_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'total_recebido_centavos'), 'Required key "Resumo[total_recebido_centavos]" is missing from JSON.');
        assert(json[r'total_recebido_centavos'] != null, 'Required key "Resumo[total_recebido_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_recebido_formatado'), 'Required key "Resumo[total_recebido_formatado]" is missing from JSON.');
        assert(json[r'total_recebido_formatado'] != null, 'Required key "Resumo[total_recebido_formatado]" has a null value in JSON.');
        return true;
      }());

      return Resumo(
        atrasados: DevedorAtrasado.listFromJson(json[r'atrasados']),
        devedoresAtivos: mapValueOfType<int>(json, r'devedores_ativos')!,
        devedoresAtrasados: mapValueOfType<int>(json, r'devedores_atrasados')!,
        grafico: MesDoGrafico.listFromJson(json[r'grafico']),
        melhorMes: mapValueOfType<bool>(json, r'melhor_mes')!,
        mesCorrente: mapValueOfType<String>(json, r'mes_corrente')!,
        percentualAtrasadoDoAberto: mapValueOfType<int>(json, r'percentual_atrasado_do_aberto')!,
        percentualRecebido: mapValueOfType<int>(json, r'percentual_recebido')!,
        recebidoNoMesCentavos: mapValueOfType<int>(json, r'recebido_no_mes_centavos')!,
        recebidoNoMesFormatado: mapValueOfType<String>(json, r'recebido_no_mes_formatado')!,
        totalAbertoCentavos: mapValueOfType<int>(json, r'total_aberto_centavos')!,
        totalAbertoFormatado: mapValueOfType<String>(json, r'total_aberto_formatado')!,
        totalAtrasadoCentavos: mapValueOfType<int>(json, r'total_atrasado_centavos')!,
        totalEmprestadoCentavos: mapValueOfType<int>(json, r'total_emprestado_centavos')!,
        totalEmprestadoFormatado: mapValueOfType<String>(json, r'total_emprestado_formatado')!,
        totalRecebidoCentavos: mapValueOfType<int>(json, r'total_recebido_centavos')!,
        totalRecebidoFormatado: mapValueOfType<String>(json, r'total_recebido_formatado')!,
      );
    }
    return null;
  }

  static List<Resumo> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <Resumo>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = Resumo.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, Resumo> mapFromJson(dynamic json) {
    final map = <String, Resumo>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = Resumo.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of Resumo-objects as value to a dart map
  static Map<String, List<Resumo>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<Resumo>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = Resumo.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'atrasados',
    'devedores_ativos',
    'devedores_atrasados',
    'grafico',
    'melhor_mes',
    'mes_corrente',
    'percentual_atrasado_do_aberto',
    'percentual_recebido',
    'recebido_no_mes_centavos',
    'recebido_no_mes_formatado',
    'total_aberto_centavos',
    'total_aberto_formatado',
    'total_atrasado_centavos',
    'total_emprestado_centavos',
    'total_emprestado_formatado',
    'total_recebido_centavos',
    'total_recebido_formatado',
  };
}

