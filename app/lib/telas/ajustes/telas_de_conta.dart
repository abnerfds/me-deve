import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/menus.dart';
import '../../design/componentes/onboarding.dart';
import '../../design/componentes/sheet.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `9a` — Alterar senha. Exige a senha atual (RN-105) e derruba as outras sessões.
class TelaAlterarSenha extends StatefulWidget {
  const TelaAlterarSenha({
    required this.aoSalvar,
    required this.aoVoltar,
    required this.aoEsquecerSenha,
    this.erroDoServidor,
    this.campoComErro,
    this.enviando = false,
    super.key,
  });

  final void Function(String atual, String nova) aoSalvar;
  final VoidCallback aoVoltar;

  /// Quem não lembra a atual sai por aqui, sem precisar deslogar.
  final VoidCallback aoEsquecerSenha;

  final String? erroDoServidor;
  final String? campoComErro;
  final bool enviando;

  @override
  State<TelaAlterarSenha> createState() => _TelaAlterarSenhaState();
}

class _TelaAlterarSenhaState extends State<TelaAlterarSenha> {
  final _atual = TextEditingController();
  final _nova = TextEditingController();
  String? _erroDaNova;

  @override
  void dispose() {
    _atual.dispose();
    _nova.dispose();
    super.dispose();
  }

  void _salvar() {
    if (_nova.text.runes.length < 8) {
      setState(() => _erroDaNova = 'A senha precisa ter pelo menos 8 caracteres');
      return;
    }
    setState(() => _erroDaNova = null);
    widget.aoSalvar(_atual.text, _nova.text);
  }

  @override
  Widget build(BuildContext context) {
    final erroDaAtual = widget.campoComErro == 'senha_atual' ? widget.erroDoServidor : null;
    final erroDaNova =
        _erroDaNova ?? (widget.campoComErro == 'nova_senha' ? widget.erroDoServidor : null);

    return MolduraDeConta(
      titulo: 'Alterar senha',
      aoVoltar: widget.aoVoltar,
      blocos: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CampoRotulado(
              rotulo: 'Senha atual',
              campo: CampoDeOnboarding(
                controlador: _atual,
                dica: '••••••',
                rotuloSemantico: 'Senha atual',
                erro: erroDaAtual,
                oculto: true,
                // `9a` — o olho só aparece no campo da senha nova.
                comOlho: false,
                compacto: true,
                // O desenho de `9a` mostra a tela com o teclado aberto: quem entra aqui veio
                // para digitar a senha atual, e um toque a menos é um toque a menos.
                autoFoco: true,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Semantics(
                container: true,
                button: true,
                label: 'Esqueci minha senha',
                excludeSemantics: true,
                // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
                // anuncia o botão e o duplo-toque não chama nada.
                onTap: widget.aoEsquecerSenha,
                // `12d` — o anel de foco vale para todo componente que recebe foco.
                child: AnelDeFoco.aoRedorDe(
                  raio: Medidas.espaco8,
                  child: InkWell(
                    onTap: widget.aoEsquecerSenha,
                    // `1u` — o texto tem 17 de altura; o alvo, 48.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                        // `9a` — 13/700, um degrau abaixo dos botões de texto de 14.
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Esqueci minha senha',
                            style: Tipos.rotulo.copyWith(color: context.cores.acao),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CampoRotulado(
              rotulo: 'Nova senha',
              campo: CampoDeOnboarding(
                controlador: _nova,
                dica: '••••••',
                rotuloSemantico: 'Nova senha',
                erro: erroDaNova,
                oculto: true,
                compacto: true,
                autoFoco: false,
                aoEnviar: _salvar,
              ),
            ),
            const SizedBox(height: 8),
            Text('Pelo menos 8 caracteres.', style: Tipos.minimo),
          ],
        ),
        BotaoMeDeve.primario(
          rotulo: 'Salvar nova senha',
          carregando: widget.enviando,
          aoTocar: _salvar,
        ),
      ],
    );
  }
}

/// `9b` — Sair. Bottom sheet, porque nada se perde: os dados ficam na nuvem.
///
/// A ação pedida é a primária — diferente de `9c`, que é destrutiva.
class SheetDeSair extends StatelessWidget {
  const SheetDeSair({
    required this.aoSair,
    required this.aoCancelar,
    this.enviando = false,
    super.key,
  });

  final VoidCallback aoSair;
  final VoidCallback aoCancelar;
  final bool enviando;

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      children: [
        Text('Sair da conta?', style: Tipos.tituloTela),
        const SizedBox(height: Medidas.espaco8),
        Text(
          'Suas dívidas continuam salvas na nuvem. É só entrar de novo quando quiser.',
          style: Tipos.corpoLongo,
        ),
        const SizedBox(height: Medidas.espaco16),
        BotaoMeDeve.primario(rotulo: 'Sair', carregando: enviando, aoTocar: aoSair),
        const SizedBox(height: Medidas.espaco8),
        // Contornado de 56dp, não botão de texto: `9b` não é destrutivo, e o desenho dá às duas
        // saídas o mesmo peso — sair e ficar são escolhas equivalentes, nada se perde.
        BotaoMeDeve.contornado(rotulo: 'Cancelar', aoTocar: aoCancelar),
      ],
    );
  }
}

