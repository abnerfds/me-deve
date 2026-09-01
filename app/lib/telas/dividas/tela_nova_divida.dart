import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/formulario.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// Quem já deve, reconhecido enquanto o nome é digitado (`7a`).
/// A API nomeia o campo do valor de dois jeitos: `valor` nas regras de negócio e
/// `valor_centavos` quando o corpo nem chega a ser lido. Os dois apontam para o mesmo campo.
bool ehOValor(String? campo) => campo == 'valor' || campo == 'valor_centavos';

class DevedorReconhecido {
  const DevedorReconhecido({
    required this.id,
    required this.nome,
    required this.inicial,
    required this.status,
    required this.aviso,
    required this.destaqueDoAviso,
  });

  final String id;
  final String nome;
  final String inicial;
  final StatusVisual status;

  /// "O Carlos já te deve R$ 450 (conserto do carro, atrasada). A nova entra na lista dele."
  final String aviso;

  /// O trecho do aviso que vai em negrito.
  final String destaqueDoAviso;
}

/// O que o formulário devolve quando o usuário salva.
class DadosDaNovaDivida {
  const DadosDaNovaDivida({
    required this.nome,
    required this.valorCentavos,
    required this.emprestadoEm,
    this.venceEm,
    this.descricao,
  });

  final String nome;
  final int valorCentavos;
  final DateTime emprestadoEm;
  final DateTime? venceEm;
  final String? descricao;
}

/// `1g` — Nova dívida, e `7a` quando o nome digitado já existe.
///
/// São a mesma tela: ao reconhecer alguém que já deve, aparece o aviso âmbar, o campo de nome
/// vira o cartão da pessoa e o botão troca de "Salvar" para "Adicionar às dívidas do Carlos".
/// A observação é o 5º campo — colapsada num link quando vazia, aberta quando já tem conteúdo.
class TelaNovaDivida extends StatefulWidget {
  const TelaNovaDivida({
    required this.hoje,
    required this.aoSalvar,
    required this.aoVoltar,
    required this.aoEscolherContato,
    required this.aoEscolherData,
    this.aoNomeMudar,
    this.reconhecido,
    this.nomeInicial = '',
    this.descricaoInicial,
    this.erroDoServidor,
    this.campoComErro,
    this.enviando = false,
    super.key,
  });

  /// Injetado — o domínio não lê o relógio (RN-061), e a tela também não.
  final DateTime hoje;

  final ValueChanged<DadosDaNovaDivida> aoSalvar;
  final VoidCallback aoVoltar;
  final VoidCallback aoEscolherContato;

  /// Abre o seletor e devolve a data escolhida, ou `null` se o usuário desistir.
  final Future<DateTime?> Function(DateTime? atual, DateTime primeira, DateTime ultima)
  aoEscolherData;

  /// `7a` — preenchido quando o nome digitado casa com alguém que já deve.
  final DevedorReconhecido? reconhecido;

  /// Avisa a cada tecla no campo de nome, para o fluxo procurar quem já está na lista (`7a`).
  final ValueChanged<String>? aoNomeMudar;

  final String nomeInicial;

  /// Pelo Téo, a observação já chega preenchida e o campo nasce aberto (`7a`).
  final String? descricaoInicial;

  final String? erroDoServidor;
  final String? campoComErro;
  final bool enviando;

  @override
  State<TelaNovaDivida> createState() => _TelaNovaDividaState();
}

class _TelaNovaDividaState extends State<TelaNovaDivida> {
  late final _nome = TextEditingController(text: widget.nomeInicial);
  late final _descricao = TextEditingController(text: widget.descricaoInicial ?? '');
  final _valor = ControladorDeDinheiro();

  late DateTime _emprestadoEm = widget.hoje;
  DateTime? _venceEm;

  /// A observação nasce aberta quando já chega com conteúdo (`7a`).
  late bool _observacaoAberta = (widget.descricaoInicial ?? '').isNotEmpty;

  String? _erroDoNome;
  String? _erroDoValor;
  String? _erroDaData;

