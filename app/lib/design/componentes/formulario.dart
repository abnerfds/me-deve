import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../dados/dinheiro.dart';
import 'botoes.dart';
import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import '../icones.dart';

/// Rótulo acima do campo (`1g`): 13/600 cinza, com o "(opcional)" em peso normal.
class RotuloDeCampo extends StatelessWidget {
  const RotuloDeCampo(this.texto, {this.sufixoOpcional, this.paraEditar = false, super.key});

  final String texto;

  /// "(opcional)" em `1g` — mesma linha, peso 400 para não competir com o rótulo.
  final String? sufixoOpcional;

  /// `11d` escreve o rótulo em 700; `1g`, em 600.
  final bool paraEditar;

  @override
  Widget build(BuildContext context) {
    final estilo = paraEditar
        ? Tipos.rotuloDeCampo.copyWith(fontWeight: FontWeight.w700)
        : Tipos.rotuloDeCampo;
    return Padding(
      // `1g` cola o rótulo no campo com 6; `11d` respira 8.
      padding: EdgeInsets.only(bottom: paraEditar ? Medidas.espaco8 : 6),
      child: Text.rich(
        TextSpan(
          style: estilo,
          children: [
            TextSpan(text: texto),
            if (sufixoOpcional != null)
              TextSpan(
                text: ' $sufixoOpcional',
                style: estilo.copyWith(fontWeight: FontWeight.w400),
              ),
          ],
        ),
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
        child: Text(mensagem, style: Tipos.erroDeCampo),
      );
    }

    final antes = mensagem.substring(0, corte + _separador.length);
    final saida = mensagem.substring(corte + _separador.length);
    final texto = Text.rich(
      TextSpan(
        style: Tipos.erroDeCampo,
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
const _padraoDoFormulario = EdgeInsets.symmetric(horizontal: 16, vertical: 15);
const _padraoDeEdicao = EdgeInsets.symmetric(horizontal: 16, vertical: 14);

/// O das datas e o da observação aberta de `7a`.
const _padraoCompacto = EdgeInsets.symmetric(horizontal: 14, vertical: 15);

/// Moldura de campo do formulário (`1g`): raio 16, borda 1,5 cinza em repouso, 2 verde no foco,
/// 2 vermelha no erro — com a mensagem 13/700 logo abaixo (`11b`).
class MolduraDeCampo extends StatelessWidget {
  const MolduraDeCampo({
    required this.child,
    required this.focado,
    this.erro,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    super.key,
  });

  final Widget child;
  final bool focado;
  final String? erro;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final temErro = erro != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: Medidas.raioCampoBorda,
            border: Border.all(
              color: temErro
                  ? context.cores.erro
                  : focado
                  ? context.cores.acao
                  : context.cores.borda,
              width: temErro || focado ? Medidas.bordaCampoFoco : Medidas.bordaCampoRepouso,
            ),
          ),
          child: child,
        ),
        // `11b` — a mensagem fica 8 abaixo do campo.
        if (temErro) ...[const SizedBox(height: Medidas.espaco8), ErroDeCampo(erro!)],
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
    this.sufixoOpcional,
    this.acaoLateral,
    this.autoFoco = false,
    this.capitalizacao = TextCapitalization.sentences,
    this.maximoDeCaracteres,
    this.paraEditar = false,
    this.compacto = false,
    super.key,
  });

  final String rotulo;
  final TextEditingController controlador;
  final String dica;
  final String? erro;
  final String? sufixoOpcional;

  /// O botão "Contatos" de `1g`, ao lado do campo de nome.
  final Widget? acaoLateral;

  final bool autoFoco;
  final TextCapitalization capitalizacao;
  final int? maximoDeCaracteres;

  /// Em `11d` os três campos têm o mesmo desenho: 17/600 e padding 14/16.
  final bool paraEditar;

  /// A observação aberta de `7a`: 16 em vez de 17, e padding 15/14 como o das datas.
  final bool compacto;

  @override
  State<CampoDeTexto> createState() => _CampoDeTextoState();
}

class _CampoDeTextoState extends State<CampoDeTexto> {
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
    final estilo = widget.paraEditar
        ? Tipos.valorDeCampoEditar
        : widget.compacto
        ? Tipos.dataDeCampo
        : Tipos.valorDeCampo;
    final campo = MolduraDeCampo(
      focado: _foco.hasFocus,
      erro: widget.erro,
      padding: widget.paraEditar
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
        style: estilo,
        cursorColor: context.cores.acao,
        decoration: InputDecoration(
          hintText: widget.dica,
          hintStyle: estilo.copyWith(color: context.cores.dica),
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
        RotuloDeCampo(
          widget.rotulo,
          sufixoOpcional: widget.sufixoOpcional,
          paraEditar: widget.paraEditar,
        ),
        if (widget.acaoLateral == null)
          campo
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: campo),
              const SizedBox(width: Medidas.espaco8),
              widget.acaoLateral!,
            ],
          ),
      ],
    );
  }
}

