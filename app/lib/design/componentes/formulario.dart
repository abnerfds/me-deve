import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../dados/dinheiro.dart';
import 'botoes.dart';
import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import '../icones.dart';

/// Rótulo acima do campo (`27d`): 14/700 cinza; em `11d` ele cai para 13.
class RotuloDeCampo extends StatelessWidget {
  const RotuloDeCampo(this.texto, {this.paraEditar = false, super.key});

  final String texto;

  /// `11d` escreve o rótulo em 700; `1g`, em 600.
  final bool paraEditar;

  @override
  Widget build(BuildContext context) {
    // O rótulo é apoio, não conteúdo: `1g` e `11d` o escrevem no cinza secundário. Sem a cor
    // aqui ele herda o corpo do tema e sai quase preto, no mesmo tom do valor digitado.
    final base = Tipos.rotuloDeCampo.copyWith(color: context.cores.textoSecundario);
    // `11d` escreve o rótulo um ponto menor que o formulário: lá ele divide a linha com a ação
    // à direita, e o campo abaixo já é o dado.
    final estilo = paraEditar ? base.copyWith(fontSize: 13) : base;
    return Padding(
      // `27d` e `28a` colam o rótulo no campo com 7; `11d` respira 8.
      padding: EdgeInsets.only(bottom: paraEditar ? Medidas.espaco8 : 7),
      // Uma linha só, encolhendo se precisar: com o rótulo quebrando em duas, os dois campos de
      // data nasciam em alturas diferentes e o "×" de um flutuava na altura do rótulo do outro.
      // Rótulo é o que RN-180 manda encurtar quando falta largura.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(texto, style: estilo, maxLines: 1, softWrap: false),
      ),
    );
  }
}

/// A mensagem de erro embaixo do campo (`11b`).
///
/// Quando ela traz uma saída — "Esse e-mail já tem conta · Entrar", "Senha incorreta · Esqueci
/// minha senha" —, a parte depois do `·` vem sublinhada, e leva a algum lugar quando a tela diz
/// para onde. O texto é do servidor; o que é decisão de tela é o destaque e o toque.
class ErroDeCampo extends StatelessWidget {
  const ErroDeCampo(this.mensagem, {this.aoTocarNaSaida, super.key});

  final String mensagem;
  final VoidCallback? aoTocarNaSaida;

  static const _separador = ' · ';

  /// `11b` — a mensagem é recuada 4 à direita, alinhada com o texto **dentro** do campo, e não
  /// com a borda dele.
  static const _recuo = EdgeInsets.only(left: Medidas.espaco4);

  @override
  Widget build(BuildContext context) {
    final corte = mensagem.indexOf(_separador);
    if (corte == -1) {
      return Padding(
        padding: _recuo,
        child: Text(mensagem, style: Tipos.erroDeCampo.copyWith(color: context.cores.erro)),
      );
    }

    final antes = mensagem.substring(0, corte + _separador.length);
    final saida = mensagem.substring(corte + _separador.length);
    final texto = Text.rich(
      TextSpan(
        style: Tipos.erroDeCampo.copyWith(color: context.cores.erro),
        children: [
          TextSpan(text: antes),
          TextSpan(
            text: saida,
            style: const TextStyle(decoration: TextDecoration.underline),
          ),
        ],
      ),
    );

    if (aoTocarNaSaida == null) return Padding(padding: _recuo, child: texto);
    return Padding(
      padding: _recuo,
      child: Semantics(
        container: true,
        button: true,
        label: mensagem,
        excludeSemantics: true,
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.espaco8,
          child: InkWell(onTap: aoTocarNaSaida, child: texto),
        ),
      ),
    );
  }
}

/// O padding do campo em `1g` e o de `11d`, que é um pouco mais baixo.
const _padraoDoFormulario = EdgeInsets.symmetric(horizontal: 16, vertical: 18);
const _padraoDeEdicao = EdgeInsets.symmetric(horizontal: 16, vertical: 14);

/// A observação aberta de `27d`, que nasce com três linhas.
const _padraoCompacto = EdgeInsets.symmetric(horizontal: 14, vertical: 12);