/// `9c` — Excluir conta. Requisito do Google Play.
///
/// É o único caso do app que pede a senha (RN-092): não tem volta nenhuma. A tela nomeia tudo
/// que se perde antes de pedir a confirmação.
class TelaExcluirConta extends StatefulWidget {
  const TelaExcluirConta({
    required this.aoExcluir,
    required this.aoCancelar,
    required this.aoVoltar,
    this.erroDoServidor,
    this.enviando = false,
    super.key,
  });

  final ValueChanged<String> aoExcluir;
  final VoidCallback aoCancelar;
  final VoidCallback aoVoltar;

  final String? erroDoServidor;
  final bool enviando;

  @override
  State<TelaExcluirConta> createState() => _TelaExcluirContaState();
}

class _TelaExcluirContaState extends State<TelaExcluirConta> {
  final _senha = TextEditingController();

  @override
  void dispose() {
    _senha.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MolduraDeConta(
      titulo: 'Excluir conta',
      aoVoltar: widget.aoVoltar,
      blocos: [
        _perdas(),
        CampoRotulado(
          rotulo: 'Digite sua senha pra confirmar',
          campo: CampoDeOnboarding(
            controlador: _senha,
            dica: '••••••',
            rotuloSemantico: 'Sua senha',
            erro: widget.erroDoServidor,
            oculto: true,
            // `9c` — só os pontinhos e o cursor vermelho; não há senha sendo criada aqui.
            comOlho: false,
            compacto: true,
            destrutivo: true,
            // Como `9a`, o desenho abre com o teclado: o campo é a única coisa a fazer na tela.
            autoFoco: true,
          ),
        ),
        BotaoMeDeve.destrutivo(
          rotulo: 'Excluir minha conta',
          carregando: widget.enviando,
          aoTocar: () => unawaited(_confirmar(context)),
        ),
        Center(
          child: BotaoDeTexto(
            rotulo: 'Cancelar',
            cor: context.cores.textoSecundario,
            aoTocar: widget.aoCancelar,
          ),
        ),
        // O link da exclusão pela web mora em Ajustes (`1l`), que é onde `12f` o pede e onde o
        // Play o procura. Aqui embaixo ele oferecia uma saída paralela na tela que já é a saída.
      ],
    );
  }

  /// A confirmação padrão do app (`4c`): sheet, nomeia a perda, botão com o verbo.
  ///
  /// Antes ela brotava no meio da página, empurrando o resto para baixo — o que faz a pessoa
  /// perder de vista o botão que acabou de tocar.
  Future<void> _confirmar(BuildContext context) async {
    await abrirSheet<void>(
      context,
      (contexto) => ConfirmacaoDestrutiva(
        titulo: 'Tem certeza?',
        mensagem: 'Sua conta e tudo que está nela some agora. Não dá pra desfazer.',
        rotuloDaAcao: 'Excluir minha conta',
        enviando: widget.enviando,
        aoConfirmar: () {
          Navigator.of(contexto).pop();
          widget.aoExcluir(_senha.text);
        },
        aoCancelar: () => Navigator.of(contexto).pop(),
      ),
    );
  }

  /// O bloco vermelho de `9c`: o aviso e as três perdas dentro dele.
  ///
  /// O desenho põe os dois num container `#FCE8E6` de raio 18 — soltos na página, como estavam,
  /// eles leem como texto de apoio, e o que é para pesar não pesa.
  Widget _perdas() {
    const itens = [
      'Todas as dívidas e pagamentos anotados',
      'Seu histórico com o Téo',
      'A assinatura Pro é cancelada no Google Play',
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: context.cores.containerVermelho,
        borderRadius: BorderRadius.all(Radius.circular(18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Isso apaga tudo, pra sempre', style: Tipos.avisoDaExclusao),
          const SizedBox(height: Medidas.espaco8),
          for (final item in itens) Text('· $item', style: Tipos.itemDaExclusao),
        ],
      ),
    );
  }
}
