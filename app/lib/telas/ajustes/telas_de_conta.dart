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
    if (_nova.text.length < 6) {
      setState(() => _erroDaNova = 'A senha precisa ter pelo menos 6 caracteres');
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

    return MolduraDeOnboarding(
      aoVoltar: widget.aoVoltar,
      espacoEntreBlocos: Medidas.espaco16,
      espacoDoSubtitulo: 10,
      titulo: 'Alterar senha',
      subtitulo: 'Trocar a senha desconecta seus outros aparelhos.',
      campos: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CampoDeOnboarding(
              controlador: _atual,
              dica: 'Senha atual',
              rotuloSemantico: 'Senha atual',
              erro: erroDaAtual,
              oculto: true,
              compacto: true,
              autoFoco: false,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Semantics(
                container: true,
                button: true,
                label: 'Esqueci minha senha',
                excludeSemantics: true,
                child: InkWell(
                  onTap: widget.aoEsquecerSenha,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    child: Text('Esqueci minha senha', style: Tipos.acaoTexto),
                  ),
                ),
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CampoDeOnboarding(
              controlador: _nova,
              dica: 'Nova senha',
              rotuloSemantico: 'Nova senha',
              erro: erroDaNova,
              oculto: true,
              compacto: true,
              autoFoco: false,
              aoEnviar: _salvar,
            ),
            const SizedBox(height: 6),
            Text('Pelo menos 6 caracteres.', style: Tipos.minimo),
          ],
        ),
      ],
      acao: BotaoMeDeve.primario(
        rotulo: 'Salvar nova senha',
        carregando: widget.enviando,
        aoTocar: _salvar,
      ),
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
        const SizedBox(height: Medidas.espaco12),
        Text(
          'Suas dívidas continuam salvas na nuvem. É só entrar de novo quando quiser.',
          style: Tipos.corpoLongo,
        ),
        const SizedBox(height: Medidas.espaco24),
        BotaoMeDeve.primario(rotulo: 'Sair', carregando: enviando, aoTocar: aoSair),
        const SizedBox(height: Medidas.espaco8),
        Center(
          child: BotaoDeTexto(rotulo: 'Cancelar', cor: Cores.textoSecundario, aoTocar: aoCancelar),
        ),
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
    required this.aoAbrirExclusaoNaWeb,
    this.erroDoServidor,
    this.enviando = false,
    super.key,
  });

  final ValueChanged<String> aoExcluir;
  final VoidCallback aoCancelar;
  final VoidCallback aoVoltar;

  /// O Play exige que a exclusão também exista fora do app, e que a página esteja linkada aqui
  /// (`12f`: medeve.app/excluir-conta).
  final VoidCallback aoAbrirExclusaoNaWeb;

  final String? erroDoServidor;
  final bool enviando;

  @override
  State<TelaExcluirConta> createState() => _TelaExcluirContaState();
}

class _TelaExcluirContaState extends State<TelaExcluirConta> {
  final _senha = TextEditingController();
  bool _confirmando = false;

  @override
  void dispose() {
    _senha.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Cores.superficie,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BotaoVoltar(aoTocar: widget.aoVoltar, circular: true),
              const SizedBox(height: Medidas.espaco16),
              Text('Excluir conta', style: Tipos.tituloTela),
              const SizedBox(height: Medidas.espaco24),
              Text('Isso apaga tudo, pra sempre', style: Tipos.tituloDeEstado),
              const SizedBox(height: Medidas.espaco12),
              _perdas(),
              const SizedBox(height: Medidas.espaco24),
              Text('Digite sua senha pra confirmar', style: Tipos.rotuloDeCampoDeConta),
              const SizedBox(height: Medidas.espaco8),
              CampoDeOnboarding(
                controlador: _senha,
                dica: '••••••',
                rotuloSemantico: 'Sua senha',
                erro: widget.erroDoServidor,
                oculto: true,
                compacto: true,
                autoFoco: false,
              ),
              const SizedBox(height: Medidas.espaco24),
              BotaoMeDeve.destrutivo(
                rotulo: 'Excluir minha conta',
                carregando: widget.enviando,
                aoTocar: () => setState(() => _confirmando = true),
              ),
              const SizedBox(height: Medidas.espaco8),
              Center(
                child: BotaoDeTexto(
                  rotulo: 'Cancelar',
                  cor: Cores.textoSecundario,
                  aoTocar: widget.aoCancelar,
                ),
              ),
              const SizedBox(height: Medidas.espaco16),
              Center(
                child: BotaoDeTexto(
                  rotulo: 'Excluir pelo site',
                  cor: Cores.textoSecundario,
                  aoTocar: widget.aoAbrirExclusaoNaWeb,
                ),
              ),
              if (_confirmando) ...[
                const SizedBox(height: Medidas.espaco16),
                // A confirmação padrão do app (`4c`): nomeia a perda, botão com o verbo.
                ConfirmacaoDestrutiva(
                  titulo: 'Tem certeza?',
                  mensagem:
                      'Sua conta e tudo que está nela some agora. '
                      'Não dá pra desfazer.',
                  rotuloDaAcao: 'Excluir minha conta',
                  enviando: widget.enviando,
                  aoConfirmar: () => widget.aoExcluir(_senha.text),
                  aoCancelar: () => setState(() => _confirmando = false),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _perdas() {
    const itens = [
      'Todas as dívidas e pagamentos anotados',
      'Seu histórico com o Téo',
      'A assinatura Pro é cancelada no Google Play',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in itens)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('· ', style: Tipos.corpoLongo),
                Expanded(child: Text(item, style: Tipos.corpoLongo)),
              ],
            ),
          ),
      ],
    );
  }
}
