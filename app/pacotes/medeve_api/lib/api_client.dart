//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;

class ApiClient {
  ApiClient({this.basePath = 'http://localhost', this.authentication,});

  final String basePath;
  final Authentication? authentication;

  var _client = Client();
  final _defaultHeaderMap = <String, String>{};

  /// Returns the current HTTP [Client] instance to use in this class.
  ///
  /// The return value is guaranteed to never be null.
  Client get client => _client;

  /// Requests to use a new HTTP [Client] in this class.
  set client(Client newClient) {
    _client = newClient;
  }

  Map<String, String> get defaultHeaderMap => _defaultHeaderMap;

  void addDefaultHeader(String key, String value) {
     _defaultHeaderMap[key] = value;
  }

  // We don't use a Map<String, String> for queryParams.
  // If collectionFormat is 'multi', a key might appear multiple times.
  Future<Response> invokeAPI(
    String path,
    String method,
    List<QueryParam> queryParams,
    Object? body,
    Map<String, String> headerParams,
    Map<String, String> formParams,
    String? contentType, {
    Future<void>? abortTrigger,
  }) async {
    await authentication?.applyToParams(queryParams, headerParams);

    headerParams.addAll(_defaultHeaderMap);
    if (contentType != null) {
      headerParams['Content-Type'] = contentType;
    }

    final urlEncodedQueryParams = queryParams.map((param) => '$param');
    final queryString = urlEncodedQueryParams.isNotEmpty ? '?${urlEncodedQueryParams.join('&')}' : '';
    final uri = Uri.parse('$basePath$path$queryString');

    try {
      // Special case for uploading a single file which isn't a 'multipart/form-data'.
      if (
        body is MultipartFile && (contentType == null ||
        !contentType.toLowerCase().startsWith('multipart/form-data'))
      ) {
        final request = AbortableStreamedRequest(method, uri, abortTrigger: abortTrigger);
        request.headers.addAll(headerParams);
        request.contentLength = body.length;
        body.finalize().listen(
          request.sink.add,
          onDone: request.sink.close,
          // ignore: avoid_types_on_closure_parameters
          onError: (Object error, StackTrace trace) => request.sink.close(),
          cancelOnError: true,
        );
        final response = await _client.send(request);
        return Response.fromStream(response);
      }

      if (body is MultipartRequest) {
        final request = AbortableMultipartRequest(method, uri, abortTrigger: abortTrigger);
        request.fields.addAll(body.fields);
        request.files.addAll(body.files);
        request.headers.addAll(body.headers);
        request.headers.addAll(headerParams);
        final response = await _client.send(request);
        return Response.fromStream(response);
      }

      final msgBody = contentType == 'application/x-www-form-urlencoded'
        ? formParams
        : await serializeAsync(body);
      final nullableHeaderParams = headerParams.isEmpty ? null : headerParams;

      final request = AbortableRequest(method, uri, abortTrigger: abortTrigger);
      if (nullableHeaderParams != null) {
        request.headers.addAll(nullableHeaderParams);
      }
      if (msgBody is String && msgBody.isNotEmpty) {
        request.body = msgBody;
      } else if (msgBody is List<int> && msgBody.isNotEmpty) {
        request.bodyBytes = msgBody;
      } else if (msgBody is Map<String, String>) {
        request.bodyFields = msgBody;
      }
      final response = await _client.send(request);
      return Response.fromStream(response);
    } on SocketException catch (error, trace) {
      throw ApiException.withInner(
        HttpStatus.badRequest,
        'Socket operation failed: $method $path',
        error,
        trace,
      );
    } on TlsException catch (error, trace) {
      throw ApiException.withInner(
        HttpStatus.badRequest,
        'TLS/SSL communication failed: $method $path',
        error,
        trace,
      );
    } on IOException catch (error, trace) {
      throw ApiException.withInner(
        HttpStatus.badRequest,
        'I/O operation failed: $method $path',
        error,
        trace,
      );
    } on ClientException catch (error, trace) {
      throw ApiException.withInner(
        HttpStatus.badRequest,
        'HTTP connection failed: $method $path',
        error,
        trace,
      );
    } on Exception catch (error, trace) {
      throw ApiException.withInner(
        HttpStatus.badRequest,
        'Exception occurred: $method $path',
        error,
        trace,
      );
    }
  }

  Future<dynamic> deserializeAsync(String value, String targetType, {bool growable = false,}) async =>
    // ignore: deprecated_member_use_from_same_package
    deserialize(value, targetType, growable: growable);