/// `7a` — o cartão da pessoa reconhecida, com o avatar de 32 dentro.
const _padraoDestacado = EdgeInsets.symmetric(horizontal: 16, vertical: 13);

/// O campo de data, que `27d` desenha com 52 de altura. Quem fecha os 48dp de alvo na fonte
/// "Pequeno" do Android é o piso de altura do conteúdo, e não este padding.
const _padraoDaData = EdgeInsets.symmetric(horizontal: 14, vertical: 16.5);

/// `27d` — o campo de dinheiro é mais alto que os outros: 64 contra 56.
const _padraoDoDinheiro = EdgeInsets.symmetric(horizontal: 16, vertical: 16);

/// `11d` — as caixas de dentro da linha de pagamento: menores que as do formulário, porque
/// vivem dentro de outra moldura.
const _padraoDaLinha = EdgeInsets.symmetric(horizontal: 10, vertical: 9);
const _raioDaLinha = 12.0;

/// Moldura de campo do formulário (`27d`): raio 16 e borda 1,5 — cinza em repouso, verde no
/// foco, vermelha no erro, com a mensagem 13/700 logo abaixo (`11b`).
class MolduraDeCampo extends StatelessWidget {
  const MolduraDeCampo({
    required this.child,
    required this.focado,
    this.erro,
    this.erroSoNaBorda,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    this.raio = Medidas.raioCampo,
    super.key,
  });

  final Widget child;
  final bool focado;
  final String? erro;

  /// Pinta a borda de erro **sem** a mensagem embaixo: quem a escreve é o campo de data, que
  /// precisa dela fora do `Stack` onde o "×" se centra.
  final String? erroSoNaBorda;
  final EdgeInsets padding;

  /// `11d` — a caixa dentro da linha de pagamento é 12, não os 16 do formulário.
  final double raio;

  @override
  Widget build(BuildContext context) {
    final temErro = erro != null || erroSoNaBorda != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(raio),
            border: Border.all(
              color: temErro
                  ? context.cores.erro
                  : focado
                  ? context.cores.acao
                  : context.cores.borda,
              // `27d` traça 1,5 no campo em foco também: a borda que engrossa empurrava o
              // conteúdo meio ponto para dentro a cada foco.
              width: Medidas.bordaCampoRepouso,
            ),
          ),
          child: child,
        ),
        // `11b` — a mensagem fica 8 abaixo do campo.
        if (erro != null) ...[const SizedBox(height: Medidas.espaco8), ErroDeCampo(erro!)],
      ],
    );
  }
}

/// Campo de texto do formulário de `1g`.
class CampoDeTexto extends StatefulWidget {
  const CampoDeTexto({
    required this.rotulo,
    required this.controlador,
    required this.dica,
    this.erro,
    this.acaoLateral,
    this.autoFoco = false,
    this.capitalizacao = TextCapitalization.sentences,
    this.maximoDeCaracteres,
    this.paraEditar = false,
    this.linhas = 1,
    this.aoEnviar,
    this.compacto = false,
    this.prefixo,
    this.destacado = false,
    super.key,
  });

  final String rotulo;
  final TextEditingController controlador;
  final String dica;
  final String? erro;

  /// O botão "Contatos" de `1g`, ao lado do campo de nome.
  final Widget? acaoLateral;

  final bool autoFoco;
  final TextCapitalization capitalizacao;
  final int? maximoDeCaracteres;

  /// Em `11d` os três campos têm o mesmo desenho: 17/600 e padding 14/16.
  final bool paraEditar;

  /// O que a tecla de confirmação do teclado faz. Nulo deixa o teclado com "próximo".
  final VoidCallback? aoEnviar;

  /// Quantas linhas o campo abre. Uma em quase todo lugar; a observação nasce com mais, porque
  /// "reforma inteira da casa, material e mão de obra" numa linha só termina em reticências — e
  /// o que a pessoa escreveu deixa de ser legível justamente para ela (`27d`, `28a`).
  final int linhas;

  /// A observação aberta de `7a`: 16 em vez de 17, e padding 15/14 como o das datas.
  final bool compacto;

