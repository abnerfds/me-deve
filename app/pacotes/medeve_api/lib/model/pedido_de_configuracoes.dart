//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDeConfiguracoes {
  /// Returns a new [PedidoDeConfiguracoes] instance.
  PedidoDeConfiguracoes({
    this.lembreteAtraso,
    this.lembreteDiario,
    this.tema,
  });

  bool? lembreteAtraso;

  bool? lembreteDiario;

  String? tema;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDeConfiguracoes &&
    other.lembreteAtraso == lembreteAtraso &&
    other.lembreteDiario == lembreteDiario &&
    other.tema == tema;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (lembreteAtraso == null ? 0 : lembreteAtraso!.hashCode) +
    (lembreteDiario == null ? 0 : lembreteDiario!.hashCode) +
    (tema == null ? 0 : tema!.hashCode);

  @override
  String toString() => 'PedidoDeConfiguracoes[lembreteAtraso=$lembreteAtraso, lembreteDiario=$lembreteDiario, tema=$tema]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.lembreteAtraso != null) {
      json[r'lembrete_atraso'] = this.lembreteAtraso;
    } else {
      json[r'lembrete_atraso'] = null;
    }
    if (this.lembreteDiario != null) {
      json[r'lembrete_diario'] = this.lembreteDiario;
    } else {
      json[r'lembrete_diario'] = null;
    }
    if (this.tema != null) {
      json[r'tema'] = this.tema;
    } else {
      json[r'tema'] = null;
    }
    return json;
  }

  /// Returns a new [PedidoDeConfiguracoes] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDeConfiguracoes? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        return true;
      }());

      return PedidoDeConfiguracoes(
        lembreteAtraso: mapValueOfType<bool>(json, r'lembrete_atraso'),
        lembreteDiario: mapValueOfType<bool>(json, r'lembrete_diario'),
        tema: mapValueOfType<String>(json, r'tema'),
      );
    }
    return null;
  }

  static List<PedidoDeConfiguracoes> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDeConfiguracoes>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDeConfiguracoes.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDeConfiguracoes> mapFromJson(dynamic json) {
    final map = <String, PedidoDeConfiguracoes>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDeConfiguracoes.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDeConfiguracoes-objects as value to a dart map
  static Map<String, List<PedidoDeConfiguracoes>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDeConfiguracoes>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDeConfiguracoes.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
  };
}

