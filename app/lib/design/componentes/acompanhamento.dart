import 'package:flutter/material.dart';

import '../cores.dart';
import '../icones.dart';
import '../medidas.dart';
import '../tipografia.dart';
import 'botoes.dart';

/// Os três jeitos da linha de `47b`.
enum EstadoDaLinha {
  /// Ninguém vinculado: a linha é um botão, não uma frase sobre a pessoa.
  convidar,

  /// Convite aberto, ninguém aceitou ainda.
  pendente,

  /// Uma conta acompanha — verde, porque deu certo.
  ativo,
}

/// `47a`/`47b` — a linha de acompanhamento, logo abaixo do nome no detalhe da pessoa.
///
/// O texto vem pronto de quem chama: a linha só desenha. Tocar abre a folha do estado
/// (`47c`, `47e` ou `47f`).
class LinhaDeAcompanhamento extends StatelessWidget {
  const LinhaDeAcompanhamento({
    required this.estado,
    required this.titulo,
    required this.apoio,
    required this.aoTocar,
    super.key,
  });

  final EstadoDaLinha estado;
  final String titulo;
  final String apoio;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final cores = context.cores;
    final convidar = estado == EstadoDaLinha.convidar;
    final ativo = estado == EstadoDaLinha.ativo;

    final fundo = switch (estado) {
      EstadoDaLinha.convidar => cores.superficie,
      EstadoDaLinha.pendente => cores.superficieApoio,
      EstadoDaLinha.ativo => cores.containerVerde,
    };
    final corDoTitulo = convidar || ativo ? cores.acaoEscura : cores.texto;
    final corDoApoio = ativo ? cores.acaoEscura : cores.textoSecundario;
    final corDaSeta = switch (estado) {
      EstadoDaLinha.convidar => cores.acao,
      EstadoDaLinha.pendente => cores.textoSecundario,
      EstadoDaLinha.ativo => cores.acaoEscura,
    };

    return Semantics(
      container: true,
      button: true,
      label: '$titulo, $apoio',
      excludeSemantics: true,
      // O toque vive no nó: `excludeSemantics` apaga a ação do filho.
      onTap: aoTocar,
      child: Material(
        color: fundo,
        shape: RoundedRectangleBorder(
          borderRadius: Medidas.raioCampoBorda,
          side: convidar
              ? BorderSide(color: cores.acao, width: Medidas.bordaCampoRepouso)
              : BorderSide.none,
        ),
        child: AnelDeFoco.aoRedorDe(
          raio: Medidas.raioCampo,
          child: InkWell(
            onTap: aoTocar,
            borderRadius: Medidas.raioCampoBorda,
            child: Padding(
              // `47b` — 12/14 por dentro da borda verde, que no artboard fica **por fora** do
              // padding; o Flutter traça a borda por dentro da caixa, então ela soma aqui.
              // 12/12/12/14 nos outros dois, que não têm borda.
              padding: convidar
                  ? const EdgeInsets.symmetric(
                      horizontal: 14 + Medidas.bordaCampoRepouso,
                      vertical: 12 + Medidas.bordaCampoRepouso,
                    )
                  : const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  if (convidar)
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: cores.containerVerde,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icones.convidar.desenho, size: 18, color: cores.acao),
                    )
                  else
                    Icon(
                      ativo ? Icones.acompanhado.desenho : Icones.convitePendente.desenho,
                      size: 20,
                      color: ativo ? cores.acao : cores.textoSecundario,
                    ),
                  const SizedBox(width: Medidas.espaco12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: (convidar ? Tipos.tituloDeConvidar : Tipos.tituloDoAcompanhamento)
                              .copyWith(color: corDoTitulo),
                        ),
                        const SizedBox(height: 1),
                        Text(apoio, style: Tipos.apoioDoAcompanhamento.copyWith(color: corDoApoio)),
                      ],
                    ),
                  ),
                  const SizedBox(width: Medidas.espaco12),
                  Icon(Icones.abrir.desenho, size: 18, color: corDaSeta),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
