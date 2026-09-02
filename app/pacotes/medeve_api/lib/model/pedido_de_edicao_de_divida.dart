//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class PedidoDeEdicaoDeDivida {
  /// Returns a new [PedidoDeEdicaoDeDivida] instance.
  PedidoDeEdicaoDeDivida({
    this.descricao,
    this.devedorId,
    this.emprestadoEm,
    this.limparVencimento = false,
    this.pagamento,
    this.valorCentavos,
    this.venceEm,
  });

  String? descricao;

  String? devedorId;

  DateTime? emprestadoEm;

  bool limparVencimento;

  PedidoDeEdicaoDePagamentoNaDivida? pagamento;

  int? valorCentavos;

  DateTime? venceEm;

  @override
  bool operator ==(Object other) => identical(this, other) || other is PedidoDeEdicaoDeDivida &&
    other.descricao == descricao &&
    other.devedorId == devedorId &&
    other.emprestadoEm == emprestadoEm &&
    other.limparVencimento == limparVencimento &&
    other.pagamento == pagamento &&
    other.valorCentavos == valorCentavos &&
    other.venceEm == venceEm;

  @override
  int get hashCode =>
    // ignore: unnecessary_parenthesis
    (descricao == null ? 0 : descricao!.hashCode) +
    (devedorId == null ? 0 : devedorId!.hashCode) +
    (emprestadoEm == null ? 0 : emprestadoEm!.hashCode) +
    (limparVencimento.hashCode) +
    (pagamento == null ? 0 : pagamento!.hashCode) +
    (valorCentavos == null ? 0 : valorCentavos!.hashCode) +
    (venceEm == null ? 0 : venceEm!.hashCode);

  @override
  String toString() => 'PedidoDeEdicaoDeDivida[descricao=$descricao, devedorId=$devedorId, emprestadoEm=$emprestadoEm, limparVencimento=$limparVencimento, pagamento=$pagamento, valorCentavos=$valorCentavos, venceEm=$venceEm]';

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{};
    if (this.descricao != null) {
      json[r'descricao'] = this.descricao;
    } else {
      json[r'descricao'] = null;
    }
    if (this.devedorId != null) {
      json[r'devedor_id'] = this.devedorId;
    } else {
      json[r'devedor_id'] = null;
    }
    if (this.emprestadoEm != null) {
      json[r'emprestado_em'] = _dateFormatter.format(this.emprestadoEm!);
    } else {
      json[r'emprestado_em'] = null;
    }
      json[r'limpar_vencimento'] = this.limparVencimento;
    if (this.pagamento != null) {
      json[r'pagamento'] = this.pagamento;
    } else {
      json[r'pagamento'] = null;
    }
    if (this.valorCentavos != null) {
      json[r'valor_centavos'] = this.valorCentavos;
    } else {
      json[r'valor_centavos'] = null;
    }
    if (this.venceEm != null) {
      json[r'vence_em'] = _dateFormatter.format(this.venceEm!);
    } else {
      json[r'vence_em'] = null;
    }
    return json;
  }

  /// Returns a new [PedidoDeEdicaoDeDivida] instance and imports its values from
  /// [value] if it's a [Map], null otherwise.
  // ignore: prefer_constructors_over_static_methods
  static PedidoDeEdicaoDeDivida? fromJson(dynamic value) {
    if (value is Map) {
      final json = value.cast<String, dynamic>();

      // Ensure that the map contains the required keys.
      // Note 1: the values aren't checked for validity beyond being non-null.
      // Note 2: this code is stripped in release mode!
      assert(() {
        return true;
      }());

      return PedidoDeEdicaoDeDivida(
        descricao: mapValueOfType<String>(json, r'descricao'),
        devedorId: mapValueOfType<String>(json, r'devedor_id'),
        emprestadoEm: mapDateTime(json, r'emprestado_em', r''),
        limparVencimento: mapValueOfType<bool>(json, r'limpar_vencimento') ?? false,
        pagamento: PedidoDeEdicaoDePagamentoNaDivida.fromJson(json[r'pagamento']),
        valorCentavos: mapValueOfType<int>(json, r'valor_centavos'),
        venceEm: mapDateTime(json, r'vence_em', r''),
      );
    }
    return null;
  }

  static List<PedidoDeEdicaoDeDivida> listFromJson(dynamic json, {bool growable = false,}) {
    final result = <PedidoDeEdicaoDeDivida>[];
    if (json is List && json.isNotEmpty) {
      for (final row in json) {
        final value = PedidoDeEdicaoDeDivida.fromJson(row);
        if (value != null) {
          result.add(value);
        }
      }
    }
    return result.toList(growable: growable);
  }

  static Map<String, PedidoDeEdicaoDeDivida> mapFromJson(dynamic json) {
    final map = <String, PedidoDeEdicaoDeDivida>{};
    if (json is Map && json.isNotEmpty) {
      json = json.cast<String, dynamic>(); // ignore: parameter_assignments
      for (final entry in json.entries) {
        final value = PedidoDeEdicaoDeDivida.fromJson(entry.value);
        if (value != null) {
          map[entry.key] = value;
        }
      }
    }
    return map;
  }

  // maps a json object with a list of PedidoDeEdicaoDeDivida-objects as value to a dart map
  static Map<String, List<PedidoDeEdicaoDeDivida>> mapListFromJson(dynamic json, {bool growable = false,}) {
    final map = <String, List<PedidoDeEdicaoDeDivida>>{};
    if (json is Map && json.isNotEmpty) {
      // ignore: parameter_assignments
      json = json.cast<String, dynamic>();
      for (final entry in json.entries) {
        map[entry.key] = PedidoDeEdicaoDeDivida.listFromJson(entry.value, growable: growable,);
      }
    }
    return map;
  }

  /// The list of required keys that must be present in a JSON.
  static const requiredKeys = <String>{
  };
}

