import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/componentes/ajustes.dart';
import 'package:medeve/design/componentes/botoes.dart';
import 'package:medeve/design/componentes/campos.dart';
import 'package:medeve/design/componentes/cartoes.dart';
import 'package:medeve/design/componentes/formulario.dart';
import 'package:medeve/design/componentes/inicio.dart';
import 'package:medeve/design/componentes/teo.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/icones.dart';
import 'package:medeve/design/tema.dart';

import '../apoio/contraste.dart';
import '../apoio/cor_do_texto.dart';

/// O contraste do que é **pintado**, e não o dos tokens soltos.
///
/// O gate de `tokens_test` compara par de token com par de token, e por construção não alcança
/// quem esqueceu de usar o token: foi assim que o botão do Pro passou a sair em 1,65:1 no tema
/// escuro enquanto o teste do par `sobreAcao`/`acao` seguia verde. Aqui a cor sai da árvore
/// montada, resolvida como o Flutter a resolve ao pintar, e nas **duas** peles — no claro os
/// três tokens de texto sobre cheio são o mesmo branco, então uma troca esquecida só aparece
/// no escuro.
void main() {
  /// A cor de fundo do preenchimento em que [texto] está pintado.
  Color fundoDe(WidgetTester tester, Finder texto) {
    // Do texto para fora, o **primeiro** preenchimento que aparecer: é ele que fica atrás do
    // rótulo. Começar pelo `Material` traria o fundo da tela, que não é o que se está lendo.
    final ancestrais = find.ancestor(of: texto, matching: find.byWidgetPredicate((_) => true));
    for (final elemento in ancestrais.evaluate()) {
      final widget = elemento.widget;
      final cor = switch (widget) {
        Material(:final color) => color,
        Container(:final decoration) => (decoration as BoxDecoration?)?.color,
        DecoratedBox(:final decoration) => (decoration as BoxDecoration?)?.color,
        _ => null,
      };
      if (cor != null && cor != Colors.transparent) return cor;
    }
    throw StateError('nenhum preenchimento atrás do texto');
  }

  Future<void> conferir(
    WidgetTester tester,
    Widget alvo,
    String rotulo, {
    double minimo = 4.5,
  }) async {
    for (final paleta in [paletaClara, paletaEscura]) {
      // A `key` por pele não é enfeite: sem ela o Flutter reconhece a mesma árvore entre as duas
      // montagens, reaproveita os elementos e a segunda pele nunca chega a ser pintada — o teste
      // mediria a clara duas vezes e diria que o escuro passa.
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(paleta.comSombra),
          theme: construirTema(paleta: paleta),
          home: Scaffold(body: Center(child: alvo)),
        ),
      );
      final texto = find.text(rotulo);
      final cor = corDoTexto(tester, texto)!;
      expect(
        contraste(cor, fundoDe(tester, texto)),
        greaterThanOrEqualTo(minimo),
        reason:
            '"$rotulo" sobre o preenchimento, na pele ${paleta == paletaClara ? 'clara' : 'escura'}',
      );
    }
  }

  group('texto sobre preenchimento cheio passa em AA nas duas peles', () {
    testWidgets('botão primário', (tester) async {
      await conferir(
        tester,
        BotaoMeDeve.primario(rotulo: 'Salvar dívida', aoTocar: () {}, rotuloForte: true),
        'Salvar dívida',
      );
    });

    testWidgets('botão destrutivo', (tester) async {
      await conferir(
        tester,
        BotaoMeDeve.destrutivo(rotulo: 'Excluir minha conta', aoTocar: () {}),
        'Excluir minha conta',
      );
    });

    testWidgets('botão do card do Pro', (tester) async {
      await conferir(tester, CardDoPro(aoAssinar: () {}), 'Experimentar 1 mês grátis');
    });

    testWidgets('chip preenchido da conversa', (tester) async {
      await conferir(
        tester,
        ChipDaConversa(rotulo: 'Criar dívida', aoTocar: () {}, preenchido: true),
        'Criar dívida',
      );
    });

    testWidgets('chip destrutivo da conversa', (tester) async {
      await conferir(
        tester,
        Builder(
          builder: (context) => ChipDaConversa(
            rotulo: 'Apagar dívida',
            aoTocar: () {},
            preenchido: true,
            cor: context.cores.destrutiva,
          ),
        ),
        'Apagar dívida',
      );
    });
  });

  _semParDeclarado();

  group('a mensagem de erro sai no vermelho', () {
    testWidgets('`11b` — o texto abaixo do campo é o `erro` da paleta', (tester) async {
      // `Tipos.erroDeCampo` não declara cor, então o texto herdava o corpo do tema e a
      // mensagem saía preta no claro e quase-branca no escuro: só a borda ficava vermelha.
      for (final paleta in [paletaClara, paletaEscura]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(paleta.comSombra),
            theme: construirTema(paleta: paleta),
            home: Scaffold(
              body: ListView(
                children: [
                  const ErroDeCampo('Digite um valor maior que zero'),
                  // Os outros três lugares que escrevem a mesma mensagem: o campo do
                  // onboarding e das telas de conta, a folha e a tela do Pro.
                  CampoMeDeve(
                    rotulo: 'Senha',
                    controlador: TextEditingController(),
                    erro: 'Digite um valor maior que zero',
                  ),
                ],
              ),
            ),
          ),
        );
        for (final indice in [0, 1]) {
          expect(
            corDoTexto(tester, find.text('Digite um valor maior que zero').at(indice)),
            paleta.erro,
            reason: 'a mensagem $indice na pele ${paleta.comSombra ? 'clara' : 'escura'}',
          );
        }
      }
    });
  });

  group('os textos de apoio saem no cinza secundário', () {
    testWidgets('`27a` e `1f` — nenhum deles herda o corpo do tema', (tester) async {
      // Token sem `color` herda o `bodyColor`, que é o texto principal: a linha "pagou R\$ 150,00
      // de R\$ 600,00" de cada cartão, o "Ainda tenho a receber" do topo e a descrição do estado
      // vazio saíam todos na cor do dado, e o desenho os pinta em cinza.
      for (final paleta in [paletaClara, paletaEscura]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(paleta.comSombra),
            theme: construirTema(paleta: paleta),
            home: Scaffold(
              body: ListView(
                children: [
                  CardDeDevedor(
                    nome: 'Carlos Silva',
                    inicial: 'C',
                    linhaDeContexto: r'pagou R$ 150,00 de R$ 600,00',
                    valorFormatado: r'R$ 450,00',
                    textoDeStatus: '12 dias de atraso',
                    pagoFormatado: r'R$ 150,00',
                    percentual: 25,
                    status: StatusVisual.atrasada,
                    aoTocar: () {},
                  ),
                  SizedBox(
                    height: 400,
                    child: EstadoIlustrado(
                      titulo: 'Ninguém quitou ainda',
                      descricao: 'Quando alguém acertar tudo com você, o histórico fica aqui.',
                      icone: Icones.confirmado.desenho,
                      corDoCirculo: paleta.containerVerde,
                      corDaForma: paleta.acao,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        for (final texto in [
          r'pagou R$ 150,00 de R$ 600,00',
          'Quando alguém acertar tudo com você, o histórico fica aqui.',
        ]) {
          expect(
            corDoTexto(tester, find.text(texto)),
            paleta.textoSecundario,
            reason: '"$texto" na pele ${paleta.comSombra ? 'clara' : 'escura'}',
          );
        }
      }
    });
  });

  group('o pino do interruptor', () {
    testWidgets('`1l` e `16d` — cada estado tem o pino que o desenho escreve', (tester) async {
      // Perguntar "o que contrasta mais" devolvia um pino quase preto sobre o trilho apagado do
      // tema claro: o desligado passava a ler como mais aceso que o ligado.
      final esperado = {
        (true, true): paletaClara.branco,
        (false, true): paletaClara.branco,
        (true, false): paletaEscura.sobreAcao,
        (false, false): paletaEscura.textoSecundario,
      };

      for (final paleta in [paletaClara, paletaEscura]) {
        for (final ligado in [true, false]) {
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey('${paleta.comSombra}-$ligado'),
              theme: construirTema(paleta: paleta),
              home: Scaffold(
                body: LinhaComToggle(
                  titulo: 'Lembrar todo dia',
                  descricao: 'Às 9h, só se houver atraso',
                  ligado: ligado,
                  aoMudar: (_) {},
                ),
              ),
            ),
          );
          final pino = tester.widget<Container>(
            find.descendant(of: find.byType(AnimatedAlign), matching: find.byType(Container)).first,
          );
          expect(
            (pino.decoration as BoxDecoration).color,
            esperado[(ligado, paleta.comSombra)],
            reason:
                'pino ${ligado ? 'ligado' : 'desligado'} na pele '
                '${paleta.comSombra ? 'clara' : 'escura'}',
          );
        }
      }
    });
  });

  group('ícone sobre preenchimento cheio passa em 3:1', () {
    testWidgets('o glifo do estado ilustrado', (tester) async {
      for (final paleta in [paletaClara, paletaEscura]) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(paleta.comSombra),
            theme: construirTema(paleta: paleta),
            home: Scaffold(
              body: Builder(
                builder: (context) => EstadoIlustrado(
                  titulo: 'Ninguém quitou ainda',
                  descricao: 'Quando alguém acertar tudo com você, o histórico fica aqui.',
                  icone: Icones.confirmado.desenho,
                  corDoCirculo: context.cores.containerVerde,
                  corDaForma: context.cores.acao,
                ),
              ),
            ),
          ),
        );
        final icone = tester.widget<Icon>(find.byIcon(Icones.confirmado.desenho));
        expect(
          contraste(icone.color!, paleta.acao),
          greaterThanOrEqualTo(3.0),
          reason: 'o glifo sobre o verde cheio',
        );
      }
    });
  });
}

