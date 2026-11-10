/// Os corpos que a API de teste devolve — o retrato canônico do design, em JSON.
///
/// Ficam aqui, e não dentro de um arquivo de teste, porque `fixtures_test.dart` os valida
/// contra o client gerado do OpenAPI: um fixture que divirja do contrato reprova antes de
/// enganar qualquer tela.
library;

import 'dart:convert';

import 'package:medeve/dados/datas.dart';
import 'package:medeve/dados/dinheiro.dart';

Map<String, dynamic> perfil({
  bool pro = false,
  bool carencia = false,
  bool cancelada = false,
  String tema = 'sistema',
  bool diario = false,
  int relatorios = 0,
}) => {
  'id': '00000000-0000-0000-0000-000000000001',
  'nome': 'Marina Souza',
  'email': 'marina@gmail.com',
  'lembrete_atraso': true,
  'lembrete_diario': diario,
  'tema': tema,
  'pro': pro,
  'pro_ate': pro ? '2026-09-27T03:00:00Z' : null,
  'assinante_desde': pro ? '2026-08-27T03:00:00Z' : null,
  'relatorios_no_mes': relatorios,
  'em_carencia': carencia,
  'assinatura_cancelada': cancelada,
  'email_confirmado': false,
};

/// `47b` — a linha de acompanhamento como a API a devolve. Sem nada, é "ninguém vinculado".
///
/// Os instantes vão em UTC, como a API serializa: 16/11 às 13h30 em Z é 16/11 em São Paulo.
Map<String, dynamic> acompanhamento({
  String estado = 'nenhum',
  String? nomeDaConta,
  String? desde,
  List<String> tambemAcompanha = const [],
  String? convitePor,
  String? conviteEnviadoEm,
  String? conviteValeAte,
  String? ultimoConviteExpirouEm,
  String? encerradoNome,
  String? encerradoEm,
  bool esgotados = false,
}) => {
  'estado': estado,
  'nome_da_conta': nomeDaConta,
  'desde': desde,
  'tambem_acompanha': tambemAcompanha,
  'convite_por': convitePor,
  'convite_enviado_em': conviteEnviadoEm,
  'convite_vale_ate': conviteValeAte,
  'ultimo_convite_expirou_em': ultimoConviteExpirouEm,
  'encerrado_nome': encerradoNome,
  'encerrado_em': encerradoEm,
  'convites_por_email_esgotados': esgotados,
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
  'total_emprestado_formatado': r'R$ 600,00',
  'percentual_pago': 25,
  'status': 'atrasada',
  'dias_de_atraso': 12,
  'dias_para_vencer': null,
  'quantidade_de_dividas': 1,
  'quantidade_atrasadas': 1,
  // `27e` — "Ingresso do show · 2 pagamentos · quitado em 20/08" na lista de quitados.
  'quantidade_de_pagamentos': 2,
};

/// `27e` — a lista de quitados como a API a devolve: os cartões e o total do topo.
Map<String, dynamic> quitadosCom(List<Map<String, dynamic>> devedores) {
  final pago = devedores.fold<int>(0, (soma, d) => soma + (d['total_pago_centavos'] as int));
  return {
    'devedores': devedores,
    'total_pago_centavos': pago,
    'total_pago_formatado': formatarDinheiro(pago),
    'quantidade_de_dividas': devedores.length,
    'desde': devedores.isEmpty
        ? null
        : devedores
              .map((d) => d['data_de_referencia'] as String)
              .reduce((a, b) => a.compareTo(b) <= 0 ? a : b),
  };
}

/// Mais gente na lista, para as levadas de RN-072.
Map<String, dynamic> outroNaLista(String id, String nome) => {
  ...carlosNaLista,
  'id': id,
  'nome': nome,
  'inicial': nome[0],
  'status': 'em_dia',
  'dias_de_atraso': 0,
  // Quem está em dia não tem dívida atrasada: herdar o 1 do Carlos montava um card que diz
  // "em dia" e conta uma atrasada ao mesmo tempo.
  'quantidade_atrasadas': 0,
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
  // `27a` — as contagens dos dois chips que filtram.
  'quantidade_atrasados': 1,
  'quantidade_em_dia': 2,
  // `36b` e `38c` — o atraso somado e o que vence primeiro. O Carlos, sozinho, é todo o atraso.
  'total_atrasado_centavos': 45000,
  'total_atrasado_formatado': r'R$ 450,00',
  'total_em_dia_centavos': 0,
  'total_em_dia_formatado': r'R$ 0,00',
  'proximo_vencimento_dias': null,
  'proximo_vencimento_formatado': null,
};

