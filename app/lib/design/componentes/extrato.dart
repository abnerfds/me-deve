import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart' as api;

import '../../dados/datas.dart';
import '../cores.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'botoes.dart';
import 'cartoes.dart';
import 'inicio_verde.dart';
import 'valor.dart';

/// `t45` — os centavos a 0,67 do real em todo valor de 18 ou mais.
const _centavos = 0.67;

/// `45a` — "Ainda tenho a receber" e, havendo atraso, a linha vermelha que abre o Início
/// nos atrasados.
class TotalDoResumo extends StatelessWidget {
  const TotalDoResumo({required this.formatado, this.atraso, this.aoVerAtrasados, super.key});

  /// "R$ 989.309,04".
  final String formatado;

  /// "R$ 985.931,25 atrasados com 3 pessoas". Nulo sem ninguém atrasado: a linha some.
  final String? atraso;
  final VoidCallback? aoVerAtrasados;

  /// O respiro do desenho entre a linha vermelha e os chips. Fica dentro deste bloco para o
  /// alvo de toque da linha caber nele sem mexer no layout.
  static const _respiroAbaixo = 22.0;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final total = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ainda tenho a receber',
          style: Tipos.rotuloDoResumo.copyWith(color: cores.textoSecundario),
        ),
        const SizedBox(height: 6),
        ValorGrande(
          formatado: formatado,
          tamanho: 40,
          cor: cores.texto,
          entressinal: -1.4,
          entressinalDosCentavos: -0.5,
          entrelinha: 1.05,
          proporcaoDosCentavos: _centavos,
        ),
      ],
    );
    final atraso = this.atraso;
    if (atraso == null) return total;

    final linha = Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: cores.erro, shape: BoxShape.circle),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: Text(atraso, style: Tipos.linhaDeAtraso.copyWith(color: cores.erro)),
        ),
        const SizedBox(width: 7),
        Text('›', style: Tipos.linhaDeAtraso.copyWith(color: cores.erro, fontSize: 16, height: 1)),
      ],
    );
    return LayoutBuilder(
      builder: (context, limites) {
        // O alvo cobre a linha inteira, de uma ou de duas linhas de texto: medida pela altura
        // fixa de uma, a metade de cima de "R$ 1.985.931,25 atrasados com 12 pessoas" a 1,3×
        // ficava sem toque.
        final escala = MediaQuery.textScalerOf(context);
        final seta = TextPainter(
          text: TextSpan(text: '›', style: Tipos.linhaDeAtraso.copyWith(fontSize: 16, height: 1)),
          textDirection: TextDirection.ltr,
          textScaler: escala,
        )..layout();
        final texto = TextPainter(
          text: TextSpan(text: atraso, style: Tipos.linhaDeAtraso),
          textDirection: TextDirection.ltr,
          textScaler: escala,
        )..layout(maxWidth: math.max(0, limites.maxWidth - 6 - 7 - 7 - seta.width));
        final alturaDaLinha = math.max(texto.height, seta.height);
        seta.dispose();
        texto.dispose();
        return _comAlvo(linha, total, atraso, alturaDaLinha);
      },
    );
  }

  Widget _comAlvo(Widget linha, Widget total, String atraso, double alturaDaLinha) {
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            total,
            const SizedBox(height: 10),
            ExcludeSemantics(child: linha),
            const SizedBox(height: _respiroAbaixo),
          ],
        ),
        // O alvo de 48 cresce para cima e para baixo da linha, sobre o respiro: a linha tem
        // 18 de altura, e um toque de 18 não passa no gate de alvos.
        Positioned(
          left: 0,
          right: 0,
          bottom: _respiroAbaixo - math.max(0, Medidas.alvoMinimo - alturaDaLinha) / 2,
          height: math.max(Medidas.alvoMinimo, alturaDaLinha),
          child: Semantics(
            button: true,
            label: atraso,
            onTap: aoVerAtrasados,
            excludeSemantics: true,
            child: AnelDeFoco.aoRedorDe(
              raio: Medidas.raioApoio,
              child: InkWell(onTap: aoVerAtrasados, excludeFromSemantics: true),
            ),
          ),
        ),
      ],
    );
  }
}

/// `45a` — os chips de mês: do primeiro com movimento até o corrente, rolando para trás.
class ChipsDeMes extends StatelessWidget {
  const ChipsDeMes({
    required this.meses,
    required this.escolhido,
    required this.aoEscolher,
    required this.anoAtual,
    super.key,
  });

