import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../idiomas/idiomas.dart';
import '../temas/espacios.dart';
import '../temas/estilos_textos.dart';
import '../temas/layout.dart';
import '../temas/medidas_campo.dart';
import '../varios/listas.dart';
import 'ventana_mensaje.dart';

/// Claves técnicas de una opción de la búsqueda asistida. Además del id y de la etiqueta (que son los datos que viajan al campo), una opción puede traer:
///  - [sClaveDeshabilitado] = ClaseSiNo.si para verse en la lista pero no poder elegirse (ej: las cuentas no asentables en la búsqueda de Cuenta N° de Asientos). Las opciones con esa
///    clave se dibujan atenuadas, las flechas las saltan, Enter no las elige y el toque no hace nada.
///  - [sClaveCodigo], [sClaveNombre] y [sClaveNivel]: presentación en árbol (ej: el Plan de Cuentas, ver ClasePlanCuentas). Con esas claves la fila se dibuja con el código en una
///    columna fija a la izquierda y el nombre a continuación, sangrado (nivel - 1) * 2 espacios.
/// Todas son claves internas del diálogo: al devolver la opción elegida se quitan, así nunca se copian a la fila del formulario ni de la grilla.
abstract final class ClaseOpcionBuscarAsistida {

  static const String sClaveCodigo        = 'sCodigoCuenta';
  static const String sClaveDeshabilitado = 'bDeshabilitado';
  static const String sClaveNivel         = 'iNivelCuenta';
  static const String sClaveNombre        = 'sNombreCuenta';

}

/// Diálogo de búsqueda asistida: lista con filtro incremental. Cada opción es {id, etiqueta} y puede traer [ClaseOpcionBuscarAsistida.sClaveDeshabilitado] para verse en la lista
/// sin poder elegirse. Devuelve la opción elegida (sin las claves técnicas del diálogo) o null si se cancela.
/// Teclas: flechas arriba/abajo mueven la selección (saltan las opciones deshabilitadas), Enter elige la selección si está habilitada, Esc cierra. Tab/Shift+Tab siguen moviendo el
/// foco del framework.
///
/// Con funcAgregar (ClaseCampoAbm.funcAgregarAsistida) el diálogo muestra el botón Agregar (el texto es sEtiquetaAgregar o, si no viene, la clave 'abmAgregar'): la función abre el
/// alta del registro nuevo y devuelve la opción recién grabada, que el diálogo devuelve como elección. Si el alta se cancela, el diálogo sigue abierto con la lista como estaba.
///
/// Espera a que la ventana termine de cerrarse (animación de cierre incluida) antes de devolver la elección: recién entonces el formulario vuelve a poder recibir el foco y el
/// campo que abrió la búsqueda lo recupera, así el llamador puede avanzar al campo siguiente sin perder el foco.
Future<Map<String, String>?> funcMostrarDialogoBuscarAsistido(
  BuildContext oContexto,
  String sIdioma,
  String sTitulo,
  List<Map<String, String>> lstOpciones, {
  Future<Map<String, String>?> Function()? funcAgregar,
  String? sEtiquetaAgregar,
}) async {
  ModalRoute<Map<String, String>>? oRuta;
  final Map<String, String>? oElegido = await showDialog<Map<String, String>>(
    context : oContexto,
    builder : (BuildContext oContextoDialogo) {
      oRuta ??= ModalRoute.of<Map<String, String>>(oContextoDialogo);
      return _DialogoBuscarAsistido(
        funcAgregar      : funcAgregar,
        lstOpciones      : lstOpciones,
        sEtiquetaAgregar : sEtiquetaAgregar,
        sIdioma          : sIdioma,
        sTitulo          : sTitulo,
      );
    },
  );
  await oRuta?.completed;
  return oElegido;
}

class _DialogoBuscarAsistido extends StatefulWidget {
  const _DialogoBuscarAsistido({
    required this.lstOpciones,
    required this.sIdioma,
    required this.sTitulo,
    this.funcAgregar,
    this.sEtiquetaAgregar,
  });
  final Future<Map<String, String>?> Function()? funcAgregar;
  final List<Map<String, String>> lstOpciones;
  final String? sEtiquetaAgregar;
  final String sIdioma;
  final String sTitulo;
  @override
  State<_DialogoBuscarAsistido> createState() => _EstadoDialogoBuscarAsistido();
}

class _EstadoDialogoBuscarAsistido extends State<_DialogoBuscarAsistido> {
  final TextEditingController oControl = TextEditingController();
  final FocusNode oFocoBusqueda = FocusNode();
  final ScrollController oScroll = ScrollController();
  String sFiltro = '';
  int iIndice = 0;
  bool bAgregando = false;

  List<Map<String, String>> get _lstFiltradas => sFiltro.isEmpty
      ? widget.lstOpciones
      : widget.lstOpciones.where((Map<String, String> o) => (o['etiqueta'] ?? '').toLowerCase().contains(sFiltro.toLowerCase())).toList();

