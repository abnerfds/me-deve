import 'dart:async';

import 'package:flutter/material.dart';

import '../../dados/dinheiro.dart';
import 'botoes.dart';
import 'orbe_do_teo.dart';
import '../cores.dart';
import '../icones.dart';
import '../medidas.dart';
import '../tipografia.dart';

/// O cabeçalho da conversa (`3b`).
///
/// A linha de baixo diz "incluído no Pro" para assinante e o contador de comandos grátis para
/// quem ainda não é (`12c`) — nesse caso, com o atalho para o plano.
class CabecalhoDoTeo extends StatelessWidget {
  const CabecalhoDoTeo({
    required this.situacao,
    required this.aoVoltar,
    this.aoAssinar,
    this.situacaoNeutra = false,
    this.estadoDoTeo = EstadoDoTeo.repouso,
    this.aoTerminarAReacao,
    super.key,
  });

  final String situacao;

  /// O contador de `12c` é cinza; o "incluído no Pro" de `3b` é verde.
  final bool situacaoNeutra;
  final VoidCallback aoVoltar;

  /// Nulo em quem é Pro: não há nada a vender.
  final VoidCallback? aoAssinar;

  /// `t15` — o momento do Téo. É aqui que o ciclo inteiro se vê: ouvindo, pensando, falando.
  final EstadoDoTeo estadoDoTeo;

  /// Uma reação de evento acabou; quem escuta volta o Téo ao repouso.
  final VoidCallback? aoTerminarAReacao;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.cores.superficieApoio)),
      ),
      child: Row(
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
                    color: context.cores.superficieApoio,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(Icones.voltar.desenho, size: 20, color: context.cores.texto),
                ),
              ),
            ),
          ),
          const SizedBox(width: Medidas.espaco12),
          OrbeDoTeo(estado: estadoDoTeo, lado: 40, aoTerminar: aoTerminarAReacao),
          const SizedBox(width: Medidas.espaco12),
          Expanded(
            child: Semantics(
              container: true,
              label: 'Téo, $situacao',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Téo', style: Tipos.nomeDoTeo),
                  Text(
                    situacao,
                    style: situacaoNeutra ? Tipos.rotuloDoSaldo : Tipos.situacaoDoTeo,
                    // Sem teto de linhas: com a fonte grande do aparelho e o "Assinar Pro" ao
                    // lado, uma linha só cortava "2 de 3 comandos gráti…" (prints de 29/10), e a
                    // 360dp com fonte 1,3× nem duas bastam. No tamanho do desenho cabe numa, como
                    // em `12c`.
                  ),
                ],
              ),
            ),
          ),
          if (aoAssinar != null) ...[
            const SizedBox(width: Medidas.espaco8),
            _PilhaDeAssinar(aoTocar: aoAssinar!),
          ],
        ],
      ),
    );
  }
}

/// "Assinar Pro" no cabeçalho de quem não é assinante (`12c`).
class _PilhaDeAssinar extends StatelessWidget {
  const _PilhaDeAssinar({required this.aoTocar});

  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Assinar Pro',
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      // O `Material` é transparente e quem pinta é o `Container` de dentro: com a cor aqui em
      // cima, o verde tomava os 48dp do alvo e o selo desenhado (padding 10/16 sobre 12px, uns
      // 36dp) crescia junto. `1u` — "o desenho pode ser menor; a área de toque não".
      child: Material(
        color: Colors.transparent,
        borderRadius: Medidas.raioPillBorda,
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.raioPill,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioPillBorda,
            child: SizedBox(
              height: Medidas.alvoMinimo,
              child: Center(
                widthFactor: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16, vertical: 10),
                  decoration: BoxDecoration(
                    color: context.cores.acao,
                    borderRadius: Medidas.raioPillBorda,
                  ),
                  child: Text(
                    'Assinar Pro',
                    style: Tipos.selo.copyWith(
                      color: context.cores.sobreAcao,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// O balão da pessoa: verde, à direita, canto de baixo cortado (`3b`).
class BalaoDaPessoa extends StatelessWidget {
  const BalaoDaPessoa({required this.texto, super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    // `3b` — a fala da pessoa ocupa no máximo 78% da largura da conversa; a fração é o que
    // mantém a proporção em qualquer tela, e não 300 pixels que só valem num aparelho.
    return LayoutBuilder(
      builder: (context, limites) => Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: limites.maxWidth * 0.78),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16, vertical: 12),
            decoration: BoxDecoration(
              color: context.cores.acao,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(6),
              ),
            ),
            child: Text(texto, style: Tipos.balaoDaPessoa),
          ),
        ),
      ),
    );
  }
}