  /// Do mais novo ao mais velho, como a API manda.
  final List<api.MesDoExtrato> meses;
  final api.MesDoExtrato escolhido;
  final ValueChanged<api.MesDoExtrato> aoEscolher;

  /// O ano de hoje: mês de outro ano leva o ano no rótulo.
  final int anoAtual;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: Medidas.alvoMinimo,
      // Invertida: o mês corrente fica na direita, à vista, e a fila rola para o passado. Com
      // poucos meses, a fila encolhe e começa na margem esquerda, como no desenho.
      child: Align(
        alignment: Alignment.centerLeft,
        child: ListView.separated(
          shrinkWrap: true,
          scrollDirection: Axis.horizontal,
          reverse: true,
          itemCount: meses.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) => BotaoDoChip(
            chip: ChipDaFolha(
              rotulo: rotuloDoMes(meses[i], anoAtual),
              rotuloFalado: '${meses[i].nome} de ${meses[i].ano}',
              escolhido: _mesmo(meses[i], escolhido),
              aoTocar: () => aoEscolher(meses[i]),
            ),
          ),
        ),
      ),
    );
  }
}

bool _mesmo(api.MesDoExtrato a, api.MesDoExtrato b) => a.ano == b.ano && a.mes == b.mes;

/// `t45` — o ano só aparece em mês de outro ano: "out" no ano atual, "out 25" nos outros. Cada
/// chip se explica sozinho, mesmo com a fila rolada.
String rotuloDoMes(api.MesDoExtrato mes, int anoAtual) => mes.ano == anoAtual
    ? mes.rotulo
    : '${mes.rotulo} ${(mes.ano % 100).toString().padLeft(2, '0')}';

/// `t45` — "outubro" no ano atual, "dezembro de 2025" nos outros.
String nomeDoMesComAno(api.MesDoExtrato mes, int anoAtual) =>
    mes.ano == anoAtual ? mes.nome : '${mes.nome} de ${mes.ano}';

/// `45a` — "Recebi por mês": os seis últimos meses. A barra escolhida acende e leva o valor.
class GraficoDoMes extends StatelessWidget {
  const GraficoDoMes({
    required this.meses,
    required this.escolhido,
    required this.aoEscolher,
    required this.anoAtual,
    super.key,
  });

  /// Do mais novo ao mais velho, como a API manda; o gráfico usa os seis primeiros.
  final List<api.MesDoExtrato> meses;
  final api.MesDoExtrato escolhido;
  final ValueChanged<api.MesDoExtrato> aoEscolher;

  /// O ano de hoje: mês de outro ano leva o ano no rótulo.
  final int anoAtual;

  /// RN-134 — seis meses, terminando no corrente.
  static const quantos = 6;
  static const _altura = 96.0;
  static const _vao = 10.0;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final janela = meses.take(quantos).toList().reversed.toList();
    final maior = janela.fold<int>(0, (m, mes) => math.max(m, mes.recebidoCentavos));