  @override
  void initState() {
    super.initState();
    oFocoBusqueda.onKeyEvent = _alPulsarTecla;
    iIndice = _getPrimerIndiceHabilitado(widget.lstOpciones);
  }

  /// true si la opción puede elegirse: las que traen [ClaseOpcionBuscarAsistida.sClaveDeshabilitado] = ClaseSiNo.si se ven en la lista (atenuadas) pero no se seleccionan.
  bool _getHabilitada(Map<String, String> oOpcion) =>
      (oOpcion[ClaseOpcionBuscarAsistida.sClaveDeshabilitado] ?? '') != ClaseSiNo.si;

  /// Primer índice habilitado de la lista (0 si no hay ninguno): la selección inicial nunca cae en una opción deshabilitada.
  int _getPrimerIndiceHabilitado(List<Map<String, String>> lst) {
    for (int i = 0; i < lst.length; i++) {
      if (_getHabilitada(lst[i])) return i;
    }
    return 0;
  }

  /// Mueve la selección [iDelta] filas entre las opciones habilitadas (las deshabilitadas se saltan) sin salir de la lista: se detiene en la primera o en la última habilitada.
  void _moverSeleccion(List<Map<String, String>> lst, int iDelta) {
    int i = iIndice;
    while (true) {
      final int iSiguiente = i + iDelta;
      if (iSiguiente < 0 || iSiguiente >= lst.length) return;
      i = iSiguiente;
      if (_getHabilitada(lst[i])) {
        iIndice = i;
        return;
      }
    }
  }

  /// Opción que vuelve al llamador: copia sin las claves técnicas del diálogo (deshabilitado y presentación en árbol: son internas y no son columnas del formulario ni de la grilla).
  Map<String, String> _getOpcionParaDevolver(Map<String, String> oOpcion) {
    return Map<String, String>.from(oOpcion)
      ..remove(ClaseOpcionBuscarAsistida.sClaveDeshabilitado)
      ..remove(ClaseOpcionBuscarAsistida.sClaveCodigo)
      ..remove(ClaseOpcionBuscarAsistida.sClaveNombre)
      ..remove(ClaseOpcionBuscarAsistida.sClaveNivel);
  }

