import 'package:flutter/material.dart';

import '../../dados/dinheiro.dart';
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

  /// "Carlos já te deve R$ 450 (conserto do carro, atrasada). A nova entra na mesma lista."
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

/// `27d` — Nova dívida, e `7a` quando o nome digitado já existe.
///
/// São a mesma tela: ao reconhecer alguém que já deve, aparece o aviso âmbar, o campo de nome
/// vira o cartão da pessoa e o botão troca de "Salvar" para "Adicionar às dívidas de Carlos".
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

  String? _erroDoNome;
  String? _erroDoValor;
  String? _erroDaData;

  @override
  void initState() {
    super.initState();
    // `7a` — quem digita um nome que já existe vê o aviso na hora, sem esperar o envio.
    _nome.addListener(_avisarONome);
    // `27d` — "VAI FICAR ASSIM" acompanha o que está sendo digitado. Sem estes dois, a frase
    // só apareceria no quadro seguinte a alguma **outra** mudança de estado, e a tela ficava
    // prometendo um resumo que não chegava.
    _nome.addListener(_repintarAPrevia);
    _valor.addListener(_repintarAPrevia);
  }

  void _avisarONome() => widget.aoNomeMudar?.call(_nome.text.trim());

  void _repintarAPrevia() => setState(() {});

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
    // `27d` abre 16 entre um campo e o próximo; `7a`, que ganhou o cartão da pessoa e o aviso
    // âmbar, aperta para 12 — a mesma conta do respiro do cabeçalho e do botão, logo abaixo.
    final respiro = SizedBox(height: reconhecido == null ? Medidas.espaco16 : Medidas.espaco12);

    return Scaffold(
      // `27d` desenha a tela sobre o fundo, com o cartão da prévia em `superficie`. Ao
      // contrário, os dois se confundiam e a prévia sumia dentro da página.
      backgroundColor: context.cores.fundo,
      body: SafeArea(
        child: Padding(
          // `27d` — 14 no topo e 18 no pé no artboard, com 18 entre o cabeçalho e o primeiro
          // campo. O topo entra como 10 e o respiro como 14 porque a linha do cabeçalho mede 48
          // para o alvo de toque, e os 4 que sobram de cada lado do disco de 40 já contam.
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CabecalhoDeTela(
                titulo: 'Nova dívida',
                aoVoltar: widget.aoVoltar,
                circuloBranco: true,
              ),
              // `1g` respira 16 entre cabeçalho, campos e botão; `7a`, que ganhou o cartão da
              // pessoa e o aviso âmbar, aperta para 12 e cabe na mesma tela.
              // 14, e não 18: a linha do cabeçalho mede 48 por causa do alvo de toque, e os 4
              // que sobram abaixo do disco já contam como respiro.
              SizedBox(height: reconhecido == null ? 14 : Medidas.espaco8),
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
                    respiro,
                    CampoDeDinheiro(
                      rotulo: 'Quanto emprestei?',
                      controlador: _valor,
                      // `27d` — 26/800 com os centavos a 17 em cinza: é o dado da tela.
                      naNovaDivida: true,
                      // `1g` abre com o valor em foco; em `7a` quem está em foco é o cartão da
                      // pessoa reconhecida, e o valor fica em repouso.
                      autoFoco: reconhecido == null,
                      erro: _erroDoValor ?? (ehOValor(campo) ? erroDoServidor : null),
                    ),
                    respiro,
                    Row(
                      // Alinhadas pelo **topo**: pela base, o campo sem erro descia até a altura da
                      // mensagem do outro — 42dp de desalinho no caminho mais comum das duas
                      // telas. O que fazia as molduras nascerem tortas era o rótulo quebrando em
                      // duas linhas, e quem resolve isso é o rótulo, que agora encolhe.
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: CampoDeData(
                            rotulo: 'Quando emprestei',
                            texto: _textoDaData(_emprestadoEm),
                            aoTocar: _escolherEmprestimo,
                            erro: campo == 'emprestado_em' ? erroDoServidor : null,
                          ),
                        ),
                        const SizedBox(width: Medidas.espaco12),
                        Expanded(
                          child: CampoDeData(
                            rotulo: 'Vai pagar até',
                            // `27d` — vazio, o campo já diz o que significa estar vazio: "Sem
                            // prazo" é o estado, e não um convite a escolher data.
                            texto: _venceEm == null ? 'Sem prazo' : _textoDaData(_venceEm!),
                            vazio: _venceEm == null,
                            aoTocar: _escolherVencimento,
                            // Um prazo posto por engano precisa ter volta: o campo só sabia
                            // trocar de data, e cancelar o seletor mantém a que estava.
                            aoLimpar: _venceEm == null
                                ? null
                                : () => setState(() => _venceEm = null),
                            erro: _erroDaData ?? (campo == 'vence_em' ? erroDoServidor : null),
                          ),
                        ),
                      ],
                    ),
                    respiro,
                    // `1g` — a observação é o quinto campo, apresentado como os outros
                    // quatro. Era um link que abria a caixa; escondê-la fazia com que quase
                    // ninguém contasse para que o dinheiro foi.
                    CampoDeTexto(
                      rotulo: 'Observação',
                      controlador: _descricao,
                      dica: 'Pra que foi o dinheiro',
                      maximoDeCaracteres: 120,
                      compacto: true,
                      // `27d` — nasce com três linhas: numa só, "reforma inteira da casa,
                      // material e mão de obra" chega truncada ao banco.
                      linhas: 3,
                      erro: campo == 'descricao' ? erroDoServidor : null,
                    ),
                    if (_previa != null) ...[respiro, _previa!],
                  ],
                ),
              ),
              SizedBox(height: reconhecido == null ? 14 : Medidas.espaco12),
              BotaoMeDeve.primario(
                rotuloForte: true,
                rotulo: reconhecido == null
                    ? 'Salvar dívida'
                    // "de", e não "do": o app não sabe o gênero de quem deve — "do Ana" saía
                    // para toda mulher (o mesmo cuidado do aviso de `7a`, RN-011).
                    : 'Adicionar às dívidas de ${_primeiroNome(reconhecido.nome)}',
                carregando: widget.enviando,
                aoTocar: _enviar,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// `27d` — "VAI FICAR ASSIM", só quando já há o que resumir.
  ///
  /// Com o formulário em branco a frase diria "te deve R$ 0,00, emprestados hoje" — um resumo
  /// de nada, ocupando a altura que os campos precisam enquanto se digita.
  PreviaDaDivida? get _previa {
    final nome = widget.reconhecido?.nome ?? _nome.text.trim();
    if (nome.isEmpty || _valor.centavos <= 0) return null;
    return PreviaDaDivida(
      antes: '$nome te deve ',
      valor: formatarDinheiro(_valor.centavos),
      depois:
          ', emprestados ${_quando(_emprestadoEm)}, '
          '${_venceEm == null ? 'sem prazo pra pagar' : 'pra pagar até ${_comoData(_venceEm!)}'}.',
    );
  }

  /// "hoje" ou "em 29/07/2025" — a data como ela cabe no meio de uma frase.
  String _quando(DateTime data) {
    final texto = _textoDaData(data);
    return texto.startsWith('Hoje') ? 'hoje' : 'em $texto';
  }

  /// A data sem o "Hoje," do campo: no fim da frase quem manda é o dia.
  String _comoData(DateTime data) => _textoDaData(data).replaceFirst('Hoje, ', '');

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
