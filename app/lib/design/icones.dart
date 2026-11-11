import 'package:flutter/material.dart';

/// Um ícone do set com o nome que o leitor de tela anuncia (`12e`).
///
/// Nome e desenho andam juntos de propósito: é o que impede o mesmo ícone de ser anunciado de
/// dois jeitos em telas diferentes.
@immutable
class Icone {
  const Icone(this.desenho, this.nome);

  final IconData desenho;

  /// O `contentDescription` de `12e` — sempre uma ação ou um destino, nunca "ícone de seta".
  final String nome;
}

/// `12e` — o set único do app: Material Symbols Rounded, cada ícone com seu nome acessível.
///
/// Os arredondados são os equivalentes de `Icons` para a família Rounded do desenho. Ícone que
/// não estiver aqui não entra em tela: se aparecer uma necessidade nova, ela entra nesta lista
/// junto com o nome, e não solta no meio de um widget.
abstract final class Icones {
  static const voltar = Icone(Icons.arrow_back_rounded, 'Voltar');
  static const microfone = Icone(Icons.mic_rounded, 'Falar com o Téo');
  static const teclado = Icone(Icons.keyboard_rounded, 'Digitar');
  static const enviar = Icone(Icons.send_rounded, 'Enviar');
  static const mostrarSenha = Icone(Icons.visibility_rounded, 'Mostrar senha');
  static const ocultarSenha = Icone(Icons.visibility_off_rounded, 'Ocultar senha');
  static const maisOpcoes = Icone(Icons.more_horiz_rounded, 'Mais opções');
  static const editar = Icone(Icons.edit_rounded, 'Editar dívida');

  static const renomear = Icone(Icons.badge_rounded, 'Renomear pessoa');
  static const quitar = Icone(Icons.check_circle_rounded, 'Marcar como quitada');

  /// `27a` — a lupa do topo do Início. Com 36 pessoas na lista, rolar até um nome é o gesto
  /// mais caro da tela.
  static const buscar = Icone(Icons.search_rounded, 'Buscar');

  static const compartilhar = Icone(Icons.share_rounded, 'Compartilhar histórico');

  /// `25a` — a seta que sai da caixa: exportar os dados da conta.
  static const exportarDados = Icone(Icons.file_upload_outlined, 'Exportar dados');
  static const apagar = Icone(Icons.delete_rounded, 'Apagar dívida');
  static const fechar = Icone(Icons.close_rounded, 'Fechar');
  static const abrir = Icone(Icons.chevron_right_rounded, 'Abrir');
  static const novaDivida = Icone(Icons.add_rounded, 'Nova dívida');

  /// As três abas têm duas formas: contornada em repouso e preenchida na ativa (`12e`).
  static const inicio = Icone(Icons.home_outlined, 'Início');
  static const inicioAtivo = Icone(Icons.home_rounded, 'Início');
  static const resumo = Icone(Icons.donut_small_outlined, 'Resumo');
  static const resumoAtivo = Icone(Icons.donut_small_rounded, 'Resumo');
  static const ajustes = Icone(Icons.settings_outlined, 'Ajustes');
  static const ajustesAtivo = Icone(Icons.settings_rounded, 'Ajustes');
  static const vencimento = Icone(Icons.event_rounded, 'Vencimento');
  static const lembretes = Icone(Icons.notifications_rounded, 'Lembretes');
  static const contatos = Icone(Icons.person_rounded, 'Contatos');

  /// Os três abaixo não estão na tabela de `12e` porque não são alvo de toque: aparecem dentro
  /// de blocos que já têm nome próprio (`1m`, `1t`, `12b`).
  static const confirmado = Icone(Icons.check_rounded, 'Pronto');
  static const abatido = Icone(Icons.arrow_downward_rounded, 'Abatido');
  static const desfazer = Icone(Icons.undo_rounded, 'Desfazer');

  // `47` — o acompanhamento. Os dois olhos são o mesmo glifo da senha, e por isso ficam fora de
  // [todos]: a tabela de `12e` não aceita desenho repetido com outro nome.
  static const acompanhar = Icone(Icons.visibility_rounded, 'Acompanhar');
  static const naoVe = Icone(Icons.visibility_off_rounded, 'Não vê');
  static const soLeitura = Icone(Icons.lock_outline_rounded, 'Só leitura');
  static const email = Icone(Icons.mail_outline_rounded, 'E-mail');
  static const informacao = Icone(Icons.info_outline_rounded, 'Informação');
  static const sairQuandoQuiser = Icone(Icons.logout_rounded, 'Sair');

  /// `48a`/`48e` — o sino de contorno, como a lupa ao lado. O cheio é o de [lembretes].
  static const notificacoes = Icone(Icons.notifications_none_rounded, 'Notificações');
  static const conviteIndisponivel = Icone(Icons.link_off_rounded, 'Convite indisponível');
  static const cobrancaFalhou = Icone(Icons.error_outline_rounded, 'Cobrança falhou');
  static const pessoas = Icone(Icons.groups_rounded, 'Devedores');

  /// `47b` — a linha de acompanhamento do detalhe, nos três estados.
  static const convidar = Icone(Icons.link_rounded, 'Convidar pra acompanhar');
  static const convitePendente = Icone(Icons.schedule_rounded, 'Convite pendente');

  /// O olho de "Mostrar senha" já tem dono: este é o outro desenho de olho do mesmo set.
  static const acompanhado = Icone(Icons.remove_red_eye_rounded, 'Quem acompanha');

  /// A lista inteira, para o teste que confere a tabela de `12e` e para não deixar entrada órfã.
  static const todos = <Icone>[
    voltar,
    microfone,
    teclado,
    enviar,
    mostrarSenha,
    ocultarSenha,
    maisOpcoes,
    editar,
    renomear,
    quitar,
    buscar,
    compartilhar,
    exportarDados,
    apagar,
    fechar,
    abrir,
    novaDivida,
    inicio,
    inicioAtivo,
    resumo,
    resumoAtivo,
    ajustes,
    ajustesAtivo,
    vencimento,
    lembretes,
    contatos,
    confirmado,
    abatido,
    cobrancaFalhou,
    pessoas,
    convidar,
    convitePendente,
    acompanhado,
    soLeitura,
    email,
    informacao,
    sairQuandoQuiser,
    conviteIndisponivel,
    notificacoes,
  ];
}
