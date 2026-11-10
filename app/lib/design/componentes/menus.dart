import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'botoes.dart';
import 'cartoes.dart';
import 'formulario.dart';
import 'sheet.dart';

/// Um item do menu "⋯" (`4e`): ícone em caixa de 36 com raio 12, título e subtítulo.
class ItemDeMenu {
  const ItemDeMenu({
    required this.titulo,
    required this.descricao,
    required this.icone,
    required this.aoTocar,
    this.destrutivo = false,
    this.neutro = false,
  });

  final String titulo;

  /// A linha de baixo: "valor, datas e observação", "não tem volta"…
  final String descricao;

  final IconData icone;
  final VoidCallback aoTocar;

  /// Vermelho no título e na caixa do ícone — só para o que não tem volta.
  final bool destrutivo;

  /// Caixa de ícone cinza, para ações que não são a ação principal (`Compartilhar histórico`).
  final bool neutro;
}

/// O menu "⋯" do detalhe (`4e`).
///
/// Abre pelo botão do canto do topo em `1h`. É onde vivem editar, quitar, compartilhar e
/// apagar — o buraco que o fluxo original não cobria.
class MenuDoDevedor extends StatelessWidget {
  const MenuDoDevedor({
    required this.nome,
    required this.inicial,
    required this.resumo,
    required this.status,
    required this.itens,
    super.key,
  });

  final String nome;
  final String inicial;

  /// "deve R$ 450,00".
  final String resumo;

  final StatusVisual status;
  final List<ItemDeMenu> itens;

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
      children: [
        Container(
          padding: const EdgeInsets.only(bottom: Medidas.espaco12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: context.cores.superficieApoio)),
          ),
          child: Row(
            children: [
              Avatar(inicial: inicial, status: status, lado: 40, foraDaLista: true),
              const SizedBox(width: Medidas.espaco12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nome,
                      style: Tipos.nomeNoMenu,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      resumo,
                      style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // `4e` — 4 entre os blocos do sheet. Cada linha já tem 15 de padding próprio; o gap é o
        // que separa o cabeçalho da pessoa das opções sem abrir um vão.
        for (var i = 0; i < itens.length; i++) ...[
          const SizedBox(height: Medidas.espaco4),
          _LinhaDeMenu(item: itens[i], comLinhaAcima: i > 0),
        ],
      ],
    );
  }
}

class _LinhaDeMenu extends StatelessWidget {
  const _LinhaDeMenu({required this.item, required this.comLinhaAcima});

  final ItemDeMenu item;
  final bool comLinhaAcima;

  @override
  Widget build(BuildContext context) {
    final corDaCaixa = item.destrutivo
        ? context.cores.containerVermelho
        : item.neutro
        ? context.cores.superficieApoio
        : context.cores.containerVerde;
    final corDoIcone = item.destrutivo
        ? context.cores.erro
        : item.neutro
        ? context.cores.textoSecundario
        : context.cores.acao;

    return Semantics(
      container: true,
      button: true,
      label: '${item.titulo}. ${item.descricao}',
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o item e o duplo-toque não chama nada.
      onTap: item.aoTocar,
      excludeSemantics: true,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco8,
        child: InkWell(
          onTap: item.aoTocar,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 15),
            decoration: comLinhaAcima
                ? BoxDecoration(
                    border: Border(top: BorderSide(color: context.cores.fundo)),
                  )
                : null,
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: corDaCaixa,
                    borderRadius: BorderRadius.circular(Medidas.raioApoio),
                  ),
                  alignment: Alignment.center,
                  child: Icon(item.icone, size: 18, color: corDoIcone),
                ),
                const SizedBox(width: Medidas.espaco12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.titulo,
                        style: item.destrutivo
                            ? Tipos.itemDeMenu.copyWith(
                                color: context.cores.erro,
                                fontWeight: FontWeight.w700,
                              )
                            : Tipos.itemDeMenu,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        item.descricao,
                        style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A confirmação destrutiva padrão do app (`4c`, `9c`).
///
/// Duas regras que valem em todo lugar: a mensagem **nomeia o que se perde**, e o botão leva o
/// **verbo** — "Apagar dívida", nunca "OK". Ação sem volta não usa "Desfazer" (RN-123).
class ConfirmacaoDestrutiva extends StatelessWidget {
  const ConfirmacaoDestrutiva({
    required this.titulo,
    required this.mensagem,
    required this.rotuloDaAcao,
    required this.aoConfirmar,
    required this.aoCancelar,
    this.enviando = false,
    super.key,
  });

  final String titulo;

  /// "Isso apaga a dívida de R$ 380 da Ana e o histórico dela. Não dá pra desfazer."
  final String mensagem;

  /// Sempre com o verbo.
  final String rotuloDaAcao;

  final VoidCallback aoConfirmar;
  final VoidCallback aoCancelar;
  final bool enviando;

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      children: [
        Text(titulo, style: Tipos.tituloTela),
        const SizedBox(height: Medidas.espaco12),
        Text(mensagem, style: Tipos.corpoLongo),
        const SizedBox(height: Medidas.espaco24),
        BotaoMeDeve.destrutivo(rotulo: rotuloDaAcao, carregando: enviando, aoTocar: aoConfirmar),
        const SizedBox(height: Medidas.espaco8),
        Center(
          child: BotaoDeTexto(
            rotulo: 'Cancelar',
            cor: context.cores.textoSecundario,
            aoTocar: aoCancelar,
          ),
        ),
      ],
    );
  }
}