  /// Título de una fila de la lista. Las opciones con código y nombre (ej: las cuentas del Plan, ver [ClaseOpcionBuscarAsistida]) se dibujan como árbol: el código rellenado con
  /// espacios hasta [iCaracteresCodigo] (columna fija a la izquierda), dos espacios de separación y el nombre sangrado (nivel - 1) * 2 espacios. Como el texto es monoespaciado
  /// (ClaseGenEstilosTexto.listaAsistida), columnas y sangrías quedan alineadas en una sola cadena. El resto de las opciones muestra su etiqueta.
  Widget _getTituloFila(Map<String, String> oOpcion, TextStyle oEstilo, int iCaracteresCodigo) {
    final String sCodigo = oOpcion[ClaseOpcionBuscarAsistida.sClaveCodigo] ?? '';
    final String sNombre = oOpcion[ClaseOpcionBuscarAsistida.sClaveNombre] ?? '';
    if (sCodigo.isEmpty || sNombre.isEmpty) {
      return Text(oOpcion['etiqueta'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: oEstilo);
    }
    final int iNivel   = int.tryParse(oOpcion[ClaseOpcionBuscarAsistida.sClaveNivel] ?? '') ?? 1;
    final int iSangria = (iNivel > 1) ? (iNivel - 1) * 2 : 0;
    return Text(
      '${sCodigo.padRight(iCaracteresCodigo)}  ${' ' * iSangria}$sNombre',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: oEstilo,
    );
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
    if (oEvento.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    final List<Map<String, String>> lst = _lstFiltradas;
    if (lst.isEmpty) return KeyEventResult.ignored;
    if (oEvento.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() { _moverSeleccion(lst, 1); });
      _scrollAIndice();
      return KeyEventResult.handled;
    }
    if (oEvento.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(() { _moverSeleccion(lst, -1); });
      _scrollAIndice();
      return KeyEventResult.handled;
    }
    if (oEvento.logicalKey == LogicalKeyboardKey.enter || oEvento.logicalKey == LogicalKeyboardKey.numpadEnter) {
      if (_getHabilitada(lst[iIndice])) Navigator.of(context).pop(_getOpcionParaDevolver(lst[iIndice]));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Botón Agregar: abre el alta (widget.funcAgregar) y, si vuelve la opción del registro grabado, la devuelve como elección del diálogo (el campo la toma como si la hubiera
  /// elegido de la lista). Si el alta se cancela, el diálogo queda abierto con la lista y el filtro como estaban.
  Future<void> _agregar() async {
    if (bAgregando) return;
    setState(() => bAgregando = true);
    final Map<String, String>? oOpcion = await widget.funcAgregar!.call();
    if (!mounted) return;
    setState(() => bAgregando = false);
    if (oOpcion == null) return;
    Navigator.of(context).pop(_getOpcionParaDevolver(oOpcion));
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
    if (lstFiltradas.isEmpty) iIndice = 0;
    if (iIndice >= lstFiltradas.length || !_getHabilitada(lstFiltradas[iIndice])) iIndice = _getPrimerIndiceHabilitado(lstFiltradas);
    // Estilo monoespaciado de las filas (ClaseGenEstilosTexto.listaAsistida) y largo del código de cuenta más largo de TODA la lista (no cambia al filtrar): con ese largo se arma
    // la columna fija del código rellenando con espacios cada fila.
    final TextStyle oEstiloLista = ClaseGenEstilosTexto.listaAsistida(oContexto);
    int iCaracteresCodigo = 0;
    for (final Map<String, String> oOpcion in widget.lstOpciones) {
      final int iLargo = (oOpcion[ClaseOpcionBuscarAsistida.sClaveCodigo] ?? '').length;
      if (iLargo > iCaracteresCodigo) iCaracteresCodigo = iLargo;
    }
    return funcConstruirEnvoltorioTeclado(
      oAlEscape  : () => Navigator.of(oContexto).pop(),
      bTomarFoco : false,
      oVentana   : AlertDialog(
        title: Row(children: <Widget>[
          Expanded(child: Text(widget.sTitulo, style: ClaseGenEstilosTexto.subtituloMediano(oContexto))),
          IconButton(icon: const Icon(Icons.close), tooltip: ClaseIdiomas.getTexto('cerrar', widget.sIdioma), onPressed: () => Navigator.of(oContexto).pop()),
        ]),
        content: SizedBox(
          width: ClaseGenLayout.dAnchoDialogoBuscarAsistido, height: 450,
          child: Column(children: <Widget>[
            TextField(
              controller: oControl, focusNode: oFocoBusqueda, autofocus: true,
              style: ClaseGenEstilosTexto.textoCampo(oContexto),
              decoration: InputDecoration(
                prefixIcon            : const Icon(Icons.search),
                prefixIconConstraints : ClaseGenMedidasCampo.getRestriccionesIconoIzquierdo(oContexto),
                hintText              : ClaseIdiomas.getTexto('abmBuscar', widget.sIdioma),
                border                : const OutlineInputBorder(),
                isDense               : true,
                // Alto único de los campos (ClaseGenMedidasCampo), igual que en los formularios.
                contentPadding : EdgeInsets.symmetric(
                  horizontal : ClaseGenEspacios.dEspacio12,
                  vertical   : ClaseGenMedidasCampo.getRellenoVerticalTexto(oContexto),
                ),
              ),
              onChanged: (String s) { setState(() { sFiltro = s; iIndice = _getPrimerIndiceHabilitado(_lstFiltradas); }); },
            ),
            const SizedBox(height: ClaseGenEspacios.dEspacio08),
            Expanded(
              child: lstFiltradas.isEmpty
                  ? Center(child: Text(ClaseIdiomas.getTexto('abmNoEncontrado', widget.sIdioma)))
                  : ListView.builder(
                      controller: oScroll, itemExtent: 48, itemCount: lstFiltradas.length,
                      itemBuilder: (BuildContext _, int i) {
                        final bool bSel       = i == iIndice;
                        final bool bHabilitada = _getHabilitada(lstFiltradas[i]);
                        return ListTile(
                          enabled: bHabilitada,
                          selected: bSel,
                          selectedTileColor: Theme.of(oContexto).colorScheme.primaryContainer,
                          title: _getTituloFila(
                            lstFiltradas[i],
                            bHabilitada ? oEstiloLista : oEstiloLista.copyWith(color: Theme.of(oContexto).disabledColor),
                            iCaracteresCodigo,
                          ),
                          dense: true,
                          onTap: bHabilitada ? () => Navigator.of(oContexto).pop(_getOpcionParaDevolver(lstFiltradas[i])) : null,
                        );
                      },
                    ),
            ),
          ]),
        ),
        // El botón Agregar solo existe cuando el campo sabe dar de alta el registro (ClaseCampoAbm.funcAgregarAsistida); el texto sale de sEtiquetaAgregar o de la clave
        // compartida 'abmAgregar'. El foco arranca en el cuadro de búsqueda, así ENTER sigue eligiendo de la lista y no abre el alta por accidente.
        actions: widget.funcAgregar == null
            ? null
            : <Widget>[
                funcConstruirBoton(
                  oContexto : oContexto,
                  sTexto    : widget.sEtiquetaAgregar ?? ClaseIdiomas.getTexto('abmAgregar', widget.sIdioma),
                  oIcono    : Icons.add_circle_outline,
                  bRelleno  : false,
                  oAlClicar : _agregar,
                ),
              ],
      ),
    );
  }

}

