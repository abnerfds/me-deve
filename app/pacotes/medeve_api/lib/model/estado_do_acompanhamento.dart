//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class EstadoDoAcompanhamento {
  /// Returns a new [EstadoDoAcompanhamento] instance.
  EstadoDoAcompanhamento({
    this.conviteEnviadoEm,
    this.convitePor,
    this.conviteValeAte,
    this.convitesPorEmailEsgotados = false,
    this.desde,
    this.encerradoEm,
    this.encerradoNome,
    required this.estado,
    this.nomeDaConta,
    this.tambemAcompanha = const [],
    this.ultimoConviteExpirouEm,
  });

  DateTime? conviteEnviadoEm;

  String? convitePor;

  DateTime? conviteValeAte;

  bool convitesPorEmailEsgotados;

  DateTime? desde;

  DateTime? encerradoEm;

  String? encerradoNome;

  String estado;

  String? nomeDaConta;

  List<String> tambemAcompanha;

  DateTime? ultimoConviteExpirouEm;

  @override
  bool operator ==(Object other) => identical(this, other) || other is EstadoDoAcompanhamento &&
    other.conviteEnviadoEm == conviteEnviadoEm &&
    other.convitePor == convitePor &&
    other.conviteValeAte == conviteValeAte &&
    other.convitesPorEmailEsgotados == convitesPorEmailEsgotados &&
    other.desde == desde &&
    other.encerradoEm == encerradoEm &&
    other.encerradoNome == encerradoNome &&
    other.estado == estado &&
    other.nomeDaConta == nomeDaConta &&
    _deepEquality.equals(other.tambemAcompanha, tambemAcompanha) &&
    other.ultimoConviteExpirouEm == ultimoConviteExpirouEm;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (conviteEnviadoEm == null ? 0 : conviteEnviadoEm!.hashCode) +
    (convitePor == null ? 0 : convitePor!.hashCode) +
    (conviteValeAte == null ? 0 : conviteValeAte!.hashCode) +
    (convitesPorEmailEsgotados.hashCode) +
    (desde == null ? 0 : desde!.hashCode) +
    (encerradoEm == null ? 0 : encerradoEm!.hashCode) +
    (encerradoNome == null ? 0 : encerradoNome!.hashCode) +
    (estado.hashCode) +
    (nomeDaConta == null ? 0 : nomeDaConta!.hashCode) +
    (tambemAcompanha.hashCode) +
    (ultimoConviteExpirouEm == null ? 0 : ultimoConviteExpirouEm!.hashCode);

  @override
  String toString() => 'EstadoDoAcompanhamento[conviteEnviadoEm=$conviteEnviadoEm, convitePor=$convitePor, conviteValeAte=$conviteValeAte, convitesPorEmailEsgotados=$convitesPorEmailEsgotados, desde=$desde, encerradoEm=$encerradoEm, encerradoNome=$encerradoNome, estado=$estado, nomeDaConta=$nomeDaConta, tambemAcompanha=$tambemAcompanha, ultimoConviteExpirouEm=$ultimoConviteExpirouEm]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.conviteEnviadoEm != null) {
      json[r'convite_enviado_em'] = this.conviteEnviadoEm!.toUtc().toIso8601String();
    } else {
      json[r'convite_enviado_em'] = null;
    }
    if (this.convitePor != null) {
      json[r'convite_por'] = this.convitePor;
    } else {
      json[r'convite_por'] = null;
    }
    if (this.conviteValeAte != null) {
      json[r'convite_vale_ate'] = this.conviteValeAte!.toUtc().toIso8601String();
    } else {
      json[r'convite_vale_ate'] = null;
    }
      json[r'convites_por_email_esgotados'] = this.convitesPorEmailEsgotados;
    if (this.desde != null) {
      json[r'desde'] = this.desde!.toUtc().toIso8601String();
    } else {
      json[r'desde'] = null;
    }
    if (this.encerradoEm != null) {
      json[r'encerrado_em'] = this.encerradoEm!.toUtc().toIso8601String();
    } else {
      json[r'encerrado_em'] = null;
    }
    if (this.encerradoNome != null) {
      json[r'encerrado_nome'] = this.encerradoNome;
    } else {
      json[r'encerrado_nome'] = null;
    }
      json[r'estado'] = this.estado;
    if (this.nomeDaConta != null) {
      json[r'nome_da_conta'] = this.nomeDaConta;
    } else {
      json[r'nome_da_conta'] = null;
    }
      json[r'tambem_acompanha'] = this.tambemAcompanha;
    if (this.ultimoConviteExpirouEm != null) {
      json[r'ultimo_convite_expirou_em'] = this.ultimoConviteExpirouEm!.toUtc().toIso8601String();
    } else {
      json[r'ultimo_convite_expirou_em'] = null;
    }
    return json;
  }

  /// Returns a new [EstadoDoAcompanhamento] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static EstadoDoAcompanhamento? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'estado'), 'Required key "EstadoDoAcompanhamento[estado]" is missing from JSON.');
        assert(json[r'estado'] != null, 'Required key "EstadoDoAcompanhamento[estado]" has a null value in JSON.');
        return true;
      }());

      return EstadoDoAcompanhamento(
        conviteEnviadoEm: mapDateTime(json, r'convite_enviado_em', r''),
        convitePor: mapValueOfType<String>(json, r'convite_por'),
        conviteValeAte: mapDateTime(json, r'convite_vale_ate', r''),
        convitesPorEmailEsgotados: mapValueOfType<bool>(json, r'convites_por_email_esgotados') ?? false,
        desde: mapDateTime(json, r'desde', r''),
        encerradoEm: mapDateTime(json, r'encerrado_em', r''),
        encerradoNome: mapValueOfType<String>(json, r'encerrado_nome'),
        estado: mapValueOfType<String>(json, r'estado')!,
        nomeDaConta: mapValueOfType<String>(json, r'nome_da_conta'),
        tambemAcompanha: json[r'tambem_acompanha'] is Iterable
            ? (json[r'tambem_acompanha'] as Iterable).cast<String>().toList(growable: false)
            : const [],
        ultimoConviteExpirouEm: mapDateTime(json, r'ultimo_convite_expirou_em', r''),
      );
    }
    return null;
  }

  static List<EstadoDoAcompanhamento> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <EstadoDoAcompanhamento>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = EstadoDoAcompanhamento.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, EstadoDoAcompanhamento> mapFromJson(dynamic json) {
    final map = <String, EstadoDoAcompanhamento>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = EstadoDoAcompanhamento.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of EstadoDoAcompanhamento-objects as value to a dart map
  static Map<String, List<EstadoDoAcompanhamento>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<EstadoDoAcompanhamento>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = EstadoDoAcompanhamento.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'estado',
  };
}

