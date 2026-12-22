import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../idiomas/idiomas.dart';
import '../modelos/campo_abm.dart';
import '../modelos/resolucion_asistida.dart';
import '../temas/espacios.dart';
import '../temas/estilos_textos.dart';
import '../temas/layout.dart';
import '../temas/radios.dart';
import '../temas/temas.dart';
import '../utilitarios/formatos.dart';
import '../widgets/campo_formulario.dart';
import 'dialogo_buscar_asistido.dart';
import 'ventana_mensaje.dart';


/// Grilla editable de detalles de ClaseFormularioCabeceraDetalle: encabezado
/// fijo arriba, filas editables con acciones (subir, bajar y borrar), fila de
/// totales con el botón "Agregar fila" a la izquierda, y el campo de la
/// cabecera al pie (ej: el Comentarios).
///
/// Regla UI/UX: el encabezado, las filas y la fila de totales comparten el
/// mismo desplazamiento horizontal; las columnas expansibles (Concepto)
/// absorben el sobrante de ancho de la ventana.
class ClaseGrillaDetalles extends StatelessWidget {

  const ClaseGrillaDetalles({
    super.key,
    required this.bModoEdicion,
    required this.funcAgregarFila,
    required this.funcAlCambiarFila,
    required this.funcBorrarFila,
    required this.funcBajarFila,
    required this.funcSubirFila,
    required this.listCamposDetalle,
    required this.listControles,
    required this.listDetalles,
    this.mapValores = const <String, String>{},
    this.oPie,
    required this.sFormatoNumeros,
    required this.sIdioma,
  });

  /// Clave de la columna Concepto: al presionar ENTER en su celda de la última fila se agrega una fila nueva con el mismo Concepto (regla UI/UX).
  static const String sClaveConcepto = 'concepto';

  /// true mientras se edita el registro: habilita celdas y acciones.
  final bool bModoEdicion;

  /// Acciones de las filas; el resto del estado vive en el formulario padre.
  final VoidCallback                                     funcAgregarFila;
  final void Function(int iFila, String sClave, String sValor) funcAlCambiarFila;
  final void Function(int iFila)                         funcBorrarFila;
  final void Function(int iFila)                         funcBajarFila;
  final void Function(int iFila)                         funcSubirFila;

  /// Columnas de la grilla de detalles (una por campo).
  final List<ClaseCampoAbm> listCamposDetalle;

  /// Un control por celda, para conservar el cursor y actualizar valores
  /// derivados (ej: el nombre de la cuenta).
  final List<Map<String, TextEditingController>> listControles;

  /// Filas de detalle que se están editando (valores internos).
  final List<Map<String, String>> listDetalles;

  /// Valores internos del formulario (cabecera): contexto que recibe el
  /// callback funcBuscarAsistida de las celdas asistidas.
  final Map<String, String> mapValores;

  /// Campo de la cabecera que se muestra debajo de la fila de totales (ej:
  /// el Comentarios); null si el formulario no tiene campo al pie.
  final Widget? oPie;

  /// Formo de números de las preferencias del usuario (latino/francés).
  final String sFormatoNumeros;
  final String sIdioma;

  @override
  Widget build(BuildContext oContexto) {
    return _construirDetalle(oContexto);
  }

  // ── Grilla editable de detalles ──────────────────────────────────────────

  /// Columnas visibles de la grilla: los campos de detalle ocultos (bOculto) no se dibujan (ej: el ID de la cuenta que viaja al backend).
  List<ClaseCampoAbm> get _listCamposVisibles =>
      listCamposDetalle.where((ClaseCampoAbm oCampo) => !oCampo.bOculto).toList();

  double _getAnchoDetalle() {
    double dAncho = ClaseGenLayout.dAnchoNumeroFila + ClaseGenLayout.dAnchoAccionesFila;
    for (final ClaseCampoAbm oCampo in _listCamposVisibles) {
      dAncho += oCampo.getAnchoColumna();
    }
    return dAncho;
  }

  /// Anchos efectivos de las columnas de la grilla de detalles: el ancho base
  /// de cada campo más el espacio sobrante de la ventana, repartido entre las
  /// columnas expansibles (ej: Concepto). Así, al contraer la grilla lateral,
  /// la columna Concepto se ensancha y se ven más caracteres (regla UI/UX).
  List<double> _listAnchosColumnas(BoxConstraints oLimites) {
    final List<ClaseCampoAbm> listVisibles = _listCamposVisibles;
    final List<double> listAnchos = <double>[
      for (final ClaseCampoAbm oCampo in listVisibles)
        oCampo.getAnchoColumna(),
    ];
    final double dSobrante = oLimites.maxWidth
        - (_getAnchoDetalle() + ClaseGenEspacios.dEspacio08 * 2);
    if (dSobrante <= 0) return listAnchos;
    final List<int> listExpansible = <int>[
      for (int i = 0; i < listVisibles.length; i++)
        if (listVisibles[i].bColumnaExpansible) i,
    ];
    if (listExpansible.isEmpty) return listAnchos;
    final double dExtra = dSobrante / listExpansible.length;
    for (final int i in listExpansible) {
      listAnchos[i] += dExtra;
    }
    return listAnchos;
  }

