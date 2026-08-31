/// Os corpos que a API de teste devolve — o retrato canônico do design, em JSON.
///
/// Ficam aqui, e não dentro de um arquivo de teste, porque `fixtures_test.dart` os valida
/// contra o client gerado do OpenAPI: um fixture que divirja do contrato reprova antes de
/// enganar qualquer tela.
library;

Map<String, dynamic> perfil({bool pro = false, bool carencia = false}) => {
  'id': '00000000-0000-0000-0000-000000000001',
  'nome': 'Marina Souza',
  'email': 'marina@gmail.com',
  'lembrete_atraso': true,
  'lembrete_diario': false,
  'pro': pro,
  'pro_ate': pro ? '2026-09-27T03:00:00Z' : null,
  'assinante_desde': pro ? '2026-08-27T03:00:00Z' : null,
  'em_carencia': carencia,
};

Map<String, dynamic> get carlosNaLista => {
  'id': 'dev-1',
  'nome': 'Carlos Silva',
  'inicial': 'C',
  'descricao': 'Conserto do carro',
  'data_de_referencia': '2026-06-02',
  'saldo_centavos': 45000,
  'saldo_formatado': r'R$ 450,00',
  'total_pago_centavos': 15000,
  'total_pago_formatado': r'R$ 150,00',
  'total_emprestado_centavos': 60000,
  'percentual_pago': 25,
  'status': 'atrasada',
  'dias_de_atraso': 12,
  'quantidade_de_dividas': 1,
  'quantidade_atrasadas': 1,
};

/// Mais gente na lista, para as levadas de RN-072.
Map<String, dynamic> outroNaLista(String id, String nome) => {
  ...carlosNaLista,
  'id': id,
  'nome': nome,
  'inicial': nome[0],
  'status': 'em_dia',
  'dias_de_atraso': 0,
};

Map<String, dynamic> paginaCom(List<Map<String, dynamic>> devedores, {String? cursor}) => {
  ...lista,
  'devedores': devedores,
  'proximo_cursor': cursor,
};

Map<String, dynamic> get lista => {
  'devedores': [carlosNaLista],
  'proximo_cursor': null,
  'total_aberto_centavos': 45000,
  'total_aberto_formatado': r'R$ 450,00',
  'total_recebido_centavos': 15000,
  'total_recebido_formatado': r'R$ 150,00',
  // 150 de 600 (RN-042).
  'percentual_recebido': 25,
  'quantidade_quitados': 1,
};

Map<String, dynamic> divida({
  String id = 'div-1',
  int valor = 60000,
  int saldo = 45000,
  String? descricao = 'Conserto do carro',
  String status = 'atrasada',
  List<Map<String, dynamic>> pagamentos = const [],
}) => {
  'id': id,
  'valor_centavos': valor,
  'valor_formatado': r'R$ 600,00',
  'saldo_centavos': saldo,
  'saldo_formatado': r'R$ 450,00',
  'total_pago_centavos': valor - saldo,
  'total_pago_formatado': r'R$ 150,00',
  'percentual_pago': 25,
  'descricao': descricao,
  'emprestado_em': '2026-06-02',
  'vence_em': '2026-08-15',
  'quitada_em': status == 'quitada' ? '2026-08-20' : null,
  'status': status,
  'dias_de_atraso': status == 'atrasada' ? 12 : 0,
  'pagamentos': pagamentos,
};

Map<String, dynamic> detalhe({int saldo = 45000, List<Map<String, dynamic>> dividas = const []}) =>
    {
      'id': 'dev-1',
      'nome': 'Carlos Silva',
      'inicial': 'C',
      'status': saldo == 0 ? 'quitada' : 'atrasada',
      'dias_de_atraso': saldo == 0 ? 0 : 12,
      'total_aberto_centavos': saldo,
      'total_aberto_formatado': saldo == 0 ? r'R$ 0,00' : r'R$ 450,00',
      'total_pago_centavos': 60000 - saldo,
      'total_pago_formatado': r'R$ 150,00',
      'total_emprestado_centavos': 60000,
      'total_emprestado_formatado': r'R$ 600,00',
      'percentual_pago': 25,
      'dividas': dividas.isEmpty ? [divida(saldo: saldo)] : dividas,
      'mensagem_de_cobranca': 'Oi Carlos! Passando pra lembrar dos R\$ 450.',
    };

Map<String, dynamic> pagamentoRegistrado({bool quitou = false}) => {
  'devedor': detalhe(saldo: quitou ? 0 : 35000),
  'quitou': quitou,
  // `1t` — o saldo que esta operação encerrou. Quitando, some o que faltava (R$ 450); num
  // pagamento parcial, a diferença entre o antes e o depois.
  'quitado_centavos': quitou ? 45000 : 10000,
  'quitado_formatado': quitou ? r'R$ 450,00' : r'R$ 100,00',
  'desfazer': {'journal_id': 'j-1', 'expira_em': '2026-08-27'},
};

Map<String, dynamic> get resumo => {
  'recebido_no_mes_centavos': 32000,
  'recebido_no_mes_formatado': r'R$ 320',
  'mes_corrente': 'ago',
  'melhor_mes': true,
  'devedores_ativos': 4,
  'devedores_atrasados': 1,
  'total_emprestado_centavos': 200000,
  'total_emprestado_formatado': r'R$ 2.000',
  'total_recebido_centavos': 76000,
  'total_recebido_formatado': r'R$ 760',
  'total_aberto_centavos': 124000,
  'total_aberto_formatado': r'R$ 1.240',
  'total_atrasado_centavos': 45000,
  'percentual_recebido': 38,
  'percentual_atrasado_do_aberto': 36,
  'grafico': [
    {
      'ano': 2026,
      'mes': 8,
      'rotulo': 'ago',
      'recebido_centavos': 32000,
      'recebido_formatado': r'R$ 320',
    },
  ],
  'atrasados': [
    {
      'id': 'dev-1',
      'nome': 'Carlos Silva',
      'inicial': 'C',
      'saldo_centavos': 45000,
      'saldo_formatado': r'R$ 450',
      'dias_de_atraso': 12,
    },
  ],
};

Map<String, dynamic> respostaDoTeo(List<Map<String, dynamic>> blocos, {int? restantes}) => {
  'mensagem_id': 'm-1',
  'blocos': blocos,
  'comandos_gratis_restantes': restantes,
  'pro': restantes == null,
};
