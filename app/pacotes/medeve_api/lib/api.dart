//
// AUTO-GENERATED FILE, DO NOT MODIFY!
//
// @dart=2.18

// ignore_for_file: unused_element, unused_import
// ignore_for_file: always_put_required_named_parameters_first
// ignore_for_file: constant_identifier_names
// ignore_for_file: lines_longer_than_80_chars

library medeve_api;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:http/http.dart';
import 'package:intl/intl.dart';
import 'package:meta/meta.dart';

part 'api_client.dart';
part 'api_helper.dart';
part 'api_exception.dart';
part 'auth/authentication.dart';
part 'auth/api_key_auth.dart';
part 'auth/oauth.dart';
part 'auth/http_basic_auth.dart';
part 'auth/http_bearer_auth.dart';

part 'api/acompanhamento_api.dart';
part 'api/conta_api.dart';
part 'api/devedores_api.dart';
part 'api/operao_api.dart';
part 'api/teo_api.dart';

part 'model/acao_desfazivel.dart';
part 'model/acompanhamentos.dart';
part 'model/arquivo_exportado.dart';
part 'model/aviso_de_fim_lido.dart';
part 'model/bloco_da_conversa.dart';
part 'model/campo_da_proposta.dart';
part 'model/configuracoes_atualizadas.dart';
part 'model/conta_criada.dart';
part 'model/conta_na_web.dart';
part 'model/convite_aceito.dart';
part 'model/convite_criado.dart';
part 'model/convite_recebido.dart';
part 'model/detalhe_do_devedor.dart';
part 'model/devedor_atrasado.dart';
part 'model/devedor_na_lista.dart';
part 'model/divida_acompanhada.dart';
part 'model/divida_editada.dart';
part 'model/divida_lida.dart';
part 'model/divida_quitada.dart';
part 'model/erro_da_api.dart';
part 'model/estado_do_acompanhamento.dart';
part 'model/extrato.dart';
part 'model/historico_do_teo.dart';
part 'model/lista_de_quitados.dart';
part 'model/mensagem_da_conversa.dart';
part 'model/mes_do_extrato.dart';
part 'model/mes_do_grafico.dart';
part 'model/mes_exportado.dart';
part 'model/movimento_do_extrato.dart';
part 'model/notificacoes.dart';
part 'model/pagamento_acompanhado.dart';
part 'model/pagamento_lido.dart';
part 'model/pagamento_registrado.dart';
part 'model/pagina_de_devedores.dart';
part 'model/pedido_de_cadastro.dart';
part 'model/pedido_de_compra.dart';
part 'model/pedido_de_configuracoes.dart';
part 'model/pedido_de_confirmacao.dart';
part 'model/pedido_de_convite.dart';
part 'model/pedido_de_divida.dart';
part 'model/pedido_de_edicao_de_divida.dart';
part 'model/pedido_de_edicao_de_pagamento.dart';
part 'model/pedido_de_edicao_de_pagamento_na_divida.dart';
part 'model/pedido_de_esquecimento.dart';
part 'model/pedido_de_exclusao_de_conta.dart';
part 'model/pedido_de_login.dart';
part 'model/pedido_de_mensagem.dart';
part 'model/pedido_de_pagamento.dart';
part 'model/pedido_de_redefinicao.dart';
part 'model/pedido_de_renomeacao.dart';
part 'model/pedido_de_renovacao.dart';
part 'model/pedido_de_troca_de_senha.dart';
part 'model/pedido_sobre_convite.dart';
part 'model/perfil.dart';
part 'model/previa_da_exportacao.dart';
part 'model/previa_do_convite.dart';
part 'model/quem_emprestou.dart';
part 'model/quitacao_desfazivel.dart';
part 'model/quitacao_nos_quitados.dart';
part 'model/resposta_do_teo.dart';
part 'model/resumo.dart';
part 'model/sessao.dart';
part 'model/sessao_da_web.dart';


/// An [ApiClient] instance that uses the default values obtained from
/// the OpenAPI specification file.
var defaultApiClient = ApiClient();

const _delimiters = {'csv': ',', 'ssv': ' ', 'tsv': '\t', 'pipes': '|'};
const _dateEpochMarker = 'epoch';
const _deepEquality = DeepCollectionEquality();
final _dateFormatter = DateFormat('yyyy-MM-dd');
final _regList = RegExp(r'^List<(.*)>$');
final _regSet = RegExp(r'^Set<(.*)>$');
final _regMap = RegExp(r'^Map<String,(.*)>$');

bool _isEpochMarker(String? pattern) => pattern == _dateEpochMarker || pattern == '/$_dateEpochMarker/';
