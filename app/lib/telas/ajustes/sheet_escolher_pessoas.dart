import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/sheet.dart';
import '../../design/cores.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `25b`, filtro "Quem" — a lista de pessoas, com o que já estava marcado.
///
/// É esta folha que cobre o export de uma pessoa só, no lugar do "Compartilhar histórico" que
/// saiu do menu `4e`: um caminho só para exportar, com o filtro fazendo o recorte.
class SheetDeEscolherPessoas extends StatefulWidget {
  const SheetDeEscolherPessoas({required this.pessoas, required this.escolhidos, super.key});

  final List<({String id, String nome})> pessoas;
  final List<String> escolhidos;

  @override
  State<SheetDeEscolherPessoas> createState() => _SheetDeEscolherPessoasState();
}

class _SheetDeEscolherPessoasState extends State<SheetDeEscolherPessoas> {
  late final Set<String> _marcados = {...widget.escolhidos};

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Text('Escolher pessoas', style: Tipos.tituloDoSheet),
        const SizedBox(height: Medidas.espaco12),
        if (widget.pessoas.isEmpty)
          Text(
            'Você ainda não anotou nenhuma dívida.',
            style: Tipos.corpo.copyWith(color: context.cores.textoSecundario),
          ),
        for (final pessoa in widget.pessoas)
          _Pessoa(
            nome: pessoa.nome,
            marcada: _marcados.contains(pessoa.id),
            aoTocar: () => setState(() {
              if (!_marcados.remove(pessoa.id)) _marcados.add(pessoa.id);
            }),
          ),
        const SizedBox(height: Medidas.espaco16),
        BotaoMeDeve.primario(
          // Ninguém marcado é "todo mundo", e não "ninguém": um arquivo vazio não é o que a
          // pessoa quis dizer ao desmarcar o último nome.
          rotulo: _marcados.isEmpty
              ? 'Todo mundo'
              : 'Usar ${_marcados.length} escolhida'
                    '${_marcados.length == 1 ? '' : 's'}',
          aoTocar: () => Navigator.of(context).pop(_marcados.toList()),
        ),
      ],
    );
  }
}

class _Pessoa extends StatelessWidget {
  const _Pessoa({required this.nome, required this.marcada, required this.aoTocar});

  final String nome;
  final bool marcada;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      checked: marcada,
      label: nome,
      onTap: aoTocar,
      excludeSemantics: true,
      child: AnelDeFoco.aoRedorDe(
        raio: Medidas.espaco8,
        child: InkWell(
          onTap: aoTocar,
          excludeFromSemantics: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Medidas.alvoMinimo),
            child: Row(
              children: [
                Expanded(child: Text(nome, style: Tipos.linhaDeAjuste)),
                Checkbox(
                  value: marcada,
                  onChanged: (_) => aoTocar(),
                  activeColor: context.cores.acao,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