/// O balão do Téo: cinza claro, à esquerda (`3b`).
///
/// Os valores saem em negrito: quem lê a resposta procura o número antes da frase. O verde é só
/// da resposta do resumo do mês (`4d`), onde o valor é o assunto; em `3b` o negrito é preto,
/// como no desenho. O destaque é decisão de tela — o servidor manda texto, não marcação.
class BalaoDoTeo extends StatefulWidget {
  const BalaoDoTeo({
    required this.texto,
    this.valorEmDestaque = false,
    this.chegando = false,
    this.aoTerminar,
    super.key,
  });

  final String texto;

  /// `15f` — a resposta acabou de chegar e aparece palavra por palavra. Só a última: uma
  /// conversa inteira se reescrevendo a cada quadro seria ilegível.
  final bool chegando;

  /// O texto terminou de aparecer — o Téo pode parar a cadência.
  final VoidCallback? aoTerminar;

  /// `4d` — a resposta do resumo do mês pinta o valor de verde, porque ele **é** a resposta.
  /// Em `3b` o mesmo negrito sai em preto: ali o número é parte da frase, não o assunto dela.
  final bool valorEmDestaque;

  @override
  State<BalaoDoTeo> createState() => _BalaoDoTeoState();
}

/// Abaixo disto a resposta aparece inteira: `15f` diz que numa resposta curta o Téo nem começa a
/// cadência, e revelar três palavras uma a uma só atrasa a leitura.
const _minimoDePalavrasParaRevelar = 5;

/// Cada palavra leva isto para aparecer, até o teto de `t15` para qualquer movimento.
const _porPalavra = Duration(milliseconds: 55);
const _tetoDaRevelacao = Duration(milliseconds: 2500);