  Widget _construirDetalle(BuildContext oContexto) {
    // Regla UI/UX: el encabezado, las filas y la fila de totales comparten
    // el mismo desplazamiento horizontal: las columnas quedan siempre
    // alineadas, el encabezado queda fijo arriba y la fila de totales no
    // desborda el ancho de la pantalla. Con LayoutBuilder, las columnas
    // expansibles (Concepto) absorben el sobrante de la ventana.
    return LayoutBuilder(
      builder: (oContexto, oLimites) {
        final List<double> listAnchos = _listAnchosColumnas(oLimites);
        double dAnchoTotal =
            ClaseGenLayout.dAnchoNumeroFila + ClaseGenLayout.dAnchoAccionesFila;
        for (final double dAncho in listAnchos) {
          dAnchoTotal += dAncho;
        }
        return Column(
          crossAxisAlignment : CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: SingleChildScrollView(
                scrollDirection : Axis.horizontal,
                child: SizedBox(
                  // El padding horizontal de las filas (dEspacio08 por lado) forma
                  // parte del ancho total de la grilla: sin estas dos columnas, la
                  // fila desborda 16 px a la derecha (rayas de OVERFLOW).
                  width : dAnchoTotal + ClaseGenEspacios.dEspacio08 * 2,
                  child : Column(
                    crossAxisAlignment : CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _construirFilaEncabezado(oContexto, listAnchos),
                      Expanded(
                        child: ListView(
                          children: <Widget>[
                            for (int i = 0; i < listDetalles.length; i++)
                              _construirFilaDetalle(oContexto, i, listAnchos),
                          ],
                        ),
                      ),
                      _construirFilaTotales(oContexto, listAnchos),
                    ],
                  ),
                ),
              ),
            ),
            oPie ?? const SizedBox.shrink(),
          ],
        );
      },
    );
  }

  /// Alineación del texto de una columna (encabezado y fila de totales):
  /// la misma que la de sus celdas, resuelta por getAlineacion (números a
  /// la derecha, resto a la izquierda; regla 24 de 00_03_02_ABMs.txt).
  TextAlign _getTextAlignColumna(ClaseCampoAbm oCampo) {
    switch (oCampo.getAlineacion()) {
      case EnumAlineacion.centro:
        return TextAlign.center;
      case EnumAlineacion.derecha:
        return TextAlign.right;
      case EnumAlineacion.izquierda:
        return TextAlign.left;
    }
  }

  /// Padding del texto dentro de una columna (encabezado y fila de totales):
  /// el mismo que el de los valores de sus celdas (el padding de la fila más
  /// el borde y el padding interior del control), para que el valor quede
  /// alineado con su encabezado y los nombres de las columnas vecinas nunca
  /// se peguen (regla 24).
  EdgeInsets _getPaddingColumna() {
    return EdgeInsets.only(
      left  : ClaseGenLayout.dAnchoBordeCampo + ClaseGenEspacios.dEspacio08,
      right : ClaseGenEspacios.dEspacio04 + ClaseGenLayout.dAnchoBordeCampo
              + ClaseGenEspacios.dEspacio08,
    );
  }

  Widget _construirFilaEncabezado(BuildContext oContexto, List<double> listAnchos) {
    final List<ClaseCampoAbm> listVisibles = _listCamposVisibles;
    // Regla UI/UX: mismos colores de encabezado que la grilla lateral de
    // los ABM (backcolor del tema + texto en negritas).
    return Container(
      color   : ClaseGenTemas.colorFondoEncabezadoGrilla(oContexto),
      padding : const EdgeInsets.symmetric(
        horizontal : ClaseGenEspacios.dEspacio08,
        vertical   : ClaseGenEspacios.dEspacio04,
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width : ClaseGenLayout.dAnchoNumeroFila,
            child : Text(ClaseIdiomas.getTexto('detFila', sIdioma),
                style: ClaseGenEstilosTexto.encabezadoGrillaDetalle(oContexto).copyWith(
                    color: ClaseGenTemas.colorTextoEncabezadoGrilla(oContexto))),
          ),
          for (int i = 0; i < listVisibles.length; i++)
            SizedBox(
              width : listAnchos[i],
              child : Padding(
                padding : _getPaddingColumna(),
                child   : Text(listVisibles[i].sEtiqueta,
                    style    : ClaseGenEstilosTexto.encabezadoGrillaDetalle(oContexto).copyWith(
                                 color: ClaseGenTemas.colorTextoEncabezadoGrilla(oContexto)),
                    textAlign: _getTextAlignColumna(listVisibles[i]),
                    maxLines : 1,
                    overflow : TextOverflow.ellipsis),
              ),
            ),
          const SizedBox(width: ClaseGenLayout.dAnchoAccionesFila),
        ],
      ),
    );
  }

  Widget _construirFilaDetalle(BuildContext oContexto, int iFila, List<double> listAnchos) {
    final List<ClaseCampoAbm> listVisibles = _listCamposVisibles;
    return Padding(
      padding : const EdgeInsets.symmetric(
        horizontal : ClaseGenEspacios.dEspacio08,
        vertical   : ClaseGenEspacios.dEspacio02 / 3,   // separación entre filas: 1/3 de la actual
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width : ClaseGenLayout.dAnchoNumeroFila,
            child : Text('${iFila + 1}',
                style: ClaseGenEstilosTexto.normalChico(oContexto)),
          ),
          for (int i = 0; i < listVisibles.length; i++)
            SizedBox(
              width : listAnchos[i],
              child : Padding(
                padding : const EdgeInsets.only(right: ClaseGenEspacios.dEspacio04),
                child   : _construirCelda(oContexto, iFila, listVisibles[i]),
              ),
            ),
          SizedBox(
            width : ClaseGenLayout.dAnchoAccionesFila,
            // Regla 26: las acciones de la fila no entran en el recorrido del Tab (el Tab pasa de Concepto a la Cuenta N° de la fila siguiente). Se activan con clic o toque.
            child : ExcludeFocus(
              excluding : true,
              child     : Row(
                mainAxisSize : MainAxisSize.min,
                children     : <Widget>[
                  IconButton(
                    visualDensity : VisualDensity.compact,
                    tooltip   : ClaseIdiomas.getTexto('menuSubirFila', sIdioma),
                    icon      : const Icon(Icons.keyboard_arrow_up, size: 18),
                    onPressed : (bModoEdicion && iFila > 0)
                        ? () => funcSubirFila(iFila)
                        : null,
                  ),
                  IconButton(
                    visualDensity : VisualDensity.compact,
                    tooltip   : ClaseIdiomas.getTexto('menuBajarFila', sIdioma),
                    icon      : const Icon(Icons.keyboard_arrow_down, size: 18),
                    onPressed : (bModoEdicion && iFila < listDetalles.length - 1)
                        ? () => funcBajarFila(iFila)
                        : null,
                  ),
                  IconButton(
                    visualDensity : VisualDensity.compact,
                    tooltip   : ClaseIdiomas.getTexto('detBorrarFila', sIdioma),
                    icon      : const Icon(Icons.delete_outline, size: 18),
                    onPressed : bModoEdicion ? () => funcBorrarFila(iFila) : null,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _construirCelda(BuildContext oContexto, int iFila, ClaseCampoAbm oCampo) {
    final String sValor = listDetalles[iFila][oCampo.sClave] ?? '';
    final bool bHabilitado = bModoEdicion
        && !oCampo.bSiempreDeshabilitado
        && !oCampo.bSoloLecturaPorRol;
    // Si el campo tiene funcBuscarAsistida, la celda se dibuja como asistida
    // sin importar su oTipo (mismo criterio que ClaseCampoFormulario); si además
    // tiene funcResolverAsistida, se dibuja escribible (el usuario escribe el
    // código y la celda lo resuelve al salir, sin ventana).
    if (oCampo.funcBuscarAsistida != null) {
      if (oCampo.funcResolverAsistida != null) {
        return _construirCeldaAsistidaEscribible(oContexto, iFila, oCampo, bHabilitado);
      }
      return _construirCeldaAsistida(oContexto, iFila, oCampo, bHabilitado);
    }
    switch (oCampo.oTipo) {
      case EnumTipoCampoAbm.lista:
        final List<String> listOpciones = oCampo.listOpciones ?? <String>[];
        final List<String> listValores  = oCampo.listValores  ?? listOpciones;
        return DropdownButtonFormField<String>(
          key          : ValueKey<String>('${oCampo.sClave}_${iFila}_$sValor'),
          initialValue : listValores.contains(sValor) ? sValor : null,
          isExpanded   : true,
          style        : bHabilitado
              ? ClaseGenEstilosTexto.textoCampo(oContexto).copyWith(
                  color: ClaseGenTemas.colorTextoCampoHabilitado(oContexto))
              : ClaseGenEstilosTexto.textoCampo(oContexto),
          decoration   : InputDecoration(
            isDense   : true,
            filled    : true,
            fillColor : bHabilitado
                ? ClaseGenTemas.colorFondoCampoHabilitado(oContexto)
                : ClaseGenTemas.colorFondoCampoDeshabilitado(oContexto),
            contentPadding : const EdgeInsets.symmetric(
              horizontal : ClaseGenEspacios.dEspacio08,
              vertical   : ClaseGenEspacios.dEspacio08,
            ),
            border    : const OutlineInputBorder(),
          ),
          items: <DropdownMenuItem<String>>[
            for (int i = 0; i < listOpciones.length; i++)
              DropdownMenuItem<String>(
                value : listValores[i],
                child : Text(listOpciones[i],
                    style: ClaseGenEstilosTexto.textoCampo(oContexto)),
              ),
          ],
          onChanged: bHabilitado
              ? (String? sNuevo) => funcAlCambiarFila(iFila, oCampo.sClave, sNuevo ?? '')
              : null,
        );
      case EnumTipoCampoAbm.numero:
        return ClaseCeldaNumero(
          bHabilitado   : bHabilitado,
          funcAlCambiar : (String sValor) => funcAlCambiarFila(iFila, oCampo.sClave, sValor),
          oCampo        : oCampo,
          oControl      : listControles[iFila][oCampo.sClave]!,
          sValor        : sValor,
        );
      default:
        return ClaseCeldaTexto(
          bHabilitado   : bHabilitado,
          funcAlCambiar : (String sValor) => funcAlCambiarFila(iFila, oCampo.sClave, sValor),
          // Regla UI/UX: ENTER en el Concepto de la última fila agrega una fila con el mismo Concepto.
          funcAlEnter   : (bHabilitado && iFila == listDetalles.length - 1 && oCampo.sClave == sClaveConcepto)
              ? () => _agregarFilaConConcepto(iFila, oCampo.sClave)
              : null,
          oCampo        : oCampo,
          oControl      : listControles[iFila][oCampo.sClave]!,
        );
    }
  }

  /// ENTER en el Concepto de la última fila: agrega una fila debajo y copia en su Concepto el valor de la fila anterior. El foco pasa a la primera celda de
  /// la fila nueva (lo hace la celda que disparó la acción, cuando el cuadro ya dibujó la fila nueva).
  void _agregarFilaConConcepto(int iFila, String sClave) {
    final String sValor = listDetalles[iFila][sClave] ?? '';
    funcAgregarFila();
    funcAlCambiarFila(iFila + 1, sClave, sValor);
  }

  /// Celda asistida (búsqueda con ENTER sobre la celda vacía): la etiqueta vive
  /// en la columna sClaveEtiqueta de la misma fila si esa columna existe en la
  /// grilla; si no existe, la celda muestra su propio valor.
  Widget _construirCeldaAsistida(BuildContext oContexto, int iFila, ClaseCampoAbm oCampo, bool bHabilitado) {
    final String sClaveEtiqueta  = oCampo.sClaveEtiqueta ?? '${oCampo.sClave}_etiqueta';
    final bool   bEtiquetaEnGrilla = _listCamposVisibles.any((ClaseCampoAbm oColumna) => oColumna.sClave == sClaveEtiqueta);
    final String sValor    = listDetalles[iFila][oCampo.sClave] ?? '';
    final String sEtiqueta = bEtiquetaEnGrilla ? (listDetalles[iFila][sClaveEtiqueta] ?? '') : sValor;
    // La búsqueda recibe los valores internos de la cabecera y de la fila que se
    // está editando (la fila pisa a la cabecera si comparten una clave).
    final Map<String, String> mapBusqueda = <String, String>{
      ...mapValores,
      ...listDetalles[iFila],
    };
    return ClaseCeldaAsistida(
      bHabilitado    : bHabilitado,
      funcAlCambiar  : (String sClave, String sValor) => funcAlCambiarFila(iFila, sClave, sValor),
      mapValores     : mapBusqueda,
      oCampo         : oCampo,
      sClaveEtiqueta : bEtiquetaEnGrilla ? sClaveEtiqueta : null,
      sIdioma        : sIdioma,
      sTexto         : sEtiqueta,
    );
  }

  /// Celda asistida escribible (campos con funcBuscarAsistida y funcResolverAsistida): el usuario escribe el código (ej: el número de cuenta), la celda lo resuelve al salir
  /// (sin ventana, con funcResolverAsistida) y, si la celda está vacía, ENTER o un toque abren la búsqueda asistida. Mismo contexto de valores que las celdas asistidas de solo lectura.
  Widget _construirCeldaAsistidaEscribible(BuildContext oContexto, int iFila, ClaseCampoAbm oCampo, bool bHabilitado) {
    final Map<String, String> mapBusqueda = <String, String>{
      ...mapValores,
      ...listDetalles[iFila],
    };
    return ClaseCeldaAsistidaEscribible(
      bHabilitado   : bHabilitado,
      funcAlCambiar : (String sClave, String sValor) => funcAlCambiarFila(iFila, sClave, sValor),
      mapValores    : mapBusqueda,
      oCampo        : oCampo,
      oControl      : listControles[iFila][oCampo.sClave]!,
      sIdioma       : sIdioma,
      sValor        : listDetalles[iFila][oCampo.sClave] ?? '',
    );
  }

  Widget _construirFilaTotales(BuildContext oContexto, List<double> listAnchos) {
    final List<ClaseCampoAbm> listVisibles = _listCamposVisibles;

    // Sumas de las columnas numéricas.
    final Map<String, double> mapSumas = <String, double>{};
    for (final ClaseCampoAbm oCampo in listVisibles) {
      if (oCampo.oTipo != EnumTipoCampoAbm.numero) continue;
      double dSuma = 0;
      for (final Map<String, String> mapFila in listDetalles) {
        dSuma += funcParsearNumero(mapFila[oCampo.sClave] ?? '') ?? 0;
      }
      mapSumas[oCampo.sClave] = dSuma;
    }

    // El rótulo TOTALES va en la columna previa a la primera numérica.
    int iPrimeraSuma = -1;
    for (int i = 0; i < listVisibles.length; i++) {
      if (listVisibles[i].oTipo == EnumTipoCampoAbm.numero) {
        iPrimeraSuma = i;
        break;
      }
    }
    final int iRotulo = (iPrimeraSuma > 0)
        ? iPrimeraSuma - 1
        : listVisibles.length - 1;

    // Regla UI/UX: el botón Agregar fila ocupa el ancho de las columnas
    // previas al rótulo (quedan vacías en la fila de totales) y así se
    // muestra a la izquierda de la grilla, en la misma fila que TOTALES.
    double dAnchoIzquierda = ClaseGenLayout.dAnchoNumeroFila;
    for (int i = 0; i < iRotulo; i++) {
      dAnchoIzquierda += listAnchos[i];
    }

    // Regla UI/UX: la suma de las columnas numéricas (Debe, Haber) es un
    // resultado de suma: se muestra en negritas y con un relleno distinto
    // al de los datos sumados.
    final TextStyle oEstilo =
        ClaseGenEstilosTexto.textoDestacado(oContexto).copyWith(
            fontWeight: FontWeight.bold);

    return Container(
      color   : ClaseGenTemas.colorFondoCampoTotal(oContexto),
      padding : const EdgeInsets.symmetric(
        horizontal : ClaseGenEspacios.dEspacio08,
        vertical   : ClaseGenEspacios.dEspacio04,
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width : dAnchoIzquierda,
            child : Align(
              alignment : Alignment.centerLeft,
              // Regla UI/UX: el botón usa el estilo de los botones ABM
              // (fondo resaltado, texto blanco) para distinguirse del fondo
              // de la fila de totales; gris cuando está deshabilitado y
              // amarillo cuando tiene el foco del teclado.
              child     : ElevatedButton.icon(
                onPressed : bModoEdicion ? funcAgregarFila : null,
                icon      : const Icon(Icons.add),
                style     : ElevatedButton.styleFrom(
                  disabledBackgroundColor : ClaseGenTemas.colorBotonDeshabilitado(oContexto),
                  disabledForegroundColor : ClaseGenTemas.colorTextoBotonDeshabilitado(oContexto),
                  shape  : RoundedRectangleBorder(
                    borderRadius : BorderRadius.circular(ClaseGenRadios.dPequeno),
                  ),
                ).copyWith(
                  backgroundColor : WidgetStateProperty.resolveWith<Color>(
                    (Set<WidgetState> setEstados) {
                      if (setEstados.contains(WidgetState.focused)) {
                        return ClaseGenTemas.colorBotonConFoco(oContexto);
                      }
                      if (setEstados.contains(WidgetState.disabled)) {
                        return ClaseGenTemas.colorBotonDeshabilitado(oContexto);
                      }
                      return ClaseGenTemas.colorBotonHabilitado(oContexto);
                    },
                  ),
                  foregroundColor : WidgetStateProperty.resolveWith<Color>(
                    (Set<WidgetState> setEstados) {
                      if (setEstados.contains(WidgetState.focused)) {
                        return ClaseGenTemas.colorTextoBotonConFoco(oContexto);
                      }
                      if (setEstados.contains(WidgetState.disabled)) {
                        return ClaseGenTemas.colorTextoBotonDeshabilitado(oContexto);
                      }
                      return ClaseGenTemas.colorTextoBotonHabilitado(oContexto);
                    },
                  ),
                ),
                label     : Text(ClaseIdiomas.getTexto('detAgregarFila', sIdioma),
                    style: ClaseGenEstilosTexto.normalMediano(oContexto)),
              ),
            ),
          ),
          for (int i = iRotulo; i < listVisibles.length; i++)
            SizedBox(
              width : listAnchos[i],
              child : Padding(
                padding : _getPaddingColumna(),
                child   : Text(
                  (i == iRotulo)
                      ? ClaseIdiomas.getTexto('detTotales', sIdioma)
                      : ((i == iPrimeraSuma || mapSumas
                              .containsKey(listVisibles[i].sClave))
                          ? funcFormatearImporte(
                              mapSumas[listVisibles[i].sClave] ?? 0, sFormatoNumeros)
                          : ''),
                  style     : oEstilo,
                  textAlign : TextAlign.right,
                ),
              ),
            ),
          const SizedBox(width: ClaseGenLayout.dAnchoAccionesFila),
        ],
      ),
    );
  }

}

/// Celda de texto de la grilla de detalles (columnas Cuenta, Nombre, Concepto, etc.).
///
/// Lleva su propio nodo de foco para que ENTER avance al siguiente campo igual que TAB (regla 26 de 00_03_02_ABMs, ver [funcAvanzarFocoComoTab]): al ser un campo de una sola
/// línea, Flutter desenfoca el campo al confirmar, así que la celda vuelve a pedir el foco y recién entonces avanza. Si la pantalla define funcAlEnter (ej: Concepto de la última
/// fila, que agrega una fila con el mismo Concepto), ENTER ejecuta esa acción y el foco avanza recién cuando el cuadro ya dibujó la fila nueva.
class ClaseCeldaTexto extends StatefulWidget {
  const ClaseCeldaTexto({
    super.key,
    required this.bHabilitado,
    required this.funcAlCambiar,
    this.funcAlEnter,
    required this.oCampo,
    required this.oControl,
  });

  final bool                         bHabilitado;
  final void Function(String sValor) funcAlCambiar;

  /// Acción de ENTER propia de la celda (opcional). Si es null, ENTER avanza el foco igual que TAB (regla 26).
  final VoidCallback?                funcAlEnter;

  final ClaseCampoAbm                oCampo;
  final TextEditingController        oControl;

  @override
  State<ClaseCeldaTexto> createState() => ClaseEstadoCeldaTexto();
}

class ClaseEstadoCeldaTexto extends State<ClaseCeldaTexto> {

  final FocusNode oFoco = FocusNode();

  /// true si la celda tenía el foco en la última notificación de su FocusNode: solo se reacciona cuando el foco realmente cambia (gana o pierde).
  bool _bTeniaFoco = false;

  @override
  void initState() {
    super.initState();
    oFoco.addListener(_alCambiarFoco);
  }

  /// ENTER: si la celda define funcAlEnter, se ejecuta esa acción y el foco avanza recién al terminar el cuadro que la aplica (ej: la fila nueva ya
  /// construida, para que el orden de Tab parta de esta celda y caiga en la primera celda de la fila nueva); si no, avanza igual que TAB (regla 26).
  void _alEnter() {
    if (widget.funcAlEnter == null) {
      funcAvanzarFocoComoTab(oFoco);
      return;
    }
    widget.funcAlEnter!.call();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) funcAvanzarFocoComoTab(oFoco);
    });
  }

  @override
  void dispose() {
    oFoco.removeListener(_alCambiarFoco);
    oFoco.dispose();
    super.dispose();
  }

  void _alCambiarFoco() {
    final bool bTieneFoco = oFoco.hasFocus;
    if (bTieneFoco == _bTeniaFoco) return;
    _bTeniaFoco = bTieneFoco;
    if (!bTieneFoco) _completarCeros();
  }

  /// Completa con ceros a la izquierda al salir de la celda (regla de las subcuentas, igual que ClaseCampoFormulario: '1' → '00001'): la fila y el control quedan con los 5 dígitos.
  /// La celda vacía queda vacía: nunca se convierte en '00000' (no es un valor válido).
  void _completarCeros() {
    if (!widget.oCampo.bCompletarCeros || !widget.bHabilitado || !mounted) return;
    final String sTexto = widget.oControl.text.trim();
    if (sTexto.isEmpty) return;
    final String sCompletado = funcCompletarCeros(sTexto, widget.oCampo.iAnchoCaracteres);
    if (sCompletado != widget.oControl.text) widget.funcAlCambiar(sCompletado);
  }

  @override
  Widget build(BuildContext oContexto) {
    return TextField(
      controller      : widget.oControl,
      enabled         : widget.bHabilitado,
      focusNode       : oFoco,
      style           : widget.bHabilitado
          ? ClaseGenEstilosTexto.textoCampo(oContexto).copyWith(
              color: ClaseGenTemas.colorTextoCampoHabilitado(oContexto))
          : ClaseGenEstilosTexto.textoCampo(oContexto),
      inputFormatters : <TextInputFormatter>[
        if (widget.oCampo.bSoloDigitos)
          FilteringTextInputFormatter.digitsOnly,
        if (widget.oCampo.iAnchoCaracteres > 0)
          LengthLimitingTextInputFormatter(widget.oCampo.iAnchoCaracteres),
      ],
      onChanged       : widget.funcAlCambiar,
      onSubmitted     : (_) => _alEnter(),   // ENTER = TAB (regla 26) o la acción propia de la celda (funcAlEnter)
      decoration      : InputDecoration(
        isDense   : true,
        filled    : true,
        fillColor : widget.bHabilitado
            ? ClaseGenTemas.colorFondoCampoHabilitado(oContexto)
            : ClaseGenTemas.colorFondoCampoDeshabilitado(oContexto),
        contentPadding : const EdgeInsets.symmetric(
          horizontal : ClaseGenEspacios.dEspacio08,
          vertical   : ClaseGenEspacios.dEspacio08,
        ),
        border    : const OutlineInputBorder(),
      ),
    );
  }
}


/// Celda numérica de la grilla de detalles: guarda el valor plano y lo
/// muestra formateado con la máscara cuando pierde el foco (regla 9).
class ClaseCeldaNumero extends StatefulWidget {
  const ClaseCeldaNumero({
    required this.bHabilitado,
    required this.funcAlCambiar,
    required this.oCampo,
    required this.oControl,
    required this.sValor,
  });

  final bool                         bHabilitado;
  final void Function(String sValor) funcAlCambiar;
  final ClaseCampoAbm                oCampo;
  final TextEditingController        oControl;
  final String                       sValor;

  @override
  State<ClaseCeldaNumero> createState() => ClaseEstadoCeldaNumero();
}

class ClaseEstadoCeldaNumero extends State<ClaseCeldaNumero> {

  final FocusNode oFoco = FocusNode();

  /// true si la celda tenía el foco en la última notificación de su FocusNode. Solo se reacciona cuando el foco realmente cambia (gana o pierde): las demás notificaciones del
  /// FocusNode (ej: canRequestFocus al habilitarse o deshabilitarse la celda) se ignoran.
  bool _bTeniaFoco = false;

  @override
  void initState() {
    super.initState();
    oFoco.addListener(_alCambiarFoco);
    // Regla UI/UX: la celda muestra el número formateado desde el primer
    // momento; el valor plano solo se ve mientras se edita.
    _mostrarFormateado();
  }

  @override
  void didUpdateWidget(covariant ClaseCeldaNumero oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Al cambiar el valor desde afuera (selección de otro registro), volver a
    // mostrar el número formateado si la celda no está en edición.
    if (oldWidget.sValor != widget.sValor && !oFoco.hasFocus) {
      _mostrarFormateado();
    }
  }

  @override
  void dispose() {
    oFoco.removeListener(_alCambiarFoco);
    super.dispose();
  }

  void _alCambiarFoco() {
    final bool bTieneFoco = oFoco.hasFocus;
    if (bTieneFoco == _bTeniaFoco) return;
    _bTeniaFoco = bTieneFoco;
    if (bTieneFoco) {
      if (widget.oControl.text != widget.sValor) widget.oControl.text = widget.sValor;
      return;
    }
    _mostrarFormateado();
  }

  void _mostrarFormateado() {
    final String? sMascara = widget.oCampo.sMascara;
    if (sMascara == null) return;
    String sSeparadorMiles = '.';
    for (int i = 0; i < sMascara.length; i++) {
      if (sMascara[i] != '9') {
        sSeparadorMiles = sMascara[i];
        break;
      }
    }
    final String sFormato = (widget.sValor.trim().isEmpty)
        ? ''
        : funcFormatearNumero(widget.sValor.replaceAll('.', ','), sMascara, sSeparadorMiles);
    if (sFormato != widget.oControl.text) widget.oControl.text = sFormato;
  }

  @override
  Widget build(BuildContext oContexto) {
    final int iLimite = widget.oCampo.sMascara
            ?.split('')
            .where((String s) => s == '9')
            .length ??
        widget.oCampo.iAnchoCaracteres;
    return TextField(
      controller      : widget.oControl,
      enabled         : widget.bHabilitado,
      focusNode       : oFoco,
      style           : widget.bHabilitado
          ? ClaseGenEstilosTexto.textoCampo(oContexto).copyWith(
              color: ClaseGenTemas.colorTextoCampoHabilitado(oContexto))
          : ClaseGenEstilosTexto.textoCampo(oContexto),
      textAlign       : TextAlign.right,
      inputFormatters : <TextInputFormatter>[
        if (widget.oCampo.bTieneDecimales)
          ClaseFormateadorImporte()
        else
          FilteringTextInputFormatter.digitsOnly,
        if (iLimite > 0)
          LengthLimitingTextInputFormatter(iLimite),
      ],
      onChanged       : widget.funcAlCambiar,
      onSubmitted     : (_) => funcAvanzarFocoComoTab(oFoco),   // ENTER = TAB (regla 26)
      decoration      : InputDecoration(
        isDense   : true,
        filled    : true,
        fillColor : widget.bHabilitado
            ? ClaseGenTemas.colorFondoCampoHabilitado(oContexto)
            : ClaseGenTemas.colorFondoCampoDeshabilitado(oContexto),
        contentPadding : const EdgeInsets.symmetric(
          horizontal : ClaseGenEspacios.dEspacio08,
          vertical   : ClaseGenEspacios.dEspacio08,
        ),
        border    : const OutlineInputBorder(),
      ),
    );
  }
}


/// Celda asistida de la grilla de detalles: columnas con funcBuscarAsistida.
///
/// Sigue el mismo patrón que el campo asistido de campo_formulario.dart:
/// control de solo lectura que muestra la etiqueta elegida y abre la búsqueda
/// asistida con ENTER (o ENTER del teclado numérico) o con un toque cuando la
/// celda está vacía; la "X" limpia la celda.
class ClaseCeldaAsistida extends StatefulWidget {
  const ClaseCeldaAsistida({
    super.key,
    required this.bHabilitado,
    required this.funcAlCambiar,
    required this.mapValores,
    required this.oCampo,
    required this.sClaveEtiqueta,
    required this.sIdioma,
    required this.sTexto,
  });

  final bool bHabilitado;

  /// Cambia el valor de una clave de la fila (el id o la etiqueta elegidos).
  final void Function(String sClave, String sValor) funcAlCambiar;

  /// Valores internos del formulario (cabecera + fila): contexto de la búsqueda.
  final Map<String, String> mapValores;

  final ClaseCampoAbm oCampo;

  /// Clave de la columna de la grilla que guarda la etiqueta (null si la grilla
  /// no tiene esa columna: en ese caso la celda muestra su propio valor).
  final String? sClaveEtiqueta;

  final String sIdioma;

  /// Texto visible de la celda (la etiqueta elegida o el propio valor).
  final String sTexto;

  @override
  State<ClaseCeldaAsistida> createState() => ClaseEstadoCeldaAsistida();
}


class ClaseEstadoCeldaAsistida extends State<ClaseCeldaAsistida> {

  final FocusNode oFoco = FocusNode();

  @override
  void dispose() {
    oFoco.dispose();
    super.dispose();
  }

  /// El diálogo solo se abre con la celda vacía: si ya hay un valor, el usuario
  /// debe limpiarlo primero con la "X" (mismo criterio que ClaseCampoFormulario).
  bool _getPuedeBuscar() => widget.bHabilitado && widget.sTexto.isEmpty;

  /// ENTER sobre la celda asistida: vacía → abre la búsqueda; con valor → pasa
  /// el foco a la celda siguiente igual que TAB (regla 26, ver [funcAvanzarFocoComoTab]).
  void _alEnterAsistido() {
    if (_getPuedeBuscar()) {
      _abrirBusquedaAsistida();
      return;
    }
    funcAvanzarFocoComoTab(oFoco);
  }

  Future<void> _abrirBusquedaAsistida() async {
    final List<Map<String, String>>? listOpciones =
        await widget.oCampo.funcBuscarAsistida!.call(widget.mapValores);
    if (!mounted) return;
    if (listOpciones == null || listOpciones.isEmpty) {
      await funcMostrarInformacion(
        context,
        widget.sIdioma,
        ClaseIdiomas.getTexto('aplicacion', widget.sIdioma),
        ClaseIdiomas.getTexto('abmNoEncontrado', widget.sIdioma),
      );
      return;
    }
    final Map<String, String>? oElegido = await funcMostrarDialogoBuscarAsistido(
      context,
      widget.sIdioma,
      widget.oCampo.sTituloBuscar ?? widget.oCampo.sEtiqueta,
      listOpciones,
    );
    if (!mounted || oElegido == null) return;
    widget.funcAlCambiar(widget.oCampo.sClave, oElegido['id'] ?? '');
    if (widget.sClaveEtiqueta != null) {
      widget.funcAlCambiar(widget.sClaveEtiqueta!, oElegido['etiqueta'] ?? '');
    }
    _aplicarClavesAdicionales(oElegido);
    // Foco a la celda siguiente tras elegir, con la misma regla que ENTER/TAB
    // (ver [funcAvanzarFocoComoTab]): la ventana ya terminó de cerrarse y el
    // foco volvió a esta celda.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) funcAvanzarFocoComoTab(oFoco);
    });
  }

  /// Aplica a la fila las claves adicionales que trae la opción elegida además de id y etiqueta (ej: subcuenta, nombreCuenta, cuentaId).
  void _aplicarClavesAdicionales(Map<String, String> oElegido) {
    for (final MapEntry<String, String> oEntrada in oElegido.entries) {
      if (oEntrada.key == 'id' || oEntrada.key == 'etiqueta') continue;
      widget.funcAlCambiar(oEntrada.key, oEntrada.value);
    }
  }

  /// Limpia la celda: el id, la etiqueta (si la grilla tiene la columna) y las claves de limpieza del campo (listClavesLimpieza).
  void _borrar() {
    widget.funcAlCambiar(widget.oCampo.sClave, '');
    if (widget.sClaveEtiqueta != null) widget.funcAlCambiar(widget.sClaveEtiqueta!, '');
    for (final String sClave in widget.oCampo.listClavesLimpieza) {
      widget.funcAlCambiar(sClave, '');
    }
  }

  @override
  Widget build(BuildContext oContexto) {
    final bool bPuedeBuscar = _getPuedeBuscar();
    // ENTER se maneja con un atajo de teclado y NO con onFieldSubmitted: la
    // celda es de solo lectura (mismo patrón que el campo asistido de
    // campo_formulario.dart). onEditingComplete vacío: el navegador manda la
    // acción "done" al presionar ENTER y, sin este callback, el foco se perdía.
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.enter)       : _alEnterAsistido,
        const SingleActivator(LogicalKeyboardKey.numpadEnter) : _alEnterAsistido,
      },
      child: TextFormField(
        key               : ValueKey<String>('asistido_${widget.oCampo.sClave}_${widget.sTexto}'),
        initialValue      : widget.sTexto,
        readOnly          : true,
        enabled           : widget.bHabilitado,
        focusNode         : oFoco,
        onEditingComplete : () {},
        style             : widget.bHabilitado
            ? ClaseGenEstilosTexto.textoCampo(oContexto).copyWith(
                color: ClaseGenTemas.colorTextoCampoHabilitado(oContexto))
            : ClaseGenEstilosTexto.textoCampo(oContexto),
        onTap             : bPuedeBuscar ? () => _abrirBusquedaAsistida() : null,
        decoration        : _getDecoracion(oContexto),
      ),
    );
  }


  InputDecoration _getDecoracion(BuildContext oContexto) {
    return InputDecoration(
      isDense   : true,
      filled    : true,
      hintText  : widget.oCampo.sHint ?? ClaseIdiomas.getTexto('campoPresioneEnter', widget.sIdioma),
      hintStyle : ClaseGenEstilosTexto.textoCampo(oContexto).copyWith(
          color: ClaseGenTemas.colorTextoHintCampo(oContexto)),
      fillColor : widget.bHabilitado
          ? ClaseGenTemas.colorFondoCampoHabilitado(oContexto)
          : ClaseGenTemas.colorFondoCampoDeshabilitado(oContexto),
      suffixIcon : (widget.bHabilitado && widget.sTexto.isNotEmpty)
          ? _construirBotonBorrar()
          : null,
      suffixIconConstraints : const BoxConstraints(
        minWidth : ClaseGenLayout.dAnchoSuffixBorrar,
        maxWidth : ClaseGenLayout.dAnchoSuffixBorrar,
      ),
      contentPadding : const EdgeInsets.symmetric(
        horizontal : ClaseGenEspacios.dEspacio08,
        vertical   : ClaseGenEspacios.dEspacio08,
      ),
      border : const OutlineInputBorder(),
    );
  }

  /// "X" para limpiar la celda (id + etiqueta), igual que el campo asistido.
  Widget _construirBotonBorrar() {
    return ExcludeFocus(
      excluding : true,
      child     : Tooltip(
        message : ClaseIdiomas.getTexto('borrarCampo', widget.sIdioma),
        child   : GestureDetector(
          onTap    : _borrar,
          behavior : HitTestBehavior.opaque,
          child    : const Padding(
            padding : EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child   : Icon(Icons.close, size: 16),
          ),
        ),
      ),
    );
  }
}


