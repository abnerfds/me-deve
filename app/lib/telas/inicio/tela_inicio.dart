import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/cartoes.dart';
import '../../design/componentes/inicio.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';

/// O que o Início está mostrando neste instante.
enum EstadoDoInicio { carregando, vazio, comDados, erro }

/// Início — `5a` com dados, `1f` vazio, `11a` carregando, `1m` com erro.
///
/// `12a` é esta mesma tela sem a faixa de anúncio: assinante Pro não vê nenhum (RN-152), e o FAB
/// e a barra do Téo descem 50dp, cabendo mais um card na dobra.
class TelaInicio extends StatelessWidget {
  const TelaInicio({
    required this.estado,
    required this.nome,
    required this.aoAbrirDevedor,
    required this.aoNovaDivida,
    required this.aoAbrirQuitados,
    required this.aoAbrirTeo,
    required this.aoFalarComTeo,
    required this.aoTrocarAba,
    required this.aoTentarDeNovo,
    this.pagina,
    this.mostrarAnuncio = true,
    this.semInternet = false,
    this.falhasSeguidas = 0,
    this.aoFalarComSuporte,
    super.key,
  });

  final EstadoDoInicio estado;
  final String nome;

  /// Presente quando [estado] é [EstadoDoInicio.comDados].
  final PaginaDeDevedores? pagina;

  final ValueChanged<DevedorNaLista> aoAbrirDevedor;
  final VoidCallback aoNovaDivida;
  final VoidCallback aoAbrirQuitados;
  final VoidCallback aoAbrirTeo;
  final VoidCallback aoFalarComTeo;
  final ValueChanged<Aba> aoTrocarAba;
  final VoidCallback aoTentarDeNovo;

  /// `12a` — sem anúncio para quem é Pro.
  final bool mostrarAnuncio;

  /// RN-161 — sem internet é diferente de servidor fora.
  final bool semInternet;

  /// `1m` — "Falar com o suporte" aparece a partir da 2ª falha seguida.
  final int falhasSeguidas;

  final VoidCallback? aoFalarComSuporte;

