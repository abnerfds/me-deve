import 'package:flutter/material.dart';

import '../../design/componentes/botoes.dart';
import '../../design/componentes/formulario.dart';
import '../../design/componentes/sheet.dart';
import '../../design/medidas.dart';
import '../../design/tipografia.dart';

/// `27a` — a busca do topo do Início.
///
/// Numa folha, e não numa barra fixa: com 36 pessoas rolar até um nome é o gesto mais caro da
/// tela, mas ele não é o gesto de todo dia — uma barra permanente custaria altura de lista em
/// todas as aberturas para servir uma minoria delas.
class SheetDeBusca extends StatefulWidget {
  const SheetDeBusca({required this.inicial, this.titulo = 'Buscar quem me deve', super.key});

  /// O que já estava sendo procurado: reabrir a busca não recomeça do zero.
  final String inicial;

  /// `50a` — em "Eu devo", a busca é por quem emprestou.
  final String titulo;

  @override
  State<SheetDeBusca> createState() => _SheetDeBuscaState();
}

class _SheetDeBuscaState extends State<SheetDeBusca> {
  late final TextEditingController _campo = TextEditingController(text: widget.inicial);

  @override
  void dispose() {
    _campo.dispose();
    super.dispose();
  }

  void _procurar() => Navigator.of(context).pop(_campo.text.trim());

  @override
  Widget build(BuildContext context) {
    return SheetMeDeve(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        Text(widget.titulo, style: Tipos.tituloDoSheet),
        const SizedBox(height: Medidas.espaco16),
        CampoDeTexto(
          rotulo: 'Nome',
          controlador: _campo,
          dica: 'Parte do nome já serve',
          autoFoco: true,
          paraEditar: true,
          // O teclado fecha buscando: é o gesto que a pessoa já faz sem pensar.
          aoEnviar: _procurar,
        ),
        const SizedBox(height: Medidas.espaco16),
        BotaoMeDeve.primario(rotulo: 'Buscar', aoTocar: _procurar),
        const SizedBox(height: Medidas.espaco12),
        // Limpar é a saída do recorte, e ela precisa existir aqui: quem buscou "jo" e não achou
        // ninguém não tem outro caminho de volta para a lista inteira.
        BotaoDeTexto(rotulo: 'Mostrar todo mundo', aoTocar: () => Navigator.of(context).pop('')),
      ],
    );
  }
}
