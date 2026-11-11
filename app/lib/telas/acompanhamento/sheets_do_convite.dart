import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/campos.dart';
import '../../design/componentes/sheet.dart';
import '../../design/cores.dart';
import '../../design/icones.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../../estado/avisos.dart';

/// O respiro das folhas do convite: `padding:12px 20px 24px` e `gap:16px` entre os blocos.
const _respiroDaFolha = EdgeInsets.fromLTRB(20, 12, 20, 24);
const _entreBlocos = Medidas.espaco16;

List<Widget> _espacados(List<Widget> blocos) => [
  for (final (indice, bloco) in blocos.indexed) ...[
    if (indice > 0) const SizedBox(height: _entreBlocos),
    bloco,
  ],
];

/// `47m` — a linha "também acompanha": até três nomes por extenso, na ordem do vínculo; do quarto
/// em diante, "e mais N". Os nomes já vêm entre aspas.
String _tambemAcompanha(List<String> outras) => switch (outras.length) {
  1 => 'Essa conta também acompanha ${outras[0]}, outra pessoa da sua lista.',
  2 => 'Essa conta também acompanha ${outras[0]} e ${outras[1]}, outras pessoas da sua lista.',
  3 =>
    'Essa conta também acompanha mais 3 pessoas da sua lista: ${outras[0]}, ${outras[1]} e '
        '${outras[2]}.',
  final n =>
    'Essa conta também acompanha mais $n pessoas da sua lista: ${outras[0]}, ${outras[1]}, '
        '${outras[2]} e mais ${n - 3}.',
};

/// O que o envio por e-mail devolveu para a folha.
enum ResultadoDoEnvio { enviado, esgotado, falhou }

/// `47c`/`47i` — convidar: a prévia do que a pessoa vai ver, e-mail ou link.
class SheetConvidar extends StatefulWidget {
  const SheetConvidar({
    required this.nomeDaPessoa,
    required this.nomeDaConta,
    required this.resumoDaPessoa,
    required this.aoEnviar,
    required this.aoCompartilhar,
    this.emailsEsgotados = false,
    this.avisoDePendente,
    super.key,
  });

  /// "Carlos do bar": como ela está na lista de quem emprestou.
  final String nomeDaPessoa;

  /// "Marina Alves": o que o outro lado vê no lugar do apelido.
  final String nomeDaConta;

  /// "2 dívidas · falta R$ 480,00".
  final String resumoDaPessoa;

  /// `47i` — o limite diário de convites por e-mail já foi atingido ao abrir.
  final bool emailsEsgotados;

  /// `47k` — já há um convite aberto, e enviar este o cancela (um por pessoa). A frase diz como
  /// ele foi e até quando valia.
  final String? avisoDePendente;

  final Future<ResultadoDoEnvio> Function(String email) aoEnviar;
  final Future<void> Function() aoCompartilhar;

  @override
  State<SheetConvidar> createState() => _SheetConvidarState();
}

class _SheetConvidarState extends State<SheetConvidar> {
  final _email = TextEditingController();
  late bool _esgotado = widget.emailsEsgotados;
  String? _erro;
  bool _enviando = false;
  bool _compartilhando = false;