/// Para onde a dívida vai (`11d`, "Trocar").
///
/// Lista só quem já existe: criar pessoa a partir daqui abriria um segundo caminho de criação,
/// com validações próprias, para o mesmo dado que `1g` já cria.
class SheetDeEscolhaDePessoa extends StatelessWidget {
  const SheetDeEscolhaDePessoa({required this.pessoas, required this.aoEscolher, super.key});

  final List<DevedorNaLista> pessoas;
  final ValueChanged<DevedorNaLista> aoEscolher;

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
      children: [
        Text('Passar esta dívida para quem?', style: Tipos.tituloDoSheet),
        const SizedBox(height: Medidas.espaco4),
        Text(
          pessoas.isEmpty
              ? 'Você ainda não tem outra pessoa para receber esta dívida.'
              : 'Ela vai inteira, com os pagamentos já registrados.',
          style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
        ),
        const SizedBox(height: Medidas.espaco16),
        for (final pessoa in pessoas) ...[
          _PessoaDoSheet(pessoa: pessoa, aoTocar: () => aoEscolher(pessoa)),
          const SizedBox(height: Medidas.espaco4),
        ],
      ],
    );
  }
}

class _PessoaDoSheet extends StatelessWidget {
  const _PessoaDoSheet({required this.pessoa, required this.aoTocar});

  final DevedorNaLista pessoa;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: '${pessoa.nome}, ${pessoa.saldoFormatado}',
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco12,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: BorderRadius.circular(Medidas.espaco12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Medidas.espaco8),
            child: Row(
              children: [
                Avatar(
                  inicial: pessoa.inicial,
                  status: statusDoTexto(pessoa.status),
                  lado: 40,
                  foraDaLista: true,
                ),
                const SizedBox(width: Medidas.espaco12),
                Expanded(
                  child: Text(
                    pessoa.nome,
                    style: Tipos.nomeNoMenu,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(pessoa.saldoFormatado, style: Tipos.minimo),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `4e` — "Renomear pessoa" (RN-112).
///
/// Um campo só, com o nome que já existe dentro dele: corrigir "Carlos" para "Carlos Silva" é a
/// razão de a tela existir, e obrigar a digitar tudo de novo seria trabalho sem motivo.
class SheetDeRenomear extends StatefulWidget {
  const SheetDeRenomear({
    required this.nomeAtual,
    required this.inicial,
    required this.status,
    required this.aoConfirmar,
    super.key,
  });

  final String nomeAtual;
  final String inicial;
  final StatusVisual status;
  final ValueChanged<String> aoConfirmar;

  @override
  State<SheetDeRenomear> createState() => _SheetDeRenomearState();
}

class _SheetDeRenomearState extends State<SheetDeRenomear> {
  late final _nome = TextEditingController(text: widget.nomeAtual);
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _confirmar() {
    final novo = _nome.text.trim();
    if (novo.isEmpty) {
      setState(() => _erro = 'Digite o nome da pessoa');
      return;
    }
    widget.aoConfirmar(novo);
  }

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
      children: [
        Row(
          children: [
            Avatar(inicial: widget.inicial, status: widget.status, lado: 40, foraDaLista: true),
            const SizedBox(width: Medidas.espaco12),
            Expanded(child: Text('Renomear pessoa', style: Tipos.tituloDoSheet)),
          ],
        ),
        const SizedBox(height: Medidas.espaco4),
        Text(
          'O nome novo vale para todas as dívidas dela.',
          style: Tipos.minimo.copyWith(color: context.cores.textoSecundario),
        ),
        const SizedBox(height: Medidas.espaco16),
        CampoDeTexto(
          rotulo: 'Nome',
          controlador: _nome,
          dica: 'Carlos Silva',
          autoFoco: true,
          maximoDeCaracteres: 60,
          erro: _erro,
        ),
        const SizedBox(height: Medidas.espaco16),
        BotaoMeDeve.primario(rotulo: 'Salvar nome', aoTocar: _confirmar),
      ],
    );
  }
}