  /// O avatar de `7a`, antes do nome reconhecido.
  final Widget? prefixo;

  /// `7a` — o nome casou com quem já deve: borda verde, 600 e padding 13/16, como o cartão do
  /// desenho. Continua sendo o mesmo campo: trocá-lo por um cartão fechava o teclado no meio
  /// do nome, e "Carlos" não deixava chegar a "Carlos Eduardo".
  final bool destacado;

  @override
  State<CampoDeTexto> createState() => _CampoDeTextoState();
}

class _CampoDeTextoState extends State<CampoDeTexto> {
  final _foco = FocusNode();

  /// Segura o campo quando a ação lateral entra ou sai: sem ela o `TextField` seria remontado
  /// em outro pai, e o teclado fecharia no meio da digitação.
  final _moldura = GlobalKey();

  @override
  void initState() {
    super.initState();
    _foco.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.paraEditar
        ? Tipos.valorDeCampoEditar
        : widget.compacto
        ? Tipos.observacaoDeCampo
        : Tipos.valorDeCampo;
    final estilo = widget.destacado ? base.copyWith(fontWeight: FontWeight.w600) : base;
    final prefixo = widget.prefixo;
    final campo = MolduraDeCampo(
      key: _moldura,
      focado: _foco.hasFocus || widget.destacado,
      erro: widget.erro,
      padding: widget.destacado
          ? _padraoDestacado
          : widget.paraEditar
          ? _padraoDeEdicao
          : widget.compacto
          ? _padraoCompacto
          : _padraoDoFormulario,
      child: TextField(
        controller: widget.controlador,
        focusNode: _foco,
        autofocus: widget.autoFoco,
        textCapitalization: widget.capitalizacao,
        maxLength: widget.maximoDeCaracteres,
        minLines: widget.linhas,
        maxLines: widget.linhas,
        textInputAction: widget.aoEnviar == null ? null : TextInputAction.search,
        // Com o avatar de 32 o campo fica mais alto que a linha; o nome vai ao meio, como no
        // cartão de `7a`.
        textAlignVertical: prefixo == null ? null : TextAlignVertical.center,
        onSubmitted: widget.aoEnviar == null ? null : (_) => widget.aoEnviar!(),
        style: estilo,
        cursorColor: context.cores.acao,
        decoration: InputDecoration(
          hintText: widget.dica,
          // A dica é o campo vazio falando: peso normal, para não competir com o que a pessoa
          // escreveu — que em `27d` sai em 700.
          hintStyle: estilo.copyWith(color: context.cores.dica, fontWeight: FontWeight.w400),
          // 4, e não os 8 do desenho: o próprio `InputDecorator` põe 4 entre o ícone e o texto.
          prefixIcon: prefixo == null
              ? null
              : Padding(padding: const EdgeInsets.only(right: 4), child: prefixo),
          prefixIconConstraints: const BoxConstraints(),
          border: InputBorder.none,
          isDense: true,
          counterText: '',
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RotuloDeCampo(widget.rotulo, paraEditar: widget.paraEditar),
        if (widget.acaoLateral == null)
          campo
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: campo),
              const SizedBox(width: 10),
              widget.acaoLateral!,
            ],
          ),
      ],
    );
  }
}

/// Campo de dinheiro: 26/800 em `27d`, 24/800 em `28a`, teclado numérico e centavos em cinza.
///
/// Digita-se em centavos e a máscara monta o valor — é o que evita o usuário se perder com
/// vírgula e ponto, e o que garante que nada vire `double` no caminho (RN-020).
class CampoDeDinheiro extends StatefulWidget {
  const CampoDeDinheiro({
    required this.controlador,
    this.rotulo,
    this.erro,
    this.autoFoco = false,
    this.paraEditar = false,
    this.naLinha = false,
    this.naNovaDivida = false,
    super.key,
  });

  /// Nulo na linha de pagamento de `11d`: ali a caixa vive dentro de um bloco que já se explica.
  final String? rotulo;
  final ControladorDeDinheiro controlador;
  final String? erro;
  final bool autoFoco;

