import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'avisos.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:medeve_api/api.dart';

import '../dados/agenda.dart';
import '../dados/anuncios.dart';
import '../dados/anuncios_do_dispositivo.dart';
import '../dados/escuta.dart';
import '../dados/versao.dart';
import '../dados/lembretes.dart';
import '../dados/loja.dart';
import '../dados/links.dart';
import '../dados/sessao.dart';

/// Endereço da API. Trocado no build com `--dart-define=MEDEVE_API=...`.
const enderecoDaApi = String.fromEnvironment(
  'MEDEVE_API',
  defaultValue: 'https://api.medeve.atoslogos.com',
);

/// Cofre real do Android. Nos testes é sobrescrito por [CofreEmMemoria], que não depende de
/// plugin de plataforma — teste de widget não sobe canal nativo.
// Fora da cobertura: adaptador de três linhas sobre o plugin de armazenamento seguro. Não há
// lógica para verificar — cobrir exigiria simular o canal nativo, o que testaria o simulador e
// não o app. O comportamento de sessão é verificado contra `CofreEmMemoria`, e o armazenamento
// real é exercitado na jornada em emulador.
// coverage:ignore-start
class CofreSeguro implements CofreDeTokens {
  const CofreSeguro(this._armazenamento);

  final FlutterSecureStorage _armazenamento;

  @override
  Future<String?> ler(String chave) => _armazenamento.read(key: chave);

  @override
  Future<void> gravar(String chave, String valor) => _armazenamento.write(key: chave, value: valor);

  @override
  Future<void> apagar(String chave) => _armazenamento.delete(key: chave);
}

final cofreProvider = Provider<CofreDeTokens>((ref) {
  return const CofreSeguro(FlutterSecureStorage());
});
// coverage:ignore-end

/// Os lembretes de cobrança de `1l`.
final lembretesProvider = Provider<Lembretes>((ref) => LembretesDoAndroid());

/// Os anúncios de `5a`, `1k` e `1j`. Assinante recebe `SemAnuncios` (RN-152).
final anunciosProvider = ChangeNotifierProvider<Anuncios>((ref) => AnunciosDoAdMob());

/// A loja do Play, para a assinatura de `2a`.
final lojaProvider = Provider<Loja>((ref) => LojaDoPlay());

/// O reconhecimento de fala de `3c`.
final escutaProvider = Provider<Escuta>((ref) => EscutaDoAndroid());

/// A versão instalada, que `1l` mostra. Fronteira de plataforma como as outras.
final versaoProvider = Provider<VersaoDoApp>((ref) => const VersaoDoPacote());

/// A agenda do aparelho, para o "Escolher dos contatos" de `1g`.
final agendaProvider = Provider<Agenda>((ref) => const AgendaDoAndroid());

/// Quem abre WhatsApp, Play e as páginas de Termos e Privacidade.
final saidasProvider = Provider<Saidas>((ref) => const SaidasDoAndroid());

/// RN-162 — "Falar com o suporte" de `1m`, que toda tela de erro oferece a partir da segunda
/// falha seguida. Fica aqui porque são seis telas chamando a mesma coisa, e cinco delas tinham
/// ficado com o botão desabilitado por não passar nada.
void abrirSuporte(WidgetRef ref) =>
    unawaited(ref.read(saidasProvider).abrirEndereco(Enderecos.suporte));

/// O contador local do intersticial (RN-151), guardado no mesmo cofre dos tokens.
final politicaDeIntersticialProvider = Provider<PoliticaDeIntersticial>((ref) {
  return PoliticaDeIntersticial(cofre: ref.watch(cofreProvider));
});

/// Sinaliza que a sessão caiu de vez — o app leva o usuário para "Entrar" (`8c`).
final sessaoPerdidaProvider = StateProvider<int>((ref) => 0);

final sessaoProvider = Provider<GerenciadorDeSessao>((ref) {
  return GerenciadorDeSessao(
    cofre: ref.watch(cofreProvider),
    aoPerderASessao: () => ref.read(sessaoPerdidaProvider.notifier).state++,
  );
});

/// O `Client` do `package:http`. Sobrescrito nos testes por um `MockClient`, para nenhuma
/// suíte tocar a rede.
final clienteHttpProvider = Provider<http.Client>((ref) => http.Client());

/// Cliente da API. O endereço é sobrescrito nos testes de jornada.
final clienteProvider = Provider<ApiClient>((ref) {
  final cliente = ApiClient(
    basePath: ref.watch(enderecoProvider),
    authentication: AutenticacaoPorToken(ref.watch(sessaoProvider)),
  );
  cliente.addDefaultHeader('Accept', 'application/json');
  cliente.client = ref.watch(clienteHttpProvider);
  return cliente;
});

