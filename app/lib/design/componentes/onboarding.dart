import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'botoes.dart';
import '../cores.dart';
import 'campos.dart';
import 'formulario.dart';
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
        mainAxisAlignment: centralizado ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          for (var i = 1; i <= total; i++) ...[
            if (i > 1) const SizedBox(width: Medidas.espaco8),
            Container(
              width: i == passo ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: i <= passo ? context.cores.acao : context.cores.pontoInativo,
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
    this.comOlho = true,
    this.capitalizacao = TextCapitalization.none,
    this.formatadores,
    this.aoEnviar,
    this.autoFoco = true,
    this.compacto = false,
    this.destrutivo = false,
    this.aoTocarNaSaidaDoErro,
    super.key,
  });

  final TextEditingController controlador;
  final String dica;
  final String rotuloSemantico;

  /// `11b` — aparece no envio, nunca enquanto digita.
  final String? erro;

  final TextInputType? tipoDeTeclado;
  final bool oculto;

  /// O olho de mostrar/ocultar. O desenho só o põe onde a senha está sendo **criada** — em
  /// `8b` e no "Nova senha" de `9a`. Conferir a senha atual (`9a`) e confirmar a exclusão
  /// (`9c`) mostram só os pontinhos.
  final bool comOlho;
  final TextCapitalization capitalizacao;
  final List<TextInputFormatter>? formatadores;
  final VoidCallback? aoEnviar;

  /// Só um campo por tela recebe o foco inicial. Em `8c` é o de senha.
  final bool autoFoco;

  /// `8c` usa 17/600 em vez dos 20/600 dos passos do onboarding.
  final bool compacto;

  /// `9c` — a senha que confirma a exclusão fica vermelha desde o repouso: o campo é parte do
  /// aviso, não um campo comum que só fica vermelho ao errar.
  final bool destrutivo;

  /// `11b` — o que fazer quando a pessoa toca na saída sublinhada da mensagem de erro
  /// ("· Entrar", "· Esqueci minha senha").
  final VoidCallback? aoTocarNaSaidaDoErro;

  @override
  State<CampoDeOnboarding> createState() => _CampoDeOnboardingState();
}

class _CampoDeOnboardingState extends State<CampoDeOnboarding> {
  final _foco = FocusNode();
  late bool _revelado = !widget.oculto;

  /// Repouso: borda 1,5 cinza. Foco: 2 verde. Erro: 2 vermelho (`1u`). Em `9c`, 2 destrutiva
  /// sempre.
  Color get _corDaBorda {
    if (widget.destrutivo) return context.cores.destrutiva;
    if (widget.erro != null) return context.cores.erro;
    return _foco.hasFocus ? context.cores.acao : context.cores.borda;
  }

  double get _larguraDaBorda => widget.destrutivo || widget.erro != null || _foco.hasFocus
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
    final estilo = widget.compacto ? Tipos.campoDeLogin : Tipos.campoDeOnboarding;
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
                  cursorColor: widget.destrutivo ? context.cores.destrutiva : context.cores.acao,
                  cursorWidth: 2,
                  style: estilo,
                  decoration: InputDecoration(
                    hintText: widget.dica,
                    hintStyle: estilo.copyWith(color: context.cores.dica),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
                    labelText: null,
                  ),
                ),
              ),
              if (widget.oculto && widget.comOlho)
                BotaoDeVisibilidade(
                  oculto: !_revelado,
                  aoTocar: () => setState(() => _revelado = !_revelado),
                ),
            ],
          ),
        ),
        if (temErro) ...[
          const SizedBox(height: Medidas.espaco8),
          ErroDeCampo(widget.erro!, aoTocarNaSaida: widget.aoTocarNaSaidaDoErro),
        ],
      ],
    );
  }
}

/// A moldura das telas de conta (`9a`, `9c`).
///
/// Diferente do onboarding: a seta e o título ficam **na mesma linha** (círculo de 48 e 22/800),
/// o padding é 16/24/20 e não há subtítulo — os campos vêm rotulados, um abaixo do outro, com 16
/// entre blocos. Antes essas duas telas emprestavam a moldura do onboarding, que empilha a seta
/// acima de um título de 30/800 e pede um subtítulo que o desenho não tem.
class MolduraDeConta extends StatelessWidget {
  const MolduraDeConta({
    required this.titulo,
    required this.aoVoltar,
    required this.blocos,
    super.key,
  });

  final String titulo;
  final VoidCallback aoVoltar;

  /// Cada bloco já vem pronto — campo rotulado, faixa, botão. O espaço entre eles é daqui.
  final List<Widget> blocos;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cores.superficie,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // `9a`/`9c` — o cabeçalho sai 4 para a esquerda da margem: o círculo da seta
              // alinha pela borda dele, e não pelo padding da tela.
              Transform.translate(
                offset: const Offset(-Medidas.espaco4, 0),
                child: Row(
                  children: [
                    BotaoVoltar(aoTocar: aoVoltar, circular: true),
                    const SizedBox(width: Medidas.espaco12),
                    Expanded(
                      child: Text(
                        titulo,
                        style: Tipos.tituloTela,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              for (final bloco in blocos) ...[const SizedBox(height: Medidas.espaco16), bloco],
            ],
          ),
        ),
      ),
    );
  }
}

/// Um campo com o rótulo acima (`9a`, `9c`): 13/600 cinza, 6 de respiro, e o campo embaixo.
///
/// O desenho rotula o campo **fora** dele; usar o rótulo como placeholder faz o texto sumir
/// assim que a pessoa começa a digitar, e aí não há mais como saber qual campo é qual.
class CampoRotulado extends StatelessWidget {
  const CampoRotulado({required this.rotulo, required this.campo, super.key});