  /// Só o formato: o endereço é digitado exato, sem busca nem sugestão (RN-187).
  static final _formato = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_enviando || _compartilhando) return;
    final email = _email.text.trim();
    if (!_formato.hasMatch(email)) {
      setState(() => _erro = 'Digite um e-mail válido');
      return;
    }
    setState(() {
      _erro = null;
      _enviando = true;
    });
    final resultado = await widget.aoEnviar(email);
    if (!mounted) return;
    setState(() {
      _enviando = false;
      // `47i` — atingido no envio: a faixa entra no lugar do campo, e o e-mail não vai.
      if (resultado == ResultadoDoEnvio.esgotado) _esgotado = true;
    });
  }

  Future<void> _compartilhar() async {
    setState(() => _compartilhando = true);
    await widget.aoCompartilhar();
    if (!mounted) return;
    setState(() => _compartilhando = false);
  }

  @override
  Widget build(BuildContext context) {
    final ocupado = _enviando || _compartilhando;
    return SheetMeDeve(
      padding: _respiroDaFolha,
      respiroDaAlca: _entreBlocos,
      // `47k` — com a faixa, a folha passa da tela e rola; o título fica.
      cabecalho: Padding(
        padding: const EdgeInsets.only(bottom: _entreBlocos),
        child: Text('Convidar ${widget.nomeDaPessoa} pra acompanhar', style: Tipos.tituloDoSheet),
      ),
      children: _espacados([
        if (widget.avisoDePendente case final aviso?)
          AvisoDoConvite(icone: Icones.convitePendente, texto: aviso),
        PreviaDoConvite(
          nomeDaPessoa: widget.nomeDaPessoa,
          nomeDaConta: widget.nomeDaConta,
          resumo: widget.resumoDaPessoa,
        ),
        if (_esgotado)
          const AvisoDoConvite(
            icone: Icones.convitePendente,
            texto:
                'Você chegou ao limite de convites por e-mail de hoje. Amanhã libera de novo. '
                'Pelo link, dá pra convidar agora.',
          )
        else
          CampoMeDeve(
            rotulo: 'E-mail de quem vai acompanhar',
            controlador: _email,
            erro: _erro,
            tipoDeTeclado: TextInputType.emailAddress,
            acaoDoTeclado: TextInputAction.send,
            formatadores: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
            aoEnviar: (_) => _enviar(),
          ),
        BotaoMeDeve.primario(
          rotulo: 'Enviar convite',
          icone: Icones.email.desenho,
          altura: 54,
          rotuloForte: true,
          carregando: _enviando,
          aoTocar: _esgotado || ocupado ? null : _enviar,
        ),
        const DivisorOu(),
        BotaoMeDeve.secundario(
          rotulo: 'Compartilhar link',
          icone: Icones.convidar.desenho,
          altura: 50,
          tamanhoDoRotulo: 16,
          carregando: _compartilhando,
          aoTocar: ocupado ? null : _compartilhar,
        ),
        Text(
          'O convite vale 7 dias e funciona uma vez. Quem aceitar passa a acompanhar todas as '
          'dívidas de ${widget.nomeDaPessoa}.',
          style: Tipos.legendaDoConvite.copyWith(color: context.cores.textoSecundario),
          textAlign: TextAlign.center,
        ),
      ]),
    );
  }
}

/// `47d` — a resposta única ao convite por e-mail: exista conta ou não (RN-187).
class SheetConviteEnviado extends StatelessWidget {
  const SheetConviteEnviado({required this.valeAte, required this.aoPronto, super.key});

  /// "16/11".
  final String valeAte;
  final VoidCallback aoPronto;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return SheetMeDeve(
      padding: _respiroDaFolha,
      respiroDaAlca: _entreBlocos,
      children: _espacados([
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: cores.containerVerde, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Icon(Icones.email.desenho, size: 28, color: cores.acao),
        ),
        Text('Convite enviado', style: Tipos.tituloDoConvite),
        Text(
          'Se o e-mail estiver certo, a pessoa recebe o link. Quando alguém aceitar, o nome da '
          'conta aparece aqui no detalhe.',
          style: Tipos.corpoLongo.copyWith(color: cores.textoSecundario),
        ),
        CaixaDoConvite(
          icone: Icones.convitePendente,
          texto: 'Vale até $valeAte. Depois disso, expira sozinho.',
        ),
        BotaoMeDeve.primario(rotulo: 'Pronto', altura: 54, rotuloForte: true, aoTocar: aoPronto),
      ]),
    );
  }
}

/// `47e` — o convite pendente: reenviar, convidar de outro jeito ou cancelar.
class SheetConvitePendente extends StatefulWidget {
  const SheetConvitePendente({
    required this.porEmail,
    required this.enviadoEm,
    required this.valeAte,
    required this.aoReenviar,
    required this.aoOutroJeito,
    required this.aoCancelar,
    this.emailsEsgotados = false,
    super.key,
  });