  /// Em `11d` o valor não é o herói da tela: sai 17/600, igual aos outros dois campos.
  final bool paraEditar;

  /// `11d` — dentro da linha de pagamento a caixa encolhe: raio 12, padding 9/10, valor 16/800.
  final bool naLinha;

  /// `27d` — o dinheiro é o dado da tela: 26/800 com os centavos a 17 em cinza, na mesma linha.
  final bool naNovaDivida;

  @override
  State<CampoDeDinheiro> createState() => _CampoDeDinheiroState();
}

class _CampoDeDinheiroState extends State<CampoDeDinheiro> {
  final _foco = FocusNode();

  @override
  void initState() {
    super.initState();
    _foco.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _foco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.rotulo != null) RotuloDeCampo(widget.rotulo!, paraEditar: widget.paraEditar),
        MolduraDeCampo(
          focado: _foco.hasFocus,
          erro: widget.erro,
          padding: widget.naLinha
              ? _padraoDaLinha
              : widget.paraEditar
              ? _padraoDeEdicao
              : widget.naNovaDivida
              ? _padraoDoDinheiro
              : _padraoDoFormulario,
          raio: widget.naLinha ? _raioDaLinha : Medidas.raioCampo,
          child: Stack(
            // Centrado: o piso de toque abaixo é mais alto que a linha de texto, e alinhado ao
            // topo ele deixava 6dp mortos embaixo do dinheiro — o texto ficava 3dp acima da
            // data ao lado, que centra o seu.
            alignment: Alignment.centerLeft,
            children: [
              // O piso do alvo de toque, só onde ele falta: dentro da linha de `11d` a caixa
              // do valor fechava em 42dp — 39 na fonte "Pequeno" do Android —, e é nela que se
              // corrige o pagamento. O campo de data ao lado tem o mesmo piso.
              if (widget.naLinha)
                SizedBox(
                  height:
                      Medidas.alvoMinimo - _padraoDaLinha.vertical - 2 * Medidas.bordaCampoRepouso,
                ),
              // O texto de verdade fica invisível por cima; embaixo, a versão com os centavos
              // em cinza. Assim o cursor e a seleção continuam sendo os do `TextField`.
              //
              // O `ValueListenableBuilder` é o que faz a versão pintada acompanhar cada tecla:
              // sem ele, o `TextField` se redesenha sozinho e o valor visível fica congelado.
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: widget.controlador,
                builder: (context, _, __) => _valorPintado(),
              ),
              TextField(
                controller: widget.controlador,
                focusNode: _foco,
                autofocus: widget.autoFoco,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: _estiloDoValor.copyWith(color: Colors.transparent),
                // Sem cursor, como no campo de valor do sheet (`1i`/`7c`): o campo guarda os
                // dígitos crus (`45000`) e quem aparece é o texto formatado (`R$ 450,00`), de
                // largura diferente — o caret pousava no meio do número. `1g` e `11d` desenham
                // este campo sem caret nenhum; o traço verde é dos campos de texto comuns.
                showCursor: false,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  TextStyle get _estiloDoValor => widget.naLinha
      ? Tipos.valorNaLinha
      : widget.paraEditar
      ? Tipos.dinheiroDeCampoEditar
      : widget.naNovaDivida
      ? Tipos.dinheiroDeNovaDivida
      : Tipos.valorDigitado;

  /// Os centavos: rebaixados e em cinza em quase toda parte, inteiros no campo grande de `11d`.
  TextStyle get _estiloDosCentavos {
    if (widget.paraEditar && !widget.naLinha) return _estiloDoValor;
    // `27d` — 17 em cinza contra os 26 do valor, o par exato do desenho.
    if (widget.naNovaDivida) {
      // RN-181 — 60% do valor, a mesma proporção do resto do app. `27d` escreve 17 sobre 26
      // (65%), e uma regra que muda de tela em tela deixa de ser regra.
      return _estiloDoValor.copyWith(
        fontSize: Tipos.dinheiroDeNovaDivida.fontSize! * 0.6,
        color: context.cores.textoSecundario,
      );
    }
    return _estiloDoValor.copyWith(color: context.cores.dica, fontWeight: FontWeight.w600);
  }

  Widget _valorPintado() {
    final texto = widget.controlador.formatado;
    final virgula = texto.lastIndexOf(',');
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: texto.substring(0, virgula), style: _estiloDoValor),
          TextSpan(text: texto.substring(virgula), style: _estiloDosCentavos),
        ],
      ),
      // Dinheiro nunca quebra de linha: partido em duas, "R$ 999.999,99" vira dois números
      // (RN-181). Quem cede aqui é o tamanho, escolhido pelo desenho de cada tela.
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.visible,
    );
  }
}

