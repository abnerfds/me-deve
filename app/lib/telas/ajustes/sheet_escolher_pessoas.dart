import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/sheet.dart';
import '../../design/cores.dart';
import '../../design/icones.dart';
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
                // A marca é desenho, e não um `Checkbox`: o `Checkbox` traz um `Focus` próprio,
                // e a linha custava **duas** paradas de teclado — a segunda delas muda, porque o
                // `excludeSemantics` acima apaga a semântica dele. Com vinte pessoas eram 41
                // paradas para 21 alvos.
                _Marca(marcada: marcada),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// O quadradinho de `25b`: cheio com o ✓ quando a pessoa entra no recorte, contornado quando não.
class _Marca extends StatelessWidget {
  const _Marca({required this.marcada});

  final bool marcada;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: marcada ? context.cores.acao : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: marcada
            ? null
            : Border.all(color: context.cores.borda, width: Medidas.bordaCampoRepouso),
      ),
      alignment: Alignment.center,
      child: marcada
          ? Icon(Icones.confirmado.desenho, size: 15, color: context.cores.sobreAcao)
          : null,
    );
  }
}
