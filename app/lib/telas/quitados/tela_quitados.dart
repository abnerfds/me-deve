import 'package:flutter/material.dart';
import 'package:medeve_api/api.dart';

import '../../design/componentes/cartoes.dart';
import '../../design/componentes/erro.dart';
import '../../design/componentes/formulario.dart';
import '../../design/componentes/inicio.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';
import '../inicio/tela_inicio.dart';
import '../../design/icones.dart';

/// `11c` — Quitados: quem já acertou, fora da lista principal (RN-070).
///
/// O card é o estado quitado de `5b`, sem mexer. Tocar no nome abre a pessoa — de onde dá para
/// anotar um empréstimo novo.
class TelaQuitados extends StatelessWidget {
  const TelaQuitados({
    required this.estado,
    required this.aoAbrirDevedor,
    required this.aoVoltar,
    required this.aoTentarDeNovo,
    this.quitados = const [],
    this.semInternet = false,
    this.falhasSeguidas = 0,
    this.aoFalarComSuporte,
    super.key,
  });

  final EstadoDoInicio estado;
  final List<DevedorNaLista> quitados;

  final ValueChanged<DevedorNaLista> aoAbrirDevedor;
  final VoidCallback aoVoltar;
  final VoidCallback aoTentarDeNovo;

  final bool semInternet;
  final int falhasSeguidas;
  final VoidCallback? aoFalarComSuporte;

  @override
  Widget build(BuildContext context) {
    if (estado == EstadoDoInicio.erro) {
      return TelaDeErro(
        semInternet: semInternet,
        falhasSeguidas: falhasSeguidas,
        aoTentarDeNovo: aoTentarDeNovo,
        aoFalarComSuporte: aoFalarComSuporte,
      );
    }

    return Scaffold(
      backgroundColor: context.cores.fundo,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CabecalhoDeTela(
                titulo: 'Quitados',
                aoVoltar: aoVoltar,
                compacto: true,
                circuloBranco: true,
              ),
              const SizedBox(height: Medidas.espaco12),
              Text(
                'Todo mundo que já acertou com você fica guardado aqui, '
                'fora da lista principal.',
                style: Tipos.status.copyWith(color: context.cores.textoSecundario),
              ),
              const SizedBox(height: Medidas.espaco12),
              Expanded(child: _miolo(context)),
              if (quitados.isNotEmpty) ...[
                const SizedBox(height: Medidas.espaco12),
                Center(
                  child: Text(
                    'Emprestou de novo? Toque no nome pra abrir uma nova dívida.',
                    style: Tipos.minimo,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _miolo(BuildContext context) {
    if (estado == EstadoDoInicio.carregando) {
      return ListView.separated(
        padding: EdgeInsets.zero,
        itemCount: 2,
        separatorBuilder: (_, __) => const SizedBox(height: Medidas.espaco12),
        itemBuilder: (_, __) => const EsqueletoDeCard(),
      );
    }

    if (quitados.isEmpty) {
      return EstadoIlustrado(
        titulo: 'Ninguém quitou ainda',
        descricao: 'Quando alguém acertar tudo com você, o histórico fica guardado aqui.',
        icone: Icones.confirmado.desenho,
        corDoCirculo: context.cores.containerVerde,
        corDaForma: context.cores.acao,
      );
    }

    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: quitados.length,
      separatorBuilder: (_, __) => const SizedBox(height: Medidas.espaco12),
      itemBuilder: (context, indice) {
        final devedor = quitados[indice];
        return CardDeDevedor(
          nome: devedor.nome,
          inicial: devedor.inicial,
          linhaDeContexto: _contexto(devedor),
          valorFormatado: devedor.totalPagoFormatado,
          textoDeStatus: 'quitado',
          pagoFormatado: devedor.totalPagoFormatado,
          percentual: devedor.percentualPago,
          status: StatusVisual.quitada,
          aoTocar: () => aoAbrirDevedor(devedor),
        );
      },
    );
  }

  /// "Ingresso do show · quitado em 20/08".
  String _contexto(DevedorNaLista devedor) {
    final data = devedor.dataDeReferencia;
    final dia = data.day.toString().padLeft(2, '0');
    final mes = data.month.toString().padLeft(2, '0');
    final quando = 'quitado em $dia/$mes';
    final descricao = devedor.descricao;
    return descricao == null || descricao.isEmpty ? quando : '$descricao · $quando';
  }
}
