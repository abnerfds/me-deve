import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/onboarding.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `1c` — Onboarding 2 de 4: nome.
class TelaNome extends StatefulWidget {
  const TelaNome({
    required this.valorInicial,
    required this.aoContinuar,
    required this.aoEntrar,
    this.faixa,
    super.key,
  });

  final String valorInicial;
  final ValueChanged<String> aoContinuar;
  final VoidCallback aoEntrar;

  /// `49c` — o convite esperando. Com ele, a frase avisa que o nome aparece para quem convidou.
  final Widget? faixa;

  @override
  State<TelaNome> createState() => _TelaNomeState();
}

class _TelaNomeState extends State<TelaNome> {
  late final _controlador = TextEditingController(text: widget.valorInicial);
  String? _erro;

  @override
  void initState() {
    super.initState();
    // `12d` — o botão nasce desabilitado e acende quando o campo obrigatório tem conteúdo.
    _controlador.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  /// Vazio de verdade — texto cru, não aparado. Espaço em branco acende o botão, e quem diz que
  /// não serve é a mensagem de `11b` no envio; desabilitar por `trim` esconderia o porquê.
  bool get _vazio => _controlador.text.isEmpty;

  void _enviar() {
    // `11b` — a validação acontece no envio, nunca enquanto digita.
    final nome = _controlador.text.trim();
    if (nome.isEmpty) {
      setState(() => _erro = 'Digite seu nome');
      return;
    }
    setState(() => _erro = null);
    widget.aoContinuar(nome);
  }

  @override
  Widget build(BuildContext context) {
    return MolduraDeOnboarding(
      // `49c` — vindo do convite não há boas-vindas: o nome é o passo 1 de 3.
      passo: widget.faixa == null ? 2 : 1,
      totalDePassos: widget.faixa == null ? 4 : 3,
      faixa: widget.faixa,
      titulo: 'Como podemos te chamar?',
      subtitulo: widget.faixa == null
          ? 'É assim que o app e o Téo vão falar com você.'
          : 'É assim que o app e o Téo vão falar com você. Quem te convidou também vê esse nome.',
      campos: [
        CampoDeOnboarding(
          controlador: _controlador,
          dica: 'Marina',
          rotuloSemantico: 'Seu nome',
          erro: _erro,
          capitalizacao: TextCapitalization.words,
          aoEnviar: _enviar,
        ),
      ],
      acao: BotaoMeDeve.primario(rotulo: 'Continuar', aoTocar: _vazio ? null : _enviar),
      rodape: Center(
        child: Semantics(
          button: true,
          label: 'Já tenho conta, entrar',
          // O rótulo já diz tudo; sem isto o leitor de tela
          // repetiria o texto em dois nós.
          excludeSemantics: true,
          // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
          // anuncia o botão e o duplo-toque não chama nada.
          onTap: widget.aoEntrar,
          // `12d` — o anel de foco vale para todo componente que recebe foco.
          child: AnelDeFoco.aoRedorDe(
            raio: Medidas.espaco8,
            child: InkWell(
              onTap: widget.aoEntrar,
              // `1u` — 48 de alvo no rodapé de `1c`.
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                  child: Text.rich(
                    TextSpan(
                      style: Tipos.apoio,
                      children: [
                        const TextSpan(text: 'Já tenho conta · '),
                        TextSpan(
                          text: 'Entrar',
                          style: Tipos.apoio.copyWith(
                            color: context.cores.acao,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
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

/// `8a` — Onboarding 3 de 4: e-mail.
class TelaEmail extends StatefulWidget {
  const TelaEmail({required this.valorInicial, required this.aoContinuar, this.faixa, super.key});

  final String valorInicial;
  final ValueChanged<String> aoContinuar;

  /// `49c`.
  final Widget? faixa;

  @override
  State<TelaEmail> createState() => _TelaEmailState();
}

class _TelaEmailState extends State<TelaEmail> {
  late final _controlador = TextEditingController(text: widget.valorInicial);
  String? _erro;

  @override
  void initState() {
    super.initState();
    // `12d` — o botão nasce desabilitado e acende quando o campo obrigatório tem conteúdo.
    _controlador.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  /// Vazio de verdade — texto cru, não aparado. Espaço em branco acende o botão, e quem diz que
  /// não serve é a mensagem de `11b` no envio; desabilitar por `trim` esconderia o porquê.
  bool get _vazio => _controlador.text.isEmpty;

  void _enviar() {
    final email = _controlador.text.trim();
    if (!emailParecValido(email)) {
      setState(() => _erro = 'Digite um e-mail válido');
      return;
    }
    setState(() => _erro = null);
    widget.aoContinuar(email);
  }

  @override
  Widget build(BuildContext context) {
    return MolduraDeOnboarding(
      // `49e`.
      passo: widget.faixa == null ? 3 : 2,
      totalDePassos: widget.faixa == null ? 4 : 3,
      faixa: widget.faixa,
      titulo: 'E o seu e-mail?',
      subtitulo: 'Suas dívidas ficam salvas na nuvem — trocou de celular, está tudo lá.',
      campos: [
        CampoDeOnboarding(
          controlador: _controlador,
          dica: 'marina@gmail.com',
          rotuloSemantico: 'Seu e-mail',
          erro: _erro,
          tipoDeTeclado: TextInputType.emailAddress,
          formatadores: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          aoEnviar: _enviar,
        ),
      ],
      acao: BotaoMeDeve.primario(rotulo: 'Continuar', aoTocar: _vazio ? null : _enviar),
    );
  }
}

/// `8b` — Onboarding 4 de 4: senha. É aqui que a conta nasce.
class TelaSenha extends StatefulWidget {
  const TelaSenha({
    required this.aoCriarConta,
    required this.aoIrParaEntrar,
    this.erroDoServidor,
    this.enviando = false,
    this.faixa,
    super.key,
  });

  /// `49c`.
  final Widget? faixa;

  /// Chamado com a senha já validada localmente; o backend revalida (RN-004).
  final ValueChanged<String> aoCriarConta;

  /// `11b` — o e-mail repetido só aparece aqui, no envio; a saída sublinhada da mensagem
  /// ("· Entrar") leva para `8c`.
  final VoidCallback aoIrParaEntrar;

  /// Mensagem vinda da API — "Esse e-mail já tem conta · Entrar", por exemplo (RN-001).
  final String? erroDoServidor;

  final bool enviando;

  @override
  State<TelaSenha> createState() => _TelaSenhaState();
}

class _TelaSenhaState extends State<TelaSenha> {
  final _controlador = TextEditingController();
  String? _erroLocal;

  @override
  void initState() {
    super.initState();
    // `12d` — o botão nasce desabilitado e acende quando o campo obrigatório tem conteúdo.
    _controlador.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  /// Vazio de verdade — texto cru, não aparado. Espaço em branco acende o botão, e quem diz que
  /// não serve é a mensagem de `11b` no envio; desabilitar por `trim` esconderia o porquê.
  bool get _vazio => _controlador.text.isEmpty;

  void _enviar() {
    final senha = _controlador.text;
    if (senha.runes.length < 8) {
      setState(() => _erroLocal = 'A senha precisa ter pelo menos 8 caracteres');
      return;
    }
    setState(() => _erroLocal = null);
    widget.aoCriarConta(senha);
  }

  @override
  Widget build(BuildContext context) {
    return MolduraDeOnboarding(
      // `49f`.
      passo: widget.faixa == null ? 4 : 3,
      totalDePassos: widget.faixa == null ? 4 : 3,
      faixa: widget.faixa,
      titulo: 'Crie uma senha',
      subtitulo: 'Pelo menos 8 caracteres. Só você acessa suas dívidas.',
      campos: [
        CampoDeOnboarding(
          controlador: _controlador,
          dica: '••••••',
          rotuloSemantico: 'Sua senha',
          erro: _erroLocal ?? widget.erroDoServidor,
          aoTocarNaSaidaDoErro: widget.aoIrParaEntrar,
          oculto: true,
          aoEnviar: _enviar,
        ),
      ],
      acao: BotaoMeDeve.primario(
        rotulo: 'Criar conta',
        carregando: widget.enviando,
        aoTocar: _vazio ? null : _enviar,
      ),
      // `8b` — o aviso dos termos fica colado no botão, a 12: é uma nota de rodapé dele, não um
      // bloco à parte.
      espacoDoRodape: Medidas.espaco12,
      rodape: Center(
        child: Text.rich(
          textAlign: TextAlign.center,
          TextSpan(
            style: Tipos.minimo.copyWith(height: 1.5),
            children: [
              const TextSpan(text: 'Criando a conta, você aceita os '),
              TextSpan(
                text: 'Termos de Uso',
                style: Tipos.minimo.copyWith(
                  height: 1.5,
                  color: context.cores.textoSecundario,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const TextSpan(text: ' e a '),
              TextSpan(
                text: 'Privacidade',
                style: Tipos.minimo.copyWith(
                  height: 1.5,
                  color: context.cores.textoSecundario,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const TextSpan(text: '.'),
            ],
          ),
        ),
      ),
    );
  }
}

/// Espelha a validação do backend (RN-003). O servidor continua sendo a autoridade — isto aqui
/// só evita uma ida à rede para avisar o óbvio.
bool emailParecValido(String bruto) {
  final email = bruto.trim();
  return RegExp(r'^[^@\s]+@[^@\s.]+(\.[^@\s.]+)+$').hasMatch(email);
}
