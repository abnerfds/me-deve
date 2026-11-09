//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PagamentoLido {
  /// Returns a new [PagamentoLido] instance.
  PagamentoLido({
    this.desfazer,
    required this.desfeito,
    required this.id,
    this.origem = 'manual',
    required this.pagoEm,
    this.quitacao = false,
    required this.saldoAposCentavos,
    required this.saldoAposFormatado,
    required this.valorCentavos,
    required this.valorFormatado,
  });

  AcaoDesfazivel? desfazer;

  bool desfeito;

  String id;

  String origem;

  DateTime pagoEm;

  bool quitacao;

  int saldoAposCentavos;

  String saldoAposFormatado;

  int valorCentavos;

  String valorFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PagamentoLido &&
    other.desfazer == desfazer &&
    other.desfeito == desfeito &&
    other.id == id &&
    other.origem == origem &&
    other.pagoEm == pagoEm &&
    other.quitacao == quitacao &&
    other.saldoAposCentavos == saldoAposCentavos &&
    other.saldoAposFormatado == saldoAposFormatado &&
    other.valorCentavos == valorCentavos &&
    other.valorFormatado == valorFormatado;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (desfazer == null ? 0 : desfazer!.hashCode) +
    (desfeito.hashCode) +
    (id.hashCode) +
    (origem.hashCode) +
    (pagoEm.hashCode) +
    (quitacao.hashCode) +
    (saldoAposCentavos.hashCode) +
    (saldoAposFormatado.hashCode) +
    (valorCentavos.hashCode) +
    (valorFormatado.hashCode);

  @override
  String toString() => 'PagamentoLido[desfazer=$desfazer, desfeito=$desfeito, id=$id, origem=$origem, pagoEm=$pagoEm, quitacao=$quitacao, saldoAposCentavos=$saldoAposCentavos, saldoAposFormatado=$saldoAposFormatado, valorCentavos=$valorCentavos, valorFormatado=$valorFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.desfazer != null) {
      json[r'desfazer'] = this.desfazer;
    } else {
      json[r'desfazer'] = null;
    }
      json[r'desfeito'] = this.desfeito;
      json[r'id'] = this.id;
      json[r'origem'] = this.origem;
      json[r'pago_em'] = _dateFormatter.format(this.pagoEm);
      json[r'quitacao'] = this.quitacao;
      json[r'saldo_apos_centavos'] = this.saldoAposCentavos;
      json[r'saldo_apos_formatado'] = this.saldoAposFormatado;
      json[r'valor_centavos'] = this.valorCentavos;
      json[r'valor_formatado'] = this.valorFormatado;
    return json;
  }

  /// Returns a new [PagamentoLido] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PagamentoLido? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'desfeito'), 'Required key "PagamentoLido[desfeito]" is missing from JSON.');
        assert(json[r'desfeito'] != null, 'Required key "PagamentoLido[desfeito]" has a null value in JSON.');
        assert(json.containsKey(r'id'), 'Required key "PagamentoLido[id]" is missing from JSON.');
        assert(json[r'id'] != null, 'Required key "PagamentoLido[id]" has a null value in JSON.');
        assert(json.containsKey(r'pago_em'), 'Required key "PagamentoLido[pago_em]" is missing from JSON.');
        assert(json[r'pago_em'] != null, 'Required key "PagamentoLido[pago_em]" has a null value in JSON.');
        assert(json.containsKey(r'saldo_apos_centavos'), 'Required key "PagamentoLido[saldo_apos_centavos]" is missing from JSON.');
        assert(json[r'saldo_apos_centavos'] != null, 'Required key "PagamentoLido[saldo_apos_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'saldo_apos_formatado'), 'Required key "PagamentoLido[saldo_apos_formatado]" is missing from JSON.');
        assert(json[r'saldo_apos_formatado'] != null, 'Required key "PagamentoLido[saldo_apos_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'valor_centavos'), 'Required key "PagamentoLido[valor_centavos]" is missing from JSON.');
        assert(json[r'valor_centavos'] != null, 'Required key "PagamentoLido[valor_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'valor_formatado'), 'Required key "PagamentoLido[valor_formatado]" is missing from JSON.');
        assert(json[r'valor_formatado'] != null, 'Required key "PagamentoLido[valor_formatado]" has a null value in JSON.');
        return true;
      }());

      return PagamentoLido(
        desfazer: AcaoDesfazivel.fromJson(json[r'desfazer']),
        desfeito: mapValueOfType<bool>(json, r'desfeito')!,
        id: mapValueOfType<String>(json, r'id')!,
        origem: mapValueOfType<String>(json, r'origem') ?? 'manual',
        pagoEm: mapDateTime(json, r'pago_em', r'')!,
        quitacao: mapValueOfType<bool>(json, r'quitacao') ?? false,
        saldoAposCentavos: mapValueOfType<int>(json, r'saldo_apos_centavos')!,
        saldoAposFormatado: mapValueOfType<String>(json, r'saldo_apos_formatado')!,
        valorCentavos: mapValueOfType<int>(json, r'valor_centavos')!,
        valorFormatado: mapValueOfType<String>(json, r'valor_formatado')!,
      );
    }
    return null;
  }

  static List<PagamentoLido> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PagamentoLido>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PagamentoLido.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PagamentoLido> mapFromJson(dynamic json) {
    final map = <String, PagamentoLido>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PagamentoLido.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PagamentoLido-objects as value to a dart map
  static Map<String, List<PagamentoLido>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PagamentoLido>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PagamentoLido.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'desfeito',
    'id',
    'pago_em',
    'saldo_apos_centavos',
    'saldo_apos_formatado',
    'valor_centavos',
    'valor_formatado',
  };
}

