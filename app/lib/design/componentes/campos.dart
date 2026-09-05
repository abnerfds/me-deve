import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../cores.dart';
import 'botoes.dart';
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
        ? context.cores.erro
        : _foco.hasFocus
        ? context.cores.acao
        : context.cores.borda;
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
            color: context.cores.superficie,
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
                  cursorColor: context.cores.acao,
                  decoration: InputDecoration(
                    hintText: widget.dica,
                    hintStyle: Tipos.botao.copyWith(color: context.cores.dica),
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
          Text(widget.erro!, style: Tipos.erroDeCampo.copyWith(color: context.cores.erro)),
        ],
      ],
    );
  }
}

/// Sufixo de senha — "Mostrar/ocultar senha" de `12e`, com alvo de 48dp.
class BotaoDeVisibilidade extends StatelessWidget {
  const BotaoDeVisibilidade({required this.oculto, required this.aoTocar, this.cor, super.key});

  final bool oculto;
  final VoidCallback aoTocar;

  /// `#6B7570` no desenho de `9a` e dos passos do onboarding.
  /// Nulo herda a cor de dica do tema: um valor padrão de construtor tem que ser constante, e a
  /// paleta depende de qual pele está em uso.
  final Color? cor;

  @override
  Widget build(BuildContext context) {
    return AlvoDeToque(
      aoTocar: aoTocar,
      rotuloSemantico: oculto ? 'Mostrar senha' : 'Ocultar senha',
      child: Icon(
        oculto ? Icones.mostrarSenha.desenho : Icones.ocultarSenha.desenho,
        size: 22,
        color: cor,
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
    this.enfase = false,
    super.key,
  });

  final String rotulo;
  final bool selecionado;
  final VoidCallback aoTocar;

  /// Verde permanente, independente de escolha — é o caso de "Pagou tudo" em `1i`, que o
  /// desenho mostra verde mesmo com o campo zerado. Sem isso ele fica cinza como qualquer
  /// atalho, e a ação mais provável perde o destaque.
  final bool enfase;

  @override
  Widget build(BuildContext context) {
    final verde = selecionado || enfase;
    return Semantics(
      container: true,
      button: true,
      selected: selecionado,
      label: rotulo,
      // A ação fica no nó anunciado: sem ela o TalkBack lê o botão e o
      // duplo-toque não chama nada.
      onTap: aoTocar,
      // `excludeSemantics`: sem ele o `InkWell` publica um segundo nó tocável dentro deste, e o
      // TalkBack lê o mesmo chip duas vezes — um deles mudo.
      excludeSemantics: true,
      // `12d` — o anel de foco vale para o chip como vale para o botão.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioPill,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: Medidas.raioPillBorda,
          child: SizedBox(
            height: Medidas.alvoMinimo,
            // Os dois `widthFactor: 1` são o que faz o chip ter a largura do texto. Num `Wrap` o
            // filho recebe a largura toda como máximo; um `Center` sem fator a ocupa inteira, e um
            // `Container` com `alignment` também — era por isso que os dois atalhos de `1i`
            // empilhavam em largura total em vez de ficar lado a lado. O desenho é `flex-wrap`
            // com `align-self:flex-start`.
            child: Center(
              widthFactor: 1,
              child: Container(
                height: Medidas.alturaChipVisual,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color: verde ? context.cores.containerVerde : context.cores.superficieApoio,
                  borderRadius: Medidas.raioPillBorda,
                  border: Border.all(
                    // A borda marca a escolha; o fundo marca a ênfase. São coisas diferentes.
                    color: selecionado ? context.cores.acao : Colors.transparent,
                    width: Medidas.bordaChipSelecionado,
                  ),
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(rotulo, style: verde ? Tipos.chipEmDestaque : Tipos.chip),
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
      container: true,
      toggled: ligado,
      label: '$titulo. $descricao',
      // A ação fica no nó anunciado: sem ela o TalkBack lê o botão e o
      // duplo-toque não chama nada.
      onTap: desabilitado ? null : () => aoMudar!(!ligado),
      // `excludeSemantics`: sem ele o `InkWell` publica um segundo nó tocável dentro deste, e o
      // TalkBack lê a mesma linha duas vezes — uma delas sem o estado do toggle. O trilho é
      // pintura, não um `Switch`: nada de semântica se perde ao excluir o que está abaixo.
      excludeSemantics: true,
      // `12d` — o anel vale para todo componente que recebe foco, não só para o botão.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco8,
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
                        // Mesma medida das outras linhas de `1l`: 16/600 e apoio 13/400.
                        Text(titulo, style: Tipos.linhaDeAjuste),
                        const SizedBox(height: 2),
                        Text(descricao, style: Tipos.status),
                      ],
                    ),
                  ),
                  // `1l` — 12 entre o texto e o trilho.
                  const SizedBox(width: Medidas.espaco12),
                  _Trilho(ligado: ligado, desabilitado: desabilitado),
                ],
              ),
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
        ? context.cores.divisor
        : ligado
        ? context.cores.acao
        : context.cores.borda;
    // O pino tem par declarado nos dois estados, e é ele que vale: `1l` desenha o disco branco
    // sobre o verde e sobre o cinza claro, e `16d` o desenha quase preto sobre o verde do
    // escuro e no cinza secundário sobre o trilho apagado. Perguntar "o que contrasta mais"
    // devolvia um pino quase preto no claro apagado — o desligado lia como mais aceso que o
    // ligado.
    final corDoPino = desabilitado
        ? context.cores.superficieApoio
        : ligado
        ? context.sobreOCheio(context.cores.acao)
        : (context.cores.comSombra ? context.cores.branco : context.cores.textoSecundario);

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
