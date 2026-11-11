//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class Perfil {
  /// Returns a new [Perfil] instance.
  Perfil({
    this.assinanteDesde,
    this.assinaturaCancelada = false,
    required this.emCarencia,
    required this.email,
    this.emailConfirmado = false,
    required this.id,
    required this.lembreteAtraso,
    required this.lembreteDiario,
    required this.nome,
    required this.pro,
    required this.proAte,
    this.relatoriosNoMes = 0,
    this.tema = 'sistema',
  });

  DateTime? assinanteDesde;

  bool assinaturaCancelada;

  bool emCarencia;

  String email;

  bool emailConfirmado;

  String id;

  bool lembreteAtraso;

  bool lembreteDiario;

  String nome;

  bool pro;

  DateTime? proAte;

  int relatoriosNoMes;

  String tema;

  @override
  bool operator ==(Object other) => identical(this, other) || other is Perfil &&
    other.assinanteDesde == assinanteDesde &&
    other.assinaturaCancelada == assinaturaCancelada &&
    other.emCarencia == emCarencia &&
    other.email == email &&
    other.emailConfirmado == emailConfirmado &&
    other.id == id &&
    other.lembreteAtraso == lembreteAtraso &&
    other.lembreteDiario == lembreteDiario &&
    other.nome == nome &&
    other.pro == pro &&
    other.proAte == proAte &&
    other.relatoriosNoMes == relatoriosNoMes &&
    other.tema == tema;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (assinanteDesde == null ? 0 : assinanteDesde!.hashCode) +
    (assinaturaCancelada.hashCode) +
    (emCarencia.hashCode) +
    (email.hashCode) +
    (emailConfirmado.hashCode) +
    (id.hashCode) +
    (lembreteAtraso.hashCode) +
    (lembreteDiario.hashCode) +
    (nome.hashCode) +
    (pro.hashCode) +
    (proAte == null ? 0 : proAte!.hashCode) +
    (relatoriosNoMes.hashCode) +
    (tema.hashCode);

  @override
  String toString() => 'Perfil[assinanteDesde=$assinanteDesde, assinaturaCancelada=$assinaturaCancelada, emCarencia=$emCarencia, email=$email, emailConfirmado=$emailConfirmado, id=$id, lembreteAtraso=$lembreteAtraso, lembreteDiario=$lembreteDiario, nome=$nome, pro=$pro, proAte=$proAte, relatoriosNoMes=$relatoriosNoMes, tema=$tema]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.assinanteDesde != null) {
      json[r'assinante_desde'] = this.assinanteDesde!.toUtc().toIso8601String();
    } else {
      json[r'assinante_desde'] = null;
    }
      json[r'assinatura_cancelada'] = this.assinaturaCancelada;
      json[r'em_carencia'] = this.emCarencia;
      json[r'email'] = this.email;
      json[r'email_confirmado'] = this.emailConfirmado;
      json[r'id'] = this.id;
      json[r'lembrete_atraso'] = this.lembreteAtraso;
      json[r'lembrete_diario'] = this.lembreteDiario;
      json[r'nome'] = this.nome;
      json[r'pro'] = this.pro;
    if (this.proAte != null) {
      json[r'pro_ate'] = this.proAte!.toUtc().toIso8601String();
    } else {
      json[r'pro_ate'] = null;
    }
      json[r'relatorios_no_mes'] = this.relatoriosNoMes;
      json[r'tema'] = this.tema;
    return json;
  }

  /// Returns a new [Perfil] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static Perfil? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'em_carencia'), 'Required key "Perfil[em_carencia]" is missing from JSON.');
        assert(json[r'em_carencia'] != null, 'Required key "Perfil[em_carencia]" has a null value in JSON.');
        assert(json.containsKey(r'email'), 'Required key "Perfil[email]" is missing from JSON.');
        assert(json[r'email'] != null, 'Required key "Perfil[email]" has a null value in JSON.');
        assert(json.containsKey(r'id'), 'Required key "Perfil[id]" is missing from JSON.');
        assert(json[r'id'] != null, 'Required key "Perfil[id]" has a null value in JSON.');
        assert(json.containsKey(r'lembrete_atraso'), 'Required key "Perfil[lembrete_atraso]" is missing from JSON.');
        assert(json[r'lembrete_atraso'] != null, 'Required key "Perfil[lembrete_atraso]" has a null value in JSON.');
        assert(json.containsKey(r'lembrete_diario'), 'Required key "Perfil[lembrete_diario]" is missing from JSON.');
        assert(json[r'lembrete_diario'] != null, 'Required key "Perfil[lembrete_diario]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "Perfil[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "Perfil[nome]" has a null value in JSON.');
        assert(json.containsKey(r'pro'), 'Required key "Perfil[pro]" is missing from JSON.');
        assert(json[r'pro'] != null, 'Required key "Perfil[pro]" has a null value in JSON.');
        assert(json.containsKey(r'pro_ate'), 'Required key "Perfil[pro_ate]" is missing from JSON.');
        return true;
      }());

      return Perfil(
        assinanteDesde: mapDateTime(json, r'assinante_desde', r''),
        assinaturaCancelada: mapValueOfType<bool>(json, r'assinatura_cancelada') ?? false,
        emCarencia: mapValueOfType<bool>(json, r'em_carencia')!,
        email: mapValueOfType<String>(json, r'email')!,
        emailConfirmado: mapValueOfType<bool>(json, r'email_confirmado') ?? false,
        id: mapValueOfType<String>(json, r'id')!,
        lembreteAtraso: mapValueOfType<bool>(json, r'lembrete_atraso')!,
        lembreteDiario: mapValueOfType<bool>(json, r'lembrete_diario')!,
        nome: mapValueOfType<String>(json, r'nome')!,
        pro: mapValueOfType<bool>(json, r'pro')!,
        proAte: mapDateTime(json, r'pro_ate', r''),
        relatoriosNoMes: mapValueOfType<int>(json, r'relatorios_no_mes') ?? 0,
        tema: mapValueOfType<String>(json, r'tema') ?? 'sistema',
      );
    }
    return null;
  }

  static List<Perfil> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <Perfil>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = Perfil.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, Perfil> mapFromJson(dynamic json) {
    final map = <String, Perfil>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = Perfil.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of Perfil-objects as value to a dart map
  static Map<String, List<Perfil>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<Perfil>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = Perfil.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'em_carencia',
    'email',
    'id',
    'lembrete_atraso',
    'lembrete_diario',
    'nome',
    'pro',
    'pro_ate',
  };
}