  @Deprecated('Scheduled for removal in OpenAPI Generator 6.x. Use deserializeAsync() instead.')
  dynamic deserialize(String value, String targetType, {bool growable = false,}) {
    // Remove all spaces. Necessary for regular expressions as well.
    targetType = targetType.replaceAll(' ', ''); // ignore: parameter_assignments

    // If the expected target type is String, nothing to do...
    return targetType == 'String'
      ? value
      : fromJson(json.decode(value), targetType, growable: growable);
  }

  // ignore: deprecated_member_use_from_same_package
  Future<String> serializeAsync(Object? value) async => serialize(value);

  @Deprecated('Scheduled for removal in OpenAPI Generator 6.x. Use serializeAsync() instead.')
  String serialize(Object? value) => value == null ? '' : json.encode(value);

  /// Returns a native instance of an OpenAPI class matching the [specified type][targetType].
  static dynamic fromJson(dynamic value, String targetType, {bool growable = false,}) {
    try {
      switch (targetType) {
        case 'String':
          return value is String ? value : value.toString();
        case 'int':
          return value is int ? value : int.parse('$value');
        case 'double':
          return value is double ? value : double.parse('$value');
        case 'bool':
          if (value is bool) {
            return value;
          }
          final valueString = '$value'.toLowerCase();
          return valueString == 'true' || valueString == '1';
        case 'DateTime':
          return value is DateTime ? value : DateTime.tryParse(value);
        case 'AcaoDesfazivel':
          return AcaoDesfazivel.fromJson(value);
        case 'Acompanhamentos':
          return Acompanhamentos.fromJson(value);
        case 'ArquivoExportado':
          return ArquivoExportado.fromJson(value);
        case 'AvisoDeFimLido':
          return AvisoDeFimLido.fromJson(value);
        case 'BlocoDaConversa':
          return BlocoDaConversa.fromJson(value);
        case 'CampoDaProposta':
          return CampoDaProposta.fromJson(value);
        case 'ConfiguracoesAtualizadas':
          return ConfiguracoesAtualizadas.fromJson(value);
        case 'ContaCriada':
          return ContaCriada.fromJson(value);
        case 'ContaNaWeb':
          return ContaNaWeb.fromJson(value);
        case 'ConviteAceito':
          return ConviteAceito.fromJson(value);
        case 'ConviteCriado':
          return ConviteCriado.fromJson(value);
        case 'ConviteRecebido':
          return ConviteRecebido.fromJson(value);
        case 'DetalheDoDevedor':
          return DetalheDoDevedor.fromJson(value);
        case 'DevedorAtrasado':
          return DevedorAtrasado.fromJson(value);
        case 'DevedorNaLista':
          return DevedorNaLista.fromJson(value);
        case 'DividaAcompanhada':
          return DividaAcompanhada.fromJson(value);
        case 'DividaEditada':
          return DividaEditada.fromJson(value);
        case 'DividaLida':
          return DividaLida.fromJson(value);
        case 'DividaQuitada':
          return DividaQuitada.fromJson(value);
        case 'ErroDaApi':
          return ErroDaApi.fromJson(value);
        case 'EstadoDoAcompanhamento':
          return EstadoDoAcompanhamento.fromJson(value);
        case 'Extrato':
          return Extrato.fromJson(value);
        case 'HistoricoDoTeo':
          return HistoricoDoTeo.fromJson(value);
        case 'ListaDeQuitados':
          return ListaDeQuitados.fromJson(value);
        case 'MensagemDaConversa':
          return MensagemDaConversa.fromJson(value);
        case 'MesDoExtrato':
          return MesDoExtrato.fromJson(value);
        case 'MesDoGrafico':
          return MesDoGrafico.fromJson(value);
        case 'MesExportado':
          return MesExportado.fromJson(value);
        case 'MovimentoDoExtrato':
          return MovimentoDoExtrato.fromJson(value);
        case 'Notificacoes':
          return Notificacoes.fromJson(value);
        case 'PagamentoAcompanhado':
          return PagamentoAcompanhado.fromJson(value);
        case 'PagamentoLido':
          return PagamentoLido.fromJson(value);
        case 'PagamentoRegistrado':
          return PagamentoRegistrado.fromJson(value);
        case 'PaginaDeDevedores':
          return PaginaDeDevedores.fromJson(value);
        case 'PedidoDeCadastro':
          return PedidoDeCadastro.fromJson(value);
        case 'PedidoDeCompra':
          return PedidoDeCompra.fromJson(value);
        case 'PedidoDeConfiguracoes':
          return PedidoDeConfiguracoes.fromJson(value);
        case 'PedidoDeConfirmacao':
          return PedidoDeConfirmacao.fromJson(value);
        case 'PedidoDeConvite':
          return PedidoDeConvite.fromJson(value);
        case 'PedidoDeDivida':
          return PedidoDeDivida.fromJson(value);
        case 'PedidoDeEdicaoDeDivida':
          return PedidoDeEdicaoDeDivida.fromJson(value);
        case 'PedidoDeEdicaoDePagamento':
          return PedidoDeEdicaoDePagamento.fromJson(value);
        case 'PedidoDeEdicaoDePagamentoNaDivida':
          return PedidoDeEdicaoDePagamentoNaDivida.fromJson(value);
        case 'PedidoDeEsquecimento':
          return PedidoDeEsquecimento.fromJson(value);
        case 'PedidoDeExclusaoDeConta':
          return PedidoDeExclusaoDeConta.fromJson(value);
        case 'PedidoDeLogin':
          return PedidoDeLogin.fromJson(value);
        case 'PedidoDeMensagem':
          return PedidoDeMensagem.fromJson(value);
        case 'PedidoDePagamento':
          return PedidoDePagamento.fromJson(value);
        case 'PedidoDeRedefinicao':
          return PedidoDeRedefinicao.fromJson(value);
        case 'PedidoDeRenomeacao':
          return PedidoDeRenomeacao.fromJson(value);
        case 'PedidoDeRenovacao':
          return PedidoDeRenovacao.fromJson(value);
        case 'PedidoDeTrocaDeSenha':
          return PedidoDeTrocaDeSenha.fromJson(value);
        case 'PedidoSobreConvite':
          return PedidoSobreConvite.fromJson(value);
        case 'Perfil':
          return Perfil.fromJson(value);
        case 'PreviaDaExportacao':
          return PreviaDaExportacao.fromJson(value);
        case 'PreviaDoConvite':
          return PreviaDoConvite.fromJson(value);
        case 'QuemEmprestou':
          return QuemEmprestou.fromJson(value);
        case 'QuitacaoDesfazivel':
          return QuitacaoDesfazivel.fromJson(value);
        case 'QuitacaoNosQuitados':
          return QuitacaoNosQuitados.fromJson(value);
        case 'RespostaDoTeo':
          return RespostaDoTeo.fromJson(value);
        case 'Resumo':
          return Resumo.fromJson(value);
        case 'Sessao':
          return Sessao.fromJson(value);
        case 'SessaoDaWeb':
          return SessaoDaWeb.fromJson(value);
        default:
          dynamic match;
          if (value is List && (match = _regList.firstMatch(targetType)?.group(1)) != null) {
            return value
              .map<dynamic>((dynamic v) => fromJson(v, match, growable: growable,))
              .toList(growable: growable);
          }
          if (value is Set && (match = _regSet.firstMatch(targetType)?.group(1)) != null) {
            return value
              .map<dynamic>((dynamic v) => fromJson(v, match, growable: growable,))
              .toSet();
          }
          if (value is Map && (match = _regMap.firstMatch(targetType)?.group(1)) != null) {
            return Map<String, dynamic>.fromIterables(
              value.keys.cast<String>(),
              value.values.map<dynamic>((dynamic v) => fromJson(v, match, growable: growable,)),
            );
          }
      }
    } on Exception catch (error, trace) {
      throw ApiException.withInner(HttpStatus.internalServerError, 'Exception during deserialization.', error, trace,);
    }
    throw ApiException(HttpStatus.internalServerError, 'Could not find a suitable class for deserialization',);
  }
}

