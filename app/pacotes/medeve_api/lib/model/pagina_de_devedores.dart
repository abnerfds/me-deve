//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PaginaDeDevedores {
  /// Returns a new [PaginaDeDevedores] instance.
  PaginaDeDevedores({
    this.devedores = const [],
    required this.percentualRecebido,
    required this.proximoCursor,
    this.proximoVencimentoDias,
    this.proximoVencimentoFormatado,
    this.quantidadeAtrasados = 0,
    this.quantidadeEmDia = 0,
    required this.quantidadeQuitados,
    required this.totalAbertoCentavos,
    required this.totalAbertoFormatado,
    this.totalAtrasadoCentavos = 0,
    this.totalAtrasadoFormatado = 'R$ 0,00',
    this.totalEmDiaCentavos = 0,
    this.totalEmDiaFormatado = 'R$ 0,00',
    required this.totalRecebidoCentavos,
    required this.totalRecebidoFormatado,
  });

  List<DevedorNaLista> devedores;

  int percentualRecebido;

  String? proximoCursor;

  int? proximoVencimentoDias;

  String? proximoVencimentoFormatado;

  int quantidadeAtrasados;

  int quantidadeEmDia;

  int quantidadeQuitados;

  int totalAbertoCentavos;

  String totalAbertoFormatado;

  int totalAtrasadoCentavos;

  String totalAtrasadoFormatado;

  int totalEmDiaCentavos;

  String totalEmDiaFormatado;

  int totalRecebidoCentavos;

  String totalRecebidoFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PaginaDeDevedores &&
    _deepEquality.equals(other.devedores, devedores) &&
    other.percentualRecebido == percentualRecebido &&
    other.proximoCursor == proximoCursor &&
    other.proximoVencimentoDias == proximoVencimentoDias &&
    other.proximoVencimentoFormatado == proximoVencimentoFormatado &&
    other.quantidadeAtrasados == quantidadeAtrasados &&
    other.quantidadeEmDia == quantidadeEmDia &&
    other.quantidadeQuitados == quantidadeQuitados &&
    other.totalAbertoCentavos == totalAbertoCentavos &&
    other.totalAbertoFormatado == totalAbertoFormatado &&
    other.totalAtrasadoCentavos == totalAtrasadoCentavos &&
    other.totalAtrasadoFormatado == totalAtrasadoFormatado &&
    other.totalEmDiaCentavos == totalEmDiaCentavos &&
    other.totalEmDiaFormatado == totalEmDiaFormatado &&
    other.totalRecebidoCentavos == totalRecebidoCentavos &&
    other.totalRecebidoFormatado == totalRecebidoFormatado;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (devedores.hashCode) +
    (percentualRecebido.hashCode) +
    (proximoCursor == null ? 0 : proximoCursor!.hashCode) +
    (proximoVencimentoDias == null ? 0 : proximoVencimentoDias!.hashCode) +
    (proximoVencimentoFormatado == null ? 0 : proximoVencimentoFormatado!.hashCode) +
    (quantidadeAtrasados.hashCode) +
    (quantidadeEmDia.hashCode) +
    (quantidadeQuitados.hashCode) +
    (totalAbertoCentavos.hashCode) +
    (totalAbertoFormatado.hashCode) +
    (totalAtrasadoCentavos.hashCode) +
    (totalAtrasadoFormatado.hashCode) +
    (totalEmDiaCentavos.hashCode) +
    (totalEmDiaFormatado.hashCode) +
    (totalRecebidoCentavos.hashCode) +
    (totalRecebidoFormatado.hashCode);

  @override
  String toString() => 'PaginaDeDevedores[devedores=$devedores, percentualRecebido=$percentualRecebido, proximoCursor=$proximoCursor, proximoVencimentoDias=$proximoVencimentoDias, proximoVencimentoFormatado=$proximoVencimentoFormatado, quantidadeAtrasados=$quantidadeAtrasados, quantidadeEmDia=$quantidadeEmDia, quantidadeQuitados=$quantidadeQuitados, totalAbertoCentavos=$totalAbertoCentavos, totalAbertoFormatado=$totalAbertoFormatado, totalAtrasadoCentavos=$totalAtrasadoCentavos, totalAtrasadoFormatado=$totalAtrasadoFormatado, totalEmDiaCentavos=$totalEmDiaCentavos, totalEmDiaFormatado=$totalEmDiaFormatado, totalRecebidoCentavos=$totalRecebidoCentavos, totalRecebidoFormatado=$totalRecebidoFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'devedores'] = this.devedores;
      json[r'percentual_recebido'] = this.percentualRecebido;
    if (this.proximoCursor != null) {
      json[r'proximo_cursor'] = this.proximoCursor;
    } else {
      json[r'proximo_cursor'] = null;
    }
    if (this.proximoVencimentoDias != null) {
      json[r'proximo_vencimento_dias'] = this.proximoVencimentoDias;
    } else {
      json[r'proximo_vencimento_dias'] = null;
    }
    if (this.proximoVencimentoFormatado != null) {
      json[r'proximo_vencimento_formatado'] = this.proximoVencimentoFormatado;
    } else {
      json[r'proximo_vencimento_formatado'] = null;
    }
      json[r'quantidade_atrasados'] = this.quantidadeAtrasados;
      json[r'quantidade_em_dia'] = this.quantidadeEmDia;
      json[r'quantidade_quitados'] = this.quantidadeQuitados;
      json[r'total_aberto_centavos'] = this.totalAbertoCentavos;
      json[r'total_aberto_formatado'] = this.totalAbertoFormatado;
      json[r'total_atrasado_centavos'] = this.totalAtrasadoCentavos;
      json[r'total_atrasado_formatado'] = this.totalAtrasadoFormatado;
      json[r'total_em_dia_centavos'] = this.totalEmDiaCentavos;
      json[r'total_em_dia_formatado'] = this.totalEmDiaFormatado;
      json[r'total_recebido_centavos'] = this.totalRecebidoCentavos;
      json[r'total_recebido_formatado'] = this.totalRecebidoFormatado;
    return json;
  }

  /// Returns a new [PaginaDeDevedores] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PaginaDeDevedores? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'devedores'), 'Required key "PaginaDeDevedores[devedores]" is missing from JSON.');
        assert(json[r'devedores'] != null, 'Required key "PaginaDeDevedores[devedores]" has a null value in JSON.');
        assert(json.containsKey(r'percentual_recebido'), 'Required key "PaginaDeDevedores[percentual_recebido]" is missing from JSON.');
        assert(json[r'percentual_recebido'] != null, 'Required key "PaginaDeDevedores[percentual_recebido]" has a null value in JSON.');
        assert(json.containsKey(r'proximo_cursor'), 'Required key "PaginaDeDevedores[proximo_cursor]" is missing from JSON.');
        assert(json.containsKey(r'quantidade_quitados'), 'Required key "PaginaDeDevedores[quantidade_quitados]" is missing from JSON.');
        assert(json[r'quantidade_quitados'] != null, 'Required key "PaginaDeDevedores[quantidade_quitados]" has a null value in JSON.');
        assert(json.containsKey(r'total_aberto_centavos'), 'Required key "PaginaDeDevedores[total_aberto_centavos]" is missing from JSON.');
        assert(json[r'total_aberto_centavos'] != null, 'Required key "PaginaDeDevedores[total_aberto_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_aberto_formatado'), 'Required key "PaginaDeDevedores[total_aberto_formatado]" is missing from JSON.');
        assert(json[r'total_aberto_formatado'] != null, 'Required key "PaginaDeDevedores[total_aberto_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'total_recebido_centavos'), 'Required key "PaginaDeDevedores[total_recebido_centavos]" is missing from JSON.');
        assert(json[r'total_recebido_centavos'] != null, 'Required key "PaginaDeDevedores[total_recebido_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_recebido_formatado'), 'Required key "PaginaDeDevedores[total_recebido_formatado]" is missing from JSON.');
        assert(json[r'total_recebido_formatado'] != null, 'Required key "PaginaDeDevedores[total_recebido_formatado]" has a null value in JSON.');
        return true;
      }());

      return PaginaDeDevedores(
        devedores: DevedorNaLista.listFromJson(json[r'devedores']),
        percentualRecebido: mapValueOfType<int>(json, r'percentual_recebido')!,
        proximoCursor: mapValueOfType<String>(json, r'proximo_cursor'),
        proximoVencimentoDias: mapValueOfType<int>(json, r'proximo_vencimento_dias'),
        proximoVencimentoFormatado: mapValueOfType<String>(json, r'proximo_vencimento_formatado'),
        quantidadeAtrasados: mapValueOfType<int>(json, r'quantidade_atrasados') ?? 0,
        quantidadeEmDia: mapValueOfType<int>(json, r'quantidade_em_dia') ?? 0,
        quantidadeQuitados: mapValueOfType<int>(json, r'quantidade_quitados')!,
        totalAbertoCentavos: mapValueOfType<int>(json, r'total_aberto_centavos')!,
        totalAbertoFormatado: mapValueOfType<String>(json, r'total_aberto_formatado')!,
        totalAtrasadoCentavos: mapValueOfType<int>(json, r'total_atrasado_centavos') ?? 0,
        totalAtrasadoFormatado: mapValueOfType<String>(json, r'total_atrasado_formatado') ?? 'R$ 0,00',
        totalEmDiaCentavos: mapValueOfType<int>(json, r'total_em_dia_centavos') ?? 0,
        totalEmDiaFormatado: mapValueOfType<String>(json, r'total_em_dia_formatado') ?? 'R$ 0,00',
        totalRecebidoCentavos: mapValueOfType<int>(json, r'total_recebido_centavos')!,
        totalRecebidoFormatado: mapValueOfType<String>(json, r'total_recebido_formatado')!,
      );
    }
    return null;
  }

  static List<PaginaDeDevedores> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PaginaDeDevedores>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PaginaDeDevedores.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PaginaDeDevedores> mapFromJson(dynamic json) {
    final map = <String, PaginaDeDevedores>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PaginaDeDevedores.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PaginaDeDevedores-objects as value to a dart map
  static Map<String, List<PaginaDeDevedores>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PaginaDeDevedores>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PaginaDeDevedores.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'devedores',
    'percentual_recebido',
    'proximo_cursor',
    'quantidade_quitados',
    'total_aberto_centavos',
    'total_aberto_formatado',
    'total_recebido_centavos',
    'total_recebido_formatado',
  };
}

