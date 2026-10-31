//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class Extrato {
  /// Returns a new [Extrato] instance.
  Extrato({
    required this.devedoresAtrasados,
    this.meses = const [],
    required this.totalAbertoCentavos,
    required this.totalAbertoFormatado,
    required this.totalAtrasadoCentavos,
    required this.totalAtrasadoFormatado,
  });

  int devedoresAtrasados;

  List<MesDoExtrato> meses;

  int totalAbertoCentavos;

  String totalAbertoFormatado;

  int totalAtrasadoCentavos;

  String totalAtrasadoFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is Extrato &&
    other.devedoresAtrasados == devedoresAtrasados &&
    _deepEquality.equals(other.meses, meses) &&
    other.totalAbertoCentavos == totalAbertoCentavos &&
    other.totalAbertoFormatado == totalAbertoFormatado &&
    other.totalAtrasadoCentavos == totalAtrasadoCentavos &&
    other.totalAtrasadoFormatado == totalAtrasadoFormatado;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (devedoresAtrasados.hashCode) +
    (meses.hashCode) +
    (totalAbertoCentavos.hashCode) +
    (totalAbertoFormatado.hashCode) +
    (totalAtrasadoCentavos.hashCode) +
    (totalAtrasadoFormatado.hashCode);

  @override
  String toString() => 'Extrato[devedoresAtrasados=$devedoresAtrasados, meses=$meses, totalAbertoCentavos=$totalAbertoCentavos, totalAbertoFormatado=$totalAbertoFormatado, totalAtrasadoCentavos=$totalAtrasadoCentavos, totalAtrasadoFormatado=$totalAtrasadoFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'devedores_atrasados'] = this.devedoresAtrasados;
      json[r'meses'] = this.meses;
      json[r'total_aberto_centavos'] = this.totalAbertoCentavos;
      json[r'total_aberto_formatado'] = this.totalAbertoFormatado;
      json[r'total_atrasado_centavos'] = this.totalAtrasadoCentavos;
      json[r'total_atrasado_formatado'] = this.totalAtrasadoFormatado;
    return json;
  }

  /// Returns a new [Extrato] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static Extrato? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'devedores_atrasados'), 'Required key "Extrato[devedores_atrasados]" is missing from JSON.');
        assert(json[r'devedores_atrasados'] != null, 'Required key "Extrato[devedores_atrasados]" has a null value in JSON.');
        assert(json.containsKey(r'meses'), 'Required key "Extrato[meses]" is missing from JSON.');
        assert(json[r'meses'] != null, 'Required key "Extrato[meses]" has a null value in JSON.');
        assert(json.containsKey(r'total_aberto_centavos'), 'Required key "Extrato[total_aberto_centavos]" is missing from JSON.');
        assert(json[r'total_aberto_centavos'] != null, 'Required key "Extrato[total_aberto_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_aberto_formatado'), 'Required key "Extrato[total_aberto_formatado]" is missing from JSON.');
        assert(json[r'total_aberto_formatado'] != null, 'Required key "Extrato[total_aberto_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'total_atrasado_centavos'), 'Required key "Extrato[total_atrasado_centavos]" is missing from JSON.');
        assert(json[r'total_atrasado_centavos'] != null, 'Required key "Extrato[total_atrasado_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_atrasado_formatado'), 'Required key "Extrato[total_atrasado_formatado]" is missing from JSON.');
        assert(json[r'total_atrasado_formatado'] != null, 'Required key "Extrato[total_atrasado_formatado]" has a null value in JSON.');
        return true;
      }());

      return Extrato(
        devedoresAtrasados: mapValueOfType<int>(json, r'devedores_atrasados')!,
        meses: MesDoExtrato.listFromJson(json[r'meses']),
        totalAbertoCentavos: mapValueOfType<int>(json, r'total_aberto_centavos')!,
        totalAbertoFormatado: mapValueOfType<String>(json, r'total_aberto_formatado')!,
        totalAtrasadoCentavos: mapValueOfType<int>(json, r'total_atrasado_centavos')!,
        totalAtrasadoFormatado: mapValueOfType<String>(json, r'total_atrasado_formatado')!,
      );
    }
    return null;
  }

  static List<Extrato> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <Extrato>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = Extrato.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, Extrato> mapFromJson(dynamic json) {
    final map = <String, Extrato>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = Extrato.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of Extrato-objects as value to a dart map
  static Map<String, List<Extrato>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<Extrato>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = Extrato.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'devedores_atrasados',
    'meses',
    'total_aberto_centavos',
    'total_aberto_formatado',
    'total_atrasado_centavos',
    'total_atrasado_formatado',
  };
}

