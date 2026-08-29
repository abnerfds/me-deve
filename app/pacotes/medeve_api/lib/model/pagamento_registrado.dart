//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PagamentoRegistrado {
  /// Returns a new [PagamentoRegistrado] instance.
  PagamentoRegistrado({
    required this.desfazer,
    required this.devedor,
    required this.quitadoCentavos,
    required this.quitadoFormatado,
    required this.quitou,
  });

  AcaoDesfazivel desfazer;

  DetalheDoDevedor devedor;

  /// O saldo que esta operação encerrou — o 'R$ 450 que faltavam' de `1t`. É o antes menos o depois: o app não consegue derivá-lo, porque o devedor devolvido já está com o saldo novo, e em RN-056 nada foi pago.
  int quitadoCentavos;

  String quitadoFormatado;

  /// `1t` estado QUITADO — dispara a celebração
  bool quitou;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PagamentoRegistrado &&
    other.desfazer == desfazer &&
    other.devedor == devedor &&
    other.quitadoCentavos == quitadoCentavos &&
    other.quitadoFormatado == quitadoFormatado &&
    other.quitou == quitou;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (desfazer.hashCode) +
    (devedor.hashCode) +
    (quitadoCentavos.hashCode) +
    (quitadoFormatado.hashCode) +
    (quitou.hashCode);

  @override
  String toString() => 'PagamentoRegistrado[desfazer=$desfazer, devedor=$devedor, quitadoCentavos=$quitadoCentavos, quitadoFormatado=$quitadoFormatado, quitou=$quitou]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'desfazer'] = this.desfazer;
      json[r'devedor'] = this.devedor;
      json[r'quitado_centavos'] = this.quitadoCentavos;
      json[r'quitado_formatado'] = this.quitadoFormatado;
      json[r'quitou'] = this.quitou;
    return json;
  }

  /// Returns a new [PagamentoRegistrado] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PagamentoRegistrado? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'desfazer'), 'Required key "PagamentoRegistrado[desfazer]" is missing from JSON.');
        assert(json[r'desfazer'] != null, 'Required key "PagamentoRegistrado[desfazer]" has a null value in JSON.');
        assert(json.containsKey(r'devedor'), 'Required key "PagamentoRegistrado[devedor]" is missing from JSON.');
        assert(json[r'devedor'] != null, 'Required key "PagamentoRegistrado[devedor]" has a null value in JSON.');
        assert(json.containsKey(r'quitado_centavos'), 'Required key "PagamentoRegistrado[quitado_centavos]" is missing from JSON.');
        assert(json[r'quitado_centavos'] != null, 'Required key "PagamentoRegistrado[quitado_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'quitado_formatado'), 'Required key "PagamentoRegistrado[quitado_formatado]" is missing from JSON.');
        assert(json[r'quitado_formatado'] != null, 'Required key "PagamentoRegistrado[quitado_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'quitou'), 'Required key "PagamentoRegistrado[quitou]" is missing from JSON.');
        assert(json[r'quitou'] != null, 'Required key "PagamentoRegistrado[quitou]" has a null value in JSON.');
        return true;
      }());

      return PagamentoRegistrado(
        desfazer: AcaoDesfazivel.fromJson(json[r'desfazer'])!,
        devedor: DetalheDoDevedor.fromJson(json[r'devedor'])!,
        quitadoCentavos: mapValueOfType<int>(json, r'quitado_centavos')!,
        quitadoFormatado: mapValueOfType<String>(json, r'quitado_formatado')!,
        quitou: mapValueOfType<bool>(json, r'quitou')!,
      );
    }
    return null;
  }

  static List<PagamentoRegistrado> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PagamentoRegistrado>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PagamentoRegistrado.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PagamentoRegistrado> mapFromJson(dynamic json) {
    final map = <String, PagamentoRegistrado>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PagamentoRegistrado.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PagamentoRegistrado-objects as value to a dart map
  static Map<String, List<PagamentoRegistrado>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PagamentoRegistrado>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PagamentoRegistrado.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'desfazer',
    'devedor',
    'quitado_centavos',
    'quitado_formatado',
    'quitou',
  };
}

