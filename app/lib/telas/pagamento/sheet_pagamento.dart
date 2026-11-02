import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart';

import '../../dados/dinheiro.dart';
import '../../design/componentes/botoes.dart';
import '../../design/componentes/campos.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/formulario.dart';
import '../../design/componentes/sheet.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../../design/icones.dart';

/// O que o sheet devolve quando o usuário confirma.
class DadosDoPagamento {
  const DadosDoPagamento({required this.valorCentavos, required this.pagoEm, this.dividaId});

  final int valorCentavos;
  final DateTime pagoEm;

  /// Nulo aciona o padrão "mais antiga primeiro" (RN-081); preenchido, o valor vai inteiro
  /// para a dívida escolhida em `7c` (RN-085).
  final String? dividaId;
}

/// Sheet de pagamento — `1i` com uma dívida, `7c` com duas ou mais.
///
/// Com uma dívida, os atalhos são "Pagou tudo" e "Metade". Com duas ou mais, entra a linha
/// "Abater de:" com "Mais antiga primeiro" já selecionado — quem não quer pensar não precisa.
class SheetDePagamento extends StatefulWidget {
  const SheetDePagamento({
    required this.devedor,
    required this.hoje,
    required this.aoConfirmar,
    required this.aoEscolherData,
    this.dividaPreSelecionada,
    this.erroDoServidor,
    this.enviando = false,
    super.key,
  });

  final DetalheDoDevedor devedor;

  /// Injetado — a tela não lê o relógio (RN-061).
  final DateTime hoje;

  final ValueChanged<DadosDoPagamento> aoConfirmar;
  final Future<DateTime?> Function(DateTime atual, DateTime primeira, DateTime ultima)
  aoEscolherData;

  /// Pelo Téo: "Carlos pagou 100 do conserto" já chega com a dívida escolhida.
  final String? dividaPreSelecionada;

  final String? erroDoServidor;
  final bool enviando;

  @override
  State<SheetDePagamento> createState() => _SheetDePagamentoState();
}

class _SheetDePagamentoState extends State<SheetDePagamento> {
  final _valor = ControladorDeDinheiro();
  late DateTime _pagoEm = widget.hoje;
  late String? _dividaEscolhida = widget.dividaPreSelecionada;
  String? _erroLocal;

  List<DividaLida> get _abertas =>
      widget.devedor.dividas.where((d) => d.saldoCentavos > 0).toList();

  bool get _varias => _abertas.length > 1;

  int get _aberto => widget.devedor.totalAbertoCentavos;

  /// O teto do pagamento: o saldo da dívida escolhida, ou o total em aberto (RN-030, RN-084).
  ///
  /// A dívida pré-selecionada pelo Téo pode ter sido quitada nesse meio-tempo; nesse caso o
  /// teto volta a ser o total do devedor, em vez de estourar.
  int get _teto {
    final escolhida = _dividaEscolhida;
    if (escolhida == null) return _aberto;
    for (final divida in _abertas) {
      if (divida.id == escolhida) return divida.saldoCentavos;
    }
    return _aberto;
  }

  @override
  void initState() {
    super.initState();
    _valor.addListener(() {
      // O erro de valor some assim que o número volta a caber — este é o único erro que
      // reage enquanto digita, porque o próprio valor é a correção (`12d`).
      if (_erroLocal != null && _valor.centavos <= _teto) {
        setState(() => _erroLocal = null);
      }
    });
  }

  @override
  void dispose() {
    _valor.dispose();
    super.dispose();
  }

  void _confirmar() {
    final centavos = _valor.centavos;
    if (centavos <= 0) {
      setState(() => _erroLocal = 'Digite um valor maior que zero');
      return;
    }
    if (centavos > _teto) {
      setState(
        () => _erroLocal = 'Maior que os ${_formatarCurto(_teto)} em aberto — confere o valor?',
      );
      return;
    }
    setState(() => _erroLocal = null);
    widget.aoConfirmar(
      DadosDoPagamento(valorCentavos: centavos, pagoEm: _pagoEm, dividaId: _dividaEscolhida),
    );
  }