/// Uma dívida como a API devolve.
///
/// Os campos formatados e o percentual são **calculados** a partir de `valor` e `saldo`, e não
/// escritos à mão: fixados, `divida(valor: 3000, saldo: 3000)` montava um corpo que a API real
/// nunca devolveria — e o teste passava consagrando o impossível.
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
  'valor_formatado': formatarDinheiro(valor),
  'saldo_centavos': saldo,
  'saldo_formatado': formatarDinheiro(saldo),
  'total_pago_centavos': valor - saldo,
  'total_pago_formatado': formatarDinheiro(valor - saldo),
  'percentual_pago': valor == 0 ? 0 : ((valor - saldo) * 100 / valor).round(),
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
      'total_aberto_formatado': formatarDinheiro(saldo),
      'total_pago_centavos': 60000 - saldo,
      'total_pago_formatado': formatarDinheiro(60000 - saldo),
      'total_emprestado_centavos': 60000,
      'total_emprestado_formatado': formatarDinheiro(60000),
      'percentual_pago': ((60000 - saldo) * 100 / 60000).round(),
      // Saldo zero é dívida **quitada** (RN-050): deixar o status "atrasada" aqui montava o
      // corpo que a API nunca devolve, e a transição atrasada → quitada da tela de detalhe
      // nunca era exercitada com um corpo de verdade.
      'dividas': dividas.isEmpty
          ? [divida(saldo: saldo, status: saldo == 0 ? 'quitada' : 'atrasada')]
          : dividas,
      'mensagem_de_cobranca': 'Oi Carlos! Passando pra lembrar dos R\$ 450.',
    };

