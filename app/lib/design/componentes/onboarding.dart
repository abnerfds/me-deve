import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import '../icones.dart';

/// Indicador de passo do onboarding (`1b`, `1c`, `8a`, `8b`).
///
/// O passo atual é uma pílula de 20×6; os demais são pontos de 6×6. Em `1b` a fileira fica
/// centralizada; nos passos seguintes, alinhada à esquerda, acima do título.
class PassosDoOnboarding extends StatelessWidget {
  const PassosDoOnboarding({
    required this.passo,
    this.total = 4,
    this.centralizado = false,
    super.key,
  });

  /// De 1 a [total].
  final int passo;
  final int total;
  final bool centralizado;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Passo $passo de $total',
      child: Row(
        mainAxisAlignment:
            centralizado ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          for (var i = 1; i <= total; i++) ...[
            if (i > 1) const SizedBox(width: Medidas.espaco8),
            Container(
              width: i == passo ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i <= passo ? Cores.acao : Cores.pontoInativo,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Campo do onboarding — um por tela, teclado já aberto, sem rótulo acima.
///
/// Diferente do campo genérico de `1u`: aqui o título da tela **é** o rótulo, e o texto digitado
/// é 20/600 em vez de 17/700. A borda nasce verde porque o campo já vem focado.
class CampoDeOnboarding extends StatefulWidget {
  const CampoDeOnboarding({
    required this.controlador,
    required this.dica,
    required this.rotuloSemantico,
    this.erro,
    this.tipoDeTeclado,
    this.oculto = false,
    this.capitalizacao = TextCapitalization.none,
    this.formatadores,
    this.aoEnviar,
    this.autoFoco = true,
    this.compacto = false,
    super.key,
  });

  final TextEditingController controlador;
  final String dica;
  final String rotuloSemantico;

  /// `11b` — aparece no envio, nunca enquanto digita.
  final String? erro;

  final TextInputType? tipoDeTeclado;
  final bool oculto;
  final TextCapitalization capitalizacao;
  final List<TextInputFormatter>? formatadores;
  final VoidCallback? aoEnviar;

  /// Só um campo por tela recebe o foco inicial. Em `8c` é o de senha.
  final bool autoFoco;

  /// `8c` usa 17/600 em vez dos 20/600 dos passos do onboarding.
  final bool compacto;

  @override
  State<CampoDeOnboarding> createState() => _CampoDeOnboardingState();
}

class _CampoDeOnboardingState extends State<CampoDeOnboarding> {
  final _foco = FocusNode();
  late bool _revelado = !widget.oculto;

  /// Repouso: borda 1,5 cinza. Foco: 2 verde. Erro: 2 vermelho (`1u`).
  Color get _corDaBorda {
    if (widget.erro != null) return Cores.erro;
    return _foco.hasFocus ? Cores.acao : Cores.borda;
  }

  double get _larguraDaBorda => widget.erro != null || _foco.hasFocus
      ? Medidas.bordaCampoFoco
      : Medidas.bordaCampoRepouso;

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
    final estilo =
        widget.compacto ? Tipos.campoDeLogin : Tipos.campoDeOnboarding;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: Medidas.raioCampoBorda,
            border: Border.all(color: _corDaBorda, width: _larguraDaBorda),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: widget.controlador,
                  focusNode: _foco,
                  autofocus: widget.autoFoco,
                  obscureText: !_revelado,
                  keyboardType: widget.tipoDeTeclado,
                  textInputAction: TextInputAction.done,
                  textCapitalization: widget.capitalizacao,
                  inputFormatters: widget.formatadores,
                  onSubmitted: (_) => widget.aoEnviar?.call(),
                  cursorColor: Cores.acao,
                  cursorWidth: 2,
                  style: estilo,
                  decoration: InputDecoration(
                    hintText: widget.dica,
                    hintStyle: estilo.copyWith(color: Cores.dica),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    labelText: null,
                  ),
                ),
              ),
              if (widget.oculto)
                Semantics(
                  button: true,
                  label: _revelado ? 'Ocultar senha' : 'Mostrar senha',
                  child: InkResponse(
                    onTap: () => setState(() => _revelado = !_revelado),
                    radius: Medidas.alvoMinimo / 2,
                    child: SizedBox(
                      width: Medidas.alvoMinimo,
                      height: Medidas.alvoMinimo,
                      child: Icon(
                        _revelado ? Icones.ocultarSenha.desenho : Icones.mostrarSenha.desenho,
                        size: 22,
                        color: Cores.dica,
                      ),
                    ),
                  ),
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

/// Estrutura comum dos passos 2 a 4 do onboarding e das telas de conta.
///
/// Fundo branco (o onboarding não usa o cinza do app), padding 36/24/20 e espaçamento de 24
/// entre blocos, com o subtítulo colado no título — como no desenho.
class MolduraDeOnboarding extends StatelessWidget {
  const MolduraDeOnboarding({
    required this.titulo,
    required this.subtitulo,
    required this.campos,
    required this.acao,
    this.passo,
    this.rodape,
    this.aoVoltar,
    this.espacoEntreBlocos = Medidas.espaco24,
    this.espacoDoSubtitulo = 14,
    super.key,
  });

  final String titulo;
  final String subtitulo;
  final List<Widget> campos;
  final Widget acao;
  final int? passo;
  final Widget? rodape;

  /// Presente nas telas que têm seta de voltar (`11e`, `9a`).
  final VoidCallback? aoVoltar;

  /// `8c` respira menos: 16 em vez de 24, porque tem dois campos e um link no meio.
  final double espacoEntreBlocos;
  final double espacoDoSubtitulo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Cores.superficie,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 36, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (aoVoltar != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: Medidas.espaco16),
                  child: BotaoVoltar(aoTocar: aoVoltar!, circular: true),
                ),
              if (passo != null) ...[
                PassosDoOnboarding(passo: passo!),
                SizedBox(height: espacoEntreBlocos),
              ],
              Text(titulo, style: Tipos.tituloOnboarding),
              SizedBox(height: espacoDoSubtitulo),
              Text(subtitulo, style: Tipos.subtituloOnboarding),
              SizedBox(height: espacoEntreBlocos),
              for (final campo in campos) ...[
                campo,
                SizedBox(height: espacoEntreBlocos),
              ],
              acao,
              if (rodape != null) ...[
                const SizedBox(height: Medidas.espaco12),
                rodape!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Seta "Voltar" de `12e`, com alvo de 48dp.
class BotaoVoltar extends StatelessWidget {
  const BotaoVoltar({required this.aoTocar, this.circular = false, super.key});

  final VoidCallback aoTocar;

  /// `11e` e as telas de conta usam a seta dentro de um círculo de superfície de apoio.
  final bool circular;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: Icones.voltar.nome,
      child: InkResponse(
        onTap: aoTocar,
        radius: Medidas.alvoMinimo / 2,
        child: Container(
          width: Medidas.alvoMinimo,
          height: Medidas.alvoMinimo,
          alignment: Alignment.center,
          decoration: circular
              ? const BoxDecoration(
                  color: Cores.superficieApoio,
                  shape: BoxShape.circle,
                )
              : null,
          child: Icon(Icones.voltar.desenho, size: 24, color: Cores.texto),
        ),
      ),
    );
  }
}