/// Celda asistida escribible de la grilla de detalles: columnas con funcBuscarAsistida y funcResolverAsistida (ej: Cuenta N° de Asientos).
///
/// El usuario escribe el código libremente; al salir de la celda se resuelve en silencio (funcResolverAsistida, sin ventana) y se aplican a la fila las claves que devuelva
/// (ej: subcuenta, nombreCuenta, cuentaId). Si la resolución detecta un error (bError), la ventana de aviso ya la mostró la pantalla y el foco vuelve a esta celda: el foco permanece
/// en la celda donde ocurrió el error (no se avanza a la siguiente) para que el usuario lo corrija. Con la celda vacía, ENTER o un toque abren la búsqueda asistida; con texto, ENTER
/// avanza a la celda siguiente como TAB (regla 26) y la "X" limpia la celda junto con las claves de limpieza del campo (listClavesLimpieza).
class ClaseCeldaAsistidaEscribible extends StatefulWidget {
  const ClaseCeldaAsistidaEscribible({
    super.key,
    required this.bHabilitado,
    required this.funcAlCambiar,
    required this.mapValores,
    required this.oCampo,
    required this.oControl,
    required this.sIdioma,
    required this.sValor,
  });

  final bool bHabilitado;

  /// Cambia el valor de una clave de la fila (el código escrito o las claves resueltas).
  final void Function(String sClave, String sValor) funcAlCambiar;

