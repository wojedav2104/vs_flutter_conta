import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../idiomas/idiomas.dart';
import '../temas/espacios.dart';
import '../temas/estilos_textos.dart';

/// Diálogo de búsqueda asistida: lista con filtro incremental. Cada opción es {id, etiqueta}. Devuelve la opción elegida o null si se cancela.
/// Teclas: flechas arriba/abajo mueven la selección, Enter elige la selección, Esc cierra. Tab/Shift+Tab siguen moviendo el foco del framework.
///
/// Espera a que la ventana termine de cerrarse (animación de cierre incluida) antes de devolver la elección: recién entonces el formulario vuelve a poder recibir el foco y el
/// campo que abrió la búsqueda lo recupera, así el llamador puede avanzar al campo siguiente sin perder el foco.
Future<Map<String, String>?> funcMostrarDialogoBuscarAsistido(BuildContext oContexto, String sIdioma, String sTitulo, List<Map<String, String>> lstOpciones) async {
  ModalRoute<Map<String, String>>? oRuta;
  final Map<String, String>? oElegido = await showDialog<Map<String, String>>(
    context : oContexto,
    builder : (BuildContext oContextoDialogo) {
      oRuta ??= ModalRoute.of<Map<String, String>>(oContextoDialogo);
      return _DialogoBuscarAsistido(sIdioma: sIdioma, sTitulo: sTitulo, lstOpciones: lstOpciones);
    },
  );
  await oRuta?.completed;
  return oElegido;
}

class _DialogoBuscarAsistido extends StatefulWidget {
  const _DialogoBuscarAsistido({required this.sIdioma, required this.sTitulo, required this.lstOpciones});
  final String sIdioma;
  final String sTitulo;
  final List<Map<String, String>> lstOpciones;
  @override
  State<_DialogoBuscarAsistido> createState() => _EstadoDialogoBuscarAsistido();
}

class _EstadoDialogoBuscarAsistido extends State<_DialogoBuscarAsistido> {
  final TextEditingController oControl = TextEditingController();
  final FocusNode oFocoBusqueda = FocusNode();
  final ScrollController oScroll = ScrollController();
  String sFiltro = '';
  int iIndice = 0;

  List<Map<String, String>> get _lstFiltradas => sFiltro.isEmpty
      ? widget.lstOpciones
      : widget.lstOpciones.where((Map<String, String> o) => (o['etiqueta'] ?? '').toLowerCase().contains(sFiltro.toLowerCase())).toList();

  @override
  void initState() {
    super.initState();
    oFocoBusqueda.onKeyEvent = _alPulsarTecla;
  }

  @override
  void dispose() {
    oControl.dispose();
    oFocoBusqueda.dispose();
    oScroll.dispose();
    super.dispose();
  }

  KeyEventResult _alPulsarTecla(FocusNode oNodo, KeyEvent oEvento) {
    if (oEvento is! KeyDownEvent) return KeyEventResult.ignored;
    final List<Map<String, String>> lst = _lstFiltradas;
    if (lst.isEmpty) return KeyEventResult.ignored;
    if (oEvento.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() { iIndice = (iIndice + 1).clamp(0, lst.length - 1); });
      _scrollAIndice();
      return KeyEventResult.handled;
    }
    if (oEvento.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(() { iIndice = (iIndice - 1).clamp(0, lst.length - 1); });
      _scrollAIndice();
      return KeyEventResult.handled;
    }
    if (oEvento.logicalKey == LogicalKeyboardKey.enter || oEvento.logicalKey == LogicalKeyboardKey.numpadEnter) {
      Navigator.of(context).pop(lst[iIndice]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _scrollAIndice() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!oScroll.hasClients) return;
      const double dAltoFila = 48.0;
      final double dDestino = (iIndice * dAltoFila).clamp(0.0, oScroll.position.maxScrollExtent);
      oScroll.animateTo(dDestino, duration: const Duration(milliseconds: 100), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext oContexto) {
    final List<Map<String, String>> lstFiltradas = _lstFiltradas;
    if (iIndice >= lstFiltradas.length) iIndice = lstFiltradas.isEmpty ? 0 : lstFiltradas.length - 1;
    return AlertDialog(
      title: Row(children: <Widget>[
        Expanded(child: Text(widget.sTitulo, style: ClaseGenEstilosTexto.subtituloMediano(oContexto))),
        IconButton(icon: const Icon(Icons.close), tooltip: ClaseIdiomas.getTexto('cerrar', widget.sIdioma), onPressed: () => Navigator.of(oContexto).pop()),
      ]),
      content: SizedBox(
        width: 450, height: 450,
        child: Column(children: <Widget>[
          TextField(
            controller: oControl, focusNode: oFocoBusqueda, autofocus: true,
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: ClaseIdiomas.getTexto('abmBuscar', widget.sIdioma), border: const OutlineInputBorder(), isDense: true),
            onChanged: (String s) { setState(() { sFiltro = s; iIndice = 0; }); },
          ),
          const SizedBox(height: ClaseGenEspacios.dEspacio08),
          Expanded(
            child: lstFiltradas.isEmpty
                ? Center(child: Text(ClaseIdiomas.getTexto('abmNoEncontrado', widget.sIdioma)))
                : ListView.builder(
                    controller: oScroll, itemExtent: 48, itemCount: lstFiltradas.length,
                    itemBuilder: (BuildContext _, int i) {
                      final bool bSel = i == iIndice;
                      return ListTile(
                        selected: bSel,
                        selectedTileColor: Theme.of(oContexto).colorScheme.primaryContainer,
                        title: Text(lstFiltradas[i]['etiqueta'] ?? ''),
                        dense: true,
                        onTap: () => Navigator.of(oContexto).pop(lstFiltradas[i]),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }

}