    // O valor em cima da barra escolhida e o respiro até ela cabem nos 96: se a escolhida não
    // deixa espaço, **todas** encolhem na mesma proporção — encolher só ela a deixava mais baixa
    // que um mês menor.
    final espacoDoValor = MediaQuery.textScalerOf(context).scale(12) * 14 / 12 + 6;
    final escolhidoNaJanela = janela.where((m) => _mesmo(m, escolhido));
    final alturaDoEscolhido = escolhidoNaJanela.isEmpty || maior == 0
        ? 0.0
        : _altura * escolhidoNaJanela.first.recebidoCentavos / maior;
    final fator = alturaDoEscolhido > _altura - espacoDoValor
        ? (_altura - espacoDoValor) / alturaDoEscolhido
        : 1.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Recebi por mês', style: Tipos.tituloDoBloco.copyWith(color: cores.texto)),
        const SizedBox(height: 14),
        Stack(
          children: [
            Positioned(
              top: _altura,
              left: 0,
              right: 0,
              height: 1,
              child: ColoredBox(color: cores.contorno),
            ),
            // O vão de 10 entre as barras é dividido entre os alvos vizinhos: a 360dp com a
            // fonte a 1,3× a coluna desenhada tem 43,7, e o toque precisa de 48. Assim o alvo
            // cresce sem a barra sair do lugar do desenho.
            LayoutBuilder(
              builder: (context, limites) {
                final ultimo = janela.length - 1;
                final coluna = (limites.maxWidth - _vao * ultimo) / janela.length;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < janela.length; i++)
                      SizedBox(
                        width: coluna + (i > 0 ? _vao / 2 : 0) + (i < ultimo ? _vao / 2 : 0),
                        child: _barra(
                          context,
                          janela[i],
                          maior,
                          fator,
                          EdgeInsets.only(
                            left: i > 0 ? _vao / 2 : 0,
                            right: i < ultimo ? _vao / 2 : 0,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _barra(
    BuildContext context,
    api.MesDoExtrato mes,
    int maior,
    double fator,
    EdgeInsets folga,
  ) {
    final cores = context.cores;
    final aceso = _mesmo(mes, escolhido);
    final valor = mes.recebidoCentavos;
    // Mês zerado não tem barra; qualquer valor acima de zero tem pelo menos 4.
    final altura = valor == 0 ? 0.0 : math.max(4.0, _altura * valor / maior * fator);
    // A mesma ação para o dedo e para o leitor de tela.
    void escolher() => aoEscolher(mes);

    return Semantics(
      button: true,
      selected: aceso,
      label: 'Recebi em ${nomeDoMesComAno(mes, anoAtual)}: ${mes.recebidoFormatado}',
      onTap: escolher,
      excludeSemantics: true,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioApoio,
        child: InkWell(
          onTap: escolher,
          excludeFromSemantics: true,
          child: Padding(
            padding: folga,
            child: Column(
              children: [
                SizedBox(
                  height: _altura,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (aceso) ...[
                        // Encolher, e não cortar: "R$ 12.345,6" é outro número.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            mes.recebidoFormatado,
                            style: Tipos.valorDaBarra.copyWith(color: cores.acao),
                            maxLines: 1,
                          ),
                        ),
                        if (altura > 0) const SizedBox(height: 6),
                      ],
                      if (altura > 0)
                        Container(
                          constraints: const BoxConstraints(maxWidth: 38),
                          height: altura,
                          decoration: BoxDecoration(
                            color: aceso ? cores.acao : cores.barraDoMes,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(altura <= 4 ? 4 : 6),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  rotuloDoMes(mes, anoAtual),
                  style: Tipos.eixoDoGrafico.copyWith(
                    color: aceso ? cores.acao : cores.textoSecundario,
                    fontWeight: aceso ? FontWeight.w800 : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `45a` — o mês escolhido em dois números, um embaixo do outro, e a contagem.
class NumerosDoMes extends StatelessWidget {
  const NumerosDoMes({required this.mes, required this.anoAtual, super.key});

  final api.MesDoExtrato mes;

  /// O mês de outro ano leva o ano: "Recebi em dezembro de 2025".
  final int anoAtual;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final rotulo = Tipos.rotuloDoResumo.copyWith(color: cores.textoSecundario);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Recebi em ${nomeDoMesComAno(mes, anoAtual)}', style: rotulo),
        const SizedBox(height: 6),
        ValorGrande(
          formatado: mes.recebidoFormatado,
          tamanho: 34,
          // `45m` — R$ 0,00 em branco, não em verde: verde é dinheiro que entrou.
          cor: mes.recebidoCentavos > 0 ? cores.acao : cores.texto,
          entressinal: -1.1,
          entressinalDosCentavos: -0.4,
          entrelinha: 1.05,
          proporcaoDosCentavos: _centavos,
        ),
        const SizedBox(height: 14),
        Text('Emprestei em ${nomeDoMesComAno(mes, anoAtual)}', style: rotulo),
        const SizedBox(height: 4),
        ValorGrande(
          formatado: mes.emprestadoFormatado,
          tamanho: 22,
          cor: cores.texto,
          entrelinha: 1.1,
          proporcaoDosCentavos: _centavos,
        ),
        const SizedBox(height: 6),
        Text(
          contagemDoMes(mes),
          style: Tipos.apoioDoExtrato.copyWith(color: cores.textoSecundario),
        ),
      ],
    );
  }
}

/// "1 pagamento · 4 dívidas novas", ou "Nenhuma movimentação" (`45m`).
String contagemDoMes(api.MesDoExtrato mes) {
  final partes = [
    if (mes.pagamentos > 0) '${mes.pagamentos} ${mes.pagamentos == 1 ? 'pagamento' : 'pagamentos'}',
    if (mes.dividasNovas > 0)
      '${mes.dividasNovas} ${mes.dividasNovas == 1 ? 'dívida nova' : 'dívidas novas'}',
  ];
  return partes.isEmpty ? 'Nenhuma movimentação' : partes.join(' · ');
}

/// "Recebi R$ 2.490,00 · emprestei R$ 1.200,00" — o subtítulo do cabeçalho de mês.
String somaDoMes(api.MesDoExtrato mes) {
  final recebi = mes.recebidoCentavos > 0 ? 'Recebi ${mes.recebidoFormatado}' : 'Nada recebido';
  final emprestei = mes.emprestadoCentavos > 0
      ? 'emprestei ${mes.emprestadoFormatado}'
      : 'nada emprestado';
  return '$recebi · $emprestei';
}

/// `45a` — o cabeçalho de duas linhas que abre cada mês anterior no extrato.
class CabecalhoDoMes extends StatelessWidget {
  const CabecalhoDoMes({required this.mes, required this.anoAtual, super.key});

  final api.MesDoExtrato mes;

  /// "Outubro" no ano atual, "Dezembro de 2025" nos outros.
  final int anoAtual;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final semCaixa = nomeDoMesComAno(mes, anoAtual);
    final nome = semCaixa[0].toUpperCase() + semCaixa.substring(1);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: cores.contorno)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nome, style: Tipos.tituloDoBloco.copyWith(color: cores.texto)),
          const SizedBox(height: 2),
          Text(somaDoMes(mes), style: Tipos.apoioDoExtrato.copyWith(color: cores.textoSecundario)),
        ],
      ),
    );
  }
}

/// `45m` — o mês escolhido sem nada: o extrato segue no mês anterior logo abaixo.
class MesSemNada extends StatelessWidget {
  const MesSemNada({required this.nome, super.key});

  final String nome;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Text(
          'Nada aconteceu em $nome',
          textAlign: TextAlign.center,
          style: Tipos.mesSemNada.copyWith(color: context.cores.textoSecundario),
        ),
      ),
    );
  }
}

/// O tipo da linha: fato, não estado (`t45`).
String tipoDoMovimento(api.MovimentoDoExtrato movimento, DateTime hoje) {
  if (movimento.pagamento) return movimento.quitou ? 'Pagou tudo' : 'Pagou parte';
  final vence = movimento.venceEm;
  return vence == null ? 'Emprestei' : 'Emprestei · vence ${dataCurta(vence, hoje)}';
}

/// `45a` — uma linha do extrato: a data, o nome e o valor na mesma linha, o tipo embaixo.
///
/// Tocar abre a dívida da pessoa.
class LinhaDoExtrato extends StatelessWidget {
  const LinhaDoExtrato({
    required this.movimento,
    required this.hoje,
    required this.aoTocar,
    super.key,
  });

  final api.MovimentoDoExtrato movimento;
  final DateTime hoje;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final pagamento = movimento.pagamento;
    final valor = pagamento ? '+${movimento.valorFormatado}' : movimento.valorFormatado;
    final tipo = tipoDoMovimento(movimento, hoje);
    final data = dataCurta(movimento.data, hoje);
    final corDoValor = pagamento ? cores.acao : cores.texto;

    return Semantics(
      button: true,
      label: '$data, ${movimento.nome}, $valor, $tipo',
      onTap: aoTocar,
      excludeSemantics: true,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.raioApoio,
        child: InkWell(
          onTap: aoTocar,
          excludeFromSemantics: true,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: cores.divisorDaLista)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  // "28/12/25" a 1,3× não cabe nos 52: encolhe, em vez de quebrar em duas linhas.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      data,
                      maxLines: 1,
                      style: Tipos.dataDoExtrato.copyWith(color: cores.textoSecundario),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // O nome é o único texto que corta. O valor fica com até 70% da linha
                      // e encolhe se nem isso bastar: "+R$ 12.345,67" a 1,3× em 360dp não
                      // cabia ao lado do nome e estourava a linha.
                      LayoutBuilder(
                        builder: (context, limites) => Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: Text(
                                movimento.nome,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Tipos.nomeDaLinha.copyWith(color: cores.texto),
                              ),
                            ),
                            const SizedBox(width: 12),
                            ConstrainedBox(
                              constraints: BoxConstraints(maxWidth: limites.maxWidth * 0.7),
                              child: ValorGrande(
                                formatado: valor,
                                tamanho: 18,
                                cor: corDoValor,
                                peso: FontWeight.w600,
                                entressinal: -0.4,
                                proporcaoDosCentavos: _centavos,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        tipo,
                        style: Tipos.apoioDoExtrato.copyWith(
                          color: pagamento ? cores.acao : cores.textoSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `45e` — o esqueleto com a geometria da tela: cada bloco tem o tamanho do que vai substituir,
/// então nada pula quando os dados chegam.
class EsqueletoDoResumo extends StatelessWidget {
  const EsqueletoDoResumo({super.key});

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return PulsoDoEsqueleto(
      construtor: (context, forte, fraca) {
        Widget faixa(double largura, double altura, {double raio = 6}) =>
            FaixaDoEsqueleto(cor: forte, largura: largura, altura: altura, raio: raio);
        Widget seis(Widget Function(int i) peca, {required double vao}) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < GraficoDoMes.quantos; i++) ...[
              if (i > 0) SizedBox(width: vao),
              peca(i),
            ],
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 28),
            faixa(150, 12),
            const SizedBox(height: 12),
            faixa(236, 34, raio: 8),
            const SizedBox(height: 14),
            faixa(262, 12),
            const SizedBox(height: 22),
            SizedBox(
              height: Medidas.alvoMinimo,
              child: seis((_) => faixa(52, 36, raio: Medidas.raioPill), vao: 8),
            ),
            const SizedBox(height: 18),
            faixa(110, 12),
            const SizedBox(height: 14),
            Container(
              height: 97,
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: cores.contorno)),
              ),
              child: seis(
                (i) => Expanded(
                  child: Center(
                    heightFactor: 1,
                    child: Container(
                      width: 38,
                      height: const [28.0, 60.0, 20.0, 28.0, 36.0, 28.0][i],
                      // Só o topo é redondo: a barra nasce no eixo.
                      decoration: BoxDecoration(
                        color: fraca,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                      ),
                    ),
                  ),
                ),
                vao: 10,
              ),
            ),
            const SizedBox(height: 10),
            seis((_) => Expanded(child: Center(child: faixa(24, 10, raio: 5))), vao: 10),
            const SizedBox(height: 24),
            faixa(130, 12),
            const SizedBox(height: 10),
            faixa(150, 28, raio: 8),
            const SizedBox(height: 16),
            faixa(140, 12),
            const SizedBox(height: 8),
            faixa(120, 18),
            const SizedBox(height: 8),
            faixa(100, 10),
            const SizedBox(height: 20),
            Container(height: 2, color: cores.contorno),
            for (var i = 0; i < 3; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: cores.divisorDaLista)),
                ),
                child: Row(
                  children: [
                    faixa(44, 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [faixa(150, 14, raio: 7), faixa(88, 14, raio: 7)],
                          ),
                          const SizedBox(height: 8),
                          faixa(120, 10, raio: 5),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// `45g` — o resumo não veio. O título tranquiliza: as dívidas não sumiram.
class ErroDoResumo extends StatelessWidget {
  const ErroDoResumo({
    required this.falhasSeguidas,
    required this.aoTentarDeNovo,
    this.aoFalarComSuporte,
    super.key,
  });

  /// Como em `1m`: "Falar com o suporte" entra a partir da 2ª falha seguida.
  final int falhasSeguidas;
  final VoidCallback aoTentarDeNovo;
  final VoidCallback? aoFalarComSuporte;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 150, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Não conseguimos carregar o resumo',
            style: Tipos.tituloDoErroDoResumo.copyWith(color: cores.texto),
          ),
          const SizedBox(height: 10),
          Text(
            'Pode ser uma instabilidade passageira. Suas dívidas continuam salvas; é só o '
            'resumo que não veio.',
            style: Tipos.fraseDoResumo.copyWith(color: cores.textoSecundario),
          ),
          const SizedBox(height: 22),
          IntrinsicWidth(
            child: BotaoMeDeve.primario(
              rotulo: 'Tentar de novo',
              altura: Medidas.alvoMinimo,
              tamanhoDoRotulo: 15,
              paddingLateral: 24,
              aoTocar: aoTentarDeNovo,
            ),
          ),
          if (falhasSeguidas >= 2) ...[
            const SizedBox(height: 8),
            BotaoDeTexto(
              rotulo: 'Falar com o suporte',
              cor: cores.textoSecundario,
              paddingLateral: 24,
              aoTocar: aoFalarComSuporte,
            ),
          ],
        ],
      ),
    );
  }
}

/// `45k` — conta nova: o total em R$ 0,00 e o que vai aparecer aqui.
class ResumoDaContaNova extends StatelessWidget {
  const ResumoDaContaNova({super.key});

  @override
  Widget build(BuildContext context) {
    // `Align` solta a largura justa da lista: sem ele o teto de 320 não valia, e a frase
    // quebrava num ponto diferente do desenho.
    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Text(
          'Quando você registrar a primeira dívida, o resumo aparece aqui: quanto falta receber, '
          'quanto entrou em cada mês e tudo o que aconteceu, dia a dia.',
          style: Tipos.fraseDoResumo.copyWith(color: context.cores.textoSecundario, height: 1.55),
        ),
      ),
    );
  }
}
