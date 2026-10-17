import 'package:flutter/material.dart';

import 'botoes.dart';
import '../cores.dart';
import 'pro.dart';
import '../medidas.dart';
import '../tipografia.dart';
import '../icones.dart';

/// Um bloco branco de Ajustes (`1l`): raio 20, linhas separadas por divisor fino.
class GrupoDeAjustes extends StatelessWidget {
  const GrupoDeAjustes({required this.linhas, this.rotulo, super.key});

  final List<Widget> linhas;

  /// `25a` — "SEUS DADOS", em caixa alta, acima da primeira linha. Ele **não** é uma linha: não
  /// ganha divisor embaixo, e o divisor de um rótulo saía com a largura do texto, um traço curto
  /// e solto no meio do card.
  final String? rotulo;

  @override
  Widget build(BuildContext context) {
    final rotulo = this.rotulo;
    return Container(
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Column(
        // `stretch`: as linhas esticam sozinhas e não sentiam falta, mas o rótulo encolhe até o
        // texto — e o `center` padrão da `Column` o jogava 130dp para o meio do card.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (rotulo != null) RotuloDoGrupo(texto: rotulo),
          for (var i = 0; i < linhas.length; i++)
            Container(
              decoration: i == linhas.length - 1
                  ? null
                  : BoxDecoration(
                      // `16e` chama esta linha de "Divisor / trilho"; `superficieApoio` é o
                      // token de campo, e no escuro os dois não coincidem.
                      border: Border(bottom: BorderSide(color: context.cores.divisor)),
                    ),
              child: linhas[i],
            ),
        ],
      ),
    );
  }
}

/// `25a` — o rótulo de um grupo de Ajustes: "SEUS DADOS", em caixa alta.
///
/// Ele separa "o que o app faz" de "o que é meu" — sem essa linha, exportar virava mais um
/// interruptor no meio dos lembretes.
class RotuloDoGrupo extends StatelessWidget {
  const RotuloDoGrupo({required this.texto, super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 2),
      child: Text(texto, style: Tipos.rotuloDoGrupo.copyWith(color: context.cores.textoSecundario)),
    );
  }
}

/// Linha com seta "›" (`1l`). A linha inteira é o alvo, não só a seta.
class LinhaComSeta extends StatelessWidget {
  const LinhaComSeta({
    required this.titulo,
    required this.aoTocar,
    this.destrutiva = false,
    super.key,
  });

  final String titulo;
  final VoidCallback aoTocar;

  /// "Excluir conta" em vermelho — mas a confirmação é que decide (`9c`).
  final bool destrutiva;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: titulo,
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoTocar,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco8,
        child: InkWell(
          onTap: aoTocar,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Medidas.alturaLinhaDeAjuste),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    titulo,
                    style: Tipos.linhaDeAjuste.copyWith(
                      color: destrutiva ? context.cores.erro : context.cores.texto,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Icones.abrir.desenho, size: 20, color: context.cores.dica),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A linha do perfil no topo do bloco de conta (`1l`).
class LinhaDoPerfil extends StatelessWidget {
  const LinhaDoPerfil({required this.nome, required this.email, super.key});

  final String nome;
  final String email;