  final bool porEmail;

  /// "09/11" e "16/11".
  final String enviadoEm;
  final String valeAte;

  /// Reenviar por e-mail conta no limite diário (`47i`): atingido, o botão fica desligado.
  final bool emailsEsgotados;

  final Future<void> Function() aoReenviar;
  final VoidCallback aoOutroJeito;
  final Future<void> Function() aoCancelar;

  @override
  State<SheetConvitePendente> createState() => _SheetConvitePendenteState();
}

class _SheetConvitePendenteState extends State<SheetConvitePendente> {
  /// Uma ação por vez: dois reenvios seguidos gastam dois e-mails do dia, e o segundo token mata
  /// o primeiro (RN-188) — o link que a folha do sistema abre já chegaria morto.
  bool _ocupado = false;
  bool _reenviando = false;

  Future<void> _uma(Future<void> Function() acao, {bool reenvio = false}) async {
    if (_ocupado) return;
    setState(() {
      _ocupado = true;
      _reenviando = reenvio;
    });
    await acao();
    if (!mounted) return;
    setState(() => _ocupado = _reenviando = false);
  }

  @override
  Widget build(BuildContext context) {
    final SheetConvitePendente(:porEmail, :enviadoEm, :valeAte, :emailsEsgotados) = widget;
    final cores = context.cores;
    final legenda = Tipos.legendaDoConvite.copyWith(color: cores.textoSecundario);
    final reenviarDesligado = porEmail && emailsEsgotados;
    return SheetMeDeve(
      padding: _respiroDaFolha,
      respiroDaAlca: _entreBlocos,
      children: _espacados([
        Text('Convite pendente', style: Tipos.tituloDoSheet),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cores.superficieApoio,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              _ParDoConvite(rotulo: 'Como', valor: porEmail ? 'Por e-mail' : 'Por link'),
              const SizedBox(height: 6),
              _ParDoConvite(rotulo: 'Enviado em', valor: enviadoEm),
              const SizedBox(height: 6),
              _ParDoConvite(rotulo: 'Vale até', valor: valeAte),
            ],
          ),
        ),
        Text(
          'Ninguém aceitou ainda. Quando alguém aceitar, você vê o nome da conta.',
          style: Tipos.textoDaObservacao.copyWith(color: cores.textoSecundario),
        ),
        _ComLegenda(
          botao: BotaoMeDeve.secundario(
            rotulo: porEmail ? 'Reenviar o e-mail' : 'Compartilhar um link novo',
            icone: (porEmail ? Icones.email : Icones.convidar).desenho,
            altura: 50,
            tamanhoDoRotulo: 16,
            carregando: _reenviando,
            aoTocar: reenviarDesligado ? null : () => _uma(widget.aoReenviar, reenvio: true),
          ),
          legenda: reenviarDesligado
              ? 'Você chegou ao limite de convites por e-mail de hoje. Amanhã libera de novo. '
                    'Pelo link, dá pra convidar agora.'
              : porEmail
              ? 'Vai um link novo. O anterior para de funcionar, inclusive no e-mail que já foi. '
                    'A validade continua até $valeAte.'
              : 'Vai um link novo. O anterior para de funcionar, inclusive o que você já mandou. '
                    'A validade continua até $valeAte.',
          estilo: legenda,
        ),
        _ComLegenda(
          botao: BotaoMeDeve.secundario(
            rotulo: 'Convidar de outro jeito',
            icone: Icones.convidar.desenho,
            altura: 50,
            tamanhoDoRotulo: 16,
            aoTocar: _ocupado ? null : widget.aoOutroJeito,
          ),
          legenda: 'Outro e-mail ou link. Este convite é cancelado.',
          estilo: legenda,
        ),
        // O aviso de falha sobe acima daqui: por cima, ele engolia o toque em "Cancelar".
        ReservaDoAviso(
          child: Center(
            child: BotaoDeTexto(
              rotulo: 'Cancelar convite',
              cor: cores.destrutiva,
              aoTocar: () => _uma(widget.aoCancelar),
            ),
          ),
        ),
      ]),
    );
  }
}

