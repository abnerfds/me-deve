//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class MovimentoDoExtrato {
  /// Returns a new [MovimentoDoExtrato] instance.
  MovimentoDoExtrato({
    required this.data,
    required this.devedorId,
    required this.nome,
    required this.pagamento,
    this.quitou = false,
    required this.valorCentavos,
    required this.valorFormatado,
    this.venceEm,
  });

  DateTime data;

  String devedorId;

  String nome;

  bool pagamento;

  bool quitou;

  int valorCentavos;

  String valorFormatado;

  DateTime? venceEm;

  @override
  bool operator ==(Object other) => identical(this, other) || other is MovimentoDoExtrato &&
    other.data == data &&
    other.devedorId == devedorId &&
    other.nome == nome &&
    other.pagamento == pagamento &&
    other.quitou == quitou &&
    other.valorCentavos == valorCentavos &&
    other.valorFormatado == valorFormatado &&
    other.venceEm == venceEm;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (data.hashCode) +
    (devedorId.hashCode) +
    (nome.hashCode) +
    (pagamento.hashCode) +
    (quitou.hashCode) +
    (valorCentavos.hashCode) +
    (valorFormatado.hashCode) +
    (venceEm == null ? 0 : venceEm!.hashCode);

  @override
  String toString() => 'MovimentoDoExtrato[data=$data, devedorId=$devedorId, nome=$nome, pagamento=$pagamento, quitou=$quitou, valorCentavos=$valorCentavos, valorFormatado=$valorFormatado, venceEm=$venceEm]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'data'] = _dateFormatter.format(this.data);
      json[r'devedor_id'] = this.devedorId;
      json[r'nome'] = this.nome;
      json[r'pagamento'] = this.pagamento;
      json[r'quitou'] = this.quitou;
      json[r'valor_centavos'] = this.valorCentavos;
      json[r'valor_formatado'] = this.valorFormatado;
    if (this.venceEm != null) {
      json[r'vence_em'] = _dateFormatter.format(this.venceEm!);
    } else {
      json[r'vence_em'] = null;
    }
    return json;
  }

  /// Returns a new [MovimentoDoExtrato] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static MovimentoDoExtrato? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'data'), 'Required key "MovimentoDoExtrato[data]" is missing from JSON.');
        assert(json[r'data'] != null, 'Required key "MovimentoDoExtrato[data]" has a null value in JSON.');
        assert(json.containsKey(r'devedor_id'), 'Required key "MovimentoDoExtrato[devedor_id]" is missing from JSON.');
        assert(json[r'devedor_id'] != null, 'Required key "MovimentoDoExtrato[devedor_id]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "MovimentoDoExtrato[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "MovimentoDoExtrato[nome]" has a null value in JSON.');
        assert(json.containsKey(r'pagamento'), 'Required key "MovimentoDoExtrato[pagamento]" is missing from JSON.');
        assert(json[r'pagamento'] != null, 'Required key "MovimentoDoExtrato[pagamento]" has a null value in JSON.');
        assert(json.containsKey(r'valor_centavos'), 'Required key "MovimentoDoExtrato[valor_centavos]" is missing from JSON.');
        assert(json[r'valor_centavos'] != null, 'Required key "MovimentoDoExtrato[valor_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'valor_formatado'), 'Required key "MovimentoDoExtrato[valor_formatado]" is missing from JSON.');
        assert(json[r'valor_formatado'] != null, 'Required key "MovimentoDoExtrato[valor_formatado]" has a null value in JSON.');
        return true;
      }());

      return MovimentoDoExtrato(
        data: mapDateTime(json, r'data', r'')!,
        devedorId: mapValueOfType<String>(json, r'devedor_id')!,
        nome: mapValueOfType<String>(json, r'nome')!,
        pagamento: mapValueOfType<bool>(json, r'pagamento')!,
        quitou: mapValueOfType<bool>(json, r'quitou') ?? false,
        valorCentavos: mapValueOfType<int>(json, r'valor_centavos')!,
        valorFormatado: mapValueOfType<String>(json, r'valor_formatado')!,
        venceEm: mapDateTime(json, r'vence_em', r''),
      );
    }
    return null;
  }

  static List<MovimentoDoExtrato> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <MovimentoDoExtrato>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = MovimentoDoExtrato.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, MovimentoDoExtrato> mapFromJson(dynamic json) {
    final map = <String, MovimentoDoExtrato>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = MovimentoDoExtrato.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of MovimentoDoExtrato-objects as value to a dart map
  static Map<String, List<MovimentoDoExtrato>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<MovimentoDoExtrato>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = MovimentoDoExtrato.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'data',
    'devedor_id',
    'nome',
    'pagamento',
    'valor_centavos',
    'valor_formatado',
  };
}

