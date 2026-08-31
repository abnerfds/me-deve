import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medeve/design/cores.dart';
import 'package:medeve/design/medidas.dart';
import 'package:medeve/design/tipografia.dart';

/// Os tokens são a fonte da fidelidade: se alguém mexer num valor sem mexer no design, este
/// arquivo fica vermelho. Os números vêm de `1b` (paleta e escala) e de `1u` (régua).

/// Luminância relativa conforme WCAG 2.1.
double _luminancia(Color cor) {
  double canal(double bruto) =>
      bruto <= 0.03928 ? bruto / 12.92 : math.pow((bruto + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * canal(cor.r) + 0.7152 * canal(cor.g) + 0.0722 * canal(cor.b);
}

double contraste(Color a, Color b) {
  final la = _luminancia(a);
  final lb = _luminancia(b);
  final claro = la > lb ? la : lb;
  final escuro = la > lb ? lb : la;
  return (claro + 0.05) / (escuro + 0.05);
}

void main() {
  group('paleta Verde Claro', () {
    test('os valores são os do design', () {
      expect(Cores.acao, const Color(0xFF197A34));
      expect(Cores.acaoEscura, const Color(0xFF15662D));
      expect(Cores.erro, const Color(0xFFC5221F));
      expect(Cores.destrutiva, const Color(0xFFB3261E));
      expect(Cores.whatsapp, const Color(0xFF0F7A41));
      expect(Cores.dica, const Color(0xFF6B7570));
      expect(Cores.borda, const Color(0xFF82898A));
      expect(Cores.barraGrafico, const Color(0xFF4C9E68));
      expect(Cores.fundo, const Color(0xFFF8F9FA));
      expect(Cores.texto, const Color(0xFF202124));
    });

    test('texto passa em AA sobre o fundo em que é usado', () {
      // 4,5:1 é o mínimo para texto normal.
      expect(contraste(Cores.acao, Cores.branco), greaterThanOrEqualTo(4.5));
      expect(contraste(Cores.texto, Cores.fundo), greaterThanOrEqualTo(4.5));
      expect(contraste(Cores.textoSecundario, Cores.superficie), greaterThanOrEqualTo(4.5));
      expect(contraste(Cores.dica, Cores.superficie), greaterThanOrEqualTo(4.5));
      expect(contraste(Cores.erro, Cores.containerVermelho), greaterThanOrEqualTo(4.5));
      expect(contraste(Cores.acaoEscura, Cores.containerVerde), greaterThanOrEqualTo(4.5));
      expect(contraste(Cores.avisoEscura, Cores.containerAviso), greaterThanOrEqualTo(4.5));
      expect(contraste(Cores.branco, Cores.acao), greaterThanOrEqualTo(4.5));
      expect(contraste(Cores.branco, Cores.destrutiva), greaterThanOrEqualTo(4.5));
    });

    test('elemento não textual passa em 3:1', () {
      // Borda de campo e barra do gráfico são gráficos, não texto.
      expect(contraste(Cores.borda, Cores.branco), greaterThanOrEqualTo(3.0));
      expect(contraste(Cores.barraGrafico, Cores.branco), greaterThanOrEqualTo(3.0));
    });

    test('o azul saiu da paleta — ação e link são verdes', () {
      const paleta = [
        Cores.acao,
        Cores.acaoEscura,
        Cores.erro,
        Cores.destrutiva,
        Cores.aviso,
        Cores.whatsapp,
      ];
      for (final cor in paleta) {
        final azulDominante = cor.b > cor.r && cor.b > cor.g;
        expect(azulDominante, isFalse, reason: 'cor com azul dominante: $cor');
      }
    });
  });

  group('escala tipográfica', () {
    test('usa só os tamanhos declarados no design', () {
      // `double` não tem igualdade primitiva, então o conjunto não pode ser `const`.
      final permitidos = <double>{12, 13, 14, 15, 16, 17, 18, 20, 22, 24, 30, 34, 38};
      final estilos = <String, TextStyle>{
        'heroi': Tipos.heroi,
        'heroiMenor': Tipos.heroiMenor,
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
        expect(
          permitidos.contains(entrada.value.fontSize),
          isTrue,
          reason: '${entrada.key} usa ${entrada.value.fontSize}, fora da escala',
        );
        expect(entrada.value.fontFamily, 'Figtree', reason: entrada.key);
      }
    });

    test('o herói de 34 tem o -1 de espaçamento do desenho', () {
      // `1h` e `7b` — o número grande fica frouxo com espaçamento normal; o -1 é o que o faz
      // ler como um bloco só. Vale para os dois heróis, o de 38 e o de 34.
      expect(Tipos.heroiMenor.letterSpacing, -1);
      expect(Tipos.heroi.letterSpacing, -1);
      // E não vale para o corpo: o recuo é dos números grandes.
      expect(Tipos.corpo.letterSpacing, isNot(-1));
    });

    test('12 é o mínimo absoluto', () {
      expect(Tipos.minimo.fontSize, 12);
      expect(Tipos.minimoForte.fontSize, 12);
    });

    test('números são tabulares — senão o valor dança quando o dígito muda', () {
      for (final estilo in [
        Tipos.heroi,
        Tipos.heroiMenor,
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
      expect(Medidas.alturaBarraDeAbas, 64);
      expect(Medidas.alturaBarraDoTeo, 56);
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
}