/// Um fundo que a paleta não declara — o âmbar do aviso, ou uma cor nova que apareça amanhã —
/// escolhe pelo contraste, e não pelo branco: sobre o âmbar, o branco dá 1,9:1.
void _semParDeclarado() {
  testWidgets('fundo sem par declarado escolhe pelo contraste', (tester) async {
    // Nas **duas** peles: no claro, `branco` e `sobreDestrutiva` são o mesmo `#FFFFFF`, e uma
    // escolha que só compare esses dois devolve branco sempre — inclusive sobre o âmbar.
    for (final paleta in [paletaClara, paletaEscura]) {
      await _conferirFundosSemPar(tester, paleta);
    }
  });
}

Future<void> _conferirFundosSemPar(WidgetTester tester, Paleta paleta) async {
  {
    final medidas = <String, double>{};
    await tester.pumpWidget(
      MaterialApp(
        key: ValueKey(paleta.comSombra),
        theme: construirTema(paleta: paleta),
        home: Builder(
          builder: (context) {
            for (final (nome, fundo) in [
              ('aviso', context.cores.aviso),
              ('texto', context.cores.texto),
              ('whatsapp', context.cores.whatsapp),
            ]) {
              medidas[nome] = contraste(context.sobreOCheio(fundo), fundo);
            }
            return const SizedBox();
          },
        ),
      ),
    );

    for (final entrada in medidas.entries) {
      expect(
        entrada.value,
        greaterThanOrEqualTo(4.5),
        reason:
            'o texto sobre o preenchimento "${entrada.key}", na pele '
            '${paleta.comSombra ? 'clara' : 'escura'}',
      );
    }
  }
}