/// `47f` — quem acompanha: a conta que aceitou, e como parar.
class SheetQuemAcompanha extends StatelessWidget {
  const SheetQuemAcompanha({
    required this.nomeDaConta,
    required this.desde,
    required this.nomeDaPessoa,
    required this.aoParar,
    required this.aoFechar,
    this.tambemAcompanha = const [],
    super.key,
  });

  final String nomeDaConta;

  /// "09/11".
  final String desde;

  /// "Carlos do bar".
  final String nomeDaPessoa;

  /// As outras pessoas da lista que a mesma conta acompanha.
  final List<String> tambemAcompanha;

  final VoidCallback aoParar;
  final VoidCallback aoFechar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final outras = [for (final nome in tambemAcompanha) '"$nome"'];
    return SheetMeDeve(
      padding: _respiroDaFolha,
      respiroDaAlca: _entreBlocos,
      children: _espacados([
        Text('Quem acompanha', style: Tipos.tituloDoSheet),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: cores.containerVerde,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: cores.containerVerde, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Text(
                    nomeDaConta.characters.first.toUpperCase(),
                    style: Tipos.nomeDaConta.copyWith(color: cores.acaoEscura),
                  ),
                ),
              ),
              const SizedBox(width: Medidas.espaco12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Conta que aceitou',
                      style: Tipos.minimoForte.copyWith(color: cores.acaoEscura),
                    ),
                    Text(nomeDaConta, style: Tipos.nomeDaConta.copyWith(color: cores.texto)),
                    Text(
                      'Acompanha desde $desde',
                      style: Tipos.apoioDoCartao.copyWith(color: cores.textoSecundario),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Text(
          'Essa conta vê as dívidas e os pagamentos que você anota pra "$nomeDaPessoa", '
          'inclusive as próximas. Não vê suas observações nem esse nome.',
          style: Tipos.textoDaObservacao.copyWith(color: cores.textoSecundario),
        ),
        if (outras.isNotEmpty)
          CaixaDoConvite(
            icone: Icones.informacao,
            texto: _tambemAcompanha(outras),
            contornada: true,
          ),
        const AvisoDoConvite(
          icone: Icones.informacao,
          texto:
              'Não reconhece esse nome? O link pode ter ido pra outra pessoa. Pare de '
              'compartilhar e faça um convite novo.',
        ),
        BotaoMeDeve.secundario(
          rotulo: 'Parar de compartilhar',
          altura: 50,
          tamanhoDoRotulo: 16,
          cor: cores.destrutiva,
          aoTocar: aoParar,
        ),
        Center(
          child: BotaoDeTexto(rotulo: 'Fechar', cor: cores.textoSecundario, aoTocar: aoFechar),
        ),
      ]),
    );
  }
}

/// `47c` — o cartão "O que a pessoa vai ver": o nome da conta no lugar do apelido, e a lista
/// do que ela vê e do que não vê.
class PreviaDoConvite extends StatelessWidget {
  const PreviaDoConvite({
    required this.nomeDaPessoa,
    required this.nomeDaConta,
    required this.resumo,
    super.key,
  });