/// Guarda o valor em **centavos inteiros** e expõe a forma escrita (RN-020).
class ControladorDeDinheiro extends TextEditingController {
  ControladorDeDinheiro({int centavos = 0}) : super(text: centavos == 0 ? '' : '$centavos');

  /// O que o usuário digitou, sempre em centavos. Nunca `double`.
  int get centavos => int.tryParse(text) ?? _centavosDoTextoLongo(text);

  /// Mais dígitos do que cabe num `int` de 64 bits.
  ///
  /// `int.tryParse` devolve nulo, e cair no zero fazia o campo desenhar "R$ 0,00" enquanto a
  /// pessoa ainda digitava. O valor vira o teto do que a API aceita (RN-021) — que é o que ela
  /// vai recusar de qualquer jeito, com a mensagem certa embaixo do campo.
  static int _centavosDoTextoLongo(String texto) {
    // Texto que não é número vira zero; número comprido demais vira o teto.
    final soDigitos = texto.isNotEmpty && RegExp(r'^[0-9]+$').hasMatch(texto);
    return soDigitos ? _tetoDeValor : 0;
  }

  /// `docs/regras-de-negocio.md`, RN-021: R$ 999.999,99.
  static const _tetoDeValor = 99999999;

  set centavos(int valor) => text = valor == 0 ? '' : '$valor';

  /// "R$ 450,00" — o que a tela desenha.
  String get formatado => formatarDinheiro(centavos);
}

/// Campo que abre um seletor em vez de teclado — as duas datas de `1g`.
class CampoDeData extends StatelessWidget {
  const CampoDeData({
    required this.texto,
    required this.aoTocar,
    this.rotulo,
    this.vazio = false,
    this.erro,
    this.paraEditar = false,
    this.naLinha = false,
    this.aoLimpar,
    super.key,
  });

  /// Nulo na linha de pagamento de `11d`.
  final String? rotulo;

  /// "Hoje, 27/08" ou "Escolher data".
  final String texto;

  final VoidCallback aoTocar;

  /// Sem data escolhida, o texto é um convite em cinza.
  final bool vazio;

  final String? erro;

  /// Em `11d` a data tem o mesmo desenho dos outros campos: 17/600 e padding 14/16.
  final bool paraEditar;

  /// `11d` — dentro da linha de pagamento: raio 12, padding 9/10, data 14/600.
  final bool naLinha;

  /// Tira a data escolhida. Nulo quando não há o que tirar — um prazo posto por engano não
  /// tinha como sair, porque o campo só sabia trocar de data.
  final VoidCallback? aoLimpar;

