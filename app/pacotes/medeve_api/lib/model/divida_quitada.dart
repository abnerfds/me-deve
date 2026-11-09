//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class DividaQuitada {
  /// Returns a new [DividaQuitada] instance.
  DividaQuitada({
    required this.descricao,
    required this.emprestadoEm,
    required this.valorFormatado,
  });

  String? descricao;

  DateTime emprestadoEm;

  String valorFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is DividaQuitada &&
    other.descricao == descricao &&
    other.emprestadoEm == emprestadoEm &&
    other.valorFormatado == valorFormatado;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (descricao == null ? 0 : descricao!.hashCode) +
    (emprestadoEm.hashCode) +
    (valorFormatado.hashCode);

  @override
  String toString() => 'DividaQuitada[descricao=$descricao, emprestadoEm=$emprestadoEm, valorFormatado=$valorFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.descricao != null) {
      json[r'descricao'] = this.descricao;
    } else {
      json[r'descricao'] = null;
    }
      json[r'emprestado_em'] = _dateFormatter.format(this.emprestadoEm);
      json[r'valor_formatado'] = this.valorFormatado;
    return json;
  }

  /// Returns a new [DividaQuitada] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static DividaQuitada? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'descricao'), 'Required key "DividaQuitada[descricao]" is missing from JSON.');
        assert(json.containsKey(r'emprestado_em'), 'Required key "DividaQuitada[emprestado_em]" is missing from JSON.');
        assert(json[r'emprestado_em'] != null, 'Required key "DividaQuitada[emprestado_em]" has a null value in JSON.');
        assert(json.containsKey(r'valor_formatado'), 'Required key "DividaQuitada[valor_formatado]" is missing from JSON.');
        assert(json[r'valor_formatado'] != null, 'Required key "DividaQuitada[valor_formatado]" has a null value in JSON.');
        return true;
      }());

      return DividaQuitada(
        descricao: mapValueOfType<String>(json, r'descricao'),
        emprestadoEm: mapDateTime(json, r'emprestado_em', r'')!,
        valorFormatado: mapValueOfType<String>(json, r'valor_formatado')!,
      );
    }
    return null;
  }

  static List<DividaQuitada> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <DividaQuitada>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = DividaQuitada.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, DividaQuitada> mapFromJson(dynamic json) {
    final map = <String, DividaQuitada>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = DividaQuitada.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of DividaQuitada-objects as value to a dart map
  static Map<String, List<DividaQuitada>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<DividaQuitada>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = DividaQuitada.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'descricao',
    'emprestado_em',
    'valor_formatado',
  };
}