  Future<void> _escolherData() async {
    final escolhida = await widget.aoEscolherData(
      _pagoEm,
      DateTime(widget.hoje.year - 5),
      widget.hoje,
    );
    if (escolhida != null) setState(() => _pagoEm = escolhida);
  }

  @override
  Widget build(BuildContext context) {
    final primeiroNome = widget.devedor.nome.trim().split(' ').first;

    return SheetMeDeve(
      children: [
        Text('$primeiroNome pagou quanto?', style: Tipos.tituloTela),
        const SizedBox(height: Medidas.espaco16),
        if (statusDoTexto(widget.devedor.status) == StatusVisual.atrasada) ...[
          _FaixaDeAtraso(
            dias: widget.devedor.diasDeAtraso,
            faltamFormatado: compactarDinheiro(widget.devedor.totalAbertoFormatado),
          ),
          const SizedBox(height: Medidas.espaco16),
        ],
        ValorDoSheet(
          controlador: _valor,
          formatar: () => _valor.formatado,
          erro: _erroLocal ?? widget.erroDoServidor,
        ),
        const SizedBox(height: Medidas.espaco16),
        if (_varias) _abaterDe() else _atalhos(),
        const SizedBox(height: Medidas.espaco16),
        LinhaDeQuando(texto: _textoDaData(), aoTocar: _escolherData),
        const SizedBox(height: Medidas.espaco16),
        BotaoMeDeve.primario(
          rotulo: 'Confirmar pagamento',
          carregando: widget.enviando,
          aoTocar: _confirmar,
        ),
      ],
    );
  }

  /// `1i` — "Pagou tudo · R$ 450" e "Metade · R$ 225": os dois casos reais.
  Widget _atalhos() {
    final metade = _aberto ~/ 2;
    return Wrap(
      spacing: Medidas.espaco8,
      runSpacing: Medidas.espaco8,
      children: [
        ChipMeDeve(
          rotulo: 'Pagou tudo · ${_formatarCurto(_aberto)}',
          // Verde sempre: no desenho ele já está assim com o campo zerado (`1i`).
          enfase: true,
          selecionado: _valor.centavos == _aberto,
          aoTocar: () => setState(() => _valor.centavos = _aberto),
        ),
        if (metade > 0)
          ChipMeDeve(
            rotulo: 'Metade · ${_formatarCurto(metade)}',
            selecionado: _valor.centavos == metade,
            aoTocar: () => setState(() => _valor.centavos = metade),
          ),
      ],
    );
  }

  /// `7c` — a linha só aparece com 2+ dívidas abertas.
  Widget _abaterDe() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Abater de:', style: Tipos.rotuloDeAbater),
        const SizedBox(height: Medidas.espaco8),
        Wrap(
          spacing: Medidas.espaco8,
          runSpacing: Medidas.espaco8,
          children: [
            ChipMeDeve(
              rotulo: 'Mais antiga primeiro',
              selecionado: _dividaEscolhida == null,
              aoTocar: () => setState(() => _dividaEscolhida = null),
            ),
            for (final divida in _abertas)
              ChipMeDeve(
                rotulo: '${_tituloCurto(divida)} · ${_formatarCurto(divida.saldoCentavos)}',
                selecionado: _dividaEscolhida == divida.id,
                aoTocar: () => setState(() => _dividaEscolhida = divida.id),
              ),
          ],
        ),
      ],
    );
  }

  /// A observação inteira: cortada na primeira palavra, "Kit Moto" e "Kit Bike" viravam dois
  /// chips "Kit" iguais, e a pessoa abatia da dívida errada (prints de 29/10). Sem observação, a
  /// data do empréstimo é o que separa uma dívida da outra.
  String _tituloCurto(DividaLida divida) {
    final descricao = divida.descricao;
    if (descricao != null && descricao.isNotEmpty) return descricao;
    final dia = divida.emprestadoEm.day.toString().padLeft(2, '0');
    final mes = divida.emprestadoEm.month.toString().padLeft(2, '0');
    return 'Dívida de $dia/$mes';
  }

  String _textoDaData() {
    final dia = _pagoEm.day.toString().padLeft(2, '0');
    final mes = _pagoEm.month.toString().padLeft(2, '0');
    final ehHoje =
        _pagoEm.year == widget.hoje.year &&
        _pagoEm.month == widget.hoje.month &&
        _pagoEm.day == widget.hoje.day;
    return ehHoje ? 'Hoje, $dia/$mes' : '$dia/$mes/${_pagoEm.year}';
  }

  String _formatar(int centavos) {
    final controlador = ControladorDeDinheiro(centavos: centavos);
    final texto = controlador.formatado;
    controlador.dispose();
    return texto;
  }

  /// "R$ 450" — sem os centavos zerados, como nos chips do desenho.
  String _formatarCurto(int centavos) {
    final texto = _formatar(centavos);
    return texto.endsWith(',00') ? texto.substring(0, texto.length - 3) : texto;
  }
}

