import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import '../icones.dart';

/// Rótulo acima do campo (`1g`): 13/600 cinza, com o "(opcional)" em peso normal.
class RotuloDeCampo extends StatelessWidget {
  const RotuloDeCampo(this.texto, {this.sufixoOpcional, super.key});

  final String texto;

  /// "(opcional)" em `1g` — mesma linha, peso 400 para não competir com o rótulo.
  final String? sufixoOpcional;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          style: Tipos.rotuloDeCampo,
          children: [
            TextSpan(text: texto),
            if (sufixoOpcional != null)
              TextSpan(
                text: ' $sufixoOpcional',
                style: Tipos.rotuloDeCampo.copyWith(fontWeight: FontWeight.w400),
              ),
          ],
        ),
      ),
    );
  }
}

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
                  ? Cores.erro
                  : focado
                      ? Cores.acao
                      : Cores.borda,
              width: temErro || focado
                  ? Medidas.bordaCampoFoco
                  : Medidas.bordaCampoRepouso,
            ),
          ),
          child: child,
        ),
        if (temErro) ...[
          const SizedBox(height: 6),
          Text(erro!, style: Tipos.erroDeCampo),
        ],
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
    final campo = MolduraDeCampo(
      focado: _foco.hasFocus,
      erro: widget.erro,
      child: TextField(
        controller: widget.controlador,
        focusNode: _foco,
        autofocus: widget.autoFoco,
        textCapitalization: widget.capitalizacao,
        maxLength: widget.maximoDeCaracteres,
        style: Tipos.valorDeCampo,
        cursorColor: Cores.acao,
        decoration: InputDecoration(
          hintText: widget.dica,
          hintStyle: Tipos.valorDeCampo.copyWith(color: Cores.dica),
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
        RotuloDeCampo(widget.rotulo, sufixoOpcional: widget.sufixoOpcional),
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
    required this.rotulo,
    required this.controlador,
    this.erro,
    this.autoFoco = false,
    super.key,
  });

  final String rotulo;
  final ControladorDeDinheiro controlador;
  final String? erro;
  final bool autoFoco;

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
        RotuloDeCampo(widget.rotulo),
        MolduraDeCampo(
          focado: _foco.hasFocus,
          erro: widget.erro,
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
                style: Tipos.valorDigitado.copyWith(color: Colors.transparent),
                cursorColor: Cores.acao,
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

  Widget _valorPintado() {
    final texto = widget.controlador.formatado;
    final virgula = texto.lastIndexOf(',');
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: texto.substring(0, virgula), style: Tipos.valorDigitado),
          TextSpan(
            text: texto.substring(virgula),
            style: Tipos.valorDigitado.copyWith(
              color: Cores.dica,
              fontWeight: FontWeight.w600,
            ),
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
  int get centavos => int.tryParse(text) ?? 0;

  set centavos(int valor) => text = valor == 0 ? '' : '$valor';

  /// "R$ 450,00" — o que a tela desenha.
  String get formatado {
    final total = centavos;
    final inteiros = total ~/ 100;
    final resto = total % 100;
    final comPontos = inteiros.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+$)'),
          (m) => '${m[1]}.',
        );
    return 'R\$ $comPontos,${resto.toString().padLeft(2, '0')}';
  }
}

/// Campo que abre um seletor em vez de teclado — as duas datas de `1g`.
class CampoDeData extends StatelessWidget {
  const CampoDeData({
    required this.rotulo,
    required this.texto,
    required this.aoTocar,
    this.vazio = false,
    this.erro,
    this.sufixoOpcional,
    super.key,
  });

  final String rotulo;

  /// "Hoje, 27/08" ou "Escolher data".
  final String texto;

  final VoidCallback aoTocar;

  /// Sem data escolhida, o texto é um convite em cinza.
  final bool vazio;

  final String? erro;
  final String? sufixoOpcional;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RotuloDeCampo(rotulo, sufixoOpcional: sufixoOpcional),
        Semantics(
          container: true,
          button: true,
          label: '$rotulo: $texto',
          excludeSemantics: true,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioCampoBorda,
            child: MolduraDeCampo(
              focado: false,
              erro: erro,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
              child: Text(
                texto,
                style: Tipos.dataDeCampo.copyWith(
                  color: vazio ? Cores.dica : Cores.texto,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
      child: Material(
        color: Cores.containerVerde,
        borderRadius: Medidas.raioCampoBorda,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: Medidas.raioCampoBorda,
          child: SizedBox(
            width: 68,
            height: Medidas.alturaCampo,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icones.contatos.desenho, size: 18, color: Cores.acao),
                const SizedBox(height: 3),
                Text(
                  'Contatos',
                  style: Tipos.minimoForte.copyWith(color: Cores.acao),
                ),
              ],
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
      decoration: const BoxDecoration(
        color: Cores.containerAviso,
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
                color: Cores.aviso,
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
class CabecalhoDeTela extends StatelessWidget {
  const CabecalhoDeTela({required this.titulo, required this.aoVoltar, this.acao, super.key});

  final String titulo;
  final VoidCallback aoVoltar;

  /// O "⋯" de `1h`, por exemplo.
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Semantics(
          container: true,
          button: true,
          label: Icones.voltar.nome,
          excludeSemantics: true,
          child: InkResponse(
            onTap: aoVoltar,
            radius: Medidas.alvoMinimo / 2,
            child: Container(
              width: Medidas.alvoMinimo,
              height: Medidas.alvoMinimo,
              decoration: const BoxDecoration(
                color: Cores.superficieApoio,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(Icones.voltar.desenho, size: 20, color: Cores.texto),
            ),
          ),
        ),
        const SizedBox(width: Medidas.espaco12),
        Expanded(
          child: Text(
            titulo,
            style: Tipos.tituloTela,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (acao != null) acao!,
      ],
    );
  }
}