  /// Valores internos del formulario (cabecera + fila): contexto de la búsqueda y de la resolución.
  final Map<String, String> mapValores;

  final ClaseCampoAbm oCampo;

  final TextEditingController oControl;

  final String sIdioma;

  /// Valor guardado de la celda en la fila (para mostrar la "X").
  final String sValor;

  @override
  State<ClaseCeldaAsistidaEscribible> createState() => ClaseEstadoCeldaAsistidaEscribible();
}

class ClaseEstadoCeldaAsistidaEscribible extends State<ClaseCeldaAsistidaEscribible> {

  final FocusNode oFoco = FocusNode();

  /// true si la celda tenía el foco en la última notificación de su FocusNode: solo se reacciona cuando el foco realmente cambia (gana o pierde).
  bool _bTeniaFoco = false;

  /// true mientras hay una resolución en curso (evita resoluciones encadenadas por los cambios que aplica).
  bool _bResolviendo = false;

  @override
  void initState() {
    super.initState();
    oFoco.addListener(_alCambiarFoco);
  }

  @override
  void dispose() {
    oFoco.removeListener(_alCambiarFoco);
    oFoco.dispose();
    super.dispose();
  }

  /// La búsqueda asistida solo se abre con la celda vacía: si ya hay un código escrito, el usuario debe limpiarlo con la "X".
  bool _getPuedeBuscar() => widget.bHabilitado && widget.oControl.text.trim().isEmpty;

