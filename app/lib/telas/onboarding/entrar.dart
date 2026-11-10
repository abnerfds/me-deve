import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/onboarding.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import 'passos.dart';

/// `8c` — "Bom te ver de novo". Chega-se aqui pelo link "Já tenho conta" de `1c`.
class TelaEntrar extends StatefulWidget {
  const TelaEntrar({
    required this.aoEntrar,
    required this.aoCriarConta,
    required this.aoEsquecerSenha,
    this.erroDoServidor,
    this.campoComErro,
    this.enviando = false,
    this.faixa,
    super.key,
  });

  /// `49b` — o convite esperando: "Entre pra abrir o convite."
  final Widget? faixa;

  final void Function(String email, String senha) aoEntrar;
  final VoidCallback aoCriarConta;
  final VoidCallback aoEsquecerSenha;

  /// "Senha incorreta · Esqueci minha senha" (RN-101).
  final String? erroDoServidor;

  /// Qual campo a mensagem do servidor acompanha.
  final String? campoComErro;

  final bool enviando;

  @override
  State<TelaEntrar> createState() => _TelaEntrarState();
}

class _TelaEntrarState extends State<TelaEntrar> {
  final _email = TextEditingController();
  final _senha = TextEditingController();
  String? _erroDoEmail;
  String? _erroDaSenha;

  @override
  void initState() {
    super.initState();
    // `12d` — "Entrar" só acende com e-mail e senha preenchidos.
    _email.addListener(() => setState(() {}));
    _senha.addListener(() => setState(() {}));
  }

  bool get _incompleto => _email.text.trim().isEmpty || _senha.text.isEmpty;

  @override
  void dispose() {
    _email.dispose();
    _senha.dispose();
    super.dispose();
  }

  void _enviar() {
    final email = _email.text.trim();
    if (!emailParecValido(email)) {
      setState(() {
        _erroDoEmail = 'Digite um e-mail válido';
        _erroDaSenha = null;
      });
      return;
    }
    setState(() {
      _erroDoEmail = null;
      _erroDaSenha = null;
    });
    widget.aoEntrar(email, _senha.text);
  }