/// Campo de dinheiro de `1g`: 24/800, teclado numérico, centavos em cinza.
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
    super.key,
  });

  /// Nulo na linha de pagamento de `11d`: ali a caixa vive dentro de um bloco que já se explica.
  final String? rotulo;
  final ControladorDeDinheiro controlador;
  final String? erro;
  final bool autoFoco;

  /// Em `11d` o valor não é o herói da tela: sai 17/600, igual aos outros dois campos.
  final bool paraEditar;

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
          padding: widget.paraEditar ? _padraoDeEdicao : _padraoDoFormulario,
          child: Stack(
            children: [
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

  TextStyle get _estiloDoValor =>
      widget.paraEditar ? Tipos.valorDeCampoEditar : Tipos.valorDigitado;

  Widget _valorPintado() {
    final texto = widget.controlador.formatado;
    final virgula = texto.lastIndexOf(',');
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: texto.substring(0, virgula), style: _estiloDoValor),
          TextSpan(
            text: texto.substring(virgula),
            // Em `11d` o valor é uma linha só, sem os centavos rebaixados de `1g`.
            style: widget.paraEditar
                ? _estiloDoValor
                : _estiloDoValor.copyWith(color: context.cores.dica, fontWeight: FontWeight.w600),
          ),
        ],
      ),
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
    this.sufixoOpcional,
    this.paraEditar = false,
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
  final String? sufixoOpcional;

  /// Em `11d` a data tem o mesmo desenho dos outros campos: 17/600 e padding 14/16.
  final bool paraEditar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (rotulo != null)
          RotuloDeCampo(rotulo!, sufixoOpcional: sufixoOpcional, paraEditar: paraEditar),
        Semantics(
          container: true,
          button: true,
          label: '$rotulo: $texto',
          excludeSemantics: true,
          // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
          // anuncia o botão e o duplo-toque não chama nada.
          onTap: aoTocar,
          // `12d` — o anel de foco vale para todo componente que recebe foco.
          child: AnelDeFoco.aoRedorDe(
            raio: Medidas.raioCampo,
            child: InkWell(
              onTap: aoTocar,
              borderRadius: Medidas.raioCampoBorda,
              child: MolduraDeCampo(
                focado: false,
                erro: erro,
                padding: paraEditar
                    ? _padraoDeEdicao
                    : const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                child: Text(
                  texto,
                  style: (paraEditar ? Tipos.valorDeCampoEditar : Tipos.dataDeCampo).copyWith(
                    color: vazio ? context.cores.dica : context.cores.texto,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ),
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
              width: 68,
              height: Medidas.alturaCampo,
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
                    Text('Contatos', style: Tipos.minimoForte.copyWith(color: context.cores.acao)),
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

/// Cabeçalho de tela com seta e título (`1g`, `11d`, `9a`).
///
/// Duas medidas no desenho: as telas de formulário (`1g`, `12b`) usam gap 12 e título 22/800;
/// as de dentro de um fluxo (`11c`, `11d`) usam gap 8, título 20/800 e puxam o círculo 8 para
/// fora do padding. E o círculo é branco quando o fundo da tela é o cinza `#F8F9FA`.
class CabecalhoDeTela extends StatelessWidget {
  const CabecalhoDeTela({
    required this.titulo,
    required this.aoVoltar,
    this.compacto = false,
    this.circuloBranco = false,
    super.key,
  });

  final String titulo;
  final VoidCallback aoVoltar;
  final bool compacto;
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
              child: Container(
                width: Medidas.alvoMinimo,
                height: Medidas.alvoMinimo,
                decoration: BoxDecoration(
                  color: circuloBranco ? context.cores.superficie : context.cores.superficieApoio,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(Icones.voltar.desenho, size: 20, color: context.cores.texto),
              ),
            ),
          ),
        ),
        SizedBox(width: compacto ? Medidas.espaco8 : Medidas.espaco12),
        Expanded(
          child: Text(
            titulo,
            style: compacto ? Tipos.tituloSecao : Tipos.tituloTela,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );

    // O `margin-left:-8` do desenho: o círculo encosta na margem da tela, e o título vem junto.
    if (!compacto) return linha;
    return Transform.translate(offset: const Offset(-8, 0), child: linha);
  }
}