  @override
  Widget build(BuildContext context) {
    if (estado == EstadoDoInicio.erro) return _erro();

    return Scaffold(
      backgroundColor: Cores.fundo,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _topo(),
            Expanded(child: _miolo()),
            BarraDoTeo(
              dica: estado == EstadoDoInicio.vazio
                  ? 'Fala: "O João me deve 50 do almoço"'
                  : 'Pergunte pro Téo: "Carlos pagou 100"',
              aoTocar: aoAbrirTeo,
              aoFalar: aoFalarComTeo,
            ),
            // Anúncios só em Início e Resumo — e nunca no estado vazio, onde não há o que
            // monetizar e o primeiro uso precisa ser limpo (RN-150).
            if (mostrarAnuncio && estado == EstadoDoInicio.comDados) const BannerDeAnuncio(),
            BarraDeAbas(ativa: Aba.inicio, aoTrocar: aoTrocarAba),
          ],
        ),
      ),
      floatingActionButton: estado == EstadoDoInicio.carregando
          ? null
          : BotaoNovaDivida(aoTocar: aoNovaDivida),
    );
  }

  Widget _topo() {
    final dados = pagina;
    if (estado != EstadoDoInicio.comDados || dados == null) {
      return TopoDoInicio(nome: nome, totalFormatado: 'R\$ 0,00');
    }
    final total = dados.totalAbertoCentavos + dados.totalRecebidoCentavos;
    final percentual = total == 0 ? 0 : (dados.totalRecebidoCentavos * 100 / total).round();
    return TopoDoInicio(
      nome: nome,
      totalFormatado: dados.totalAbertoFormatado,
      recebidoFormatado: _compacto(dados.totalRecebidoFormatado),
      emAbertoFormatado: _compacto(dados.totalAbertoFormatado),
      percentualRecebido: percentual,
    );
  }

  /// As legendas da barra usam a forma curta: "R$ 760 recebido", não "R$ 760,00 recebido".
  String _compacto(String formatado) =>
      formatado.endsWith(',00') ? formatado.substring(0, formatado.length - 3) : formatado;

  /// O erro não passa por aqui: `build` devolve `_erro()` antes de montar a moldura, porque
  /// `1m` toma a tela inteira — sem abas, sem barra do Téo.
  Widget _miolo() {
    if (estado == EstadoDoInicio.carregando) return const _Carregando();
    if (estado == EstadoDoInicio.vazio) return _vazio();
    return _lista();
  }

  Widget _vazio() {
    return const EstadoIlustrado(
      titulo: 'Ninguém te deve por aqui',
      descricao: 'Quando você emprestar dinheiro, toque no botão verde para anotar. '
          'A gente lembra por você.',
      icone: Icons.add,
      corDoCirculo: Cores.containerVerde,
      corDaForma: Cores.acao,
    );
  }

  Widget _lista() {
    final dados = pagina!;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      itemCount: dados.devedores.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: Medidas.espaco12),
      itemBuilder: (context, indice) {
        if (indice == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 0),
            child: TituloDaLista(
              quantidadeQuitados: dados.quantidadeQuitados,
              aoAbrirQuitados: aoAbrirQuitados,
            ),
          );
        }
        final devedor = dados.devedores[indice - 1];
        return CardDeDevedor(
          nome: devedor.nome,
          inicial: devedor.inicial,
          linhaDeContexto: _contexto(devedor),
          valorFormatado: devedor.saldoFormatado,
          textoDeStatus: _status(devedor),
          pagoFormatado: devedor.totalPagoFormatado,
          percentual: devedor.percentualPago,
          status: statusDoTexto(devedor.status),
          aoTocar: () => aoAbrirDevedor(devedor),
        );
      },
    );
  }

  /// "Conserto do carro · 02/06" — ou "quitado em 20/08" para quem já acertou (`5b`).
  String _contexto(DevedorNaLista devedor) {
    final dia = _diaEMes(devedor.dataDeReferencia);
    final quitado = statusDoTexto(devedor.status) == StatusVisual.quitada;
    final quando = quitado ? 'quitado em $dia' : dia;
    final descricao = devedor.descricao;
    return descricao == null || descricao.isEmpty ? quando : '$descricao · $quando';
  }

  String _status(DevedorNaLista devedor) => switch (statusDoTexto(devedor.status)) {
        StatusVisual.atrasada => devedor.diasDeAtraso == 1
            ? '1 dia de atraso'
            : '${devedor.diasDeAtraso} dias de atraso',
        StatusVisual.quitada => 'quitado',
        StatusVisual.emDia => 'em dia',
      };

  String _diaEMes(DateTime data) =>
      '${data.day.toString().padLeft(2, '0')}/${data.month.toString().padLeft(2, '0')}';

  Widget _erro() {
    return Scaffold(
      backgroundColor: Cores.superficie,
      body: SafeArea(
        child: EstadoIlustrado(
          titulo: semInternet ? 'Você está sem internet' : 'Ops, algo deu errado',
          descricao: semInternet
              ? 'Suas anotações continuam salvas — a gente sincroniza quando voltar.'
              : 'Não conseguimos falar com a nuvem agora. Suas anotações estão salvas lá — '
                  'nada se perdeu.',
          icone: semInternet ? Icons.wifi_off : Icons.priority_high,
          corDoCirculo: Cores.containerVermelho,
          corDaForma: Cores.erro,
          acoes: [
            BotaoMeDeve.primario(rotulo: 'Tentar de novo', aoTocar: aoTentarDeNovo),
            // Ninguém fica preso no "Tentar de novo": a partir da 2ª falha seguida aparece
            // uma saída (`1m`).
            if (falhasSeguidas >= 2)
              BotaoDeTexto(
                rotulo: 'Falar com o suporte',
                cor: Cores.textoSecundario,
                aoTocar: aoFalarComSuporte,
              ),
          ],
        ),
      ),
    );
  }
}

/// `11a` — o skeleton do Início. Toda tela com dado da nuvem tem este estado.
class _Carregando extends StatelessWidget {
  const _Carregando();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: Medidas.espaco12),
      itemBuilder: (_, __) => const EsqueletoDeCard(),
    );
  }
}