/// `1t` estado ATRASADO — a faixa que diz há quanto tempo e quanto falta.
///
/// Sem ela o modal de quem está atrasado fica idêntico ao de quem está em dia, e o desenho tem
/// os dois como estados diferentes da mesma tela.
class _FaixaDeAtraso extends StatelessWidget {
  const _FaixaDeAtraso({required this.dias, required this.faltamFormatado});

  final int dias;
  final String faltamFormatado;

  @override
  Widget build(BuildContext context) {
    final tempo = dias == 1 ? '1 dia de atraso' : '$dias dias de atraso';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.cores.containerVermelho,
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      child: Text(
        '$tempo · faltam $faltamFormatado',
        style: Tipos.statusDoCard.copyWith(color: context.cores.erro),
      ),
    );
  }
}

/// `1t` estado QUITADO — a celebração que aparece depois de confirmar o pagamento que zera.
///
/// O intersticial nunca interrompe este momento (RN-151).
class SheetDeQuitacao extends StatelessWidget {
  const SheetDeQuitacao({
    required this.nome,
    required this.valorQuitadoFormatado,
    required this.totalRecebidoFormatado,
    required this.aoAgradecer,
    super.key,
  });

  final String nome;

  /// "R$ 450" — o que faltava e acabou de entrar.
  final String valorQuitadoFormatado;

  /// "R$ 600" — o total recebido dessa pessoa.
  final String totalRecebidoFormatado;

  final VoidCallback aoAgradecer;

  @override
  Widget build(BuildContext context) {
    final primeiroNome = nome.trim().split(' ').first;
    return SheetMeDeve(
      alinhamento: CrossAxisAlignment.center,
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: context.cores.containerVerde, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Icon(Icones.confirmado.desenho, size: 34, color: context.cores.acao),
          ),
        ),
        const SizedBox(height: Medidas.espaco12),
        // `1t` — o card inteiro é centralizado, não só o círculo.
        Text('Dívida quitada!', style: Tipos.tituloTela, textAlign: TextAlign.center),
        const SizedBox(height: Medidas.espaco12),
        Text(
          '$primeiroNome quitou os $valorQuitadoFormatado que faltavam — '
          '$totalRecebidoFormatado recebidos no total. Que tal avisar que está tudo certo?',
          style: Tipos.avisoDeQuitacao,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: Medidas.espaco12),
        BotaoDeAgradecimento(aoTocar: aoAgradecer),
      ],
    );
  }
}

/// "Agradecer no WhatsApp" (`1t`): mesmo desenho do botão de cobrança, outro verbo.
class BotaoDeAgradecimento extends StatelessWidget {
  const BotaoDeAgradecimento({required this.aoTocar, super.key});

  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cores.superficie,
      borderRadius: Medidas.raioPillBorda,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioPill,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: Medidas.raioPillBorda,
          child: Container(
            height: Medidas.alturaBotaoWhatsApp,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16),
            decoration: BoxDecoration(
              borderRadius: Medidas.raioPillBorda,
              border: Border.all(color: context.cores.whatsapp, width: Medidas.bordaCampoFoco),
            ),
            alignment: Alignment.center,
            child: Text(
              'Agradecer no WhatsApp',
              style: Tipos.botaoWhatsApp.copyWith(color: context.cores.whatsapp),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}