  void _alCambiarFoco() {
    final bool bTieneFoco = oFoco.hasFocus;
    if (bTieneFoco == _bTeniaFoco) return;
    _bTeniaFoco = bTieneFoco;
    if (!bTieneFoco) {
      _completarCeros();
      _resolver();
    }
  }

  /// Completa con ceros a la izquierda al salir de la celda (regla de las subcuentas, igual que ClaseCampoFormulario: '1' → '00001'): la fila y el control quedan con los 5 dígitos.
  /// La celda vacía queda vacía: nunca se convierte en '00000' (no es un valor válido).
  void _completarCeros() {
    if (!widget.oCampo.bCompletarCeros || !widget.bHabilitado || !mounted) return;
    final String sTexto = widget.oControl.text.trim();
    if (sTexto.isEmpty) return;
    final String sCompletado = funcCompletarCeros(sTexto, widget.oCampo.iAnchoCaracteres);
    if (sCompletado != widget.oControl.text) widget.funcAlCambiar(widget.oCampo.sClave, sCompletado);
  }

  /// Resolución silenciosa al salir de la celda: si hay texto, se pide la resolución al campo y se aplican las claves que devuelva. Si la resolución detectó un error (bError: la
  /// ventana de aviso ya la mostró la pantalla), el foco vuelve a esta celda: el foco permanece en la celda donde ocurrió el error y no se avanza a la siguiente, así el usuario
  /// corrige el error allí mismo (regla UI/UX: si se detecta un error se le muestra el mensaje al usuario y el foco permanece en el campo donde ocurrió).
  Future<void> _resolver() async {
    final Future<ClaseResolucionAsistida?> Function(Map<String, String>, String)? funcResolver = widget.oCampo.funcResolverAsistida;
    if (funcResolver == null || _bResolviendo || !widget.bHabilitado || !mounted) return;
    final String sTexto = widget.oControl.text.trim();
    if (sTexto.isEmpty) return;
    // El contexto lleva el texto recién escrito en la celda (puede no estar todavía en mapValores si el cuadro no se redibujó).
    final Map<String, String> mapContexto = <String, String>{
      ...widget.mapValores,
      widget.oCampo.sClave: sTexto,
    };
    _bResolviendo = true;
    try {
      final ClaseResolucionAsistida? oResolucion = await funcResolver(mapContexto, sTexto);
      if (!mounted || oResolucion == null) return;
      final Map<String, String>? mapCambios = oResolucion.mapCambios;
      if (mapCambios != null) {
        for (final MapEntry<String, String> oEntrada in mapCambios.entries) {
          widget.funcAlCambiar(oEntrada.key, oEntrada.value);
        }
      }
      if (oResolucion.bError) _recuperarFoco();
    } finally {
      _bResolviendo = false;
    }
  }

