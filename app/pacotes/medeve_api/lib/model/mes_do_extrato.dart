//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class MesDoExtrato {
  /// Returns a new [MesDoExtrato] instance.
  MesDoExtrato({
    required this.ano,
    required this.dividasNovas,
    required this.emprestadoCentavos,
    required this.emprestadoFormatado,
    required this.mes,
    this.movimentos = const [],
    required this.nome,
    required this.pagamentos,
    required this.recebidoCentavos,
    required this.recebidoFormatado,
    required this.rotulo,
  });

  int ano;

  int dividasNovas;

  int emprestadoCentavos;

  String emprestadoFormatado;

  int mes;

  List<MovimentoDoExtrato> movimentos;

  String nome;

  int pagamentos;

  int recebidoCentavos;

  String recebidoFormatado;

  String rotulo;

  @override
  bool operator ==(Object other) => identical(this, other) || other is MesDoExtrato &&
    other.ano == ano &&
    other.dividasNovas == dividasNovas &&
    other.emprestadoCentavos == emprestadoCentavos &&
    other.emprestadoFormatado == emprestadoFormatado &&
    other.mes == mes &&
    _deepEquality.equals(other.movimentos, movimentos) &&
    other.nome == nome &&
    other.pagamentos == pagamentos &&
    other.recebidoCentavos == recebidoCentavos &&
    other.recebidoFormatado == recebidoFormatado &&
    other.rotulo == rotulo;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (ano.hashCode) +
    (dividasNovas.hashCode) +
    (emprestadoCentavos.hashCode) +
    (emprestadoFormatado.hashCode) +
    (mes.hashCode) +
    (movimentos.hashCode) +
    (nome.hashCode) +
    (pagamentos.hashCode) +
    (recebidoCentavos.hashCode) +
    (recebidoFormatado.hashCode) +
    (rotulo.hashCode);

  @override
  String toString() => 'MesDoExtrato[ano=$ano, dividasNovas=$dividasNovas, emprestadoCentavos=$emprestadoCentavos, emprestadoFormatado=$emprestadoFormatado, mes=$mes, movimentos=$movimentos, nome=$nome, pagamentos=$pagamentos, recebidoCentavos=$recebidoCentavos, recebidoFormatado=$recebidoFormatado, rotulo=$rotulo]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'ano'] = this.ano;
      json[r'dividas_novas'] = this.dividasNovas;
      json[r'emprestado_centavos'] = this.emprestadoCentavos;
      json[r'emprestado_formatado'] = this.emprestadoFormatado;
      json[r'mes'] = this.mes;
      json[r'movimentos'] = this.movimentos;
      json[r'nome'] = this.nome;
      json[r'pagamentos'] = this.pagamentos;
      json[r'recebido_centavos'] = this.recebidoCentavos;
      json[r'recebido_formatado'] = this.recebidoFormatado;
      json[r'rotulo'] = this.rotulo;
    return json;
  }

  /// Returns a new [MesDoExtrato] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static MesDoExtrato? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'ano'), 'Required key "MesDoExtrato[ano]" is missing from JSON.');
        assert(json[r'ano'] != null, 'Required key "MesDoExtrato[ano]" has a null value in JSON.');
        assert(json.containsKey(r'dividas_novas'), 'Required key "MesDoExtrato[dividas_novas]" is missing from JSON.');
        assert(json[r'dividas_novas'] != null, 'Required key "MesDoExtrato[dividas_novas]" has a null value in JSON.');
        assert(json.containsKey(r'emprestado_centavos'), 'Required key "MesDoExtrato[emprestado_centavos]" is missing from JSON.');
        assert(json[r'emprestado_centavos'] != null, 'Required key "MesDoExtrato[emprestado_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'emprestado_formatado'), 'Required key "MesDoExtrato[emprestado_formatado]" is missing from JSON.');
        assert(json[r'emprestado_formatado'] != null, 'Required key "MesDoExtrato[emprestado_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'mes'), 'Required key "MesDoExtrato[mes]" is missing from JSON.');
        assert(json[r'mes'] != null, 'Required key "MesDoExtrato[mes]" has a null value in JSON.');
        assert(json.containsKey(r'movimentos'), 'Required key "MesDoExtrato[movimentos]" is missing from JSON.');
        assert(json[r'movimentos'] != null, 'Required key "MesDoExtrato[movimentos]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "MesDoExtrato[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "MesDoExtrato[nome]" has a null value in JSON.');
        assert(json.containsKey(r'pagamentos'), 'Required key "MesDoExtrato[pagamentos]" is missing from JSON.');
        assert(json[r'pagamentos'] != null, 'Required key "MesDoExtrato[pagamentos]" has a null value in JSON.');
        assert(json.containsKey(r'recebido_centavos'), 'Required key "MesDoExtrato[recebido_centavos]" is missing from JSON.');
        assert(json[r'recebido_centavos'] != null, 'Required key "MesDoExtrato[recebido_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'recebido_formatado'), 'Required key "MesDoExtrato[recebido_formatado]" is missing from JSON.');
        assert(json[r'recebido_formatado'] != null, 'Required key "MesDoExtrato[recebido_formatado]" has a null value in JSON.');
        assert(json.containsKey(r'rotulo'), 'Required key "MesDoExtrato[rotulo]" is missing from JSON.');
        assert(json[r'rotulo'] != null, 'Required key "MesDoExtrato[rotulo]" has a null value in JSON.');
        return true;
      }());

      return MesDoExtrato(
        ano: mapValueOfType<int>(json, r'ano')!,
        dividasNovas: mapValueOfType<int>(json, r'dividas_novas')!,
        emprestadoCentavos: mapValueOfType<int>(json, r'emprestado_centavos')!,
        emprestadoFormatado: mapValueOfType<String>(json, r'emprestado_formatado')!,
        mes: mapValueOfType<int>(json, r'mes')!,
        movimentos: MovimentoDoExtrato.listFromJson(json[r'movimentos']),
        nome: mapValueOfType<String>(json, r'nome')!,
        pagamentos: mapValueOfType<int>(json, r'pagamentos')!,
        recebidoCentavos: mapValueOfType<int>(json, r'recebido_centavos')!,
        recebidoFormatado: mapValueOfType<String>(json, r'recebido_formatado')!,
        rotulo: mapValueOfType<String>(json, r'rotulo')!,
      );
    }
    return null;
  }

  static List<MesDoExtrato> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <MesDoExtrato>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = MesDoExtrato.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, MesDoExtrato> mapFromJson(dynamic json) {
    final map = <String, MesDoExtrato>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = MesDoExtrato.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of MesDoExtrato-objects as value to a dart map
  static Map<String, List<MesDoExtrato>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<MesDoExtrato>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = MesDoExtrato.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'ano',
    'dividas_novas',
    'emprestado_centavos',
    'emprestado_formatado',
    'mes',
    'movimentos',
    'nome',
    'pagamentos',
    'recebido_centavos',
    'recebido_formatado',
    'rotulo',
  };
}

