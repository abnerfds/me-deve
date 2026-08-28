//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;


class DevedoresApi {
  DevedoresApi([ApiClient? apiClient]) : apiClient = apiClient ?? defaultApiClient;

  final ApiClient apiClient;

  /// Apagar Devedor
  ///
  /// RN-123 — sem volta.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<Response> apagarDevedorDevedoresDevedorIdDeleteWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores/{devedor_id}'
      .replaceAll('{devedor_id}', devedorId);

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>[];


    return apiClient.invokeAPI(
      path,
      'DELETE',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Apagar Devedor
  ///
  /// RN-123 — sem volta.
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<void> apagarDevedorDevedoresDevedorIdDelete(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await apagarDevedorDevedoresDevedorIdDeleteWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Apagar Divida
  ///
  /// Item \"Apagar dívida\" do menu `4e`. RN-123.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] dividaId (required):
  ///
  /// * [String] authorization:
  Future<Response> apagarDividaDividasDividaIdDeleteWithHttpInfo(String dividaId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/dividas/{divida_id}'
      .replaceAll('{divida_id}', dividaId);

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>[];


    return apiClient.invokeAPI(
      path,
      'DELETE',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Apagar Divida
  ///
  /// Item \"Apagar dívida\" do menu `4e`. RN-123.
  ///
  /// Parameters:
  ///
  /// * [String] dividaId (required):
  ///
  /// * [String] authorization:
  Future<void> apagarDividaDividasDividaIdDelete(String dividaId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await apagarDividaDividasDividaIdDeleteWithHttpInfo(dividaId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Criar Divida
  ///
  /// `1g` e `7a`.  O cabeçalho `X-Devedor-Ja-Existia` diz ao app se deve mostrar o aviso de `7a` (\"O Carlos já te deve...\") e trocar o rótulo do botão para \"Adicionar às dívidas\".
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeDivida] pedidoDeDivida (required):
  ///
  /// * [String] authorization:
  Future<Response> criarDividaDividasPostWithHttpInfo(PedidoDeDivida pedidoDeDivida, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/dividas';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeDivida;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>['application/json'];


    return apiClient.invokeAPI(
      path,
      'POST',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Criar Divida
  ///
  /// `1g` e `7a`.  O cabeçalho `X-Devedor-Ja-Existia` diz ao app se deve mostrar o aviso de `7a` (\"O Carlos já te deve...\") e trocar o rótulo do botão para \"Adicionar às dívidas\".
  ///
  /// Parameters:
  ///
  /// * [PedidoDeDivida] pedidoDeDivida (required):
  ///
  /// * [String] authorization:
  Future<DetalheDoDevedor?> criarDividaDividasPost(PedidoDeDivida pedidoDeDivida, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await criarDividaDividasPostWithHttpInfo(pedidoDeDivida, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'DetalheDoDevedor',) as DetalheDoDevedor;
    
    }
    return null;
  }

  /// Desfazer
  ///
  /// O \"Desfazer\" do toast e da conversa do Téo — RN-120 a RN-122.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] journalId (required):
  ///
  /// * [String] authorization:
  Future<Response> desfazerJournalJournalIdDesfazerPostWithHttpInfo(String journalId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/journal/{journal_id}/desfazer'
      .replaceAll('{journal_id}', journalId);

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>[];


    return apiClient.invokeAPI(
      path,
      'POST',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Desfazer
  ///
  /// O \"Desfazer\" do toast e da conversa do Téo — RN-120 a RN-122.
  ///
  /// Parameters:
  ///
  /// * [String] journalId (required):
  ///
  /// * [String] authorization:
  Future<void> desfazerJournalJournalIdDesfazerPost(String journalId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await desfazerJournalJournalIdDesfazerPostWithHttpInfo(journalId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Detalhar
  ///
  /// `1h` e `7b`.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<Response> detalharDevedoresDevedorIdGetWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores/{devedor_id}'
      .replaceAll('{devedor_id}', devedorId);

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>[];


    return apiClient.invokeAPI(
      path,
      'GET',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Detalhar
  ///
  /// `1h` e `7b`.
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<DetalheDoDevedor?> detalharDevedoresDevedorIdGet(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await detalharDevedoresDevedorIdGetWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'DetalheDoDevedor',) as DetalheDoDevedor;
    
    }
    return null;
  }

  /// Editar Divida
  ///
  /// `11d`.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] dividaId (required):
  ///
  /// * [PedidoDeEdicaoDeDivida] pedidoDeEdicaoDeDivida (required):
  ///
  /// * [String] authorization:
  Future<Response> editarDividaDividasDividaIdPatchWithHttpInfo(String dividaId, PedidoDeEdicaoDeDivida pedidoDeEdicaoDeDivida, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/dividas/{divida_id}'
      .replaceAll('{divida_id}', dividaId);

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeEdicaoDeDivida;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>['application/json'];


    return apiClient.invokeAPI(
      path,
      'PATCH',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Editar Divida
  ///
  /// `11d`.
  ///
  /// Parameters:
  ///
  /// * [String] dividaId (required):
  ///
  /// * [PedidoDeEdicaoDeDivida] pedidoDeEdicaoDeDivida (required):
  ///
  /// * [String] authorization:
  Future<DividaEditada?> editarDividaDividasDividaIdPatch(String dividaId, PedidoDeEdicaoDeDivida pedidoDeEdicaoDeDivida, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await editarDividaDividasDividaIdPatchWithHttpInfo(dividaId, pedidoDeEdicaoDeDivida, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'DividaEditada',) as DividaEditada;
    
    }
    return null;
  }

  /// Exportar Historico
  ///
  /// `11f` — \"Compartilhar histórico\". Recurso Pro (RN-145).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<Response> exportarHistoricoExportacoesDevedorIdCsvGetWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/exportacoes/{devedor_id}.csv'
      .replaceAll('{devedor_id}', devedorId);

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>[];


    return apiClient.invokeAPI(
      path,
      'GET',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Exportar Historico
  ///
  /// `11f` — \"Compartilhar histórico\". Recurso Pro (RN-145).
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<void> exportarHistoricoExportacoesDevedorIdCsvGet(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await exportarHistoricoExportacoesDevedorIdCsvGetWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Listar
  ///
  /// `5a` — Início. `1f` é esta rota devolvendo lista vazia.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] cursor:
  ///
  /// * [String] authorization:
  Future<Response> listarDevedoresGetWithHttpInfo({ String? cursor, String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores';

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (cursor != null) {
      queryParams.addAll(_queryParams('', 'cursor', cursor));
    }

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>[];


    return apiClient.invokeAPI(
      path,
      'GET',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Listar
  ///
  /// `5a` — Início. `1f` é esta rota devolvendo lista vazia.
  ///
  /// Parameters:
  ///
  /// * [String] cursor:
  ///
  /// * [String] authorization:
  Future<PaginaDeDevedores?> listarDevedoresGet({ String? cursor, String? authorization, Future<void>? abortTrigger, }) async {
    final response = await listarDevedoresGetWithHttpInfo(cursor: cursor, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'PaginaDeDevedores',) as PaginaDeDevedores;
    
    }
    return null;
  }

  /// Listar Quitados
  ///
  /// `11c`.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> listarQuitadosDevedoresQuitadosGetWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores/quitados';

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>[];


    return apiClient.invokeAPI(
      path,
      'GET',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Listar Quitados
  ///
  /// `11c`.
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<List<DevedorNaLista>?> listarQuitadosDevedoresQuitadosGet({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await listarQuitadosDevedoresQuitadosGetWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      final responseBody = await _decodeBodyBytes(response);
      return (await apiClient.deserializeAsync(responseBody, 'List<DevedorNaLista>') as List)
        .cast<DevedorNaLista>()
        .toList(growable: false);

    }
    return null;
  }

  /// Quitar Divida
  ///
  /// \"Marcar como quitada\" do menu `4e` — RN-055.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] dividaId (required):
  ///
  /// * [String] authorization:
  Future<Response> quitarDividaDividasDividaIdQuitarPostWithHttpInfo(String dividaId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/dividas/{divida_id}/quitar'
      .replaceAll('{divida_id}', dividaId);

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>[];


    return apiClient.invokeAPI(
      path,
      'POST',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Quitar Divida
  ///
  /// \"Marcar como quitada\" do menu `4e` — RN-055.
  ///
  /// Parameters:
  ///
  /// * [String] dividaId (required):
  ///
  /// * [String] authorization:
  Future<PagamentoRegistrado?> quitarDividaDividasDividaIdQuitarPost(String dividaId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await quitarDividaDividasDividaIdQuitarPostWithHttpInfo(dividaId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'PagamentoRegistrado',) as PagamentoRegistrado;
    
    }
    return null;
  }

  /// Quitar Tudo
  ///
  /// `7b` — \"Marcar tudo como quitado\" (RN-056), numa transação só.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<Response> quitarTudoDevedoresDevedorIdQuitarPostWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores/{devedor_id}/quitar'
      .replaceAll('{devedor_id}', devedorId);

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>[];


    return apiClient.invokeAPI(
      path,
      'POST',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Quitar Tudo
  ///
  /// `7b` — \"Marcar tudo como quitado\" (RN-056), numa transação só.
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<PagamentoRegistrado?> quitarTudoDevedoresDevedorIdQuitarPost(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await quitarTudoDevedoresDevedorIdQuitarPostWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'PagamentoRegistrado',) as PagamentoRegistrado;
    
    }
    return null;
  }

  /// Registrar Pagamento
  ///
  /// `1i` e `7c`.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [PedidoDePagamento] pedidoDePagamento (required):
  ///
  /// * [String] authorization:
  Future<Response> registrarPagamentoDevedoresDevedorIdPagamentosPostWithHttpInfo(String devedorId, PedidoDePagamento pedidoDePagamento, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores/{devedor_id}/pagamentos'
      .replaceAll('{devedor_id}', devedorId);

    // ignore: prefer_final_locals
    Object? postBody = pedidoDePagamento;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>['application/json'];


    return apiClient.invokeAPI(
      path,
      'POST',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Registrar Pagamento
  ///
  /// `1i` e `7c`.
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [PedidoDePagamento] pedidoDePagamento (required):
  ///
  /// * [String] authorization:
  Future<PagamentoRegistrado?> registrarPagamentoDevedoresDevedorIdPagamentosPost(String devedorId, PedidoDePagamento pedidoDePagamento, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await registrarPagamentoDevedoresDevedorIdPagamentosPostWithHttpInfo(devedorId, pedidoDePagamento, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'PagamentoRegistrado',) as PagamentoRegistrado;
    
    }
    return null;
  }

  /// Resumo
  ///
  /// `1k`.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> resumoResumoGetWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/resumo';

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (authorization != null) {
      headerParams[r'authorization'] = parameterToString(authorization);
    }

    const contentTypes = <String>[];


    return apiClient.invokeAPI(
      path,
      'GET',
      queryParams,
      postBody,
      headerParams,
      formParams,
      contentTypes.isEmpty ? null : contentTypes.first,
      abortTrigger: abortTrigger,
    );
  }

  /// Resumo
  ///
  /// `1k`.
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Resumo?> resumoResumoGet({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await resumoResumoGetWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'Resumo',) as Resumo;
    
    }
    return null;
  }
}
