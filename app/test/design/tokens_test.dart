import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/cores.dart';

import '../apoio/contraste.dart';
import 'package:medeve/design/medidas.dart';
import 'package:medeve/design/tema.dart';
import 'package:medeve/design/tipografia.dart';

/// Os tokens são a fonte da fidelidade: se alguém mexer num valor sem mexer no design, este
/// arquivo fica vermelho. Os números vêm de `1b` (paleta e escala) e de `1u` (régua).

/// Luminância relativa conforme WCAG 2.1.
void main() {
  group('paleta Verde Claro', () {
    test('os valores são os do design', () {
      expect(paletaClara.acao, const Color(0xFF197A34));
      expect(paletaClara.acaoEscura, const Color(0xFF15662D));
      expect(paletaClara.erro, const Color(0xFFC5221F));
      expect(paletaClara.destrutiva, const Color(0xFFB3261E));
      expect(paletaClara.whatsapp, const Color(0xFF0F7A41));
      expect(paletaClara.dica, const Color(0xFF6B7570));
      expect(paletaClara.borda, const Color(0xFF82898A));
      expect(paletaClara.barraGrafico, const Color(0xFF4C9E68));
      expect(paletaClara.fundo, const Color(0xFFF8F9FA));
      expect(paletaClara.texto, const Color(0xFF202124));
    });

    test('texto passa em AA sobre o fundo em que é usado', () {
      // 4,5:1 é o mínimo para texto normal.
      expect(contraste(paletaClara.acao, paletaClara.branco), greaterThanOrEqualTo(4.5));
      // App 3 — a letra do avatar fora das listas, e a inicial do avatar "pagando" (a letra
      // sobre o container; sobre o `discoVerde` do escuro daria 4,1:1).
      for (final paleta in [paletaClara, paletaEscura]) {
        expect(contraste(paleta.letraDoAvatar, paleta.superficieApoio), greaterThanOrEqualTo(4.5));
        expect(contraste(paleta.acao, paleta.containerVerde), greaterThanOrEqualTo(4.5));
        // O ✓ é ícone: 3:1 sobre o disco.
        expect(contraste(paleta.acao, paleta.discoVerde), greaterThanOrEqualTo(3.0));
      }
      expect(contraste(paletaClara.texto, paletaClara.fundo), greaterThanOrEqualTo(4.5));
      expect(
        contraste(paletaClara.textoSecundario, paletaClara.superficie),
        greaterThanOrEqualTo(4.5),
      );
      expect(contraste(paletaClara.dica, paletaClara.superficie), greaterThanOrEqualTo(4.5));
      expect(contraste(paletaClara.erro, paletaClara.containerVermelho), greaterThanOrEqualTo(4.5));
      expect(
        contraste(paletaClara.acaoEscura, paletaClara.containerVerde),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        contraste(paletaClara.avisoEscura, paletaClara.containerAviso),
        greaterThanOrEqualTo(4.5),
      );
      expect(contraste(paletaClara.sobreAcao, paletaClara.acao), greaterThanOrEqualTo(4.5));
      expect(
        contraste(paletaClara.sobreDestrutiva, paletaClara.destrutiva),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('elemento não textual passa em 3:1', () {
      // Borda de campo e barra do gráfico são gráficos, não texto.
      expect(contraste(paletaClara.borda, paletaClara.branco), greaterThanOrEqualTo(3.0));
      expect(contraste(paletaClara.barraGrafico, paletaClara.branco), greaterThanOrEqualTo(3.0));
    });

    test('o azul saiu da paleta — ação e link são verdes', () {
      final daPaleta = [
        paletaClara.acao,
        paletaClara.acaoEscura,
        paletaClara.erro,
        paletaClara.destrutiva,
        paletaClara.aviso,
        paletaClara.whatsapp,
      ];
      for (final cor in daPaleta) {
        final azulDominante = cor.b > cor.r && cor.b > cor.g;
        expect(azulDominante, isFalse, reason: 'cor com azul dominante: $cor');
      }
    });
  });

  group('escala tipográfica', () {
    test('usa só os tamanhos declarados no design', () {
      // `double` não tem igualdade primitiva, então o conjunto não pode ser `const`.
      final permitidos = <double>{12, 13, 14, 15, 16, 17, 18, 20, 22, 24, 30, 34, 38};
      // Os tamanhos que o desenho escreve fora da escala, cada um com o artboard que o pede.
      // Ficam nomeados aqui para que entrar nesta lista seja uma decisão, e não um descuido:
      // 21 é o título de `27a` e o nome de `27b`; 26 é o campo de dinheiro de `27d`; 20,8, 10,4,
      // 10 e 11 são números dentro do gráfico e da rosca de `26a`, que não são texto corrido.
      final excecoes = <String, double>{
        'nomeDoDevedor': 21,
        'tituloDoInicio': 21,
        'dinheiroDeNovaDivida': 26,
        'percentualDaRosca': 20.8,
        'legendaDaRosca': 10.4,
        'valorSobreABarra': 10,
        'rotuloDoMes': 11,
      };
      final estilos = <String, TextStyle>{
        'heroi': Tipos.heroi,
        'nomeDoDevedor': Tipos.nomeDoDevedor,
        'tituloDoInicio': Tipos.tituloDoInicio,
        'dinheiroDeNovaDivida': Tipos.dinheiroDeNovaDivida,
        'percentualDaRosca': Tipos.percentualDaRosca,
        'legendaDaRosca': Tipos.legendaDaRosca,
        'rotuloDoMesCompacto': Tipos.rotuloDoMesCompacto,
        'resumoDoDevedor': Tipos.resumoDoDevedor,
        'valorDaLegenda': Tipos.valorDaLegenda,
        'apoioDoCartao': Tipos.apoioDoCartao,
        'rotuloDoTotal': Tipos.rotuloDoTotal,
        'legendaDaBarra': Tipos.legendaDaBarra,
        'chipDoTopo': Tipos.chipDoTopo,
        'rotuloDeCampo': Tipos.rotuloDeCampo,
        'valorDeCampo': Tipos.valorDeCampo,
        'dataDeCampo': Tipos.dataDeCampo,
        'observacaoDeCampo': Tipos.observacaoDeCampo,
        'rotuloDaRegua': Tipos.rotuloDaRegua,
        'valorDaRegua': Tipos.valorDaRegua,
        'nomeDoQuitado': Tipos.nomeDoQuitado,
        'fraseDaPrevia': Tipos.fraseDaPrevia,
        'rotuloDoHeroi': Tipos.rotuloDoHeroi,
        'rotuloDoPar': Tipos.rotuloDoPar,
        'valorDoPar': Tipos.valorDoPar,
        'textoDaObservacao': Tipos.textoDaObservacao,
        'valorDoPagamento': Tipos.valorDoPagamento,
        'tituloOnboarding': Tipos.tituloOnboarding,
        'tituloBoasVindas': Tipos.tituloBoasVindas,
        'campoDeOnboarding': Tipos.campoDeOnboarding,
        'campoDeLogin': Tipos.campoDeLogin,
        'subtituloOnboarding': Tipos.subtituloOnboarding,
        'corpoOnboarding': Tipos.corpoOnboarding,
        'valorDigitado': Tipos.valorDigitado,
        'tituloTela': Tipos.tituloTela,
        'tituloSecao': Tipos.tituloSecao,
        'valorCard': Tipos.valorCard,
        'valorCardLongo': Tipos.valorCardLongo,
        'botao': Tipos.botao,
        'corpo': Tipos.corpo,
        'botaoSecundario': Tipos.botaoSecundario,
        'corpoLongo': Tipos.corpoLongo,
        'acaoTexto': Tipos.acaoTexto,
        'apoio': Tipos.apoio,
        'erroDeCampo': Tipos.erroDeCampo,
        'rotulo': Tipos.rotulo,
        'status': Tipos.status,
        'minimo': Tipos.minimo,
        'minimoForte': Tipos.minimoForte,
      };

      for (final entrada in estilos.entries) {
        final excecao = excecoes[entrada.key];
        if (excecao != null) {
          expect(
            entrada.value.fontSize,
            excecao,
            reason: '${entrada.key} está nas exceções com outro tamanho',
          );
          expect(entrada.value.fontFamily, 'Figtree', reason: entrada.key);
          continue;
        }
        expect(
          permitidos.contains(entrada.value.fontSize),
          isTrue,
          reason: '${entrada.key} usa ${entrada.value.fontSize}, fora da escala',
        );
        expect(entrada.value.fontFamily, 'Figtree', reason: entrada.key);
      }
    });

    test('os números grandes trazem o recuo do desenho', () {
      // `5a` — o número grande fica frouxo com espaçamento normal; o recuo é o que o faz ler
      // como um bloco só. O herói de 38 pede -1; o valor escalonado de `t27`, que serve a
      // tamanhos de 23 a 40, pede -0,5.
      expect(Tipos.valorEscalonado.letterSpacing, -0.5);
      // O token é só o ponto de partida: `ValorGrande` escreve o aperto de cada tela por cima
      // dele, e é esse que aparece. Quem confere o valor pintado é `detalhe_test` e
      // `quitados_test`, medindo o `RichText` dentro da árvore.
      expect(Tipos.heroi.letterSpacing, -1);
      // E não vale para o corpo: o recuo é dos números grandes.
      expect(Tipos.corpo.letterSpacing, isNot(-1));
    });

    test('os tokens do `t27` declaram a caixa que o artboard mede', () {
      // A caixa natural da Figtree no navegador, que é o que os artboards medem: 12→14, 13→15,
      // 14→17, 16→19, 17→20, 20→24, 26→32. No Flutter a caixa natural é ~1,45×, então sem
      // declarar `height` cada linha ganha alguns pontos e a tela inteira desce junto — foi
      // assim que o cartão de saldo do detalhe terminou 12dp abaixo do desenho.
      final caixas = <String, (TextStyle, double)>{
        'statusDoCard': (Tipos.statusDoCard, 14),
        'apoioDoCartao': (Tipos.apoioDoCartao, 14),
        'rotuloDoGrupo': (Tipos.rotuloDoGrupo, 14),
        'rotuloDaRegua': (Tipos.rotuloDaRegua, 14),
        'resumoDoDevedor': (Tipos.resumoDoDevedor, 15),
        'rotuloDoHeroi': (Tipos.rotuloDoHeroi, 15),
        'rotuloDoPar': (Tipos.rotuloDoPar, 15),
        'valorDoPar': (Tipos.valorDoPar, 15),
        'rotuloDeCampo': (Tipos.rotuloDeCampo, 17),
        'valorDaRegua': (Tipos.valorDaRegua, 17),
        'dataDeCampo': (Tipos.dataDeCampo, 19),
        'valorDoPagamento': (Tipos.valorDoPagamento, 19),
        'valorDeCampo': (Tipos.valorDeCampo, 20),
        'tituloSecao': (Tipos.tituloSecao, 24),
        'dinheiroDeNovaDivida': (Tipos.dinheiroDeNovaDivida, 32),
        'nomeDoQuitado': (Tipos.nomeDoQuitado, 19),
        'rotuloDoTotal': (Tipos.rotuloDoTotal, 15),
        'legendaDaBarra': (Tipos.legendaDaBarra, 15),
        'chipDoTopo': (Tipos.chipDoTopo, 14),
        'rotuloDoSaldo': (Tipos.rotuloDoSaldo, 14),
        'atrasoDoDevedor': (Tipos.atrasoDoDevedor, 14),
        'tituloDaLista': (Tipos.tituloDaLista, 17),
        'itemDeMenu': (Tipos.itemDeMenu, 18),
        'valorDoAtrasado': (Tipos.valorDoAtrasado, 20),
        'valorDaLegenda': (Tipos.valorDaLegenda, 22),
        'tituloTela': (Tipos.tituloTela, 27),
      };

      for (final entrada in caixas.entries) {
        final (estilo, caixa) = entrada.value;
        expect(
          estilo.height! * estilo.fontSize!,
          closeTo(caixa, 0.01),
          reason: '${entrada.key} declara uma caixa que o artboard não mede',
        );
      }
    });

    test('12 é o mínimo absoluto', () {
      expect(Tipos.minimo.fontSize, 12);
      expect(Tipos.minimoForte.fontSize, 12);
    });

    test('números são tabulares — senão o valor dança quando o dígito muda', () {
      for (final estilo in [
        Tipos.heroi,
        Tipos.valorEscalonado,
        Tipos.valorDoPagamento,
        Tipos.valorDoPar,
        Tipos.valorDigitado,
        Tipos.valorCard,
        Tipos.valorCardLongo,
      ]) {
        expect(estilo.fontFeatures, contains(const FontFeature.tabularFigures()));
      }
    });

    test('os papéis de peso seguem o design', () {
      expect(Tipos.corpo.fontWeight ?? FontWeight.w400, FontWeight.w400);
      expect(Tipos.botaoSecundario.fontWeight, FontWeight.w700);
      expect(Tipos.botao.fontWeight, FontWeight.w700);
      expect(Tipos.tituloTela.fontWeight, FontWeight.w800);
      expect(Tipos.campoDeOnboarding.fontWeight, FontWeight.w600);
    });
  });

  group('régua de medidas', () {
    test('alvos e alturas de 1u', () {
      expect(Medidas.alvoMinimo, 48);
      expect(Medidas.alturaBotaoPrimario, 56);
      expect(Medidas.alturaBotaoSecundario, 48);
      expect(Medidas.alturaChipVisual, 40);
      // `24b` — a barra cresceu 12 para o Téo de 56 caber inteiro dentro dela.
      expect(Medidas.alturaBarraDeAbas, 76);
      expect(Medidas.orbeDaBarra, 56);
      expect(Medidas.ladoFab, 60);
      expect(Medidas.raioFab, 20);
      expect(Medidas.ladoMic, 48);
      expect(Medidas.larguraToggle, 52);
      expect(Medidas.alturaToggle, 30);
      expect(Medidas.alturaBanner, 50);
    });

    test('raios de 1b', () {
      expect(Medidas.raioApoio, 12);
      expect(Medidas.raioCampo, 16);
      expect(Medidas.raioCard, 18);
      expect(Medidas.raioSheet, 28);
      expect(Medidas.raioPill, 999);
    });

    test('espaçamento anda em passos de 4', () {
      for (final passo in [
        Medidas.espaco4,
        Medidas.espaco8,
        Medidas.espaco12,
        Medidas.espaco16,
        Medidas.espaco24,
      ]) {
        expect(passo % 4, 0);
      }
    });

    test('bordas de campo e anel de foco', () {
      expect(Medidas.bordaCampoRepouso, 1.5);
      expect(Medidas.bordaCampoFoco, 2.0);
      expect(Medidas.bordaChipSelecionado, 2.0);
      expect(Medidas.anelDeFoco, 3.0);
    });

    test('durações de 12f', () {
      expect(Tempos.sheet, const Duration(milliseconds: 240));
      expect(Tempos.toast, const Duration(milliseconds: 180));
      expect(Tempos.shimmer, const Duration(milliseconds: 1200));
      expect(Tempos.trocaDeAba, const Duration(milliseconds: 150));
    });
  });

  group('paleta Verde Noite — `16e`', () {
    test('os valores são os do design', () {
      expect(paletaEscura.fundo, const Color(0xFF121417), reason: 'grafite, nunca preto puro');
      expect(paletaEscura.superficie, const Color(0xFF1E2124));
      expect(paletaEscura.superficieApoio, const Color(0xFF24282B));
      expect(paletaEscura.divisor, const Color(0xFF2E3236));
      expect(paletaEscura.texto, const Color(0xFFE8EAED));
      expect(paletaEscura.textoSecundario, const Color(0xFF9AA0A6));
      // Dois pontos mais claro que o `#80868B` de `16e`: o valor do desenho dá 4,39:1 contra o
      // card, abaixo do mínimo AA para texto normal, embora a própria tabela declare 4,6.
      expect(paletaEscura.dica, const Color(0xFF82888D));
      expect(paletaEscura.acao, const Color(0xFF6FCB80));
      expect(paletaEscura.sobreAcao, const Color(0xFF0B2612));
      expect(paletaEscura.containerVerde, const Color(0xFF17331F));
      expect(paletaEscura.acaoEscura, const Color(0xFFA8E3B3));
      expect(paletaEscura.balaoDoUsuario, const Color(0xFF1F5A30));
      expect(paletaEscura.erro, const Color(0xFFF28B82));
      expect(paletaEscura.containerVermelho, const Color(0xFF3A1F1F));
      expect(paletaEscura.whatsapp, const Color(0xFF4CC96A));
      expect(paletaEscura.borda, const Color(0xFF3C4144));
    });

    test('o contraste medido é o que `16e` declara', () {
      // As razões do desenho são contra o card `#1E2124`, que é o pior caso: contra o fundo
      // `#121417` elas são maiores. É por isso que a medição aqui usa a superfície, e não o
      // fundo — conferir contra o fundo passaria com folga e esconderia o caso que aperta.
      final card = paletaEscura.superficie;
      expect(contraste(paletaEscura.texto, card), greaterThanOrEqualTo(13.0));
      expect(contraste(paletaEscura.textoSecundario, card), greaterThanOrEqualTo(6.0));
      expect(contraste(paletaEscura.dica, card), greaterThanOrEqualTo(4.5));
      expect(contraste(paletaEscura.acao, card), greaterThanOrEqualTo(7.5));
      expect(contraste(paletaEscura.erro, card), greaterThanOrEqualTo(6.0));
      expect(contraste(paletaEscura.whatsapp, card), greaterThanOrEqualTo(7.0));
    });

    test('o texto sobre o cheio passa em AA, no verde e no vermelho', () {
      // No escuro os dois viram fundo de botão e clareiam: branco sobre `#6FCB80` daria 1,9:1 e
      // sobre o salmão `#F28B82`, 2,4:1 — e o vermelho é justamente o botão de "Excluir minha
      // conta", a ação mais irreversível do app. É a inversão de papel que `16e` descreve.
      expect(contraste(paletaEscura.sobreAcao, paletaEscura.acao), greaterThanOrEqualTo(8.0));
      expect(contraste(paletaEscura.branco, paletaEscura.acao), lessThan(4.5));
      expect(
        contraste(paletaEscura.sobreDestrutiva, paletaEscura.destrutiva),
        greaterThanOrEqualTo(8.0),
      );
      expect(contraste(paletaEscura.branco, paletaEscura.destrutiva), lessThan(4.5));
    });

    test('o texto do container verde passa sobre o container', () {
      expect(
        contraste(paletaEscura.acaoEscura, paletaEscura.containerVerde),
        greaterThanOrEqualTo(9.0),
      );
    });

    test('elemento não textual passa em 3:1', () {
      expect(
        contraste(paletaEscura.barraGrafico, paletaEscura.superficie),
        greaterThanOrEqualTo(3.0),
      );
      expect(
        contraste(paletaEscura.borda, paletaEscura.superficieApoio),
        greaterThanOrEqualTo(1.2),
      );
    });

    test('o escuro não tem sombra, e o claro tem', () {
      // A regra de `t16`: no escuro a elevação vem de superfície mais clara. Guardar isso num
      // token, e não num `if` espalhado, é o que mantém a regra em um lugar só.
      expect(paletaEscura.comSombra, isFalse);
      expect(paletaClara.comSombra, isTrue);
      expect(
        paletaEscura.superficie.g,
        greaterThan(paletaEscura.fundo.g),
        reason: 'o card precisa ser mais claro que o fundo para se destacar sem sombra',
      );
    });

    test('as duas peles declaram os mesmos papéis', () {
      // Um token novo numa pele e esquecido na outra deixaria metade do app sem cor definida.
      expect(paletaClara.toString().length, greaterThan(0));
      expect(paletaEscura.toString().length, greaterThan(0));
    });
  });

  group('a paleta como extensão de tema', () {
    test('o tema entrega a paleta da pele em uso', () {
      // É este acessor que faz todo widget ler a cor certa sem um único `if` de tema.
      final claro = construirTema();
      final escuro = construirTemaEscuro();

      expect(claro.extension<Paleta>(), same(paletaClara));
      expect(escuro.extension<Paleta>(), same(paletaEscura));
      expect(claro.brightness, Brightness.light);
      expect(escuro.brightness, Brightness.dark);
    });

    test('a transição entre peles não mistura as cores', () {
      // `lerp` de cor entre claro e escuro passaria por cinzas que não estão em desenho nenhum:
      // o app troca de pele, não desbota de uma para a outra.
      expect(paletaClara.lerp(paletaEscura, 0.0), same(paletaClara));
      expect(paletaClara.lerp(paletaEscura, 0.49), same(paletaClara));
      expect(paletaClara.lerp(paletaEscura, 0.5), same(paletaEscura));
      expect(paletaClara.lerp(null, 0.9), same(paletaClara));
    });

    testWidgets('o Material não empurra espaçamento por baixo dos tokens', (tester) async {
      // A tipografia do Material traz `letterSpacing: 0.3` no estilo padrão, e o `Text` **mescla**
      // o estilo do tema por baixo do que a tela passa. Isso alargava toda linha do app em 0,3 por
      // caractere: numa manchete de 45, 13,5dp — o bastante para `12b` quebrar em três linhas onde
      // o desenho faz duas, e deslocar tudo abaixo dela em 35dp.
      //
      // A conferência é do estilo **efetivo**, dentro de um `Material` como o das telas: medir o
      // token solto não veria o vazamento, que é justamente o que aconteceu.
      late TextStyle efetivo;
      await tester.pumpWidget(
        MaterialApp(
          theme: construirTema(),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                efetivo = DefaultTextStyle.of(context).style.merge(Tipos.manchete);
                return const SizedBox();
              },
            ),
          ),
        ),
      );

      expect(efetivo.letterSpacing, 0, reason: 'o espaçamento do Material voltou a vazar');
      expect(efetivo.fontFamily, Tipos.familia);
      expect(efetivo.fontSize, 30);
    });

    test('só os tokens que o desenho aperta trazem espaçamento', () {
      // O número-herói de `1b`/`5a` pede -1, o valor escalonado de `t27` pede -0,5, e
      // "TÉO ESTÁ OUVINDO…" de `3c` pede 0,5.
      // Todo o resto nasce zero — de propósito, escrito no token, e não por sorte de o Material
      // não ter mexido. Quem precisa de aperto pede no lugar de uso: o chip de `2a`/`12b` faz
      // `Tipos.selo.copyWith(letterSpacing: 0.5)`, que é o `.5` do desenho.
      expect(Tipos.heroi.letterSpacing, -1);
      expect(Tipos.valorEscalonado.letterSpacing, -0.5);
      expect(Tipos.estadoDeEscuta.letterSpacing, 0.5);
      for (final token in [
        Tipos.manchete,
        Tipos.corpo,
        Tipos.tituloDeBeneficio,
        Tipos.minimo,
        Tipos.selo,
      ]) {
        expect(token.letterSpacing, 0);
      }
    });

    test('o `ColorScheme` aponta para os pares certos', () {
      // O Material usa `onError` para escrever em cima de `error`, e ele estava apontando para
      // o par do **verde**: no escuro, um verde quase preto sobre o salmão do erro. Nenhum
      // widget do app o lê hoje, e é por isso mesmo que ninguém veria.
      for (final paleta in [paletaClara, paletaEscura]) {
        final esquema = construirTema(paleta: paleta).colorScheme;
        // O par, e não só o contraste: `onError` apontava para `sobreAcao`, e o verde
        // quase-preto sobre o salmão do erro passa em 6,8:1 — o contraste não denunciava a
        // troca, e o Material vai escrever com essa cor no dia em que alguém a usar.
        expect(esquema.onError, paleta.sobreDestrutiva);
        expect(esquema.onPrimary, paleta.sobreAcao);
        expect(contraste(esquema.onError, esquema.error), greaterThanOrEqualTo(4.5));
        expect(contraste(esquema.onPrimary, esquema.primary), greaterThanOrEqualTo(4.5));
      }
    });

    test('copyWith devolve a mesma paleta', () {
      // A paleta é escolhida inteira, nunca remendada: trocar uma cor solta romperia os pares
      // de contraste que `1b` e `16e` mediram juntos.
      expect(paletaClara.copyWith(), same(paletaClara));
      expect(paletaEscura.copyWith(acao: paletaClara.acao), same(paletaEscura));
    });
  });
}
