//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class ArquivoExportado {
  /// Returns a new [ArquivoExportado] instance.
  ArquivoExportado({
    required this.conteudoBase64,
    required this.nome,
    required this.resumo,
    required this.tipo,
  });

  String conteudoBase64;

  /// Como em `11f`: \"Carlos-Silva-historico.pdf\"
  String nome;

  String resumo;

  /// `application/pdf` ou `text/csv`
  String tipo;

  @override
  bool operator ==(Object other) => identical(this, other) || other is ArquivoExportado &&
    other.conteudoBase64 == conteudoBase64 &&
    other.nome == nome &&
    other.resumo == resumo &&
    other.tipo == tipo;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (conteudoBase64.hashCode) +
    (nome.hashCode) +
    (resumo.hashCode) +
    (tipo.hashCode);

  @override
  String toString() => 'ArquivoExportado[conteudoBase64=$conteudoBase64, nome=$nome, resumo=$resumo, tipo=$tipo]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'conteudo_base64'] = this.conteudoBase64;
      json[r'nome'] = this.nome;
      json[r'resumo'] = this.resumo;
      json[r'tipo'] = this.tipo;
    return json;
  }

  /// Returns a new [ArquivoExportado] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static ArquivoExportado? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'conteudo_base64'), 'Required key "ArquivoExportado[conteudo_base64]" is missing from JSON.');
        assert(json[r'conteudo_base64'] != null, 'Required key "ArquivoExportado[conteudo_base64]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "ArquivoExportado[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "ArquivoExportado[nome]" has a null value in JSON.');
        assert(json.containsKey(r'resumo'), 'Required key "ArquivoExportado[resumo]" is missing from JSON.');
        assert(json[r'resumo'] != null, 'Required key "ArquivoExportado[resumo]" has a null value in JSON.');
        assert(json.containsKey(r'tipo'), 'Required key "ArquivoExportado[tipo]" is missing from JSON.');
        assert(json[r'tipo'] != null, 'Required key "ArquivoExportado[tipo]" has a null value in JSON.');
        return true;
      }());

      return ArquivoExportado(
        conteudoBase64: mapValueOfType<String>(json, r'conteudo_base64')!,
        nome: mapValueOfType<String>(json, r'nome')!,
        resumo: mapValueOfType<String>(json, r'resumo')!,
        tipo: mapValueOfType<String>(json, r'tipo')!,
      );
    }
    return null;
  }

  static List<ArquivoExportado> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <ArquivoExportado>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = ArquivoExportado.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, ArquivoExportado> mapFromJson(dynamic json) {
    final map = <String, ArquivoExportado>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = ArquivoExportado.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of ArquivoExportado-objects as value to a dart map
  static Map<String, List<ArquivoExportado>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<ArquivoExportado>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = ArquivoExportado.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'conteudo_base64',
    'nome',
    'resumo',
    'tipo',
  };
}

