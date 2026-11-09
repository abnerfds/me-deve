//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class QuitacaoNosQuitados {
  /// Returns a new [QuitacaoNosQuitados] instance.
  QuitacaoNosQuitados({
    required this.devedorId,
    this.divida,
    required this.expiraEm,
    required this.journalId,
    required this.nome,
    required this.quantidade,
  });

  String devedorId;

  DividaQuitada? divida;

  DateTime expiraEm;

  String journalId;

  String nome;

  int quantidade;

  @override
  bool operator ==(Object other) => identical(this, other) || other is QuitacaoNosQuitados &&
    other.devedorId == devedorId &&
    other.divida == divida &&
    other.expiraEm == expiraEm &&
    other.journalId == journalId &&
    other.nome == nome &&
    other.quantidade == quantidade;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (devedorId.hashCode) +
    (divida == null ? 0 : divida!.hashCode) +
    (expiraEm.hashCode) +
    (journalId.hashCode) +
    (nome.hashCode) +
    (quantidade.hashCode);

  @override
  String toString() => 'QuitacaoNosQuitados[devedorId=$devedorId, divida=$divida, expiraEm=$expiraEm, journalId=$journalId, nome=$nome, quantidade=$quantidade]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
      json[r'devedor_id'] = this.devedorId;
    if (this.divida != null) {
      json[r'divida'] = this.divida;
    } else {
      json[r'divida'] = null;
    }
      json[r'expira_em'] = this.expiraEm.toUtc().toIso8601String();
      json[r'journal_id'] = this.journalId;
      json[r'nome'] = this.nome;
      json[r'quantidade'] = this.quantidade;
    return json;
  }

  /// Returns a new [QuitacaoNosQuitados] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static QuitacaoNosQuitados? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'devedor_id'), 'Required key "QuitacaoNosQuitados[devedor_id]" is missing from JSON.');
        assert(json[r'devedor_id'] != null, 'Required key "QuitacaoNosQuitados[devedor_id]" has a null value in JSON.');
        assert(json.containsKey(r'expira_em'), 'Required key "QuitacaoNosQuitados[expira_em]" is missing from JSON.');
        assert(json[r'expira_em'] != null, 'Required key "QuitacaoNosQuitados[expira_em]" has a null value in JSON.');
        assert(json.containsKey(r'journal_id'), 'Required key "QuitacaoNosQuitados[journal_id]" is missing from JSON.');
        assert(json[r'journal_id'] != null, 'Required key "QuitacaoNosQuitados[journal_id]" has a null value in JSON.');
        assert(json.containsKey(r'nome'), 'Required key "QuitacaoNosQuitados[nome]" is missing from JSON.');
        assert(json[r'nome'] != null, 'Required key "QuitacaoNosQuitados[nome]" has a null value in JSON.');
        assert(json.containsKey(r'quantidade'), 'Required key "QuitacaoNosQuitados[quantidade]" is missing from JSON.');
        assert(json[r'quantidade'] != null, 'Required key "QuitacaoNosQuitados[quantidade]" has a null value in JSON.');
        return true;
      }());

      return QuitacaoNosQuitados(
        devedorId: mapValueOfType<String>(json, r'devedor_id')!,
        divida: DividaQuitada.fromJson(json[r'divida']),
        expiraEm: mapDateTime(json, r'expira_em', r'')!,
        journalId: mapValueOfType<String>(json, r'journal_id')!,
        nome: mapValueOfType<String>(json, r'nome')!,
        quantidade: mapValueOfType<int>(json, r'quantidade')!,
      );
    }
    return null;
  }

  static List<QuitacaoNosQuitados> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <QuitacaoNosQuitados>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = QuitacaoNosQuitados.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, QuitacaoNosQuitados> mapFromJson(dynamic json) {
    final map = <String, QuitacaoNosQuitados>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = QuitacaoNosQuitados.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of QuitacaoNosQuitados-objects as value to a dart map
  static Map<String, List<QuitacaoNosQuitados>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<QuitacaoNosQuitados>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = QuitacaoNosQuitados.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'devedor_id',
    'expira_em',
    'journal_id',
    'nome',
    'quantidade',
  };
}