final enderecoProvider = Provider<String>((ref) => enderecoDaApi);

final contaApiProvider = Provider<ContaApi>((ref) => ContaApi(ref.watch(clienteProvider)));

final teoApiProvider = Provider<TeoApi>((ref) => TeoApi(ref.watch(clienteProvider)));

final devedoresApiProvider = Provider<DevedoresApi>(
  (ref) => DevedoresApi(ref.watch(clienteProvider)),
);

final acompanhamentoApiProvider = Provider<AcompanhamentoApi>(
  (ref) => AcompanhamentoApi(ref.watch(clienteProvider)),
);

/// RN-120 — um "Desfazer" mudou dados que outras telas estão mostrando.
///
/// O toast do desfazer sobrevive à tela que o criou: a pessoa pode tocá-lo já no Início, durante a
/// animação de saída do detalhe, ou com o detalhe da mesma pessoa reaberto. Decidir pela tela quem
/// relê deixava sempre um desses de fora, com o saldo de antes; com o sinal, quem está na tela relê.
final dadosMudaramProvider = StateProvider<int>((ref) => 0);

/// RN-120 — os journals cujo desfazer já saiu, de qualquer tela. O toast da tela velha e a pílula
/// da tela reaberta são de telas diferentes: com um controle por tela, os dois mandavam o POST, o
/// segundo levava 410, e o erro tomava o lugar de "Pagamento desfeito".
final desfazeresProvider = Provider<Desfazeres>((ref) => Desfazeres());

/// O que já saiu e o que está no ar, separados: tirar a faixa no segundo toque com o primeiro
/// ainda no ar a perdia de vez quando o primeiro falhava.
class Desfazeres {
  /// No ar: o segundo toque espera em silêncio, sem tirar nada da tela.
  final noAr = <String>{};

  /// Feitos: uma faixa que volta numa leitura velha sai no toque, sem mandar de novo.
  final feitos = <String>{};
}

/// Perfil de quem está logado (`1l`, `12b`). Nulo antes de entrar.
final perfilProvider = StateProvider<Perfil?>((ref) => null);

/// Quem está atrasado, pelo que o Início viu da última vez (RN-148). Nulo antes de a lista
/// carregar.
///
/// Fica fora do Início porque Ajustes também agenda: ligar o lembrete lá precisa saber a quem
/// ele vai se referir sem esperar a próxima abertura do app.
final lembreteDeHojeProvider = StateProvider<LembreteDeHoje?>((ref) => null);

/// RN-148 — o lembrete local refeito a partir do perfil e do que o Início viu.
///
/// O caminho único do agendamento: o Início chama depois de carregar a lista, e Ajustes depois
/// de salvar um interruptor. Antes de a lista carregar não há o que dizer, e nada muda.
Future<void> reagendarLembretes(WidgetRef ref) async {
  final perfil = ref.read(perfilProvider);
  final hoje = ref.read(lembreteDeHojeProvider);
  if (perfil == null || hoje == null) return;
  await ref
      .read(lembretesProvider)
      .sincronizar(avisarAtraso: perfil.lembreteAtraso, todoDia: perfil.lembreteDiario, hoje: hoje);
}

/// O que Ajustes não conseguiu salvar (`1l`).
///
/// Fora da tela porque a casca reconstrói `FluxoDeAjustes` a cada troca de aba: guardado no
/// `State`, o aviso morria junto com a tela, e a pessoa via a pele voltar sem explicação
/// nenhuma. É o único caminho em que o app desfaz algo que a pessoa acabou de pedir.
final falhaAoSalvarProvider = StateProvider<String?>((ref) => null);

/// O que o onboarding acumulou entre os passos 2 e 4.
@immutable
class RascunhoDaConta {
  const RascunhoDaConta({this.nome = '', this.email = ''});

  final String nome;
  final String email;

  RascunhoDaConta comNome(String valor) => RascunhoDaConta(nome: valor, email: email);
  RascunhoDaConta comEmail(String valor) => RascunhoDaConta(nome: nome, email: valor);
}

final rascunhoProvider = StateProvider<RascunhoDaConta>((ref) => const RascunhoDaConta());

/// `15b` — o Téo entra com overshoot uma vez por sessão. Vive fora da tela do Início porque ela
/// é montada de novo a cada volta de aba, e a segunda volta não é uma chegada.
final teoJaChegouProvider = StateProvider<bool>((ref) => false);

/// Onde os avisos aparecem (`12f`): no `Overlay` da raiz, e não dentro de uma tela.
final avisosProvider = Provider<Avisos>((ref) => const Avisos());