  @override
  void initState() {
    super.initState();
    // `7a` — quem digita um nome que já existe vê o aviso na hora, sem esperar o envio.
    _nome.addListener(_avisarONome);
  }

  void _avisarONome() => widget.aoNomeMudar?.call(_nome.text.trim());

  @override
  void didUpdateWidget(TelaNovaDivida anterior) {
    super.didUpdateWidget(anterior);
    if (widget.nomeInicial == anterior.nomeInicial) return;

    // O nome que veio da agenda entra **no campo**, sem recriar a tela. Trocar a `key` do lado
    // de fora destruía o `State` inteiro: valor, datas e observação já digitados sumiam sem
    // aviso quando a pessoa ia buscar o nome nos contatos.
    _nome.removeListener(_avisarONome);
    _nome.text = widget.nomeInicial;
    _nome.addListener(_avisarONome);
    // A busca de `7a` fica para depois deste quadro: `aoNomeMudar` mexe no estado de quem nos
    // desenhou, e chamá-la aqui seria `setState` durante o build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _avisarONome();
    });
  }

  @override
  void dispose() {
    _nome.dispose();
    _descricao.dispose();
    _valor.dispose();
    super.dispose();
  }

  void _enviar() {
    // `11b` — a validação acontece no envio, nunca enquanto digita.
    final nome = _nome.text.trim();
    final reconhecido = widget.reconhecido;
    final temNome = reconhecido != null || nome.isNotEmpty;

    setState(() {
      _erroDoNome = temNome ? null : 'Digite o nome de quem pegou emprestado';
      _erroDoValor = _valor.centavos > 0 ? null : 'Digite um valor maior que zero';
      _erroDaData = (_venceEm != null && _venceEm!.isBefore(_emprestadoEm))
          ? 'A data de pagamento não pode ser antes do empréstimo'
          : null;
    });
    if (_erroDoNome != null || _erroDoValor != null || _erroDaData != null) return;

    final observacao = _descricao.text.trim();
    widget.aoSalvar(
      DadosDaNovaDivida(
        nome: reconhecido?.nome ?? nome,
        valorCentavos: _valor.centavos,
        emprestadoEm: _emprestadoEm,
        venceEm: _venceEm,
        descricao: observacao.isEmpty ? null : observacao,
      ),
    );
  }

  Future<void> _escolherEmprestimo() async {
    final escolhida = await widget.aoEscolherData(
      _emprestadoEm,
      DateTime(widget.hoje.year - 5),
      widget.hoje,
    );
    if (escolhida != null) setState(() => _emprestadoEm = escolhida);
  }

  Future<void> _escolherVencimento() async {
    final escolhida = await widget.aoEscolherData(
      _venceEm,
      _emprestadoEm,
      DateTime(widget.hoje.year + 5),
    );
    if (escolhida != null) setState(() => _venceEm = escolhida);
  }

  @override
  Widget build(BuildContext context) {
    final reconhecido = widget.reconhecido;
    final erroDoServidor = widget.erroDoServidor;
    final campo = widget.campoComErro;

    return Scaffold(
      backgroundColor: context.cores.superficie,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CabecalhoDeTela(titulo: 'Nova dívida', aoVoltar: widget.aoVoltar),
              // `1g` respira 16 entre cabeçalho, campos e botão; `7a`, que ganhou o cartão da
              // pessoa e o aviso âmbar, aperta para 12 e cabe na mesma tela.
              SizedBox(height: reconhecido == null ? Medidas.espaco16 : Medidas.espaco12),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    if (reconhecido == null)
                      CampoDeTexto(
                        rotulo: 'Quem pegou emprestado?',
                        controlador: _nome,
                        dica: 'Nome',
                        erro: _erroDoNome ?? (campo == 'nome' ? erroDoServidor : null),
                        capitalizacao: TextCapitalization.words,
                        maximoDeCaracteres: 60,
                        acaoLateral: BotaoDeContatos(aoTocar: widget.aoEscolherContato),
                      )
                    else
                      _pessoaReconhecida(reconhecido),
                    if (reconhecido != null) ...[
                      const SizedBox(height: Medidas.espaco12),
                      AvisoAmbar(texto: reconhecido.aviso, destaque: reconhecido.destaqueDoAviso),
                    ],
                    const SizedBox(height: Medidas.espaco12),
                    CampoDeDinheiro(
                      rotulo: 'Quanto?',
                      controlador: _valor,
                      // `1g` abre com o valor em foco; em `7a` quem está em foco é o cartão da
                      // pessoa reconhecida, e o valor fica em repouso.
                      autoFoco: reconhecido == null,
                      erro: _erroDoValor ?? (ehOValor(campo) ? erroDoServidor : null),
                    ),
                    const SizedBox(height: Medidas.espaco12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: CampoDeData(
                            rotulo: 'Quando emprestou?',
                            texto: _textoDaData(_emprestadoEm),
                            aoTocar: _escolherEmprestimo,
                            erro: campo == 'emprestado_em' ? erroDoServidor : null,
                          ),
                        ),
                        const SizedBox(width: Medidas.espaco8),
                        Expanded(
                          child: CampoDeData(
                            rotulo: 'Vai pagar até',
                            sufixoOpcional: '(opcional)',
                            texto: _venceEm == null ? 'Escolher data' : _textoDaData(_venceEm!),
                            vazio: _venceEm == null,
                            aoTocar: _escolherVencimento,
                            erro: _erroDaData ?? (campo == 'vence_em' ? erroDoServidor : null),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: Medidas.espaco12),
                    if (_observacaoAberta)
                      CampoDeTexto(
                        rotulo: 'Observação',
                        controlador: _descricao,
                        dica: 'Conserto do carro',
                        maximoDeCaracteres: 120,
                        // Aberta, a observação tem o corpo das datas (16) e o mesmo padding
                        // 15/14 — é uma linha de apoio, não um campo principal (`7a`).
                        compacto: true,
                        erro: campo == 'descricao' ? erroDoServidor : null,
                      )
                    else
                      _linkDaObservacao(),
                  ],
                ),
              ),
              SizedBox(height: reconhecido == null ? Medidas.espaco16 : Medidas.espaco12),
              BotaoMeDeve.primario(
                rotulo: reconhecido == null
                    ? 'Salvar'
                    : 'Adicionar às dívidas do ${_primeiroNome(reconhecido.nome)}',
                carregando: widget.enviando,
                aoTocar: _enviar,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pessoaReconhecida(DevedorReconhecido reconhecido) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const RotuloDeCampo('Quem pegou emprestado?'),
        MolduraDeCampo(
          focado: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Avatar(
                inicial: reconhecido.inicial,
                status: reconhecido.status,
                lado: 32,
                tamanhoDaInicial: 14,
              ),
              const SizedBox(width: Medidas.espaco8),
              Expanded(
                child: Text(
                  reconhecido.nome,
                  style: Tipos.valorDeCampo.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _linkDaObservacao() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        container: true,
        button: true,
        label: 'Adicionar observação',
        excludeSemantics: true,
        // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
        // anuncia o botão e o duplo-toque não chama nada.
        onTap: () => setState(() => _observacaoAberta = true),
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.espaco8,
          child: InkWell(
            onTap: () => setState(() => _observacaoAberta = true),
            // `1u` — 48 de alvo; o link continua com o mesmo corpo.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 12),
                child: Center(
                  widthFactor: 1,
                  child: Text('+ Adicionar observação', style: Tipos.linkDeFormulario),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// "Hoje, 27/08" quando é o dia corrente; senão "02/06/2026".
  String _textoDaData(DateTime data) {
    final dia = data.day.toString().padLeft(2, '0');
    final mes = data.month.toString().padLeft(2, '0');
    final mesmoDia =
        data.year == widget.hoje.year &&
        data.month == widget.hoje.month &&
        data.day == widget.hoje.day;
    return mesmoDia ? 'Hoje, $dia/$mes' : '$dia/$mes/${data.year}';
  }

  String _primeiroNome(String completo) => completo.trim().split(' ').first;
}