class _BalaoDoTeoState extends State<BalaoDoTeo> with SingleTickerProviderStateMixin {
  late final List<String> _palavras = widget.texto.split(' ');
  AnimationController? _controle;
  bool _decidido = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decidido) return;
    _decidido = true;

    if (!widget.chegando) return;

    // Resposta curta não tem cadência (`15f`), e com o movimento desligado nenhuma tem. Nos dois
    // casos o texto já está inteiro na tela — mas quem espera o fim da fala precisa ser avisado
    // assim mesmo, senão o Téo ficaria falando para sempre.
    if (_palavras.length < _minimoDePalavrasParaRevelar ||
        MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.aoTerminar?.call();
      });
      return;
    }

    final quanto = _porPalavra * _palavras.length;
    _controle =
        AnimationController(
            vsync: this,
            duration: quanto > _tetoDaRevelacao ? _tetoDaRevelacao : quanto,
          )
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) widget.aoTerminar?.call();
          })
          ..forward();
  }

  @override
  void dispose() {
    _controle?.dispose();
    super.dispose();
  }

  /// O texto até onde a revelação chegou. Sem revelação — ou com o movimento desligado — é o
  /// texto inteiro desde o primeiro quadro.
  String _ate(double avanco) {
    if (avanco >= 1) return widget.texto;
    final quantas = (_palavras.length * avanco).ceil().clamp(1, _palavras.length);
    return _palavras.take(quantas).join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final controle = _controle;
    if (controle == null) return _balao(context, widget.texto);
    return AnimatedBuilder(
      animation: controle,
      // O leitor de tela recebe a resposta inteira de uma vez: um texto que cresce seria
      // anunciado em pedaços.
      builder: (context, _) => Semantics(
        label: widget.texto,
        excludeSemantics: true,
        child: _balao(context, _ate(controle.value)),
      ),
    );
  }

  Widget _balao(BuildContext context, String texto) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16, vertical: 12),
      decoration: BoxDecoration(
        color: context.cores.fundo,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
          bottomLeft: Radius.circular(6),
          bottomRight: Radius.circular(20),
        ),
      ),
      child: Text.rich(
        TextSpan(
          style: Tipos.balao,
          children: [
            for (final pedaco in pedacosDeDinheiro(texto))
              TextSpan(
                text: pedaco.texto,
                style: pedaco.valor
                    ? Tipos.balao.copyWith(
                        fontWeight: FontWeight.w700,
                        color: widget.valorEmDestaque ? context.cores.acao : null,
                      )
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

/// Envelope de uma resposta do Téo: balão e cards, alinhados à esquerda (`3b`).
class RespostaDoTeoNaConversa extends StatelessWidget {
  const RespostaDoTeoNaConversa({
    required this.filhos,
    this.larga = false,
    this.aoConteudo = false,
    super.key,
  });

  final List<Widget> filhos;

  /// Os blocos do turno 4 — proposta, confirmação e resumo — que o desenho abre a 90%. O cartão
  /// de devedor de `3b` fica nos 88% do balão: os dois valores convivem no desenho, e é o tipo
  /// do bloco que decide, não a existência dele.
  final bool larga;

  /// A coluna encolhe ao conteúdo, com o teto acima como limite — o `fit-content` do desenho. O
  /// cartão da proposta (`4b`) mede 252 no artboard, e esticado até o teto ele espalhava "dos
  /// contatos" para longe do nome e jogava os valores para a beira direita.
  ///
  /// Só onde o conteúdo tem largura própria: o gráfico de `4d` se declara da largura toda, e
  /// medir o intrínseco dele não faria sentido.
  final bool aoConteudo;

  @override
  Widget build(BuildContext context) {
    // A resposta do Téo é um pouco mais larga que a fala da pessoa: 88% (`3b`), e 90% nas
    // respostas do turno 4 (`4b`, `4c`, `4d`). Ter cartão não bastava como critério: com ele,
    // `3b` — que tem o cartão do devedor — ia a 90% e ficava 7dp mais largo que o desenho.
    return LayoutBuilder(
      builder: (context, limites) => Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: limites.maxWidth * (larga ? 0.90 : 0.88)),
          child: _talvezAoConteudo(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < filhos.length; i++) ...[
                  if (i > 0) const SizedBox(height: Medidas.espaco8),
                  filhos[i],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _talvezAoConteudo(Widget filho) => aoConteudo ? IntrinsicWidth(child: filho) : filho;
}

/// Chip de ação da conversa: "Cobrar no WhatsApp", "Criar dívida", "Cancelar" (`3b`, `4b`, `4c`).
class ChipDaConversa extends StatelessWidget {
  const ChipDaConversa({
    required this.rotulo,
    required this.aoTocar,
    this.cor,
    this.corDaBorda,
    this.preenchido = false,
    this.folgaLateral = 18,
    super.key,
  });

  final String rotulo;

  /// Nulo desabilita: o chip continua na tela, sem responder — é o que impede a segunda
  /// confirmação enquanto a primeira ainda está em voo (RN-171).
  final VoidCallback? aoTocar;

  /// A cor do texto — ou do fundo, quando preenchido.
  final Color? cor;

  /// A borda do chip contornado. No desenho ela é o cinza `#82898A` em quase todos: só o
  /// "Cobrar no WhatsApp" tem a borda na cor do texto.
  final Color? corDaBorda;

  /// O chip da ação principal (`Criar dívida`, `Apagar dívida`) é chapado.
  final bool preenchido;

  /// 18 na conversa (`3b`, `4b`); 20 na confirmação destrutiva de `4c`, onde os dois chips são
  /// a decisão inteira e ganham corpo.
  final double folgaLateral;

  @override
  Widget build(BuildContext context) {
    final corDoChip = cor ?? context.cores.textoSecundario;
    final corDoContorno = corDaBorda ?? context.cores.borda;
    return Semantics(
      container: true,
      button: true,
      label: rotulo,
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioPill,
        child: Material(
          color: Colors.transparent,
          borderRadius: Medidas.raioPillBorda,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioPillBorda,
            // A pílula tem 40 de altura, como no desenho; a folga em cima e embaixo é o que
            // leva a área de toque aos 48 exigidos, sem engordar o chip.
            //
            // Mínimo, e não os 4 fixos de antes: a pílula encolhe com a fonte do sistema, e na
            // fonte "Pequeno" do Android (0,85×, que o clamp de `app.dart` não limita porque só
            // tem teto) o alvo caía para 45. Com o mínimo a folga se refaz em cada escala.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
              child: Center(
                widthFactor: 1,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  // Sem `alignment`: um Container alinhado se estica até a largura disponível, e
                  // os chips deixariam de caber lado a lado como no desenho.
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: folgaLateral, vertical: 11),
                    decoration: BoxDecoration(
                      color: preenchido ? corDoChip : null,
                      borderRadius: Medidas.raioPillBorda,
                      border: preenchido
                          ? null
                          : Border.all(color: corDoContorno, width: Medidas.bordaCampoRepouso),
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        rotulo,
                        style: Tipos.chipDaConversa.copyWith(
                          // `corDoChip`, e não `cor`: nulo aqui herdava o texto principal do
                          // tema, e "Ver detalhe", "Corrigir" e "Ver resumo completo" saíam em
                          // preto onde o desenho os pinta no cinza secundário.
                          // Sobre o cheio, a cor que o tema pede: no escuro o verde e o
                          // vermelho clareiam, e branco em cima deles fica em 2:1 — inclusive no
                          // chip que confirma um apagamento (`16e`).
                          color: preenchido
                              ? context.sobreOCheio(cor ?? context.cores.acao)
                              : corDoChip,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A fileira de chips embaixo de uma resposta. Quebra a linha em vez de estourar a largura.
class AcoesDaConversa extends StatelessWidget {
  const AcoesDaConversa({required this.chips, super.key});

  final List<Widget> chips;

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: Medidas.espaco8, runSpacing: Medidas.espaco8, children: chips);
  }
}

/// O card do devedor dentro da conversa (`3b`): avatar, nome, régua de progresso e saldo.
class DevedorNaConversa extends StatelessWidget {
  const DevedorNaConversa({
    required this.nome,
    required this.inicial,
    required this.saldo,
    required this.percentualPago,
    required this.atrasado,
    super.key,
  });

  final String nome;
  final String inicial;
  final String saldo;
  final int percentualPago;

  /// Vermelho quando está atrasado, verde quando está em dia — a mesma leitura de `5b`.
  final bool atrasado;

  @override
  Widget build(BuildContext context) {
    final cor = atrasado ? context.cores.erro : context.cores.acao;
    final fundoDoAvatar = atrasado ? context.cores.containerVermelho : context.cores.containerVerde;

    return Semantics(
      container: true,
      label: '$nome, $saldo, $percentualPago por cento pago',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: context.cores.superficie,
          border: Border.all(color: context.cores.divisor),
          borderRadius: const BorderRadius.all(Radius.circular(Medidas.raioCampo)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: fundoDoAvatar, shape: BoxShape.circle),
              alignment: Alignment.center,
              // A inicial é um degrau maior que o nome ao lado (`3b`).
              child: Text(inicial, style: Tipos.inicialNaConversa.copyWith(color: cor)),
            ),
            const SizedBox(width: Medidas.espaco8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    nome,
                    style: Tipos.nomeNaConversa,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: percentualPago / 100,
                      minHeight: 6,
                      backgroundColor: fundoDoAvatar,
                      valueColor: AlwaysStoppedAnimation(context.cores.acao),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: Medidas.espaco8),
            Text(saldo, style: Tipos.valorNaConversa.copyWith(color: cor)),
          ],
        ),
      ),
    );
  }
}

/// O card verde de ação concluída (`3b`, `4c`, `4d`).
///
/// A ação da direita muda com o caso: "Desfazer" no que é reversível (RN-173), "Ver na lista"
/// depois de criar, "Compartilhar" depois de exportar.
class FeitoNaConversa extends StatelessWidget {
  const FeitoNaConversa({
    required this.titulo,
    required this.detalhe,
    this.rotuloDaAcao,
    this.aoTocarNaAcao,
    super.key,
  });

  final String titulo;
  final String detalhe;
  final String? rotuloDaAcao;
  final VoidCallback? aoTocarNaAcao;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$titulo, $detalhe',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: context.cores.containerVerde,
          borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCampo)),
        ),
        child: Row(
          children: [
            // `✓` desenhado, não escrito: a Figtree não tem o glifo (ver `marcas.dart`).
            Icon(Icones.confirmado.desenho, size: 18, color: context.cores.acao),
            const SizedBox(width: Medidas.espaco8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(titulo, style: Tipos.tituloDoFeito),
                  Text(detalhe, style: Tipos.detalheDoFeito),
                ],
              ),
            ),
            if (rotuloDaAcao != null && aoTocarNaAcao != null) ...[
              const SizedBox(width: Medidas.espaco8),
              Semantics(
                container: true,
                button: true,
                label: rotuloDaAcao,
                excludeSemantics: true,
                // O desenho cresce a área de toque com margem negativa, sem crescer o card. No
                // Flutter isso não tem equivalente estável dentro de uma `Row` — `OverflowBox`
                // precisa de largura fechada, e margem negativa não é posicionada. Fica o
                // padding de verdade: o alvo de 48dp que `1u` exige vence os poucos dp a mais de
                // altura, e o card continua com a mesma anatomia.
                // `12d` — o anel de foco vale para todo componente que recebe foco.
                child: AnelDeFoco.aoRedorDe(
                  raio: Medidas.espaco8,
                  child: InkWell(
                    onTap: aoTocarNaAcao,
                    // O `minHeight` é o que fecha os 48dp: só o padding dava 46, e este era o
                    // último tocável do app abaixo do mínimo. Os irmãos deste arquivo — o toast
                    // e as ações da conversa — já o tinham.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                        child: Center(
                          widthFactor: 1,
                          child: Text(rotuloDaAcao!, style: Tipos.acaoDoFeito),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Uma linha "rótulo · valor" do card de proposta (`4b`).
class LinhaDaProposta extends StatelessWidget {
  const LinhaDaProposta({required this.rotulo, required this.valor, this.nota, super.key});

  final String rotulo;
  final String valor;

  /// A leitura em palavras que o servidor manda junto da data: `4b` desenha "**ontem, 26/08**",
  /// não "26/08". É ela que deixa a pessoa conferir o que o Téo entendeu sem fazer conta de
  /// calendário — e por isso a proposta existe.
  final String? nota;

  @override
  Widget build(BuildContext context) {
    // `space-between` do desenho: rótulo à esquerda, valor colado na borda direita do card, os
    // três valores formando uma coluna. Com `Spacer()` + `Flexible()` os dois dividiam a folga
    // meio a meio — o `Flexible` encolhia até o texto e sobrava espaço à direita, deixando a
    // borda serrilhada. `Expanded` com o texto alinhado à direita é o que `space-between` faz.
    return Row(
      children: [
        Text(rotulo, style: Tipos.rotuloDaProposta),
        const SizedBox(width: Medidas.espaco8),
        Expanded(
          child: Text(
            nota == null ? valor : '$nota, $valor',
            style: Tipos.valorDaProposta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}

/// O card "Entendi assim — confere?" (`4b`). Nada acontece até a pessoa tocar em "Criar dívida"
/// — é a primeira metade do padrão de duas fases (RN-171).
class PropostaNaConversa extends StatelessWidget {
  const PropostaNaConversa({
    required this.nome,
    required this.inicial,
    required this.linhas,
    this.nota,
    super.key,
  });

  final String nome;
  final String inicial;
  final List<Widget> linhas;

  /// "dos contatos", "já está na sua lista".
  final String? nota;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16, vertical: 14),
      decoration: BoxDecoration(
        color: context.cores.superficie,
        border: Border.all(color: context.cores.acao, width: Medidas.bordaCampoRepouso),
        borderRadius: const BorderRadius.all(Radius.circular(Medidas.raioCard)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: context.cores.containerVerde,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  inicial,
                  style: Tipos.nomeDaProposta.copyWith(color: context.cores.acao),
                ),
              ),
              const SizedBox(width: Medidas.espaco8),
              Expanded(
                child: Text(
                  nome,
                  style: Tipos.nomeDaProposta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (nota != null) ...[
                const SizedBox(width: Medidas.espaco8),
                Flexible(
                  child: Text(
                    nota!,
                    style: Tipos.minimo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                  ),
                ),
              ],
            ],
          ),
          for (final linha in linhas) ...[const SizedBox(height: Medidas.espaco8), linha],
        ],
      ),
    );
  }
}

/// O card "Tem certeza?" da conversa (`4c`): vermelho, com a perda nomeada.
class ConfirmacaoNaConversa extends StatelessWidget {
  const ConfirmacaoNaConversa({required this.titulo, required this.aviso, super.key});

  final String titulo;
  final String aviso;

  /// O corte entre o que explica e o que avisa: o último ponto final do meio da frase.
  int get _corte {
    final ponto = aviso.trimRight().lastIndexOf('. ');
    return ponto == -1 ? 0 : ponto + 2;
  }

  String get _antes => aviso.substring(0, _corte);
  String get _ultimaFrase => aviso.substring(_corte);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$titulo $aviso',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16, vertical: 14),
        decoration: BoxDecoration(
          color: context.cores.containerVermelho,
          borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCard)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: Tipos.tituloDaConfirmacao),
            const SizedBox(height: Medidas.espaco4),
            Text.rich(
              TextSpan(
                style: Tipos.avisoDaConfirmacao,
                children: [
                  TextSpan(text: _antes),
                  // `4c` — a última frase do aviso é a que nomeia a perda, e vai em negrito.
                  TextSpan(
                    text: _ultimaFrase,
                    style: Tipos.avisoDaConfirmacao.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A barra de escrever da conversa (`3b`): fala **ou** digita, sempre as duas.
class CampoDaConversa extends StatelessWidget {
  const CampoDaConversa({
    required this.controlador,
    required this.aoEnviar,
    required this.aoFalar,
    this.enviando = false,
    super.key,
  });

  final TextEditingController controlador;
  final VoidCallback aoEnviar;
  final VoidCallback aoFalar;

  /// `12c` — sem permissão de microfone, a conversa segue inteira por texto.

  final bool enviando;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: Container(
        height: Medidas.alturaCampo,
        padding: const EdgeInsets.only(left: Medidas.espaco16, right: Medidas.espaco8),
        decoration: BoxDecoration(
          color: context.cores.fundo,
          borderRadius: Medidas.raioPillBorda,
          border: Border.all(color: context.cores.borda, width: Medidas.bordaCampoRepouso),
        ),
        child: Row(
          children: [
            Expanded(
              // A barra tem 52 de altura, mas o campo denso só respondia por 26: o alvo mínimo
              // de 48 (`1u`) vale para ele também, e aqui cabe sem mexer no desenho.
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
                child: TextField(
                  controller: controlador,
                  onSubmitted: (_) => aoEnviar(),
                  textInputAction: TextInputAction.send,
                  style: Tipos.dicaDoTeo.copyWith(color: context.cores.texto),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: 'Fale ou digite…',
                    hintStyle: Tipos.dicaDoTeo,
                  ),
                ),
              ),
            ),
            const SizedBox(width: Medidas.espaco12),
            _BotaoDeVoz(
              enviando: enviando,
              controlador: controlador,
              aoEnviar: aoEnviar,
              aoFalar: aoFalar,
            ),
          ],
        ),
      ),
    );
  }
}

/// O botão redondo da barra: microfone com o campo vazio, "enviar" com texto digitado.
class _BotaoDeVoz extends StatelessWidget {
  const _BotaoDeVoz({
    required this.enviando,
    required this.controlador,
    required this.aoEnviar,
    required this.aoFalar,
  });

  final bool enviando;
  final TextEditingController controlador;
  final VoidCallback aoEnviar;
  final VoidCallback aoFalar;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controlador,
      builder: (contexto, valor, _) {
        final tem = valor.text.trim().isNotEmpty;
        // O disco verde é **sempre** o microfone: o Téo é agente de voz, e o toque principal é
        // falar. Trocá-lo por um teclado quando o microfone não está disponível oferecia o que
        // o campo de texto ao lado já oferece — e escondia justamente a permissão que falta,
        // que é o que `aoFalar` pede quando o aparelho não deixa ouvir.
        final icone = tem ? Icones.enviar : Icones.microfone;

        return Semantics(
          container: true,
          button: true,
          label: icone.nome,
          excludeSemantics: true,
          // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
          // anuncia o botão e o duplo-toque não chama nada.
          onTap: enviando ? null : (tem ? aoEnviar : aoFalar),
          // `12d` — o anel de foco vale para todo componente que recebe foco.
          child: AnelDeFoco.aoRedorDe(
            raio: Medidas.ladoMic / 2,
            child: InkResponse(
              onTap: enviando ? null : (tem ? aoEnviar : aoFalar),
              radius: Medidas.ladoMic / 2,
              child: Container(
                width: Medidas.ladoMic,
                height: Medidas.ladoMic,
                decoration: BoxDecoration(color: context.cores.acao, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: enviando
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          valueColor: AlwaysStoppedAnimation(context.cores.sobreAcao),
                        ),
                      )
                    : Icon(icone.desenho, size: 22, color: context.cores.sobreAcao),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// O toast do Téo (`1u`): verde claro, "✓", ação à direita com alvo de 48dp.
///
/// Entra com fade subindo 8dp em 180ms e se fecha sozinho. É o aviso das ações rápidas — as que
/// acontecem fora da conversa, pela barra do Téo no Início.
class ToastDoTeo extends StatefulWidget {
  const ToastDoTeo({
    required this.mensagem,
    required this.aoFechar,
    this.rotuloDaAcao,
    this.aoTocarNaAcao,
    this.duracao = const Duration(seconds: 6),
    super.key,
  });

  final String mensagem;

  /// Chamado quando o toast sai — por tempo ou porque a ação foi usada.
  final VoidCallback aoFechar;

  /// "Desfazer" (RN-120), "Ver na lista"…
  final String? rotuloDaAcao;
  final VoidCallback? aoTocarNaAcao;

  /// Quanto tempo o toast fica na tela. O "Desfazer" continua valendo por 5 minutos depois
  /// disso (RN-120) — o que some é o aviso, não a chance de desfazer.
  final Duration duracao;

  @override
  State<ToastDoTeo> createState() => _ToastDoTeoState();
}

class _ToastDoTeoState extends State<ToastDoTeo> with SingleTickerProviderStateMixin {
  late final AnimationController _animacao = AnimationController(
    vsync: this,
    duration: Tempos.toast,
  );

  Timer? _relogio;

  /// `52b` — o tempo do toast só conta com ele à vista. Com o app coberto (anúncio intersticial,
  /// tela bloqueada, outro app), o relógio para; na volta, recomeça cheio. Contando por baixo do
  /// anúncio, o "Desfazer" sumia antes de a pessoa vê-lo.
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    _animacao.forward();
    _contar();
    _ciclo = AppLifecycleListener(onHide: () => _relogio?.cancel(), onShow: _contar);
  }

  void _contar() {
    _relogio?.cancel();
    _relogio = Timer(widget.duracao, _sair);
  }

  @override
  void dispose() {
    // O toast pode sair antes da hora — quando a tela troca, por exemplo. O timer vai junto.
    _relogio?.cancel();
    _ciclo.dispose();
    _animacao.dispose();
    super.dispose();
  }

  Future<void> _sair() async {
    _relogio?.cancel();
    if (!mounted) return;
    await _animacao.reverse();
    if (!mounted) return;
    widget.aoFechar();
  }

  void _usarAcao() {
    widget.aoTocarNaAcao?.call();
    unawaited(_sair());
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _animacao,
      child: SlideTransition(
        position: Tween<Offset>(
          // 8dp para cima em 180ms, na altura do toast: ~0,14 da própria altura.
          begin: const Offset(0, 0.14),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: _animacao, curve: Curves.decelerate)),
        child: Semantics(
          container: true,
          liveRegion: true,
          label: widget.mensagem,
          // O toast flutua sobre a tela, às vezes fora de um Scaffold: o Material é dele.
          child: Material(
            color: context.cores.containerVerde,
            borderRadius: const BorderRadius.all(Radius.circular(Medidas.raioCampo)),
            child: Container(
              padding: const EdgeInsets.only(left: 14, right: 4),
              child: Row(
                children: [
                  // `✓` desenhado, não escrito: a Figtree não tem o glifo (ver `marcas.dart`).
                  Icon(Icones.confirmado.desenho, size: 18, color: context.cores.acao),
                  const SizedBox(width: Medidas.espaco8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(widget.mensagem, style: Tipos.tituloDoFeito),
                    ),
                  ),
                  if (widget.rotuloDaAcao != null) ...[
                    const SizedBox(width: Medidas.espaco8),
                    Semantics(
                      container: true,
                      button: true,
                      label: widget.rotuloDaAcao,
                      excludeSemantics: true,
                      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
                      // anuncia o botão e o duplo-toque não chama nada.
                      onTap: _usarAcao,
                      // `12d` — o anel de foco vale para todo componente que recebe foco.
                      child: AnelDeFoco.aoRedorDe(
                        raio: Medidas.espaco8,
                        child: InkWell(
                          onTap: _usarAcao,
                          child: Container(
                            constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            child: Text(widget.rotuloDaAcao!, style: Tipos.acaoDoFeito),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