/// Primarily intended for use in an isolate.
class DeserializationMessage {
  const DeserializationMessage({
    required this.json,
    required this.targetType,
    this.growable = false,
  });

  /// The JSON value to deserialize.
  final String json;

  /// Target type to deserialize to.
  final String targetType;

  /// Whether to make deserialized lists or maps growable.
  final bool growable;
}

/// Primarily intended for use in an isolate.
Future<dynamic> decodeAsync(DeserializationMessage message) async {
  // Remove all spaces. Necessary for regular expressions as well.
  final targetType = message.targetType.replaceAll(' ', '');

  // If the expected target type is String, nothing to do...
  return targetType == 'String'
    ? message.json
    : json.decode(message.json);
}

/// Primarily intended for use in an isolate.
Future<dynamic> deserializeAsync(DeserializationMessage message) async {
  // Remove all spaces. Necessary for regular expressions as well.
  final targetType = message.targetType.replaceAll(' ', '');

  // If the expected target type is String, nothing to do...
  return targetType == 'String'
    ? message.json
    : ApiClient.fromJson(
        json.decode(message.json),
        targetType,
        growable: message.growable,
      );
}

/// Primarily intended for use in an isolate.
Future<String> serializeAsync(Object? value) async => value == null ? '' : json.encode(value);
