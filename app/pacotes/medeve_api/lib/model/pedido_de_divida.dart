//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDeDivida {
  /// Returns a new [PedidoDeDivida] instance.
  PedidoDeDivida({
    this.descricao,
    required this.emprestadoEm,
    required this.nome,
    required this.valorCentavos,
    this.venceEm,
  });

  String? descricao;

  DateTime emprestadoEm;

  String nome;

  int valorCentavos;

  DateTime? venceEm;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDeDivida &&
    other.descricao == descricao &&
    other.emprestadoEm == emprestadoEm &&
    other.nome == nome &&
    other.valorCentavos == valorCentavos &&
    other.venceEm == venceEm;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (descricao == null ? 0 : descricao!.hashCode) +
    (emprestadoEm.hashCode) +
    (nome.hashCode) +
    (valorCentavos.hashCode) +
    (venceEm == null ? 0 : venceEm!.hashCode);

  @override
  String toString() => 'PedidoDeDivida[descricao=$descricao, emprestadoEm=$emprestadoEm, nome=$nome, valorCentavos=$valorCentavos, venceEm=$venceEm]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.descricao != null) {
      json[r'descricao'] = this.descricao;
    } else {
      json[r'descricao'] = null;
    }
      json[r'emprestado_em'] = _dateFormatter.format(this.emprestadoEm);
      json[r'nome'] = this.nome;
      json[r'valor_centavos'] = this.valorCentavos;
    if (this.venceEm != null) {
      json[r'vence_em'] = _dateFormatter.format(this.venceEm!);
    } else {
      json[r'vence_em'] = null;
    }
    return json;
  }

  /// Returns a new [PedidoDeDivida] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDeDivida? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'emprestado_em'), 'Required key "PedidoDeDivida[emprestado_em]" is missing from JSON.');
        assert(json[r'emprestado_em'] != null, 'Required key "PedidoDeDivida[emprestado_em]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "PedidoDeDivida[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "PedidoDeDivida[nome]" has a null value in JSON.');
        assert(json.containsKey(r'valor_centavos'), 'Required key "PedidoDeDivida[valor_centavos]" is missing from JSON.');
        assert(json[r'valor_centavos'] != null, 'Required key "PedidoDeDivida[valor_centavos]" has a null value in JSON.');
        return true;
      }());

      return PedidoDeDivida(
        descricao: mapValueOfType<String>(json, r'descricao'),
        emprestadoEm: mapDateTime(json, r'emprestado_em', r'')!,
        nome: mapValueOfType<String>(json, r'nome')!,
        valorCentavos: mapValueOfType<int>(json, r'valor_centavos')!,
        venceEm: mapDateTime(json, r'vence_em', r''),
      );
    }
    return null;
  }

  static List<PedidoDeDivida> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDeDivida>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDeDivida.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDeDivida> mapFromJson(dynamic json) {
    final map = <String, PedidoDeDivida>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDeDivida.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDeDivida-objects as value to a dart map
  static Map<String, List<PedidoDeDivida>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDeDivida>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDeDivida.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'emprestado_em',
    'nome',
    'valor_centavos',
  };
}