  @override
  Widget build(BuildContext context) {
    // O estilo do texto e o piso da caixa saem do **mesmo** token: o piso usava o do formulário
    // mesmo dentro da linha de pagamento de `11d`, onde o texto é dois pontos menor.
    final estiloDaData = naLinha
        ? Tipos.dataNaLinha
        : (paraEditar ? Tipos.valorDeCampoEditar : Tipos.dataDeCampo);
    final padding = naLinha ? _padraoDaLinha : (paraEditar ? _padraoDeEdicao : _padraoDaData);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // O rótulo entra no `label` do campo logo abaixo; visível ao leitor de tela aqui, ele
        // seria lido duas vezes — "Quando emprestei" e depois "Quando emprestei: 02/06/2026".
        if (rotulo != null) ExcludeSemantics(child: RotuloDeCampo(rotulo!, paraEditar: paraEditar)),
        Stack(
          alignment: Alignment.centerRight,
          children: [
            Semantics(
              container: true,
              button: true,
              // Sem rótulo, o nó anuncia só o que está escrito: com a interpolação crua, a data
              // da linha de pagamento de `11d` era anunciada como "null: 10/07".
              // E a mensagem de erro entra no anúncio: ela é pintada **dentro** deste nó, que
              // esconde a semântica dos filhos — o leitor de tela lia "Vai pagar até:
              // 15/08/2026" e nada mais, e a pessoa tocava em Salvar sem saber por quê.
              label: [
                if (rotulo == null) texto else '$rotulo: $texto',
                if (erro != null) erro!,
              ].join(', '),
              excludeSemantics: true,
              // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o
              // TalkBack anuncia o botão e o duplo-toque não chama nada. É por isso que o "×"
              // fica **fora** deste nó: dentro, ele seria apagado junto.
              onTap: aoTocar,
              // `12d` — o anel de foco vale para todo componente que recebe foco.
              child: AnelDeFoco.aoRedorDe(
                raio: naLinha ? _raioDaLinha : Medidas.raioCampo,
                child: InkWell(
                  onTap: aoTocar,
                  borderRadius: BorderRadius.circular(naLinha ? _raioDaLinha : Medidas.raioCampo),
                  child: MolduraDeCampo(
                    focado: false,
                    // A mensagem fica **fora** do `Stack`: dentro, ela entrava na altura que o
                    // "×" usa para se centrar, e o glifo escorregava 18dp para baixo da borda
                    // do campo, por cima da primeira linha do erro.
                    erroSoNaBorda: erro,
                    padding: padding,
                    raio: naLinha ? _raioDaLinha : Medidas.raioCampo,
                    child: Padding(
                      // A faixa do "×" fica reservada: sem ela a data passava por baixo dele.
                      // A faixa do "×" é reservada **sempre** que o campo pode ganhar um, e não
                      // só quando ele está lá: as duas datas de `27d` são gêmeas, e com larguras
                      // úteis diferentes uma encolhia o texto e a outra não — dois tamanhos na
                      // mesma linha. São 20: o glifo de 16 fica no meio do alvo de 48, ou seja
                      // a 16 da borda, e 4 de folga bastam.
                      padding: EdgeInsets.only(right: naLinha ? 0 : 20),
                      // Dois pisos, e vale o maior. O primeiro é a linha de texto **cheia**: o
                      // `FittedBox` encolhe o que está escrito, e sem ele a caixa encolhia
                      // junto. O segundo é o alvo de toque — o campo inteiro é um botão, e
                      // `1u` não abre exceção para o que está dentro de uma linha.
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: math.max(
                            MediaQuery.textScalerOf(
                              context,
                            ).scale(estiloDaData.fontSize! * (estiloDaData.height ?? 1.3)),
                            Medidas.alvoMinimo - padding.vertical - 2 * Medidas.bordaCampoRepouso,
                          ),
                        ),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            texto,
                            style: estiloDaData.copyWith(
                              // Vazio, o campo é estado e não dado: um peso abaixo, no
                              // cinza secundário de `27d`.
                              color: vazio ? context.cores.textoSecundario : context.cores.texto,
                              fontWeight: vazio ? FontWeight.w600 : null,
                            ),
                            maxLines: 1,
                            softWrap: false,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (aoLimpar != null)
              // Sem folga à direita: o alvo tem 48 com o glifo de 16 no meio, então o "×" já
              // nasce a 16 da borda do campo — com 10 a mais, ele andava para o meio da caixa.
              _TirarAData(aoTocar: aoLimpar!),
          ],
        ),
        // `11b` — a mensagem fica 8 abaixo do campo, e por fora do `Stack` do "×".
        if (erro != null) ...[const SizedBox(height: Medidas.espaco8), ErroDeCampo(erro!)],
      ],
    );
  }
}

/// Botão "Contatos" de `1g` — puxa o nome do telefone com um toque.
class BotaoDeContatos extends StatelessWidget {
  const BotaoDeContatos({required this.aoTocar, super.key});

  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Escolher dos contatos',
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      child: Material(
        color: context.cores.containerVerde,
        borderRadius: Medidas.raioCampoBorda,
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.raioCampo,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioCampoBorda,
            child: SizedBox(
              // `27d` — 72 fixos: o nome ocupa a linha inteira menos esta largura, e quem
              // trunca, se faltar espaço, é o nome — nunca o botão nem o valor (RN-180).
              width: 72,
              // A altura é a do campo ao lado, montada pela mesma conta: padding, borda e a
              // linha de texto **na escala do sistema**. Fixa em 56, ela batia num aparelho e
              // abria degrau em todos os outros — e os dois têm raio 16 e ficam encostados.
              height:
                  2 * _padraoDoFormulario.vertical / 2 +
                  2 * Medidas.bordaCampoRepouso +
                  MediaQuery.textScalerOf(
                    context,
                  ).scale(Tipos.valorDeCampo.fontSize! * Tipos.valorDeCampo.height!),
              // `min` e `FittedBox`: a altura é a do campo ao lado, que o desenho fixa, e com a
              // fonte grande do sistema o ícone mais o rótulo passavam dela. Encolher o conteúdo
              // é melhor que estourar a linha — e o alvo de toque continua o mesmo.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icones.contatos.desenho, size: 18, color: context.cores.acao),
                    const SizedBox(height: 3),
                    Text(
                      'Contatos',
                      style: Tipos.minimoForte.copyWith(
                        color: context.cores.acao,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `27d` — "VAI FICAR ASSIM": o que vai ser salvo, escrito em português antes de salvar.
///
/// A frase chega partida em três, e não como um texto com um trecho a procurar: o valor pode
/// aparecer duas vezes na mesma frase ("R$ 100 emprestados em 100 dias"), e um `split` cego
/// deixaria o negrito no lugar errado.
class PreviaDaDivida extends StatelessWidget {
  const PreviaDaDivida({required this.antes, required this.valor, required this.depois, super.key});

  /// "Construtora Horizonte te deve ".
  final String antes;

  /// "R$ 999.999,99" — o único trecho em negrito.
  final String valor;

  /// ", emprestados em 29/07/2025, sem prazo pra pagar."
  final String depois;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Vai ficar assim: $antes$valor$depois',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: context.cores.superficie,
          borderRadius: Medidas.raioCampoBorda,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'VAI FICAR ASSIM',
              style: Tipos.rotuloDoGrupo.copyWith(color: context.cores.textoSecundario),
            ),
            const SizedBox(height: 3),
            Text.rich(
              style: Tipos.fraseDaPrevia.copyWith(color: context.cores.textoSecundario),
              TextSpan(
                children: [
                  TextSpan(text: antes),
                  TextSpan(
                    text: valor,
                    style: Tipos.fraseDaPrevia.copyWith(
                      color: context.cores.texto,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(text: depois),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Caixa de aviso âmbar (`7a`). Âmbar é só aviso de verdade — nunca decoração.
class AvisoAmbar extends StatelessWidget {
  const AvisoAmbar({required this.texto, this.destaque, super.key});

  final String texto;

  /// Trecho em negrito no meio da frase — "R$ 450" em `7a`.
  final String? destaque;

  @override
  Widget build(BuildContext context) {
    final partes = destaque == null ? [texto] : texto.split(destaque!);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.cores.containerAviso,
        borderRadius: Medidas.raioCampoBorda,
      ),
      child: Row(
        children: [
          Transform.rotate(
            angle: 0.7853981633974483,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: context.cores.aviso,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(width: Medidas.espaco8),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: Tipos.avisoAmbar,
                children: [
                  TextSpan(text: partes.first),
                  if (destaque != null) ...[
                    TextSpan(
                      text: destaque,
                      style: Tipos.avisoAmbar.copyWith(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: partes.length > 1 ? partes[1] : ''),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cabeçalho de tela com seta e título (`27d`, `27e`, `28a`).
///
/// Uma medida só: disco de 40, 14 até o título e título 20/800, com o círculo puxado 8 para fora
/// do padding. Os três artboards mais novos desenham exatamente isto, e o app tinha duas
/// montagens diferentes para a mesma peça. O círculo é branco quando o fundo da tela é o cinza
/// `#F8F9FA`.
class CabecalhoDeTela extends StatelessWidget {
  const CabecalhoDeTela({
    required this.titulo,
    required this.aoVoltar,
    this.circuloBranco = false,
    super.key,
  });

  final String titulo;
  final VoidCallback aoVoltar;

  /// O disco acompanha o fundo da tela: `superficie` sobre o cinza de `27e`, e o apoio sobre o
  /// branco das telas de formulário — nas duas, ele precisa aparecer contra o que está atrás.
  final bool circuloBranco;

  @override
  Widget build(BuildContext context) {
    final linha = Row(
      children: [
        Semantics(
          container: true,
          button: true,
          label: Icones.voltar.nome,
          excludeSemantics: true,
          // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
          // anuncia o botão e o duplo-toque não chama nada.
          onTap: aoVoltar,
          // `12d` — o anel de foco vale para todo componente que recebe foco.
          child: AnelDeFoco.aoRedorDe(
            raio: Medidas.alvoMinimo / 2,
            child: InkResponse(
              onTap: aoVoltar,
              radius: Medidas.alvoMinimo / 2,
              // `27d` e `27e` desenham o mesmo cabeçalho: disco de 40 e título 20/800, com 14
              // entre eles. A **área** de toque continua nos 48 de `1u` — encolher o círculo
              // não encolhe o dedo.
              child: SizedBox(
                width: Medidas.alvoMinimo,
                height: Medidas.alvoMinimo,
                child: Center(
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: circuloBranco
                          ? context.cores.superficie
                          : context.cores.superficieApoio,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(Icones.voltar.desenho, size: 20, color: context.cores.texto),
                  ),
                ),
              ),
            ),
          ),
        ),
        // 10, e não 14: o disco de 40 está centrado numa caixa de 48, e os 4 que sobram do
        // lado direito já são parte da folga que o desenho mede até o título.
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            titulo,
            style: Tipos.tituloSecao,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    // O disco tem 40 e a área de toque, 48: os 4 que sobram de cada lado saem para fora do
    // padding da tela, e não para dentro. Na vertical quem resolve é a tela, com 4 a menos de
    // padding no topo e 4 a menos de respiro embaixo: um `Transform` mexeria só no desenho, e
    // a linha continuaria medindo 48 e empurrando tudo o que vem abaixo.
    return Transform.translate(offset: const Offset(-4, 0), child: linha);
  }
}

/// O "×" que tira a data escolhida, dentro do próprio campo.
///
/// O desenho não o mostra porque desenha o campo já preenchido, mas sem ele um prazo posto por
/// engano fica para sempre: `11d` só sabia trocar uma data por outra.
class _TirarAData extends StatelessWidget {
  const _TirarAData({required this.aoTocar});

  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    // A caixa **mede** os 48 do alvo. Com `OverflowBox` ela media 20 e só desenhava 48: o toque
    // para no que o pai mede, então o dedo acertava um quadrado de 20dp enquanto o TalkBack e o
    // gate liam 48. Aqui o "×" flutua sobre o campo num `Stack`, e crescer não empurra nada —
    // o que a data reserva à direita é que acompanha.
    return SizedBox(
      width: Medidas.alvoMinimo,
      height: Medidas.alvoMinimo,
      child: Semantics(
        container: true,
        button: true,
        label: 'Tirar a data',
        excludeSemantics: true,
        onTap: aoTocar,
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.alvoMinimo / 2,
          child: InkWell(
            onTap: aoTocar,
            customBorder: const CircleBorder(),
            // O glifo de 16 é centrado **por dentro** do alvo: um `Center` por fora afrouxa a
            // altura, e o nó de semântica volta a medir o tamanho do ícone.
            child: Center(
              child: Icon(Icones.fechar.desenho, size: 16, color: context.cores.textoSecundario),
            ),
          ),
        ),
      ),
    );
  }
}