Map<String, dynamic> pagamentoRegistrado({bool quitou = false}) => {
  'devedor': detalhe(saldo: quitou ? 0 : 35000),
  'quitou': quitou,
  // `1t` — o saldo que esta operação encerrou. Quitando, some o que faltava (R$ 450); num
  // pagamento parcial, a diferença entre o antes e o depois.
  'quitado_centavos': quitou ? 45000 : 10000,
  'quitado_formatado': quitou ? r'R$ 450,00' : r'R$ 100,00',
  // RN-121 — cinco minutos depois do pagamento, com fuso: o "Desfazer" some no minuto certo.
  'desfazer': {'journal_id': 'j-1', 'expira_em': '2026-08-27T10:35:00Z'},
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

/// Uma linha do extrato (`45a`).
Map<String, dynamic> movimento(
  String data,
  String devedorId,
  String nome,
  int centavos, {
  bool pagamento = false,
  String? venceEm,
  bool quitou = false,
}) => {
  'pagamento': pagamento,
  'data': data,
  'devedor_id': devedorId,
  'nome': nome,
  'valor_centavos': centavos,
  'valor_formatado': formatarDinheiro(centavos),
  'vence_em': venceEm,
  'quitou': quitou,
};

/// Um mês do extrato, com as somas e contagens tiradas das linhas — como a API faz.
Map<String, dynamic> mesDoExtrato(int ano, int mes, List<Map<String, dynamic>> movimentos) {
  final pagamentos = movimentos.where((m) => m['pagamento'] == true).toList();
  final dividas = movimentos.where((m) => m['pagamento'] == false).toList();
  int soma(List<Map<String, dynamic>> lista) =>
      lista.fold(0, (total, m) => total + (m['valor_centavos'] as int));
  return {
    'ano': ano,
    'mes': mes,
    'rotulo': mesesCurtos[mes - 1],
    'nome': nomeDoMes(mes),
    'recebido_centavos': soma(pagamentos),
    'recebido_formatado': formatarDinheiro(soma(pagamentos)),
    'emprestado_centavos': soma(dividas),
    'emprestado_formatado': formatarDinheiro(soma(dividas)),
    'pagamentos': pagamentos.length,
    'dividas_novas': dividas.length,
    'movimentos': movimentos,
  };
}

/// `45a` — o retrato do Resumo novo, hoje 30/10/2026: julho sem nada, para `45m` existir.
Map<String, dynamic> get extrato => {
  'total_aberto_centavos': 98930904,
  'total_aberto_formatado': r'R$ 989.309,04',
  'total_atrasado_centavos': 98593125,
  'total_atrasado_formatado': r'R$ 985.931,25',
  'devedores_atrasados': 3,
  'meses': [
    mesDoExtrato(2026, 10, [
      movimento('2026-10-28', 'dev-ana', 'Ana Paula', 48000, venceEm: '2026-11-11'),
      movimento('2026-10-24', 'dev-pedro', 'Pedro Alencar', 120000, venceEm: '2026-11-06'),
      movimento('2026-10-21', 'dev-marcos', 'Marcos Vinícius', 89000, venceEm: '2026-10-31'),
      movimento('2026-10-14', 'dev-rafa', 'Rafa Moura', 222, pagamento: true),
      movimento('2026-10-09', 'dev-rafa', 'Rafa Moura', 65222, venceEm: '2026-10-30'),
    ]),
    mesDoExtrato(2026, 9, [
      movimento('2026-09-26', 'dev-carla', 'Carla Mendes', 240000, pagamento: true, quitou: true),
      movimento('2026-09-22', 'dev-lucia', 'Dona Lúcia', 120000, venceEm: '2026-10-22'),
      movimento('2026-09-12', 'dev-rafa', 'Rafa Moura', 9000, pagamento: true, quitou: true),
    ]),
    mesDoExtrato(2026, 8, [
      movimento('2026-08-25', 'dev-joelma', 'Tia Joelma', 5000, pagamento: true),
      movimento('2026-08-20', 'dev-juliana', 'Juliana Reis', 15779),
      movimento('2026-08-14', 'dev-bruno', 'Bruno Sales', 207693, venceEm: '2026-10-29'),
      movimento('2026-08-03', 'dev-joelma', 'Tia Joelma', 32000),
      movimento('2026-08-02', 'dev-rafa', 'Rafa Moura', 9000),
    ]),
    mesDoExtrato(2026, 7, []),
    mesDoExtrato(2026, 6, [
      movimento('2026-06-18', 'dev-construtora', 'Construtora Horizonte', 1640000, pagamento: true),
    ]),
    mesDoExtrato(2026, 5, [
      movimento('2026-05-20', 'dev-antonio', 'Seu Antônio', 10000, pagamento: true),
      movimento(
        '2026-05-12',
        'dev-construtora',
        'Construtora Horizonte',
        99905432,
        venceEm: '2026-06-30',
      ),
      movimento('2026-05-02', 'dev-antonio', 'Seu Antônio', 150000, venceEm: '2026-06-02'),
    ]),
  ],
};

/// `45k` — conta nova: nada emprestado, nenhum mês.
Map<String, dynamic> get extratoVazio => {
  'total_aberto_centavos': 0,
  'total_aberto_formatado': r'R$ 0,00',
  'total_atrasado_centavos': 0,
  'total_atrasado_formatado': r'R$ 0,00',
  'devedores_atrasados': 0,
  'meses': <Object>[],
};

Map<String, dynamic> respostaDoTeo(
  List<Map<String, dynamic>> blocos, {
  int? restantes,
  int porDia = 3,
}) => {
  'mensagem_id': 'm-1',
  'blocos': blocos,
  'comandos_gratis_restantes': restantes,
  'comandos_gratis_por_dia': porDia,
  'pro': restantes == null,
};

/// O histórico que `3b` lê ao abrir.
///
/// Fica aqui, e não solto em cada teste, porque é `fixtures_test.dart` que confere estes corpos
/// contra o OpenAPI versionado: escrito à mão dentro do teste, um campo renomeado no contrato
/// deixaria as duas suítes verdes e o app quebraria contra a API real.
Map<String, dynamic> conversaDoTeo({
  List<Map<String, dynamic>> mensagens = const [],
  int? restantes = 3,
  int porDia = 3,
  bool pro = false,
}) => {
  'mensagens': mensagens,
  'comandos_gratis_restantes': restantes,
  'comandos_gratis_por_dia': porDia,
  'pro': pro,
};

/// Uma mensagem da conversa — a da pessoa não tem blocos; a do Téo pode ter.
Map<String, dynamic> mensagemDoTeo({
  required String id,
  required String papel,
  required String texto,
  List<Map<String, dynamic>> blocos = const [],
}) => {'id': id, 'papel': papel, 'texto': texto, 'blocos': blocos};

/// O arquivo que `11f` recebe pronto para compartilhar.
Map<String, dynamic> arquivoExportado({
  String nome = 'Carlos-Silva-historico.pdf',
  String conteudo = 'conteúdo do arquivo',
  String resumo = '1 dívida · 1 pagamento',
}) => {
  'nome': nome,
  'tipo': nome.endsWith('.pdf') ? 'application/pdf' : 'text/csv; charset=utf-8',
  'conteudo_base64': base64Encode(utf8.encode(conteudo)),
  'resumo': resumo,
};

/// O par de tokens que `8b`/`8c` recebem (RN-100).
///
/// O instante vai em UTC, como a API o serializa: o mesmo momento escrito com o deslocamento de
/// São Paulo volta do contrato em Z, e a comparação do `confereContrato` acusaria a diferença de
/// forma — que não é diferença de dado.
Map<String, dynamic> get sessaoAberta => {
  'token_de_acesso': 'acesso',
  'token_de_renovacao': 'renovacao',
  'expira_em': '2026-08-27T13:45:00Z',
};

/// A conta criada ou reaberta: sessão e perfil no mesmo corpo.
Map<String, dynamic> contaCriada({bool pro = false}) => {
  'sessao': sessaoAberta,
  'perfil': perfil(pro: pro),
};

/// Um pagamento de "Eu devo" (`50b`): só valor e data.
Map<String, dynamic> pagamentoAcompanhado(int centavos, String pagoEm) => {
  'valor_centavos': centavos,
  'valor_formatado': formatarDinheiro(centavos),
  'pago_em': pagoEm,
};

/// Uma dívida de "Eu devo" (`50b`), sem observação (RN-192).
Map<String, dynamic> dividaAcompanhada({
  String id = 'da-1',
  int valor = 45000,
  int pago = 0,
  String emprestadoEm = '2026-06-02',
  String? venceEm,
  String status = 'em_dia',
  int diasDeAtraso = 0,
  String? quitadaEm,
  List<Map<String, dynamic>> pagamentos = const [],
}) => {
  'id': id,
  'valor_centavos': valor,
  'valor_formatado': formatarDinheiro(valor),
  'saldo_centavos': valor - pago,
  'saldo_formatado': formatarDinheiro(valor - pago),
  'total_pago_centavos': pago,
  'total_pago_formatado': formatarDinheiro(pago),
  'percentual_pago': valor == 0 ? 0 : pago * 100 ~/ valor,
  'emprestado_em': emprestadoEm,
  'vence_em': venceEm,
  'quitada_em': quitadaEm,
  'status': status,
  'dias_de_atraso': diasDeAtraso,
  'pagamentos': pagamentos,
};

/// Uma linha de "Eu devo" (`50a`): quem emprestou, pelo nome da conta (RN-199).
Map<String, dynamic> quemEmprestou({
  String id = 'u-1',
  String nome = 'Marina Alves',
  String status = 'em_dia',
  int diasDeAtraso = 0,
  int? diasParaVencer,
  List<Map<String, dynamic>> dividas = const [],
}) {
  int soma(String campo) => dividas.fold(0, (t, d) => t + (d[campo] as int));
  final aberto = soma('saldo_centavos');
  final pago = soma('total_pago_centavos');
  final emprestado = soma('valor_centavos');
  return {
    'id': id,
    'nome': nome,
    'inicial': nome[0],
    'status': status,
    'dias_de_atraso': diasDeAtraso,
    'dias_para_vencer': diasParaVencer,
    'total_aberto_centavos': aberto,
    'total_aberto_formatado': formatarDinheiro(aberto),
    'total_pago_centavos': pago,
    'total_pago_formatado': formatarDinheiro(pago),
    'total_emprestado_centavos': emprestado,
    'total_emprestado_formatado': formatarDinheiro(emprestado),
    'percentual_pago': emprestado == 0 ? 0 : pago * 100 ~/ emprestado,
    'quantidade_de_dividas': dividas.length,
    'quantidade_atrasadas': dividas.where((d) => d['status'] == 'atrasada').length,
    'dividas': dividas,
  };
}

Map<String, dynamic> acompanhamentos({
  List<Map<String, dynamic>> quem = const [],
  List<Map<String, dynamic>> avisos = const [],
}) => {'quem_emprestou': quem, 'avisos': avisos};
