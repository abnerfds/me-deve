//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;


class TeoApi {
  TeoApi([ApiClient? apiClient]) : apiClient = apiClient ?? defaultApiClient;

  final ApiClient apiClient;

  /// Confirmar
  ///
  /// O toque no card de `4b`/`4c`. Não passa pelo modelo — é o que sustenta RN-172.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] propostaId (required):
  ///
  /// * [String] authorization:
  Future<Response> confirmarWithHttpInfo(String propostaId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/teo/propostas/{proposta_id}/confirmar'
      .replaceAll('{proposta_id}', propostaId);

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

  /// Confirmar
  ///
  /// O toque no card de `4b`/`4c`. Não passa pelo modelo — é o que sustenta RN-172.
  ///
  /// Parameters:
  ///
  /// * [String] propostaId (required):
  ///
  /// * [String] authorization:
  Future<RespostaDoTeo?> confirmar(String propostaId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await confirmarWithHttpInfo(propostaId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'RespostaDoTeo',) as RespostaDoTeo;
    
    }
    return null;
  }

  /// Falar
  ///
  /// Sem Pro e sem comando grátis sobrando, responde 402 e o app abre `4f` (RN-144).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeMensagem] pedidoDeMensagem (required):
  ///
  /// * [String] authorization:
  Future<Response> falarWithHttpInfo(PedidoDeMensagem pedidoDeMensagem, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/teo/mensagens';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeMensagem;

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

  /// Falar
  ///
  /// Sem Pro e sem comando grátis sobrando, responde 402 e o app abre `4f` (RN-144).
  ///
  /// Parameters:
  ///
  /// * [PedidoDeMensagem] pedidoDeMensagem (required):
  ///
  /// * [String] authorization:
  Future<RespostaDoTeo?> falar(PedidoDeMensagem pedidoDeMensagem, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await falarWithHttpInfo(pedidoDeMensagem, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'RespostaDoTeo',) as RespostaDoTeo;
    
    }
    return null;
  }

  /// Historico
  ///
  /// `3b` ao abrir — e o contador de `12c` no cabeçalho.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> historicoWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/teo/mensagens';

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

  /// Historico
  ///
  /// `3b` ao abrir — e o contador de `12c` no cabeçalho.
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<HistoricoDoTeo?> historico({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await historicoWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'HistoricoDoTeo',) as HistoricoDoTeo;
    
    }
    return null;
  }
}
