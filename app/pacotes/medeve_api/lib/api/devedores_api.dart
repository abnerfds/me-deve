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
  Future<Response> apagarDevedorWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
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
  Future<void> apagarDevedor(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await apagarDevedorWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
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
  Future<Response> apagarDividaWithHttpInfo(String dividaId, { String? authorization, Future<void>? abortTrigger, }) async {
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
  Future<void> apagarDivida(String dividaId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await apagarDividaWithHttpInfo(dividaId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Apagar Pagamento
  ///
  /// `11d` — \"Remover\" tira a linha do histórico (RN-114).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] pagamentoId (required):
  ///
  /// * [String] authorization:
  Future<Response> apagarPagamentoWithHttpInfo(String pagamentoId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/pagamentos/{pagamento_id}'
      .replaceAll('{pagamento_id}', pagamentoId);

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

  /// Apagar Pagamento
  ///
  /// `11d` — \"Remover\" tira a linha do histórico (RN-114).
  ///
  /// Parameters:
  ///
  /// * [String] pagamentoId (required):
  ///
  /// * [String] authorization:
  Future<DetalheDoDevedor?> apagarPagamento(String pagamentoId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await apagarPagamentoWithHttpInfo(pagamentoId, authorization: authorization, abortTrigger: abortTrigger,);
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
  Future<Response> criarDividaWithHttpInfo(PedidoDeDivida pedidoDeDivida, { String? authorization, Future<void>? abortTrigger, }) async {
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
  Future<DetalheDoDevedor?> criarDivida(PedidoDeDivida pedidoDeDivida, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await criarDividaWithHttpInfo(pedidoDeDivida, authorization: authorization, abortTrigger: abortTrigger,);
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
  Future<Response> desfazerWithHttpInfo(String journalId, { String? authorization, Future<void>? abortTrigger, }) async {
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
  Future<void> desfazer(String journalId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await desfazerWithHttpInfo(journalId, authorization: authorization, abortTrigger: abortTrigger,);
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
  Future<Response> detalharWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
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
  Future<DetalheDoDevedor?> detalhar(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await detalharWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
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
  Future<Response> editarDividaWithHttpInfo(String dividaId, PedidoDeEdicaoDeDivida pedidoDeEdicaoDeDivida, { String? authorization, Future<void>? abortTrigger, }) async {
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
  Future<DividaEditada?> editarDivida(String dividaId, PedidoDeEdicaoDeDivida pedidoDeEdicaoDeDivida, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await editarDividaWithHttpInfo(dividaId, pedidoDeEdicaoDeDivida, authorization: authorization, abortTrigger: abortTrigger,);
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

  /// Editar Pagamento
  ///
  /// `11d` — a linha do pagamento, editada onde ela está (RN-113).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] pagamentoId (required):
  ///
  /// * [PedidoDeEdicaoDePagamento] pedidoDeEdicaoDePagamento (required):
  ///
  /// * [String] authorization:
  Future<Response> editarPagamentoWithHttpInfo(String pagamentoId, PedidoDeEdicaoDePagamento pedidoDeEdicaoDePagamento, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/pagamentos/{pagamento_id}'
      .replaceAll('{pagamento_id}', pagamentoId);

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeEdicaoDePagamento;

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

  /// Editar Pagamento
  ///
  /// `11d` — a linha do pagamento, editada onde ela está (RN-113).
  ///
  /// Parameters:
  ///
  /// * [String] pagamentoId (required):
  ///
  /// * [PedidoDeEdicaoDePagamento] pedidoDeEdicaoDePagamento (required):
  ///
  /// * [String] authorization:
  Future<DetalheDoDevedor?> editarPagamento(String pagamentoId, PedidoDeEdicaoDePagamento pedidoDeEdicaoDePagamento, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await editarPagamentoWithHttpInfo(pagamentoId, pedidoDeEdicaoDePagamento, authorization: authorization, abortTrigger: abortTrigger,);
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

  /// Exportar Dados Em Csv
  ///
  /// `25b` — \"Gerar planilha\". Recurso Pro (RN-145).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] periodo:
  ///
  /// * [DateTime] de:
  ///
  /// * [DateTime] ate:
  ///
  /// * [List<String>] pessoas:
  ///
  /// * [String] authorization:
  Future<Response> exportarDadosEmCsvWithHttpInfo({ String? periodo, DateTime? de, DateTime? ate, List<String>? pessoas, String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/exportacoes/dados.csv';

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (periodo != null) {
      queryParams.addAll(_queryParams('', 'periodo', periodo));
    }
    if (de != null) {
      queryParams.addAll(_queryParams('', 'de', de));
    }
    if (ate != null) {
      queryParams.addAll(_queryParams('', 'ate', ate));
    }
    if (pessoas != null) {
      queryParams.addAll(_queryParams('multi', 'pessoas', pessoas));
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

  /// Exportar Dados Em Csv
  ///
  /// `25b` — \"Gerar planilha\". Recurso Pro (RN-145).
  ///
  /// Parameters:
  ///
  /// * [String] periodo:
  ///
  /// * [DateTime] de:
  ///
  /// * [DateTime] ate:
  ///
  /// * [List<String>] pessoas:
  ///
  /// * [String] authorization:
  Future<ArquivoExportado?> exportarDadosEmCsv({ String? periodo, DateTime? de, DateTime? ate, List<String>? pessoas, String? authorization, Future<void>? abortTrigger, }) async {
    final response = await exportarDadosEmCsvWithHttpInfo(periodo: periodo, de: de, ate: ate, pessoas: pessoas, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ArquivoExportado',) as ArquivoExportado;
    
    }
    return null;
  }

  /// Exportar Dados Em Pdf
  ///
  /// `25b` — \"Gerar relatório\". Recurso Pro (RN-145).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] periodo:
  ///
  /// * [DateTime] de:
  ///
  /// * [DateTime] ate:
  ///
  /// * [List<String>] pessoas:
  ///
  /// * [String] authorization:
  Future<Response> exportarDadosEmPdfWithHttpInfo({ String? periodo, DateTime? de, DateTime? ate, List<String>? pessoas, String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/exportacoes/dados.pdf';

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (periodo != null) {
      queryParams.addAll(_queryParams('', 'periodo', periodo));
    }
    if (de != null) {
      queryParams.addAll(_queryParams('', 'de', de));
    }
    if (ate != null) {
      queryParams.addAll(_queryParams('', 'ate', ate));
    }
    if (pessoas != null) {
      queryParams.addAll(_queryParams('multi', 'pessoas', pessoas));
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

  /// Exportar Dados Em Pdf
  ///
  /// `25b` — \"Gerar relatório\". Recurso Pro (RN-145).
  ///
  /// Parameters:
  ///
  /// * [String] periodo:
  ///
  /// * [DateTime] de:
  ///
  /// * [DateTime] ate:
  ///
  /// * [List<String>] pessoas:
  ///
  /// * [String] authorization:
  Future<ArquivoExportado?> exportarDadosEmPdf({ String? periodo, DateTime? de, DateTime? ate, List<String>? pessoas, String? authorization, Future<void>? abortTrigger, }) async {
    final response = await exportarDadosEmPdfWithHttpInfo(periodo: periodo, de: de, ate: ate, pessoas: pessoas, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ArquivoExportado',) as ArquivoExportado;
    
    }
    return null;
  }

  /// Exportar Historico
  ///
  /// `11f` — \"Compartilhar histórico\" em CSV. Recurso Pro (RN-145).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<Response> exportarHistoricoWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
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
  /// `11f` — \"Compartilhar histórico\" em CSV. Recurso Pro (RN-145).
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<ArquivoExportado?> exportarHistorico(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await exportarHistoricoWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ArquivoExportado',) as ArquivoExportado;
    
    }
    return null;
  }

  /// Exportar Historico Em Pdf
  ///
  /// `11f` — o PDF que vai no WhatsApp. Recurso Pro (RN-145).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<Response> exportarHistoricoEmPdfWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/exportacoes/{devedor_id}.pdf'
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

  /// Exportar Historico Em Pdf
  ///
  /// `11f` — o PDF que vai no WhatsApp. Recurso Pro (RN-145).
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<ArquivoExportado?> exportarHistoricoEmPdf(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await exportarHistoricoEmPdfWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ArquivoExportado',) as ArquivoExportado;
    
    }
    return null;
  }

  /// Exportar Mes Em Pdf
  ///
  /// `4d` — \"Me manda o PDF de agosto\". Recurso Pro (RN-145).  Vem antes das rotas por devedor: `mensal` não é um UUID, e com a ordem invertida o roteador tentava casar `{devedor_id}.pdf` primeiro e respondia 422.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [int] ano (required):
  ///
  /// * [int] mes (required):
  ///
  /// * [String] authorization:
  Future<Response> exportarMesEmPdfWithHttpInfo(int ano, int mes, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/exportacoes/mensal.pdf';

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

      queryParams.addAll(_queryParams('', 'ano', ano));
      queryParams.addAll(_queryParams('', 'mes', mes));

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

  /// Exportar Mes Em Pdf
  ///
  /// `4d` — \"Me manda o PDF de agosto\". Recurso Pro (RN-145).  Vem antes das rotas por devedor: `mensal` não é um UUID, e com a ordem invertida o roteador tentava casar `{devedor_id}.pdf` primeiro e respondia 422.
  ///
  /// Parameters:
  ///
  /// * [int] ano (required):
  ///
  /// * [int] mes (required):
  ///
  /// * [String] authorization:
  Future<ArquivoExportado?> exportarMesEmPdf(int ano, int mes, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await exportarMesEmPdfWithHttpInfo(ano, mes, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ArquivoExportado',) as ArquivoExportado;
    
    }
    return null;
  }

  /// Extrato
  ///
  /// `45a` — o Resumo novo: total, atraso e o extrato mês a mês.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> extratoWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/resumo/extrato';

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

  /// Extrato
  ///
  /// `45a` — o Resumo novo: total, atraso e o extrato mês a mês.
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Extrato?> extrato({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await extratoWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'Extrato',) as Extrato;
    
    }
    return null;
  }

  /// Listar
  ///
  /// `5a` — Início. `1f` é esta rota devolvendo lista vazia.  `27a` acrescentou a busca do topo e os dois chips que filtram (`atrasados`, `em_dia`).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] cursor:
  ///
  /// * [String] busca:
  ///
  /// * [String] filtro:
  ///
  /// * [String] authorization:
  Future<Response> listarWithHttpInfo({ String? cursor, String? busca, String? filtro, String? authorization, Future<void>? abortTrigger, }) async {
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
    if (busca != null) {
      queryParams.addAll(_queryParams('', 'busca', busca));
    }
    if (filtro != null) {
      queryParams.addAll(_queryParams('', 'filtro', filtro));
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
  /// `5a` — Início. `1f` é esta rota devolvendo lista vazia.  `27a` acrescentou a busca do topo e os dois chips que filtram (`atrasados`, `em_dia`).
  ///
  /// Parameters:
  ///
  /// * [String] cursor:
  ///
  /// * [String] busca:
  ///
  /// * [String] filtro:
  ///
  /// * [String] authorization:
  Future<PaginaDeDevedores?> listar({ String? cursor, String? busca, String? filtro, String? authorization, Future<void>? abortTrigger, }) async {
    final response = await listarWithHttpInfo(cursor: cursor, busca: busca, filtro: filtro, authorization: authorization, abortTrigger: abortTrigger,);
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
  /// `11c`, agora sob o desenho de `27e`; com o cartão do `52k`.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> listarQuitadosWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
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
  /// `11c`, agora sob o desenho de `27e`; com o cartão do `52k`.
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<ListaDeQuitados?> listarQuitados({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await listarQuitadosWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ListaDeQuitados',) as ListaDeQuitados;
    
    }
    return null;
  }

  /// Previa Da Exportacao
  ///
  /// `25b` — a frase acima do botão. Não gera arquivo e não conta relatório (RN-177).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] periodo:
  ///
  /// * [DateTime] de:
  ///
  /// * [DateTime] ate:
  ///
  /// * [List<String>] pessoas:
  ///
  /// * [String] authorization:
  Future<Response> previaDaExportacaoWithHttpInfo({ String? periodo, DateTime? de, DateTime? ate, List<String>? pessoas, String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/exportacoes/previa';

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

    if (periodo != null) {
      queryParams.addAll(_queryParams('', 'periodo', periodo));
    }
    if (de != null) {
      queryParams.addAll(_queryParams('', 'de', de));
    }
    if (ate != null) {
      queryParams.addAll(_queryParams('', 'ate', ate));
    }
    if (pessoas != null) {
      queryParams.addAll(_queryParams('multi', 'pessoas', pessoas));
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

  /// Previa Da Exportacao
  ///
  /// `25b` — a frase acima do botão. Não gera arquivo e não conta relatório (RN-177).
  ///
  /// Parameters:
  ///
  /// * [String] periodo:
  ///
  /// * [DateTime] de:
  ///
  /// * [DateTime] ate:
  ///
  /// * [List<String>] pessoas:
  ///
  /// * [String] authorization:
  Future<PreviaDaExportacao?> previaDaExportacao({ String? periodo, DateTime? de, DateTime? ate, List<String>? pessoas, String? authorization, Future<void>? abortTrigger, }) async {
    final response = await previaDaExportacaoWithHttpInfo(periodo: periodo, de: de, ate: ate, pessoas: pessoas, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'PreviaDaExportacao',) as PreviaDaExportacao;
    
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
  Future<Response> quitarDividaWithHttpInfo(String dividaId, { String? authorization, Future<void>? abortTrigger, }) async {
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
  Future<PagamentoRegistrado?> quitarDivida(String dividaId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await quitarDividaWithHttpInfo(dividaId, authorization: authorization, abortTrigger: abortTrigger,);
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
  Future<Response> quitarTudoWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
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
  Future<PagamentoRegistrado?> quitarTudo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await quitarTudoWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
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
  Future<Response> registrarPagamentoWithHttpInfo(String devedorId, PedidoDePagamento pedidoDePagamento, { String? authorization, Future<void>? abortTrigger, }) async {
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
  Future<PagamentoRegistrado?> registrarPagamento(String devedorId, PedidoDePagamento pedidoDePagamento, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await registrarPagamentoWithHttpInfo(devedorId, pedidoDePagamento, authorization: authorization, abortTrigger: abortTrigger,);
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

  /// Renomear Devedor
  ///
  /// `4e` — \"Renomear pessoa\" (RN-112).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [PedidoDeRenomeacao] pedidoDeRenomeacao (required):
  ///
  /// * [String] authorization:
  Future<Response> renomearDevedorWithHttpInfo(String devedorId, PedidoDeRenomeacao pedidoDeRenomeacao, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores/{devedor_id}'
      .replaceAll('{devedor_id}', devedorId);

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeRenomeacao;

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

  /// Renomear Devedor
  ///
  /// `4e` — \"Renomear pessoa\" (RN-112).
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [PedidoDeRenomeacao] pedidoDeRenomeacao (required):
  ///
  /// * [String] authorization:
  Future<DetalheDoDevedor?> renomearDevedor(String devedorId, PedidoDeRenomeacao pedidoDeRenomeacao, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await renomearDevedorWithHttpInfo(devedorId, pedidoDeRenomeacao, authorization: authorization, abortTrigger: abortTrigger,);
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

  /// Resumo
  ///
  /// `1k`.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> resumoWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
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
  Future<Resumo?> resumo({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await resumoWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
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
