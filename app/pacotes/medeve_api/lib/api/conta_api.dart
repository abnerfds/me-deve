//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

part of medeve_api;


class ContaApi {
  ContaApi([ApiClient? apiClient]) : apiClient = apiClient ?? defaultApiClient;

  final ApiClient apiClient;

  /// Atualizar Configuracoes
  ///
  /// `1l` — os toggles de lembrete.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeConfiguracoes] pedidoDeConfiguracoes (required):
  ///
  /// * [String] authorization:
  Future<Response> atualizarConfiguracoesWithHttpInfo(PedidoDeConfiguracoes pedidoDeConfiguracoes, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/configuracoes';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeConfiguracoes;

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

  /// Atualizar Configuracoes
  ///
  /// `1l` — os toggles de lembrete.
  ///
  /// Parameters:
  ///
  /// * [PedidoDeConfiguracoes] pedidoDeConfiguracoes (required):
  ///
  /// * [String] authorization:
  Future<ConfiguracoesAtualizadas?> atualizarConfiguracoes(PedidoDeConfiguracoes pedidoDeConfiguracoes, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await atualizarConfiguracoesWithHttpInfo(pedidoDeConfiguracoes, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ConfiguracoesAtualizadas',) as ConfiguracoesAtualizadas;
    
    }
    return null;
  }

  /// Cadastrar
  ///
  /// Fim do onboarding — `1c` + `8a` + `8b`.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeCadastro] pedidoDeCadastro (required):
  Future<Response> cadastrarWithHttpInfo(PedidoDeCadastro pedidoDeCadastro, { Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/cadastro';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeCadastro;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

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

  /// Cadastrar
  ///
  /// Fim do onboarding — `1c` + `8a` + `8b`.
  ///
  /// Parameters:
  ///
  /// * [PedidoDeCadastro] pedidoDeCadastro (required):
  Future<ContaCriada?> cadastrar(PedidoDeCadastro pedidoDeCadastro, { Future<void>? abortTrigger, }) async {
    final response = await cadastrarWithHttpInfo(pedidoDeCadastro, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ContaCriada',) as ContaCriada;
    
    }
    return null;
  }

  /// Cadastrar Na Web
  ///
  /// Criar conta pela web — RN-106.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeCadastro] pedidoDeCadastro (required):
  Future<Response> cadastrarNaWebWithHttpInfo(PedidoDeCadastro pedidoDeCadastro, { Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/web/cadastro';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeCadastro;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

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

  /// Cadastrar Na Web
  ///
  /// Criar conta pela web — RN-106.
  ///
  /// Parameters:
  ///
  /// * [PedidoDeCadastro] pedidoDeCadastro (required):
  Future<ContaNaWeb?> cadastrarNaWeb(PedidoDeCadastro pedidoDeCadastro, { Future<void>? abortTrigger, }) async {
    final response = await cadastrarNaWebWithHttpInfo(pedidoDeCadastro, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ContaNaWeb',) as ContaNaWeb;
    
    }
    return null;
  }

  /// Entrar
  ///
  /// `8c` — \"Bom te ver de novo\".
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeLogin] pedidoDeLogin (required):
  Future<Response> entrarWithHttpInfo(PedidoDeLogin pedidoDeLogin, { Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/login';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeLogin;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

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

  /// Entrar
  ///
  /// `8c` — \"Bom te ver de novo\".
  ///
  /// Parameters:
  ///
  /// * [PedidoDeLogin] pedidoDeLogin (required):
  Future<ContaCriada?> entrar(PedidoDeLogin pedidoDeLogin, { Future<void>? abortTrigger, }) async {
    final response = await entrarWithHttpInfo(pedidoDeLogin, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ContaCriada',) as ContaCriada;
    
    }
    return null;
  }

  /// Entrar Na Web
  ///
  /// Entrar pela web — RN-106.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeLogin] pedidoDeLogin (required):
  Future<Response> entrarNaWebWithHttpInfo(PedidoDeLogin pedidoDeLogin, { Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/web/login';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeLogin;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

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

  /// Entrar Na Web
  ///
  /// Entrar pela web — RN-106.
  ///
  /// Parameters:
  ///
  /// * [PedidoDeLogin] pedidoDeLogin (required):
  Future<ContaNaWeb?> entrarNaWeb(PedidoDeLogin pedidoDeLogin, { Future<void>? abortTrigger, }) async {
    final response = await entrarNaWebWithHttpInfo(pedidoDeLogin, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'ContaNaWeb',) as ContaNaWeb;
    
    }
    return null;
  }

  /// Esquecer Senha
  ///
  /// `11e` — RN-103: 202 sempre, exista ou não a conta.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeEsquecimento] pedidoDeEsquecimento (required):
  Future<Response> esquecerSenhaWithHttpInfo(PedidoDeEsquecimento pedidoDeEsquecimento, { Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/esqueci-senha';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeEsquecimento;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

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

  /// Esquecer Senha
  ///
  /// `11e` — RN-103: 202 sempre, exista ou não a conta.
  ///
  /// Parameters:
  ///
  /// * [PedidoDeEsquecimento] pedidoDeEsquecimento (required):
  Future<void> esquecerSenha(PedidoDeEsquecimento pedidoDeEsquecimento, { Future<void>? abortTrigger, }) async {
    final response = await esquecerSenhaWithHttpInfo(pedidoDeEsquecimento, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Excluir Conta
  ///
  /// `9c` — RN-092. Exigência do Google Play; RN-093 cancela a renovação antes.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeExclusaoDeConta] pedidoDeExclusaoDeConta (required):
  ///
  /// * [String] authorization:
  Future<Response> excluirContaWithHttpInfo(PedidoDeExclusaoDeConta pedidoDeExclusaoDeConta, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/conta/excluir';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeExclusaoDeConta;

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

  /// Excluir Conta
  ///
  /// `9c` — RN-092. Exigência do Google Play; RN-093 cancela a renovação antes.
  ///
  /// Parameters:
  ///
  /// * [PedidoDeExclusaoDeConta] pedidoDeExclusaoDeConta (required):
  ///
  /// * [String] authorization:
  Future<void> excluirConta(PedidoDeExclusaoDeConta pedidoDeExclusaoDeConta, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await excluirContaWithHttpInfo(pedidoDeExclusaoDeConta, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Ler Configuracoes
  ///
  /// `1l` — o card de conta e o estado do Pro, com a carência de `12b` (RN-143).
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> lerConfiguracoesWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/configuracoes';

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

  /// Ler Configuracoes
  ///
  /// `1l` — o card de conta e o estado do Pro, com a carência de `12b` (RN-143).
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Perfil?> lerConfiguracoes({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await lerConfiguracoesWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'Perfil',) as Perfil;
    
    }
    return null;
  }

  /// Redefinir
  ///
  /// Link do e-mail — RN-104.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeRedefinicao] pedidoDeRedefinicao (required):
  Future<Response> redefinirWithHttpInfo(PedidoDeRedefinicao pedidoDeRedefinicao, { Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/redefinir';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeRedefinicao;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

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

  /// Redefinir
  ///
  /// Link do e-mail — RN-104.
  ///
  /// Parameters:
  ///
  /// * [PedidoDeRedefinicao] pedidoDeRedefinicao (required):
  Future<void> redefinir(PedidoDeRedefinicao pedidoDeRedefinicao, { Future<void>? abortTrigger, }) async {
    final response = await redefinirWithHttpInfo(pedidoDeRedefinicao, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Renovar
  ///
  /// RN-102 — renova sem derrubar o usuário.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeRenovacao] pedidoDeRenovacao (required):
  Future<Response> renovarWithHttpInfo(PedidoDeRenovacao pedidoDeRenovacao, { Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/renovar';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeRenovacao;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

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

  /// Renovar
  ///
  /// RN-102 — renova sem derrubar o usuário.
  ///
  /// Parameters:
  ///
  /// * [PedidoDeRenovacao] pedidoDeRenovacao (required):
  Future<Sessao?> renovar(PedidoDeRenovacao pedidoDeRenovacao, { Future<void>? abortTrigger, }) async {
    final response = await renovarWithHttpInfo(pedidoDeRenovacao, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'Sessao',) as Sessao;
    
    }
    return null;
  }

  /// Renovar Na Web
  ///
  /// RN-102 + RN-106 — a aba recarregada volta logada sem ver o token de renovação.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] medeveRenovacao:
  Future<Response> renovarNaWebWithHttpInfo({ String? medeveRenovacao, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/web/renovar';

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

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

  /// Renovar Na Web
  ///
  /// RN-102 + RN-106 — a aba recarregada volta logada sem ver o token de renovação.
  ///
  /// Parameters:
  ///
  /// * [String] medeveRenovacao:
  Future<SessaoDaWeb?> renovarNaWeb({ String? medeveRenovacao, Future<void>? abortTrigger, }) async {
    final response = await renovarNaWebWithHttpInfo(medeveRenovacao: medeveRenovacao, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'SessaoDaWeb',) as SessaoDaWeb;
    
    }
    return null;
  }

  /// Sair
  ///
  /// `9b` — os dados ficam na nuvem, e só este aparelho sai.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<Response> sairWithHttpInfo({ String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/sair';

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

  /// Sair
  ///
  /// `9b` — os dados ficam na nuvem, e só este aparelho sai.
  ///
  /// Parameters:
  ///
  /// * [String] authorization:
  Future<void> sair({ String? authorization, Future<void>? abortTrigger, }) async {
    final response = await sairWithHttpInfo(authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Sair Na Web
  ///
  /// `9b` na web — derruba a sessão do cookie e apaga o cookie, mesmo com o acesso vencido.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [String] medeveRenovacao:
  Future<Response> sairNaWebWithHttpInfo({ String? medeveRenovacao, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/web/sair';

    // ignore: prefer_final_locals
    Object? postBody;

    final queryParams = <QueryParam>[];
    final headerParams = <String, String>{};
    final formParams = <String, String>{};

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

  /// Sair Na Web
  ///
  /// `9b` na web — derruba a sessão do cookie e apaga o cookie, mesmo com o acesso vencido.
  ///
  /// Parameters:
  ///
  /// * [String] medeveRenovacao:
  Future<void> sairNaWeb({ String? medeveRenovacao, Future<void>? abortTrigger, }) async {
    final response = await sairNaWebWithHttpInfo(medeveRenovacao: medeveRenovacao, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
  }

  /// Trocar Senha
  ///
  /// `9a` — RN-105. Devolve o par novo: a troca derruba todas as sessões, inclusive esta.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeTrocaDeSenha] pedidoDeTrocaDeSenha (required):
  ///
  /// * [String] authorization:
  Future<Response> trocarSenhaWithHttpInfo(PedidoDeTrocaDeSenha pedidoDeTrocaDeSenha, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/auth/senha';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeTrocaDeSenha;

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

  /// Trocar Senha
  ///
  /// `9a` — RN-105. Devolve o par novo: a troca derruba todas as sessões, inclusive esta.
  ///
  /// Parameters:
  ///
  /// * [PedidoDeTrocaDeSenha] pedidoDeTrocaDeSenha (required):
  ///
  /// * [String] authorization:
  Future<Sessao?> trocarSenha(PedidoDeTrocaDeSenha pedidoDeTrocaDeSenha, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await trocarSenhaWithHttpInfo(pedidoDeTrocaDeSenha, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'Sessao',) as Sessao;
    
    }
    return null;
  }

  /// Validar Assinatura
  ///
  /// RN-140 — o token da compra é conferido no Google, nunca no aparelho.
  ///
  /// Note: This method returns the HTTP [Response].
  ///
  /// Parameters:
  ///
  /// * [PedidoDeCompra] pedidoDeCompra (required):
  ///
  /// * [String] authorization:
  Future<Response> validarAssinaturaWithHttpInfo(PedidoDeCompra pedidoDeCompra, { String? authorization, Future<void>? abortTrigger, }) async {
    // ignore: prefer_const_declarations
    final path = r'/assinatura/validar';

    // ignore: prefer_final_locals
    Object? postBody = pedidoDeCompra;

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

  /// Validar Assinatura
  ///
  /// RN-140 — o token da compra é conferido no Google, nunca no aparelho.
  ///
  /// Parameters:
  ///
  /// * [PedidoDeCompra] pedidoDeCompra (required):
  ///
  /// * [String] authorization:
  Future<Perfil?> validarAssinatura(PedidoDeCompra pedidoDeCompra, { String? authorization, Future<void>? abortTrigger, }) async {
    final response = await validarAssinaturaWithHttpInfo(pedidoDeCompra, authorization: authorization, abortTrigger: abortTrigger,);
    if (response.statusCode >= HttpStatus.badRequest) {
      throw ApiException(response.statusCode, await _decodeBodyBytes(response));
    }
    // When a remote server returns no body with a status of 204, we shall not decode it.
    // At the time of writing this, `dart:convert` will throw an "Unexpected end of input"
    // FormatException when trying to decode an empty string.
    if (response.body.isNotEmpty && response.statusCode != HttpStatus.noContent) {
      return await apiClient.deserializeAsync(await _decodeBodyBytes(response), 'Perfil',) as Perfil;
    
    }
    return null;
  }
}
