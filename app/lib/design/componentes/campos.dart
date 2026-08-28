import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import '../icones.dart';

/// Campo da régua de `1u`.
///
/// Raio 16 · repouso borda 1,5 cinza · foco 2 verde · erro 2 vermelho, com a mensagem 13/700
/// logo abaixo. A mensagem aparece **no envio, nunca enquanto digita** (`11b`) — por isso o
/// erro é uma propriedade vinda de fora, e não uma validação interna do campo.
class CampoMeDeve extends StatefulWidget {
  const CampoMeDeve({
    required this.rotulo,
    required this.controlador,
    this.dica,
    this.erro,
    this.tipoDeTeclado,
    this.acaoDoTeclado,
    this.oculto = false,
    this.autoFoco = false,
    this.formatadores,
    this.aoEnviar,
    this.sufixo,
    this.capitalizacao = TextCapitalization.none,
    super.key,
  });

  final String rotulo;
  final TextEditingController controlador;
  final String? dica;

  /// Mensagem de `11b`. Nula em repouso.
  final String? erro;

  final TextInputType? tipoDeTeclado;
  final TextInputAction? acaoDoTeclado;
  final bool oculto;
  final bool autoFoco;
  final List<TextInputFormatter>? formatadores;
  final ValueChanged<String>? aoEnviar;
  final Widget? sufixo;
  final TextCapitalization capitalizacao;

  @override
  State<CampoMeDeve> createState() => _CampoMeDeveState();
}

class _CampoMeDeveState extends State<CampoMeDeve> {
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
    final temErro = widget.erro != null;
    final corDaBorda = temErro
        ? Cores.erro
        : _foco.hasFocus
            ? Cores.acao
            : Cores.borda;
    final larguraDaBorda = temErro || _foco.hasFocus
        ? Medidas.bordaCampoFoco
        : Medidas.bordaCampoRepouso;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.rotulo, style: Tipos.rotulo),
        const SizedBox(height: Medidas.espaco8),
        Container(
          decoration: BoxDecoration(
            color: Cores.superficie,
            borderRadius: Medidas.raioCampoBorda,
            border: Border.all(color: corDaBorda, width: larguraDaBorda),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: widget.controlador,
                  focusNode: _foco,
                  autofocus: widget.autoFoco,
                  obscureText: widget.oculto,
                  keyboardType: widget.tipoDeTeclado,
                  textInputAction: widget.acaoDoTeclado,
                  inputFormatters: widget.formatadores,
                  textCapitalization: widget.capitalizacao,
                  onSubmitted: widget.aoEnviar,
                  style: Tipos.botao,
                  cursorColor: Cores.acao,
                  decoration: InputDecoration(
                    hintText: widget.dica,
                    hintStyle: Tipos.botao.copyWith(color: Cores.dica),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: Medidas.espaco16,
                      vertical: Medidas.espaco16,
                    ),
                  ),
                ),
              ),
              if (widget.sufixo != null)
                Padding(
                  padding: const EdgeInsets.only(right: Medidas.espaco8),
                  child: widget.sufixo,
                ),
            ],
          ),
        ),
        if (temErro) ...[
          const SizedBox(height: Medidas.espaco8),
          Text(widget.erro!, style: Tipos.erroDeCampo),
        ],
      ],
    );
  }
}

/// Sufixo de senha — "Mostrar/ocultar senha" de `12e`, com alvo de 48dp.
class BotaoDeVisibilidade extends StatelessWidget {
  const BotaoDeVisibilidade({required this.oculto, required this.aoTocar, super.key});

  final bool oculto;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: oculto ? 'Mostrar senha' : 'Ocultar senha',
      child: InkResponse(
        onTap: aoTocar,
        radius: Medidas.alvoMinimo / 2,
        child: SizedBox(
          width: Medidas.alvoMinimo,
          height: Medidas.alvoMinimo,
          child: Icon(
            oculto ? Icones.mostrarSenha.desenho : Icones.ocultarSenha.desenho,
            size: 22,
            color: Cores.textoSecundario,
          ),
        ),
      ),
    );
  }
}

/// Chip pill de `1u`: 40dp visual, alvo de 48dp.
///
/// Selecionado: container verde com borda 2 verde. Repouso: superfície de apoio com borda
/// transparente da mesma espessura — sem isso o texto pula 2px ao selecionar.
class ChipMeDeve extends StatelessWidget {
  const ChipMeDeve({
    required this.rotulo,
    required this.selecionado,
    required this.aoTocar,
    super.key,
  });

  final String rotulo;
  final bool selecionado;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selecionado,
      label: rotulo,
      child: InkWell(
        onTap: aoTocar,
        borderRadius: Medidas.raioPillBorda,
        child: SizedBox(
          height: Medidas.alvoMinimo,
          child: Center(
            child: Container(
              height: Medidas.alturaChipVisual,
              padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selecionado ? Cores.containerVerde : Cores.superficieApoio,
                borderRadius: Medidas.raioPillBorda,
                border: Border.all(
                  color: selecionado ? Cores.acao : Colors.transparent,
                  width: Medidas.bordaChipSelecionado,
                ),
              ),
              child: Text(
                rotulo,
                style: Tipos.botaoSecundario.copyWith(
                  color: selecionado ? Cores.acaoEscura : Cores.texto,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Toggle de `1u` e `1l`: 52×30 visual, e a **linha inteira** (56dp) é o alvo.
class LinhaComToggle extends StatelessWidget {
  const LinhaComToggle({
    required this.titulo,
    required this.descricao,
    required this.ligado,
    required this.aoMudar,
    super.key,
  });

  final String titulo;
  final String descricao;
  final bool ligado;

  /// Nulo desabilita: trilha cinza-claro com pino de superfície (`1u`).
  final ValueChanged<bool>? aoMudar;

  @override
  Widget build(BuildContext context) {
    final desabilitado = aoMudar == null;
    return Semantics(
      toggled: ligado,
      label: '$titulo. $descricao',
      child: InkWell(
        onTap: desabilitado ? null : () => aoMudar!(!ligado),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Medidas.alturaLinhaDeAjuste),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Medidas.espaco8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo, style: Tipos.corpoForte),
                      const SizedBox(height: 2),
                      Text(descricao, style: Tipos.apoio),
                    ],
                  ),
                ),
                const SizedBox(width: Medidas.espaco16),
                _Trilho(ligado: ligado, desabilitado: desabilitado),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Trilho extends StatelessWidget {
  const _Trilho({required this.ligado, required this.desabilitado});

  final bool ligado;
  final bool desabilitado;

  @override
  Widget build(BuildContext context) {
    final corDoTrilho = desabilitado
        ? Cores.divisor
        : ligado
            ? Cores.acao
            : Cores.borda;
    final corDoPino = desabilitado ? Cores.superficieApoio : Cores.branco;

    return Container(
      width: Medidas.larguraToggle,
      height: Medidas.alturaToggle,
      decoration: BoxDecoration(color: corDoTrilho, borderRadius: Medidas.raioPillBorda),
      child: AnimatedAlign(
        duration: Tempos.trocaDeAba,
        alignment: ligado ? Alignment.centerRight : Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(color: corDoPino, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}
