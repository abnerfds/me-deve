import 'package:flutter/material.dart';

import 'botoes.dart';
import '../cores.dart';
import 'pro.dart';
import '../medidas.dart';
import '../tipografia.dart';
import '../icones.dart';

/// Um bloco branco de Ajustes (`1l`): raio 20, linhas separadas por divisor fino.
class GrupoDeAjustes extends StatelessWidget {
  const GrupoDeAjustes({required this.linhas, super.key});

  final List<Widget> linhas;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Cores.superficie,
        borderRadius: BorderRadius.all(Radius.circular(Medidas.raioCardGrande)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < linhas.length; i++)
            Container(
              decoration: i == linhas.length - 1
                  ? null
                  : const BoxDecoration(
                      border: Border(bottom: BorderSide(color: Cores.superficieApoio)),
                    ),
              child: linhas[i],
            ),
        ],
      ),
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
                      color: destrutiva ? Cores.erro : Cores.texto,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Icones.abrir.desenho, size: 20, color: Cores.dica),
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
              decoration: const BoxDecoration(color: Cores.containerVerde, shape: BoxShape.circle),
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
                    style: Tipos.status.copyWith(color: Cores.textoSecundario),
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
        color: Cores.containerVerde,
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
                      const SeloDoPro(rotulo: 'ATIVA', fundo: Cores.acao, cor: Cores.branco),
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
  const CardDoPro({required this.aoAssinar, this.preco, super.key});

  final VoidCallback aoAssinar;

  /// O preço vem do Play, como em `2a` e `12b`: valor e moeda mudam por país, e o app só mostra
  /// o que a loja informou. Nulo enquanto a loja não respondeu — aí a linha fala só do que não
  /// depende de preço.
  final String? preco;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        color: Cores.containerVerde,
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
              const SizedBox(width: Medidas.espaco8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: const BoxDecoration(
                  color: Cores.acao,
                  borderRadius: Medidas.raioPillBorda,
                ),
                child: Text('1º MÊS GRÁTIS', style: Tipos.selo.copyWith(color: Cores.branco)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Sem anúncios · CSV e PDF ilimitados · Téo, o assistente de voz',
            // `1l` — 90% do verde escuro: a lista fica um degrau atrás do título do card.
            style: Tipos.descricaoDoPro.copyWith(color: Cores.acaoEscura.withValues(alpha: 0.9)),
          ),
          const SizedBox(height: 14),
          _BotaoDoPro(rotulo: 'Experimentar 1 mês grátis', aoTocar: aoAssinar),
          const SizedBox(height: Medidas.espaco8),
          Center(
            child: Text(
              preco == null
                  ? 'cancele quando quiser pelo Google Play'
                  : 'depois $preco/mês · cancele pelo Google Play',
              style: Tipos.minimo.copyWith(color: Cores.acaoEscura),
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
      color: Cores.acao,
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
              style: Tipos.botaoDoPro,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}