  final String rotulo;
  final Widget campo;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(rotulo, style: Tipos.rotuloDeCampoDeConta),
        const SizedBox(height: 6),
        campo,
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
    this.espacoDoRodape = Medidas.espaco24,
    this.faixa,
    this.totalDePassos = 4,
    super.key,
  });

  /// `49c` — vindo do convite, sem as boas-vindas, o cadastro tem 3 passos.
  final int totalDePassos;

  final String titulo;
  final String subtitulo;
  final List<Widget> campos;

  /// `49b`/`49c` — a faixa do convite que espera, no topo de "Entrar" e dos passos do cadastro.
  final Widget? faixa;
  final Widget acao;
  final int? passo;
  final Widget? rodape;

  /// Presente nas telas que têm seta de voltar (`11e`, `9a`).
  final VoidCallback? aoVoltar;

  /// `8c` respira menos: 16 em vez de 24, porque tem dois campos e um link no meio.
  final double espacoEntreBlocos;
  final double espacoDoSubtitulo;

  /// A folga antes do rodapé: 24 em `1c`, 16 em `8c`.
  final double espacoDoRodape;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.cores.superficie,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 36, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // `49b`/`49c` — a faixa fica a 24 do que vem embaixo, nas duas telas.
              if (faixa != null) ...[faixa!, const SizedBox(height: Medidas.espaco24)],
              if (aoVoltar != null)
                // `11e` puxa o círculo para fora da margem (-14 em cima, -8 à esquerda) e o
                // aproxima do título (-6 embaixo): o alvo continua com 48, mas o desenho fica
                // com a seta encostada no canto, e não flutuando dentro da margem de 24/36.
                Transform.translate(
                  offset: const Offset(-8, -14),
                  child: Padding(
                    // O desenho puxa o círculo 6 para baixo do próprio bloco: com o gap de 24 do
                    // container, sobram 18 até o título.
                    padding: const EdgeInsets.only(bottom: 4),
                    child: BotaoVoltar(aoTocar: aoVoltar!, circular: true),
                  ),
                ),
              if (passo != null) ...[
                PassosDoOnboarding(passo: passo!, total: totalDePassos),
                SizedBox(height: espacoEntreBlocos),
              ],
              Text(titulo, style: Tipos.tituloOnboarding),
              SizedBox(height: espacoDoSubtitulo),
              Text(subtitulo, style: Tipos.subtituloOnboarding),
              SizedBox(height: espacoEntreBlocos),
              for (final campo in campos) ...[campo, SizedBox(height: espacoEntreBlocos)],
              acao,
              if (rodape != null) ...[SizedBox(height: espacoDoRodape), rodape!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Seta "Voltar" de `12e`, com alvo de 48dp.
class BotaoVoltar extends StatelessWidget {
  const BotaoVoltar({
    required this.aoTocar,
    this.circular = false,
    this.icone = Icones.voltar,
    super.key,
  });

  final VoidCallback aoTocar;

  /// `49a` — o mesmo círculo com o ✕, para fechar o convite.
  final Icone icone;

  /// `11e` e as telas de conta usam a seta dentro de um círculo de superfície de apoio.
  final bool circular;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: icone.nome,
      // A ação fica no nó anunciado: sem ela o TalkBack lê o botão e o
      // duplo-toque não chama nada.
      onTap: aoTocar,
      // `excludeSemantics`: sem ele o `InkResponse` publica um segundo nó tocável dentro deste,
      // e o TalkBack lê o mesmo botão duas vezes — um deles mudo.
      excludeSemantics: true,
      // `12d` — o anel de foco vale para todo componente que recebe foco, com o raio do próprio
      // componente: a seta mora num alvo redondo de 48.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.alvoMinimo / 2,
        child: InkResponse(
          onTap: aoTocar,
          radius: Medidas.alvoMinimo / 2,
          child: Container(
            width: Medidas.alvoMinimo,
            height: Medidas.alvoMinimo,
            alignment: Alignment.center,
            decoration: circular
                ? BoxDecoration(color: context.cores.superficieApoio, shape: BoxShape.circle)
                : null,
            // Dentro do círculo de 48 a seta é 20: 24 encostava nas bordas e o círculo perdia o ar
            // que o desenho lhe dá (`11e`, `9a`, `9c`).
            child: Icon(icone.desenho, size: circular ? 20 : 24, color: context.cores.texto),
          ),
        ),
      ),
    );
  }
}

/// `49b`/`49c` — há um convite esperando. A faixa não diz de quem nem quanto: nada do convite
/// aparece antes do login (RN-189). A segunda linha só vem no convite por e-mail, porque só a
/// conta daquele e-mail pode aceitar, e ela pede o e-mail sem revelá-lo.
class FaixaDoConvite extends StatelessWidget {
  const FaixaDoConvite({required this.texto, this.apoio, super.key});

  final String texto;
  final String? apoio;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cores.containerVerde,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icones.email.desenho, size: 20, color: cores.acaoEscura),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                text: texto,
                style: Tipos.avisoDoConvite.copyWith(color: cores.texto),
                children: [
                  if (apoio case final apoio?)
                    TextSpan(
                      text: '\n$apoio',
                      style: Tipos.avisoDoConvite.copyWith(
                        fontWeight: FontWeight.w500,
                        color: cores.textoDeApoio,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