  /// Foco de vuelta en esta celda cuando la resolución detectó un error: la ventana de aviso ya se cerró (se espera el próximo frame, igual que al volver de la búsqueda asistida) y
  /// el foco queda en la celda del error para que el usuario lo corrija, sin avanzar a la celda siguiente. Si la celda ya no está habilitada (ej: se salió del modo edición), no se
  /// pide el foco.
  void _recuperarFoco() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.bHabilitado) oFoco.requestFocus();
    });
  }
  /// ENTER: con la celda vacía abre la búsqueda asistida; con texto pasa el foco a la celda siguiente igual que TAB (regla 26, ver [funcAvanzarFocoComoTab]).
  void _alEnter() {
    if (_getPuedeBuscar()) {
      _abrirBusquedaAsistida();
      return;
    }
    funcAvanzarFocoComoTab(oFoco);
  }

  Future<void> _abrirBusquedaAsistida() async {
    final List<Map<String, String>>? listOpciones = await widget.oCampo.funcBuscarAsistida!.call(widget.mapValores);
    if (!mounted) return;
    if (listOpciones == null || listOpciones.isEmpty) {
      await funcMostrarInformacion(
        context,
        widget.sIdioma,
        ClaseIdiomas.getTexto('aplicacion', widget.sIdioma),
        ClaseIdiomas.getTexto('abmNoEncontrado', widget.sIdioma),
      );
      return;
    }
    final Map<String, String>? oElegido = await funcMostrarDialogoBuscarAsistido(
      context,
      widget.sIdioma,
      widget.oCampo.sTituloBuscar ?? widget.oCampo.sEtiqueta,
      listOpciones,
    );
    if (!mounted || oElegido == null) return;
    _bResolviendo = true;                             // la opción elegida ya trae las claves resueltas: no hay que volver a resolver al salir
    try {
      widget.funcAlCambiar(widget.oCampo.sClave, oElegido['id'] ?? '');
      for (final MapEntry<String, String> oEntrada in oElegido.entries) {
        if (oEntrada.key == 'id') continue;
        widget.funcAlCambiar(oEntrada.key, oEntrada.value);
      }
    } finally {
      _bResolviendo = false;
    }
    // Foco a la celda siguiente tras elegir, con la misma regla que ENTER/TAB (la ventana ya terminó de cerrarse y el foco volvió a esta celda).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) funcAvanzarFocoComoTab(oFoco);
    });
  }

  /// Limpia la celda: la clave del campo y las claves de limpieza (ej: subcuenta, nombreCuenta y cuentaId al limpiar la cuenta).
  void _borrar() {
    widget.funcAlCambiar(widget.oCampo.sClave, '');
    for (final String sClave in widget.oCampo.listClavesLimpieza) {
      widget.funcAlCambiar(sClave, '');
    }
  }

  @override
  Widget build(BuildContext oContexto) {
    final bool bPuedeBuscar = _getPuedeBuscar();
    return TextField(
      controller      : widget.oControl,
      enabled         : widget.bHabilitado,
      focusNode       : oFoco,
      style           : widget.bHabilitado
          ? ClaseGenEstilosTexto.textoCampo(oContexto).copyWith(
              color: ClaseGenTemas.colorTextoCampoHabilitado(oContexto))
          : ClaseGenEstilosTexto.textoCampo(oContexto),
      inputFormatters : _getFormateadores(),
      onChanged       : (String sValor) => widget.funcAlCambiar(widget.oCampo.sClave, sValor),
      onSubmitted     : (_) => _alEnter(),
      onTap           : bPuedeBuscar ? () => _abrirBusquedaAsistida() : null,
      decoration      : InputDecoration(
        isDense   : true,
        filled    : true,
        hintText  : widget.oCampo.sHint ?? ClaseIdiomas.getTexto('campoPresioneEnter', widget.sIdioma),
        hintStyle : ClaseGenEstilosTexto.textoCampo(oContexto).copyWith(
            color: ClaseGenTemas.colorTextoHintCampo(oContexto)),
        fillColor : widget.bHabilitado
            ? ClaseGenTemas.colorFondoCampoHabilitado(oContexto)
            : ClaseGenTemas.colorFondoCampoDeshabilitado(oContexto),
        suffixIcon : (widget.bHabilitado && widget.sValor.isNotEmpty)
            ? _construirBotonBorrar()
            : null,
        suffixIconConstraints : const BoxConstraints(
          minWidth : ClaseGenLayout.dAnchoSuffixBorrar,
          maxWidth : ClaseGenLayout.dAnchoSuffixBorrar,
        ),
        contentPadding : const EdgeInsets.symmetric(
          horizontal : ClaseGenEspacios.dEspacio08,
          vertical   : ClaseGenEspacios.dEspacio08,
        ),
        border : const OutlineInputBorder(),
      ),
    );
  }

  /// Formateadores de entrada (regla de ClaseCampoFormulario): los campos numéricos sin decimales aceptan solo dígitos; todos se limitan a su ancho en caracteres.
  List<TextInputFormatter> _getFormateadores() {
    return <TextInputFormatter>[
      if ((widget.oCampo.oTipo == EnumTipoCampoAbm.numero && !widget.oCampo.bTieneDecimales)
          || widget.oCampo.bSoloDigitos)
        FilteringTextInputFormatter.digitsOnly,
      if (widget.oCampo.iAnchoCaracteres > 0)
        LengthLimitingTextInputFormatter(widget.oCampo.iAnchoCaracteres),
    ];
  }

  /// "X" para limpiar la celda, igual que en la celda asistida de solo lectura.
  Widget _construirBotonBorrar() {
    return ExcludeFocus(
      excluding : true,
      child     : Tooltip(
        message : ClaseIdiomas.getTexto('borrarCampo', widget.sIdioma),
        child   : GestureDetector(
          onTap    : _borrar,
          behavior : HitTestBehavior.opaque,
          child    : const Padding(
            padding : EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child   : Icon(Icons.close, size: 16),
          ),
        ),
      ),
    );
  }
}



