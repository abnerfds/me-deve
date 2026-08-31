//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class BlocoDaConversa {
  /// Returns a new [BlocoDaConversa] instance.
  BlocoDaConversa({
    this.aviso,
    this.campos = const [],
    this.detalhe,
    this.devedor,
    this.exportacao,
    this.journalId,
    this.propostaId,
    this.resumo,
    this.rotuloDaAcao,
    this.texto,
    required this.tipo,
    this.titulo,
  });

  String? aviso;

  List<CampoDaProposta> campos;

  String? detalhe;

  DevedorNaLista? devedor;

  MesExportado? exportacao;

  String? journalId;

  String? propostaId;

  Resumo? resumo;

  String? rotuloDaAcao;

  String? texto;

  String tipo;

  String? titulo;

  @override
  bool operator ==(Object other) => identical(this, other) || other is BlocoDaConversa &&
    other.aviso == aviso &&
    _deepEquality.equals(other.campos, campos) &&
    other.detalhe == detalhe &&
    other.devedor == devedor &&
    other.exportacao == exportacao &&
    other.journalId == journalId &&
    other.propostaId == propostaId &&
    other.resumo == resumo &&
    other.rotuloDaAcao == rotuloDaAcao &&
    other.texto == texto &&
    other.tipo == tipo &&
    other.titulo == titulo;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (aviso == null ? 0 : aviso!.hashCode) +
    (campos.hashCode) +
    (detalhe == null ? 0 : detalhe!.hashCode) +
    (devedor == null ? 0 : devedor!.hashCode) +
    (exportacao == null ? 0 : exportacao!.hashCode) +
    (journalId == null ? 0 : journalId!.hashCode) +
    (propostaId == null ? 0 : propostaId!.hashCode) +
    (resumo == null ? 0 : resumo!.hashCode) +
    (rotuloDaAcao == null ? 0 : rotuloDaAcao!.hashCode) +
    (texto == null ? 0 : texto!.hashCode) +
    (tipo.hashCode) +
    (titulo == null ? 0 : titulo!.hashCode);

  @override
  String toString() => 'BlocoDaConversa[aviso=$aviso, campos=$campos, detalhe=$detalhe, devedor=$devedor, exportacao=$exportacao, journalId=$journalId, propostaId=$propostaId, resumo=$resumo, rotuloDaAcao=$rotuloDaAcao, texto=$texto, tipo=$tipo, titulo=$titulo]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.aviso != null) {
      json[r'aviso'] = this.aviso;
    } else {
      json[r'aviso'] = null;
    }
      json[r'campos'] = this.campos;
    if (this.detalhe != null) {
      json[r'detalhe'] = this.detalhe;
    } else {
      json[r'detalhe'] = null;
    }
    if (this.devedor != null) {
      json[r'devedor'] = this.devedor;
    } else {
      json[r'devedor'] = null;
    }
    if (this.exportacao != null) {
      json[r'exportacao'] = this.exportacao;
    } else {
      json[r'exportacao'] = null;
    }
    if (this.journalId != null) {
      json[r'journal_id'] = this.journalId;
    } else {
      json[r'journal_id'] = null;
    }
    if (this.propostaId != null) {
      json[r'proposta_id'] = this.propostaId;
    } else {
      json[r'proposta_id'] = null;
    }
    if (this.resumo != null) {
      json[r'resumo'] = this.resumo;
    } else {
      json[r'resumo'] = null;
    }
    if (this.rotuloDaAcao != null) {
      json[r'rotulo_da_acao'] = this.rotuloDaAcao;
    } else {
      json[r'rotulo_da_acao'] = null;
    }
    if (this.texto != null) {
      json[r'texto'] = this.texto;
    } else {
      json[r'texto'] = null;
    }
      json[r'tipo'] = this.tipo;
    if (this.titulo != null) {
      json[r'titulo'] = this.titulo;
    } else {
      json[r'titulo'] = null;
    }
    return json;
  }

  /// Returns a new [BlocoDaConversa] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static BlocoDaConversa? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        assert(json.containsKey(r'tipo'), 'Required key "BlocoDaConversa[tipo]" is missing from JSON.');
        assert(json[r'tipo'] != null, 'Required key "BlocoDaConversa[tipo]" has a null value in JSON.');
        return true;
      }());

      return BlocoDaConversa(
        aviso: mapValueOfType<String>(json, r'aviso'),
        campos: CampoDaProposta.listFromJson(json[r'campos']),
        detalhe: mapValueOfType<String>(json, r'detalhe'),
        devedor: DevedorNaLista.fromJson(json[r'devedor']),
        exportacao: MesExportado.fromJson(json[r'exportacao']),
        journalId: mapValueOfType<String>(json, r'journal_id'),
        propostaId: mapValueOfType<String>(json, r'proposta_id'),
        resumo: Resumo.fromJson(json[r'resumo']),
        rotuloDaAcao: mapValueOfType<String>(json, r'rotulo_da_acao'),
        texto: mapValueOfType<String>(json, r'texto'),
        tipo: mapValueOfType<String>(json, r'tipo')!,
        titulo: mapValueOfType<String>(json, r'titulo'),
      );
    }
    return null;
  }

  static List<BlocoDaConversa> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <BlocoDaConversa>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = BlocoDaConversa.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, BlocoDaConversa> mapFromJson(dynamic json) {
    final map = <String, BlocoDaConversa>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = BlocoDaConversa.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of BlocoDaConversa-objects as value to a dart map
  static Map<String, List<BlocoDaConversa>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<BlocoDaConversa>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = BlocoDaConversa.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
    'tipo',
  };
}