  @override
  Widget build(BuildContext context) {
    // O erro do servidor vem com o campo ao qual se prende (`11b`).
    final erroDoEmail =
        _erroDoEmail ?? (widget.campoComErro == 'email' ? widget.erroDoServidor : null);
    final erroDaSenha =
        _erroDaSenha ?? (widget.campoComErro != 'email' ? widget.erroDoServidor : null);

    return MolduraDeOnboarding(
      faixa: widget.faixa,
      espacoEntreBlocos: Medidas.espaco16,
      espacoDoSubtitulo: 10,
      titulo: 'Bom te ver de novo',
      subtitulo: 'Entre pra abrir suas dívidas em qualquer aparelho.',
      campos: [
        CampoDeOnboarding(
          controlador: _email,
          dica: 'marina@gmail.com',
          rotuloSemantico: 'Seu e-mail',
          erro: erroDoEmail,
          compacto: true,
          // O foco começa aqui, no primeiro campo, como `9a` faz. Estava no campo de senha: numa
          // tela recém-aberta e vazia, as primeiras teclas de quem chega iam para a senha.
          autoFoco: true,
          tipoDeTeclado: TextInputType.emailAddress,
          formatadores: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
        ),
        CampoDeOnboarding(
          controlador: _senha,
          dica: '••••••',
          rotuloSemantico: 'Sua senha',
          erro: erroDaSenha,
          // `11b` — "Senha incorreta · Esqueci minha senha": a saída sublinhada leva a `11e`.
          aoTocarNaSaidaDoErro: widget.aoEsquecerSenha,
          oculto: true,
          compacto: true,
          autoFoco: false,
          aoEnviar: _enviar,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Semantics(
            container: true,
            button: true,
            label: 'Esqueci minha senha',
            // A ação fica no nó anunciado: sem ela o TalkBack lê o botão e o
            // duplo-toque não chama nada.
            onTap: widget.aoEsquecerSenha,
            // `excludeSemantics`: sem ele o `InkWell` publica um segundo nó tocável dentro deste,
            // e `8c` anunciava "Esqueci minha senha" duas vezes.
            excludeSemantics: true,
            // `12d` — o anel de foco vale para todo componente que recebe foco.
            child: AnelDeFoco.aoRedorDe(
              raio: Medidas.espaco8,
              child: InkWell(
                onTap: widget.aoEsquecerSenha,
                // O texto tem 19 de altura; o alvo, 48 (`1u`). Sem o mínimo, a saída de quem
                // esqueceu a senha ficava com metade do alvo que o Android pede.
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        'Esqueci minha senha',
                        style: Tipos.acaoTexto.copyWith(color: context.cores.acao),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
      acao: BotaoMeDeve.primario(
        rotulo: 'Entrar',
        rotuloNoEnvio: 'Entrando…',
        carregando: widget.enviando,
        aoTocar: _incompleto ? null : _enviar,
      ),
      // `8c` fecha com 16 até o rodapé; `1c`, com 24.
      espacoDoRodape: Medidas.espaco16,
      rodape: Center(
        child: Semantics(
          button: true,
          label: 'Primeira vez aqui? Criar conta',
          // O rótulo já diz tudo; sem isto o leitor de tela
          // repetiria o texto em dois nós.
          excludeSemantics: true,
          // O toque vive no nó: `excludeSemantics` apaga a ação do filho, e sem ela o TalkBack
          // anuncia o botão e o duplo-toque não chama nada.
          onTap: widget.aoCriarConta,
          // `12d` — o anel de foco vale para todo componente que recebe foco.
          child: AnelDeFoco.aoRedorDe(
            raio: Medidas.espaco8,
            child: InkWell(
              onTap: widget.aoCriarConta,
              // `1u` — 48 de alvo no rodapé de `8c`.
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                  child: Text.rich(
                    TextSpan(
                      style: Tipos.apoio,
                      children: [
                        const TextSpan(text: 'Primeira vez aqui? '),
                        TextSpan(
                          text: 'Criar conta',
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

/// `11e` — "Esqueceu a senha?".
///
/// Depois do envio a mesma tela vira confirmação: "Link enviado — confere tua caixa de entrada",
/// com o botão "Abrir e-mail". A API responde 202 exista ou não a conta (RN-103), então esta
/// tela **nunca** revela se o e-mail está cadastrado.
class TelaEsqueciSenha extends StatefulWidget {
  const TelaEsqueciSenha({
    required this.aoEnviarLink,
    required this.aoVoltar,
    required this.aoAbrirEmail,
    this.emailInicial,
    this.enviado = false,
    this.enviando = false,
    this.erroDoServidor,
    super.key,
  });

  final ValueChanged<String> aoEnviarLink;
  final VoidCallback aoVoltar;
  final VoidCallback aoAbrirEmail;

  /// Quando `11e` é aberta de dentro de `9a`, o e-mail da conta já é conhecido e vem preenchido.
  final String? emailInicial;

  final bool enviado;
  final bool enviando;

  /// Falha de rede — sem isto o toque no botão não daria retorno nenhum.
  final String? erroDoServidor;

  @override
  State<TelaEsqueciSenha> createState() => _TelaEsqueciSenhaState();
}

class _TelaEsqueciSenhaState extends State<TelaEsqueciSenha> {
  late final _email = TextEditingController(text: widget.emailInicial ?? '');
  String? _erro;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _enviar() {
    final email = _email.text.trim();
    if (!emailParecValido(email)) {
      setState(() => _erro = 'Digite um e-mail válido');
      return;
    }
    setState(() => _erro = null);
    widget.aoEnviarLink(email);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.enviado) {
      return MolduraDeOnboarding(
        aoVoltar: widget.aoVoltar,
        titulo: 'Link enviado',
        subtitulo: 'Confere tua caixa de entrada — o link vale por 1 hora.',
        campos: const [],
        acao: BotaoMeDeve.primario(rotulo: 'Abrir e-mail', aoTocar: widget.aoAbrirEmail),
      );
    }

    return MolduraDeOnboarding(
      aoVoltar: widget.aoVoltar,
      titulo: 'Esqueceu a senha?',
      subtitulo: 'Digite seu e-mail e a gente manda um link pra criar uma nova.',
      campos: [
        CampoDeOnboarding(
          controlador: _email,
          dica: 'marina@gmail.com',
          rotuloSemantico: 'Seu e-mail',
          erro: _erro ?? widget.erroDoServidor,
          tipoDeTeclado: TextInputType.emailAddress,
          formatadores: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
          aoEnviar: _enviar,
        ),
      ],
      acao: BotaoMeDeve.primario(
        rotulo: 'Enviar link',
        carregando: widget.enviando,
        aoTocar: _enviar,
      ),
    );
  }
}
