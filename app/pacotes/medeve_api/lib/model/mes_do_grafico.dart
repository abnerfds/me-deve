//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class MesDoGrafico {
  /// Returns a new [MesDoGrafico] instance.
  MesDoGrafico({
    required this.ano,
    required this.mes,
    required this.recebidoCentavos,
    required this.recebidoFormatado,
    required this.rotulo,
  });

  int ano;

  int mes;

  int recebidoCentavos;

  String recebidoFormatado;

  String rotulo;

  @override
  bool operator ==(Object other) => identical(this, other) || other is MesDoGrafico &&
    other.ano == ano &&
    other.mes == mes &&
    other.recebidoCentavos == recebidoCentavos &&
    other.recebidoFormatado == recebidoFormatado &&
    other.rotulo == rotulo;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (ano.hashCode) +
    (mes.hashCode) +
    (recebidoCentavos.hashCode) +
    (recebidoFormatado.hashCode) +
    (rotulo.hashCode);

  @override
  String toString() => 'MesDoGrafico[ano=$ano, mes=$mes, recebidoCentavos=$recebidoCentavos, recebidoFormatado=$recebidoFormatado, rotulo=$rotulo]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'ano'] = this.ano;
      json[r'mes'] = this.mes;
      json[r'recebido_centavos'] = this.recebidoCentavos;
      json[r'recebido_formatado'] = this.recebidoFormatado;
      json[r'rotulo'] = this.rotulo;
    return json;
  }

  /// Returns a new [MesDoGrafico] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static MesDoGrafico? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'ano'), 'Required key "MesDoGrafico[ano]" is missing from JSON.');
        assert(json[r'ano'] != null, 'Required key "MesDoGrafico[ano]" has a null value in JSON.');
        assert(json.containsKey(r'mes'), 'Required key "MesDoGrafico[mes]" is missing from JSON.');
        assert(json[r'mes'] != null, 'Required key "MesDoGrafico[mes]" has a null value in JSON.');
        assert(json.containsKey(r'recebido_centavos'), 'Required key "MesDoGrafico[recebido_centavos]" is missing from JSON.');
        assert(json[r'recebido_centavos'] != null, 'Required key "MesDoGrafico[recebido_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'recebido_formatado'), 'Required key "MesDoGrafico[recebido_formatado]" is missing from JSON.');
        assert(json[r'recebido_formatado'] != null, 'Required key "MesDoGrafico[recebido_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'rotulo'), 'Required key "MesDoGrafico[rotulo]" is missing from JSON.');
        assert(json[r'rotulo'] != null, 'Required key "MesDoGrafico[rotulo]" has a null value in JSON.');
        return true;
      }());

      return MesDoGrafico(
        ano: mapValueOfType<int>(json, r'ano')!,
        mes: mapValueOfType<int>(json, r'mes')!,
        recebidoCentavos: mapValueOfType<int>(json, r'recebido_centavos')!,
        recebidoFormatado: mapValueOfType<String>(json, r'recebido_formatado')!,
        rotulo: mapValueOfType<String>(json, r'rotulo')!,
      );
    }
    return null;
  }

  static List<MesDoGrafico> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <MesDoGrafico>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = MesDoGrafico.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, MesDoGrafico> mapFromJson(dynamic json) {
    final map = <String, MesDoGrafico>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = MesDoGrafico.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of MesDoGrafico-objects as value to a dart map
  static Map<String, List<MesDoGrafico>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<MesDoGrafico>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = MesDoGrafico.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'ano',
    'mes',
    'recebido_centavos',
    'recebido_formatado',
    'rotulo',
  };
}

