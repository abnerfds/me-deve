//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;


class AcompanhamentoApi {
  AcompanhamentoApi([ApiClient? apiClient]) : apiClient = apiClient ?? defaultApiClient;

  final ApiClient apiClient;

  /// Aceitar Convite
  ///
  /// `49a` — \"Aceitar e ver as dívidas\".
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoSobreConvite] pedidoSobreConvite (required):
  ///
  /// * [String] authorization:
  Future<Response> aceitarConviteWithHttpInfo(PedidoSobreConvite pedidoSobreConvite, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/convites/aceitar';

    // ignore: prefer_final_locals
    Object? postBody = pedidoSobreConvite;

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

  /// Aceitar Convite
  ///
  /// `49a` — \"Aceitar e ver as dívidas\".
  ///
  /// Parameters:
  ///
  /// * [PedidoSobreConvite] pedidoSobreConvite (required):
  ///
  /// * [String] authorization:
  Future<ConviteAceito?> aceitarConvite(PedidoSobreConvite pedidoSobreConvite, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await aceitarConviteWithHttpInfo(pedidoSobreConvite, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ConviteAceito',) as ConviteAceito;
    
    }
    return null;
  }

  /// Cancelar Convite
  ///
  /// `47e` — \"Cancelar convite\".
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<Response> cancelarConviteWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores/{devedor_id}/convite'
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

  /// Cancelar Convite
  ///
  /// `47e` — \"Cancelar convite\".
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<void> cancelarConvite(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await cancelarConviteWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Confirmar Email
  ///
  /// `48d` — o código certo prova o e-mail (RN-190).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeConfirmacao] pedidoDeConfirmacao (required):
  ///
  /// * [String] authorization:
  Future<Response> confirmarEmailWithHttpInfo(PedidoDeConfirmacao pedidoDeConfirmacao, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/conta/email/confirmar';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeConfirmacao;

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

  /// Confirmar Email
  ///
  /// `48d` — o código certo prova o e-mail (RN-190).
  ///
  /// Parameters:
  ///
  /// * [PedidoDeConfirmacao] pedidoDeConfirmacao (required):
  ///
  /// * [String] authorization:
  Future<void> confirmarEmail(PedidoDeConfirmacao pedidoDeConfirmacao, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await confirmarEmailWithHttpInfo(pedidoDeConfirmacao, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Convidar
  ///
  /// `47c` → `47d` — por e-mail ou por link (RN-186).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [PedidoDeConvite] pedidoDeConvite (required):
  ///
  /// * [String] authorization:
  Future<Response> convidarWithHttpInfo(String devedorId, PedidoDeConvite pedidoDeConvite, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores/{devedor_id}/convite'
      .replaceAll('{devedor_id}', devedorId);

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeConvite;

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

  /// Convidar
  ///
  /// `47c` → `47d` — por e-mail ou por link (RN-186).
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [PedidoDeConvite] pedidoDeConvite (required):
  ///
  /// * [String] authorization:
  Future<ConviteCriado?> convidar(String devedorId, PedidoDeConvite pedidoDeConvite, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await convidarWithHttpInfo(devedorId, pedidoDeConvite, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ConviteCriado',) as ConviteCriado;
    
    }
    return null;
  }

  /// Dispensar Aviso
  ///
  /// O ✕ da faixa de `50g`.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] avisoId (required):
  ///
  /// * [String] authorization:
  Future<Response> dispensarAvisoWithHttpInfo(String avisoId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/acompanhando/avisos/{aviso_id}'
      .replaceAll('{aviso_id}', avisoId);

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

  /// Dispensar Aviso
  ///
  /// O ✕ da faixa de `50g`.
  ///
  /// Parameters:
  ///
  /// * [String] avisoId (required):
  ///
  /// * [String] authorization:
  Future<void> dispensarAviso(String avisoId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await dispensarAvisoWithHttpInfo(avisoId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Ler Acompanhamento
  ///
  /// `47a`/`47b` — a linha de acompanhamento no detalhe da pessoa.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<Response> lerAcompanhamentoWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores/{devedor_id}/acompanhamento'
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

  /// Ler Acompanhamento
  ///
  /// `47a`/`47b` — a linha de acompanhamento no detalhe da pessoa.
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<EstadoDoAcompanhamento?> lerAcompanhamento(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await lerAcompanhamentoWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'EstadoDoAcompanhamento',) as EstadoDoAcompanhamento;
    
    }
    return null;
  }

  /// Ler Notificacoes
  ///
  /// `48b`, `48c` e `48e`, e o ponto do sino de `48a`.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> lerNotificacoesWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/notificacoes';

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

  /// Ler Notificacoes
  ///
  /// `48b`, `48c` e `48e`, e o ponto do sino de `48a`.
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Notificacoes?> lerNotificacoes({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await lerNotificacoesWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'Notificacoes',) as Notificacoes;
    
    }
    return null;
  }

  /// Listar Acompanhamentos
  ///
  /// \"Eu devo\" — `50a`, `50b`, `50f`, `50g` e `50i`.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> listarAcompanhamentosWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/acompanhando';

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

  /// Listar Acompanhamentos
  ///
  /// \"Eu devo\" — `50a`, `50b`, `50f`, `50g` e `50i`.
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Acompanhamentos?> listarAcompanhamentos({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await listarAcompanhamentosWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'Acompanhamentos',) as Acompanhamentos;
    
    }
    return null;
  }

  /// Marcar Notificacoes Vistas
  ///
  /// `48a` — o ponto do sino some quando Notificações abre.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> marcarNotificacoesVistasWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/notificacoes/vistas';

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

  /// Marcar Notificacoes Vistas
  ///
  /// `48a` — o ponto do sino some quando Notificações abre.
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<void> marcarNotificacoesVistas({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await marcarNotificacoesVistasWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Parar De Acompanhar
  ///
  /// `50c` — encerra todos os vínculos com quem emprestou (RN-199).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] quemEmprestouId (required):
  ///
  /// * [String] authorization:
  Future<Response> pararDeAcompanharWithHttpInfo(String quemEmprestouId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/acompanhando/{quem_emprestou_id}'
      .replaceAll('{quem_emprestou_id}', quemEmprestouId);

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

  /// Parar De Acompanhar
  ///
  /// `50c` — encerra todos os vínculos com quem emprestou (RN-199).
  ///
  /// Parameters:
  ///
  /// * [String] quemEmprestouId (required):
  ///
  /// * [String] authorization:
  Future<void> pararDeAcompanhar(String quemEmprestouId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await pararDeAcompanharWithHttpInfo(quemEmprestouId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Parar De Compartilhar
  ///
  /// `47g` — \"Parar de compartilhar\" (RN-195).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<Response> pararDeCompartilharWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores/{devedor_id}/acompanhamento'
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

  /// Parar De Compartilhar
  ///
  /// `47g` — \"Parar de compartilhar\" (RN-195).
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<void> pararDeCompartilhar(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await pararDeCompartilharWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Pedir Codigo
  ///
  /// `48c` → `48d` — manda o código de 6 números (RN-190).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> pedirCodigoWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/conta/email/codigo';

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

  /// Pedir Codigo
  ///
  /// `48c` → `48d` — manda o código de 6 números (RN-190).
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<void> pedirCodigo({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await pedirCodigoWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Recusar Convite
  ///
  /// `49a` — \"Recusar\". Quem emprestou nunca fica sabendo (RN-187).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoSobreConvite] pedidoSobreConvite (required):
  ///
  /// * [String] authorization:
  Future<Response> recusarConviteWithHttpInfo(PedidoSobreConvite pedidoSobreConvite, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/convites/recusar';

    // ignore: prefer_final_locals
    Object? postBody = pedidoSobreConvite;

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

  /// Recusar Convite
  ///
  /// `49a` — \"Recusar\". Quem emprestou nunca fica sabendo (RN-187).
  ///
  /// Parameters:
  ///
  /// * [PedidoSobreConvite] pedidoSobreConvite (required):
  ///
  /// * [String] authorization:
  Future<void> recusarConvite(PedidoSobreConvite pedidoSobreConvite, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await recusarConviteWithHttpInfo(pedidoSobreConvite, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Reenviar Convite
  ///
  /// `47e` — link novo, mesma validade; o anterior para de valer (RN-188).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<Response> reenviarConviteWithHttpInfo(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/devedores/{devedor_id}/convite/reenviar'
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

  /// Reenviar Convite
  ///
  /// `47e` — link novo, mesma validade; o anterior para de valer (RN-188).
  ///
  /// Parameters:
  ///
  /// * [String] devedorId (required):
  ///
  /// * [String] authorization:
  Future<ConviteCriado?> reenviarConvite(String devedorId, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await reenviarConviteWithHttpInfo(devedorId, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ConviteCriado',) as ConviteCriado;
    
    }
    return null;
  }

  /// Ver Convite
  ///
  /// `49a` — só depois do login, e sem valor nenhum (RN-189).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoSobreConvite] pedidoSobreConvite (required):
  ///
  /// * [String] authorization:
  Future<Response> verConviteWithHttpInfo(PedidoSobreConvite pedidoSobreConvite, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/convites/previa';

    // ignore: prefer_final_locals
    Object? postBody = pedidoSobreConvite;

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

  /// Ver Convite
  ///
  /// `49a` — só depois do login, e sem valor nenhum (RN-189).
  ///
  /// Parameters:
  ///
  /// * [PedidoSobreConvite] pedidoSobreConvite (required):
  ///
  /// * [String] authorization:
  Future<PreviaDoConvite?> verConvite(PedidoSobreConvite pedidoSobreConvite, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await verConviteWithHttpInfo(pedidoSobreConvite, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'PreviaDoConvite',) as PreviaDoConvite;
    
    }
    return null;
  }
}