  @override
  Widget build(BuildContext context) {
    final inicial = nome.trim().isEmpty ? '?' : nome.trim()[0].toUpperCase();
    return Semantics(
      container: true,
      label: '$nome, $email, dados na nuvem',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Medidas.alturaLinhaDeAjuste),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: context.cores.containerVerde,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(inicial, style: Tipos.inicialDoPerfil),
            ),
            const SizedBox(width: Medidas.espaco12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    nome,
                    style: Tipos.linhaDeAjuste,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '$email · dados na nuvem',
                    style: Tipos.status.copyWith(color: context.cores.textoSecundario),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

/// O card do Me Deve Pro em Ajustes (`1l`). Vira o card de assinatura ativa em `12b`.
/// O card da assinatura ativa em Ajustes (`12b`: "substitui o convite em Ajustes quando há
/// assinatura").
///
/// Sem ele, quem assina fica sem caminho nenhum até `12b` — o convite some e nada toma o lugar.
class CardDeAssinaturaAtiva extends StatelessWidget {
  const CardDeAssinaturaAtiva({required this.aoAbrir, this.emCarencia = false, super.key});

  final VoidCallback aoAbrir;

  /// RN-143 — a cobrança falhou e o Pro segue por até 7 dias.
  final bool emCarencia;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: 'Me Deve Pro, assinatura ativa. Gerenciar assinatura',
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
      // anuncia o botão e o duplo-toque não chama nada.
      onTap: aoAbrir,
      child: Material(
        color: context.cores.containerVerde,
        borderRadius: const BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
        // `12d` — o anel de foco vale para todo componente que recebe foco.
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.espaco8,
          child: InkWell(
            onTap: aoAbrir,
            borderRadius: const BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Me Deve Pro',
                          style: Tipos.tituloDoPro,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: Medidas.espaco8),
                      SeloDoPro(
                        rotulo: 'ATIVA',
                        fundo: context.cores.acao,
                        cor: context.cores.sobreAcao,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    emCarencia
                        ? 'Não conseguimos cobrar — atualize o pagamento no Play'
                        : 'Gerenciar assinatura',
                    style: Tipos.descricaoDoPro,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CardDoPro extends StatelessWidget {
  const CardDoPro({required this.aoAssinar, this.preco, this.mesGratis = true, super.key});

  final VoidCallback aoAssinar;

  /// O preço vem do Play, como em `2a` e `12b`: valor e moeda mudam por país, e o app só mostra
  /// o que a loja informou. Nulo enquanto a loja não respondeu — aí a linha fala só do que não
  /// depende de preço.
  final String? preco;

  /// Falso para quem já usou o mês grátis: some o selo, e o botão e a linha param de prometê-lo.
  final bool mesGratis;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.cores.containerVerde,
        borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Me Deve Pro',
                  style: Tipos.tituloDoPro,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (mesGratis) ...[
                const SizedBox(width: Medidas.espaco8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: context.cores.acao,
                    borderRadius: Medidas.raioPillBorda,
                  ),
                  child: Text(
                    '1º MÊS GRÁTIS',
                    style: Tipos.selo.copyWith(color: context.cores.sobreAcao),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Sem anúncios · CSV e PDF ilimitados · Téo, o assistente de voz',
            // `1l` — 90% do verde escuro: a lista fica um degrau atrás do título do card.
            style: Tipos.descricaoDoPro.copyWith(
              color: context.cores.acaoEscura.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 14),
          _BotaoDoPro(
            rotulo: mesGratis ? 'Experimentar 1 mês grátis' : 'Assinar o Pro',
            aoTocar: aoAssinar,
          ),
          const SizedBox(height: Medidas.espaco8),
          Center(
            child: Text(
              preco == null
                  ? 'cancele quando quiser pelo Google Play'
                  : '${mesGratis ? 'depois ' : ''}$preco/mês · cancele pelo Google Play',
              style: Tipos.minimo.copyWith(color: context.cores.acaoEscura),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

/// Botão de 50dp do card do Pro — mais baixo que o primário de 56, como no desenho.
class _BotaoDoPro extends StatelessWidget {
  const _BotaoDoPro({required this.rotulo, required this.aoTocar});

  final String rotulo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cores.acao,
      borderRadius: Medidas.raioPillBorda,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioPill,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: Medidas.raioPillBorda,
          child: Container(
            height: 50,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: Medidas.espaco16),
            alignment: Alignment.center,
            child: Text(
              rotulo,
              // Sem a cor, o `Material` acima entrega o texto do tema: no escuro isso é
              // quase-branco sobre o verde claro, 1,65:1 — o pior contraste do app, e na única
              // chamada paga que ele tem (`16e`).
              style: Tipos.botaoDoPro.copyWith(color: context.cores.sobreAcao),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}

/// O bloco "Aparência" de `16d`: três opções numa pílula, e o estado atual dito em palavras.
///
/// "Seguindo o sistema: escuro agora" — a segunda linha existe porque "Sistema" sozinho não diz
/// o que a pessoa está vendo, e é ela que responde a dúvida de quem escolheu seguir o sistema e
/// não lembra o que o sistema está fazendo.
class EscolhaDeAparencia extends StatelessWidget {
  const EscolhaDeAparencia({required this.escolhido, required this.aoEscolher, super.key});

  final ThemeMode escolhido;
  final ValueChanged<ThemeMode> aoEscolher;

  String _situacao(BuildContext context) {
    final escuro = Theme.of(context).brightness == Brightness.dark;
    return switch (escolhido) {
      ThemeMode.system => 'Seguindo o sistema: ${escuro ? 'escuro' : 'claro'} agora',
      ThemeMode.light => 'Sempre claro',
      ThemeMode.dark => 'Sempre escuro',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.cores.superficie,
        borderRadius: const BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Aparência', style: Tipos.linhaDeAjuste),
          const SizedBox(height: 2),
          Text(
            _situacao(context),
            style: Tipos.status.copyWith(color: context.cores.textoSecundario),
          ),
          const SizedBox(height: Medidas.espaco12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: context.cores.fundo,
              borderRadius: Medidas.raioPillBorda,
            ),
            child: Row(
              children: [
                for (final (modo, rotulo) in const [
                  (ThemeMode.light, 'Claro'),
                  (ThemeMode.dark, 'Escuro'),
                  (ThemeMode.system, 'Sistema'),
                ])
                  Expanded(
                    child: _OpcaoDeAparencia(
                      rotulo: rotulo,
                      escolhida: escolhido == modo,
                      aoTocar: () => aoEscolher(modo),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OpcaoDeAparencia extends StatelessWidget {
  const _OpcaoDeAparencia({required this.rotulo, required this.escolhida, required this.aoTocar});

  final String rotulo;
  final bool escolhida;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      selected: escolhida,
      label: rotulo,
      onTap: aoTocar,
      excludeSemantics: true,
      // `12d` — o anel de foco vale para todo componente que recebe foco.
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioPill,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: Medidas.raioPillBorda,
          child: Container(
            // 40 é o desenho; o alvo de 48 vem do `SizedBox` de fora, como no chip de `1i`.
            height: Medidas.alvoMinimo,
            alignment: Alignment.center,
            child: Container(
              height: Medidas.alturaChipVisual,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: escolhida ? context.cores.acao : null,
                borderRadius: Medidas.raioPillBorda,
              ),
              child: Text(
                rotulo,
                style: Tipos.status.copyWith(
                  fontWeight: escolhida ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 14,
                  color: escolhida ? context.cores.sobreAcao : context.cores.textoSecundario,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
