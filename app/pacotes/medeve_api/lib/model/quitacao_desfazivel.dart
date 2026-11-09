//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class QuitacaoDesfazivel {
  /// Returns a new [QuitacaoDesfazivel] instance.
  QuitacaoDesfazivel({
    this.abertasDepois,
    this.dividas = const [],
    required this.expiraEm,
    required this.journalId,
    required this.valorFormatado,
  });

  int? abertasDepois;

  List<String> dividas;

  DateTime expiraEm;

  String journalId;

  String valorFormatado;

  @override
  bool operator ==(Object other) => identical(this, other) || other is QuitacaoDesfazivel &&
    other.abertasDepois == abertasDepois &&
    _deepEquality.equals(other.dividas, dividas) &&
    other.expiraEm == expiraEm &&
    other.journalId == journalId &&
    other.valorFormatado == valorFormatado;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (abertasDepois == null ? 0 : abertasDepois!.hashCode) +
    (dividas.hashCode) +
    (expiraEm.hashCode) +
    (journalId.hashCode) +
    (valorFormatado.hashCode);

  @override
  String toString() => 'QuitacaoDesfazivel[abertasDepois=$abertasDepois, dividas=$dividas, expiraEm=$expiraEm, journalId=$journalId, valorFormatado=$valorFormatado]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.abertasDepois != null) {
      json[r'abertas_depois'] = this.abertasDepois;
    } else {
      json[r'abertas_depois'] = null;
    }
      json[r'dividas'] = this.dividas;
      json[r'expira_em'] = this.expiraEm.toUtc().toIso8601String();
      json[r'journal_id'] = this.journalId;
      json[r'valor_formatado'] = this.valorFormatado;
    return json;
  }

  /// Returns a new [QuitacaoDesfazivel] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static QuitacaoDesfazivel? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'dividas'), 'Required key "QuitacaoDesfazivel[dividas]" is missing from JSON.');
        assert(json[r'dividas'] != null, 'Required key "QuitacaoDesfazivel[dividas]" has a null value in JSON.');
        assert(json.containsKey(r'expira_em'), 'Required key "QuitacaoDesfazivel[expira_em]" is missing from JSON.');
        assert(json[r'expira_em'] != null, 'Required key "QuitacaoDesfazivel[expira_em]" has a null value in JSON.');
        assert(json.containsKey(r'journal_id'), 'Required key "QuitacaoDesfazivel[journal_id]" is missing from JSON.');
        assert(json[r'journal_id'] != null, 'Required key "QuitacaoDesfazivel[journal_id]" has a null value in JSON.');
        assert(json.containsKey(r'valor_formatado'), 'Required key "QuitacaoDesfazivel[valor_formatado]" is missing from JSON.');
        assert(json[r'valor_formatado'] != null, 'Required key "QuitacaoDesfazivel[valor_formatado]" has a null value in JSON.');
        return true;
      }());

      return QuitacaoDesfazivel(
        abertasDepois: mapValueOfType<int>(json, r'abertas_depois'),
        dividas: json[r'dividas'] is Iterable
            ? (json[r'dividas'] as Iterable).cast<String>().toList(growable: false)
            : const [],
        expiraEm: mapDateTime(json, r'expira_em', r'')!,
        journalId: mapValueOfType<String>(json, r'journal_id')!,
        valorFormatado: mapValueOfType<String>(json, r'valor_formatado')!,
      );
    }
    return null;
  }

  static List<QuitacaoDesfazivel> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <QuitacaoDesfazivel>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = QuitacaoDesfazivel.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, QuitacaoDesfazivel> mapFromJson(dynamic json) {
    final map = <String, QuitacaoDesfazivel>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = QuitacaoDesfazivel.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of QuitacaoDesfazivel-objects as value to a dart map
  static Map<String, List<QuitacaoDesfazivel>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<QuitacaoDesfazivel>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = QuitacaoDesfazivel.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'dividas',
    'expira_em',
    'journal_id',
    'valor_formatado',
  };
}