  final String nomeDaPessoa;
  final String nomeDaConta;
  final String resumo;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final lista = Tipos.listaDaPrevia.copyWith(color: cores.textoDeApoio);
    Widget coluna(Icone icone, String titulo, Color cor, List<String> itens) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icone.desenho, size: 14, color: cor),
            const SizedBox(width: 4),
            Text(
              titulo,
              style: lista.copyWith(fontWeight: FontWeight.w800, color: cor),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(itens.join('\n'), style: lista),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: cores.divisor),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'O QUE A PESSOA VAI VER',
            style: Tipos.rotuloDoGrupo.copyWith(color: cores.textoSecundario),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: cores.fundo, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                // O avatar das listas (anel de 1,5), como o outro lado vai ver.
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: cores.contorno, width: Medidas.bordaCampoRepouso),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    nomeDaConta.characters.first.toUpperCase(),
                    style: Tipos.inicialDaLinha.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: cores.textoDeApoio,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nomeDaConta, style: Tipos.nomeFixo.copyWith(color: cores.texto)),
                      Text(
                        resumo,
                        style: Tipos.apoioDoCartao.copyWith(color: cores.textoSecundario),
                      ),
                    ],
                  ),
                ),
                Icon(Icones.soLeitura.desenho, size: 16, color: cores.textoSecundario),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: coluna(Icones.acompanhar, 'Vê', cores.acaoEscura, const [
                  'Valores, datas e prazos',
                  'Status e quanto falta',
                  'Cada pagamento',
                  'Dívidas que você anotar depois',
                ]),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: coluna(Icones.naoVe, 'Não vê', cores.textoSecundario, [
                  'Suas observações, como "Conserto do carro"',
                  'O nome "$nomeDaPessoa": aparece o seu nome',
                  'Seu e-mail',
                ]),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Quem aceitar só vê. Não anota, não muda e não apaga nada.',
            style: Tipos.listaDaPrevia.copyWith(
              fontWeight: FontWeight.w600,
              color: cores.textoSecundario,
            ),
          ),
        ],
      ),
    );
  }
}

/// `47c` — "ou" entre o e-mail e o link.
class DivisorOu extends StatelessWidget {
  const DivisorOu({super.key});

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    Widget fio() => Expanded(child: Container(height: 1, color: cores.divisor));
    return Row(
      children: [
        fio(),
        const SizedBox(width: Medidas.espaco12),
        Text('ou', style: Tipos.rotuloDoTotal.copyWith(color: cores.textoSecundario)),
        const SizedBox(width: Medidas.espaco12),
        fio(),
      ],
    );
  }
}

/// `47i`/`47f` — o aviso âmbar com ícone das folhas do convite.
class AvisoDoConvite extends StatelessWidget {
  const AvisoDoConvite({required this.icone, required this.texto, super.key});

  final Icone icone;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cores.containerAviso,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone.desenho, size: 20, color: cores.avisoEscura),
          const SizedBox(width: 10),
          Expanded(
            child: Text(texto, style: Tipos.avisoDoConvite.copyWith(color: cores.texto)),
          ),
        ],
      ),
    );
  }
}

/// `47d`/`47f` — a caixa neutra com ícone: cinza (`47d`) ou contornada (`47f`).
class CaixaDoConvite extends StatelessWidget {
  const CaixaDoConvite({
    required this.icone,
    required this.texto,
    this.contornada = false,
    super.key,
  });

  final Icone icone;
  final String texto;
  final bool contornada;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: contornada ? 10 : 12),
      decoration: BoxDecoration(
        color: contornada ? null : cores.superficieApoio,
        border: contornada ? Border.all(color: cores.divisor) : null,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icone.desenho, size: 18, color: cores.textoSecundario),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: contornada
                  ? Tipos.avisoDaConfirmacao.copyWith(color: cores.textoDeApoio)
                  : Tipos.avisoDoConvite.copyWith(color: cores.textoDeApoio),
            ),
          ),
        ],
      ),
    );
  }
}

class _ParDoConvite extends StatelessWidget {
  const _ParDoConvite({required this.rotulo, required this.valor});

  final String rotulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(rotulo, style: Tipos.textoDaObservacao.copyWith(color: cores.textoSecundario)),
        Text(
          valor,
          style: Tipos.textoDaObservacao.copyWith(fontWeight: FontWeight.w700, color: cores.texto),
        ),
      ],
    );
  }
}

class _ComLegenda extends StatelessWidget {
  const _ComLegenda({required this.botao, required this.legenda, required this.estilo});

  final Widget botao;
  final String legenda;
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        botao,
        const SizedBox(height: 6),
        Text(legenda, style: estilo, textAlign: TextAlign.center),
      ],
    );
  }
}
