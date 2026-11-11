//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class ListaDeQuitados {
  /// Returns a new [ListaDeQuitados] instance.
  ListaDeQuitados({
    this.desde,
    this.devedores = const [],
    required this.quantidadeDeDividas,
    this.quitacoesRecentes = const [],
    required this.totalPagoCentavos,
    required this.totalPagoFormatado,
  });

  DateTime? desde;

  List<DevedorNaLista> devedores;

  int quantidadeDeDividas;

  List<QuitacaoNosQuitados> quitacoesRecentes;

  int totalPagoCentavos;

  String totalPagoFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is ListaDeQuitados &&
    other.desde == desde &&
    _deepEquality.equals(other.devedores, devedores) &&
    other.quantidadeDeDividas == quantidadeDeDividas &&
    _deepEquality.equals(other.quitacoesRecentes, quitacoesRecentes) &&
    other.totalPagoCentavos == totalPagoCentavos &&
    other.totalPagoFormatado == totalPagoFormatado;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (desde == null ? 0 : desde!.hashCode) +
    (devedores.hashCode) +
    (quantidadeDeDividas.hashCode) +
    (quitacoesRecentes.hashCode) +
    (totalPagoCentavos.hashCode) +
    (totalPagoFormatado.hashCode);

  @override
  String toString() => 'ListaDeQuitados[desde=$desde, devedores=$devedores, quantidadeDeDividas=$quantidadeDeDividas, quitacoesRecentes=$quitacoesRecentes, totalPagoCentavos=$totalPagoCentavos, totalPagoFormatado=$totalPagoFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.desde != null) {
      json[r'desde'] = _dateFormatter.format(this.desde!);
    } else {
      json[r'desde'] = null;
    }
      json[r'devedores'] = this.devedores;
      json[r'quantidade_de_dividas'] = this.quantidadeDeDividas;
      json[r'quitacoes_recentes'] = this.quitacoesRecentes;
      json[r'total_pago_centavos'] = this.totalPagoCentavos;
      json[r'total_pago_formatado'] = this.totalPagoFormatado;
    return json;
  }

  /// Returns a new [ListaDeQuitados] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static ListaDeQuitados? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'devedores'), 'Required key "ListaDeQuitados[devedores]" is missing from JSON.');
        assert(json[r'devedores'] != null, 'Required key "ListaDeQuitados[devedores]" has a null value in JSON.');
        assert(json.containsKey(r'quantidade_de_dividas'), 'Required key "ListaDeQuitados[quantidade_de_dividas]" is missing from JSON.');
        assert(json[r'quantidade_de_dividas'] != null, 'Required key "ListaDeQuitados[quantidade_de_dividas]" has a null value in JSON.');
        assert(json.containsKey(r'total_pago_centavos'), 'Required key "ListaDeQuitados[total_pago_centavos]" is missing from JSON.');
        assert(json[r'total_pago_centavos'] != null, 'Required key "ListaDeQuitados[total_pago_centavos]" has a null value in JSON.');
        assert(json.containsKey(r'total_pago_formatado'), 'Required key "ListaDeQuitados[total_pago_formatado]" is missing from JSON.');
        assert(json[r'total_pago_formatado'] != null, 'Required key "ListaDeQuitados[total_pago_formatado]" has a null value in JSON.');
        return true;
      }());

      return ListaDeQuitados(
        desde: mapDateTime(json, r'desde', r''),
        devedores: DevedorNaLista.listFromJson(json[r'devedores']),
        quantidadeDeDividas: mapValueOfType<int>(json, r'quantidade_de_dividas')!,
        quitacoesRecentes: QuitacaoNosQuitados.listFromJson(json[r'quitacoes_recentes']),
        totalPagoCentavos: mapValueOfType<int>(json, r'total_pago_centavos')!,
        totalPagoFormatado: mapValueOfType<String>(json, r'total_pago_formatado')!,
      );
    }
    return null;
  }

  static List<ListaDeQuitados> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <ListaDeQuitados>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = ListaDeQuitados.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, ListaDeQuitados> mapFromJson(dynamic json) {
    final map = <String, ListaDeQuitados>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = ListaDeQuitados.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of ListaDeQuitados-objects as value to a dart map
  static Map<String, List<ListaDeQuitados>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<ListaDeQuitados>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = ListaDeQuitados.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'devedores',
    'quantidade_de_dividas',
    'total_pago_centavos',
    'total_pago_formatado',
  };
}

