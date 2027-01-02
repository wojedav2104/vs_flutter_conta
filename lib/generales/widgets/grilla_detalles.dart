import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../idiomas/idiomas.dart';
import '../modelos/campo_abm.dart';
import '../modelos/resolucion_asistida.dart';
import '../temas/espacios.dart';
import '../temas/estilos_textos.dart';
import '../temas/layout.dart';
import '../temas/medidas_campo.dart';
import '../temas/radios.dart';
import '../temas/temas.dart';
import '../utilitarios/formatos.dart';
import '../validaciones/detalle_validar.dart';
import '../widgets/campo_formulario.dart';
import 'combo_por_letra.dart';
import 'dialogo_buscar_asistido.dart';
import 'ventana_mensaje.dart';


/// Grilla editable de detalles de ClaseFormularioCabeceraDetalle: encabezado
/// fijo arriba, filas editables con acciones (borrar, subir y bajar), fila de
/// totales con el botón "Agregar fila" a la izquierda, y el campo de la
/// cabecera al pie (ej: el Comentarios).
///
/// Regla UI/UX: es la ÚNICA grilla de introducción de datos del proyecto, así
/// que todas las grillas (existentes y futuras) tienen el mismo comportamiento:
/// - Sin columna de número de fila: la primera columna es la del primer campo.
/// - A la derecha de cada fila, después de la última columna, van 3 iconos en
///   orden: borrar la fila, subir la fila y bajar la fila.
/// - El encabezado, las filas y la fila de totales comparten el mismo
///   desplazamiento horizontal; las columnas expansibles (Concepto) absorben el
///   sobrante de ancho de la ventana.
class ClaseGrillaDetalles extends StatelessWidget {

  const ClaseGrillaDetalles({
    super.key,
    required this.bModoEdicion,
    required this.bPuedeAgregarFila,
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
    required this.sClaveDebe,
    required this.sClaveHaber,
    required this.sFormatoNumeros,
    required this.sIdioma,
  });

  /// Clave de la columna Concepto: al presionar ENTER en su celda, el Concepto se copia a la fila siguiente cuando esa fila lo tiene vacío (si ya tiene texto, se respeta) y, en la
  /// última fila, se agrega una fila nueva con el mismo Concepto (regla UI/UX, regla 37 de 00_03_01_ABMs).
  static const String sClaveConcepto = 'concepto';

  /// Clave de la columna Cuenta N° (la misma en todas las grillas de introducción de datos): regla UI/UX, la fila nueva solo se agrega si la última fila tiene un
  /// número de cuenta escrito en esta columna.
  static const String sClaveCuenta = 'cuenta';

  /// Clave de la columna Nombre de la cuenta (la misma en todas las grillas de introducción de datos): en las filas con el importe en el Haber su texto se dibuja
  /// iSangriaCuentaHaber caracteres a la derecha (regla 41 de 00_03_01_ABMs); es solo visual, el valor guardado es el mismo nombre sin espacios.
  static const String sClaveNombreCuenta = 'nombreCuenta';

  /// Caracteres que se corre a la derecha el Nombre de la cuenta en las filas del Haber (regla 41 de 00_03_01_ABMs).
  static const int iSangriaCuentaHaber = 2;

  /// true mientras se edita el registro: habilita celdas y acciones.
  final bool bModoEdicion;

  /// true si se puede agregar una fila nueva (regla UI/UX: la última fila de la grilla debe tener escrito un número de cuenta en la columna Cuenta N°). Lo calcula el
  /// formulario padre, que es el único lugar donde vive la regla; sin él, el botón "Agregar fila" queda deshabilitado y ENTER en el Concepto no agrega nada.
  final bool bPuedeAgregarFila;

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

  /// Claves del Debe y del Haber de la grilla: definen si la fila tiene importe y, entonces, si sus celdas se validan como obligatorias al salir (regla 27 de 00_03_01_ABMs:
  /// la validación al salir de la celda es la MISMA del Grabar, que descarta las filas sin importe).
  final String sClaveDebe;
  final String sClaveHaber;

  @override
  Widget build(BuildContext oContexto) {
    return _construirDetalle(oContexto);
  }

  // ── Grilla editable de detalles ──────────────────────────────────────────

  /// Columnas visibles de la grilla: los campos de detalle ocultos (bOculto) no se dibujan (ej: el ID de la cuenta que viaja al backend).
  List<ClaseCampoAbm> get _listCamposVisibles =>
      listCamposDetalle.where((ClaseCampoAbm oCampo) => !oCampo.bOculto).toList();

  /// Ancho que necesita el título de la columna para verse completo: el título se mide con el MISMO estilo con que se dibuja el encabezado (encabezadoGrillaDetalle, ya
  /// escalado por texto grande y ventana) y se le suman los rellenos internos de la columna. Decisión (23-dic-2026): ningún título se corta con "…"; si un título es más ancho
  /// que el dato que muestra la columna (ej.: "Sous-c." en francés, columna "Subc."), la columna se ensancha lo justo y necesario.
  double _getAnchoTitulo(BuildContext oContexto, ClaseCampoAbm oCampo) {
    final TextPainter oMedidor = TextPainter(
      text          : TextSpan(text: oCampo.sEtiqueta, style: ClaseGenEstilosTexto.encabezadoGrillaDetalle(oContexto)),
      textScaler    : MediaQuery.textScalerOf(oContexto),
      textDirection : TextDirection.ltr,
    )..layout();
    final double dAncho = oMedidor.width;
    oMedidor.dispose();
    return dAncho + _getPaddingColumna().horizontal;
  }

  /// Ancho en píxeles de la sangría del Nombre de la cuenta en las filas del Haber: se mide con la MISMA unidad de carácter que ClaseCampoAbm.getAnchoColumna, así los 2
  /// caracteres de la sangría son exactamente 2 caracteres de ancho de columna (regla 41 de 00_03_01_ABMs).
  double _getAnchoSangria() =>
      iSangriaCuentaHaber * ClaseGenLayout.dAnchoCaracter * ClaseGenEstilosTexto.dFactorTexto * ClaseGenLayout.dEscala;

  /// Ancho base de la columna de un campo: el que pide por sus caracteres (getAnchoColumna) o, si es mayor, el que necesita su título para verse completo. La columna
  /// Nombre de la cuenta suma la sangría de las filas del Haber para que el nombre no se corte cuando la fila se dibuja 2 caracteres a la derecha (regla 41).
  double _getAnchoBaseColumna(BuildContext oContexto, ClaseCampoAbm oCampo) {
    final double dAncho = math.max(oCampo.getAnchoColumna(), _getAnchoTitulo(oContexto, oCampo));
    return oCampo.sClave == sClaveNombreCuenta ? dAncho + _getAnchoSangria() : dAncho;
  }

  double _getAnchoDetalle(BuildContext oContexto) {
    double dAncho = ClaseGenLayout.dAnchoAccionesFila;
    for (final ClaseCampoAbm oCampo in _listCamposVisibles) {
      dAncho += _getAnchoBaseColumna(oContexto, oCampo);
    }
    return dAncho;
  }

  /// Anchos efectivos de las columnas de la grilla de detalles: el ancho base
  /// de cada campo más el espacio sobrante de la ventana, repartido entre las
  /// columnas expansibles (ej: Concepto). Así, al contraer la grilla lateral,
  /// la columna Concepto se ensancha y se ven más caracteres (regla UI/UX).
  List<double> _listAnchosColumnas(BuildContext oContexto, BoxConstraints oLimites) {
    final List<ClaseCampoAbm> listVisibles = _listCamposVisibles;
    final List<double> listAnchos = <double>[
      for (final ClaseCampoAbm oCampo in listVisibles)
        _getAnchoBaseColumna(oContexto, oCampo),
    ];
    final double dSobrante = oLimites.maxWidth
        - (_getAnchoDetalle(oContexto) + ClaseGenEspacios.dEspacio08 * 2);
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
        final List<double> listAnchos = _listAnchosColumnas(oContexto, oLimites);
        double dAnchoTotal = ClaseGenLayout.dAnchoAccionesFila;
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
                  // Orden de las acciones (regla UI/UX, igual en todas las grillas de introducción de datos): primero borrar, luego subir y por último bajar.
                  // Alto del campo (ClaseGenMedidasCampo): los botones de acción miden lo mismo que las celdas de su fila.
                  _construirBotonAccion(oContexto,
                      tooltip   : ClaseIdiomas.getTexto('detBorrarFila', sIdioma),
                      icono     : Icons.delete_outline,
                      onPressed : bModoEdicion ? () => funcBorrarFila(iFila) : null),
                  _construirBotonAccion(oContexto,
                      tooltip   : ClaseIdiomas.getTexto('menuSubirFila', sIdioma),
                      icono     : Icons.keyboard_arrow_up,
                      onPressed : (bModoEdicion && iFila > 0) ? () => funcSubirFila(iFila) : null),
                  _construirBotonAccion(oContexto,
                      tooltip   : ClaseIdiomas.getTexto('menuBajarFila', sIdioma),
                      icono     : Icons.keyboard_arrow_down,
                      onPressed : (bModoEdicion && iFila < listDetalles.length - 1) ? () => funcBajarFila(iFila) : null),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Botón de acción de una fila (borrar, subir y bajar): ancho fijo y el alto de las celdas de la grilla (ClaseGenMedidasCampo), sin el área táctil de 48 px
  /// que lo haría más alto que su fila. El icono queda centrado y el botón se activa con clic o toque (la fila no entra en el orden del Tab).
  Widget _construirBotonAccion(
    BuildContext oContexto, {
    required IconData icono,
    required VoidCallback? onPressed,
    required String tooltip,
  }) {
    return SizedBox(
      width  : ClaseGenLayout.dAnchoBotonAccionFila,
      height : ClaseGenMedidasCampo.getAltoCampo(oContexto),
      child  : IconButton(
        tooltip   : tooltip,
        icon      : Icon(icono, size: 18),
        style     : IconButton.styleFrom(
          padding       : EdgeInsets.zero,
          tapTargetSize : MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed : onPressed,
      ),
    );
  }

  Widget _construirCelda(BuildContext oContexto, int iFila, ClaseCampoAbm oCampo) {
    final String sValor = listDetalles[iFila][oCampo.sClave] ?? '';
    final bool bHabilitado = bModoEdicion
        && !oCampo.bSiempreDeshabilitado
        && !oCampo.bSoloLecturaPorRol;
    // Regla 27 de 00_03_01_ABMs: lo obligatorio al salir de la celda sigue la MISMA regla del Grabar, que descarta las filas sin importe (ClaseDetalleValidar.getFilaConImporte).
    // Por eso en una fila sin importe (ej: la fila nueva vacía) las celdas no se quejan por estar vacías: el usuario puede pasar por ellas para escribir el importe.
    final bool bValidarObligatorio = ClaseDetalleValidar.getFilaConImporte(listDetalles[iFila], sClaveDebe, sClaveHaber);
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
        return ClaseCeldaLista(
          bHabilitado  : bHabilitado,
          funcAlCambiar: (String sValor) => funcAlCambiarFila(iFila, oCampo.sClave, sValor),
          iFila        : iFila,
          oCampo       : oCampo,
          sValor       : sValor,
        );
      case EnumTipoCampoAbm.numero:
        return ClaseCeldaNumero(
          bHabilitado         : bHabilitado,
          bValidarObligatorio : bValidarObligatorio,
          funcAlCambiar       : (String sValor) => funcAlCambiarFila(iFila, oCampo.sClave, sValor),
          funcValorActual     : () => listDetalles[iFila][oCampo.sClave] ?? '',
          oCampo              : oCampo,
          oControl            : listControles[iFila][oCampo.sClave]!,
          sIdioma             : sIdioma,
          sValor              : sValor,
        );
      default:
        return ClaseCeldaTexto(
          bHabilitado         : bHabilitado,
          bValidarObligatorio : bValidarObligatorio,
          // Regla 41 de 00_03_01_ABMs: en las filas con el importe en el Haber, el Nombre de la cuenta se dibuja 2 caracteres a la derecha (solo el texto: la celda
          // y su valor guardado no cambian).
          dSangriaIzquierda   : _getSangriaCelda(iFila, oCampo),
          funcAlCambiar       : (String sValor) => funcAlCambiarFila(iFila, oCampo.sClave, sValor),
          // Regla UI/UX (regla 37 de 00_03_01_ABMs): ENTER en el Concepto copia el texto a la fila siguiente y, en la última fila, agrega una fila con el mismo Concepto.
          funcAlEnter         : _getFuncAlEnter(iFila, oCampo, bHabilitado),
          funcValorActual     : () => listDetalles[iFila][oCampo.sClave] ?? '',
          oCampo              : oCampo,
          oControl            : listControles[iFila][oCampo.sClave]!,
          sIdioma             : sIdioma,
        );
    }
  }

  /// Sangría izquierda de una celda (regla 41 de 00_03_01_ABMs): solo el Nombre de la cuenta de las filas con el importe en el Haber se dibuja iSangriaCuentaHaber
  /// caracteres a la derecha; las demás columnas y las filas del Debe (o sin importe) quedan como estaban.
  double _getSangriaCelda(int iFila, ClaseCampoAbm oCampo) {
    if (oCampo.sClave != sClaveNombreCuenta) return 0;
    if (!ClaseDetalleValidar.esFilaHaber(listDetalles[iFila], sClaveDebe, sClaveHaber)) return 0;
    return _getAnchoSangria();
  }

  /// Acción de ENTER de una celda de texto (columna Concepto, regla 37 de 00_03_01_ABMs): en la última fila agrega una fila debajo con el mismo Concepto (solo si la última fila
  /// tiene Cuenta N° escrito, la misma regla del botón Agregar fila); en las demás filas copia el Concepto a la fila siguiente, siempre que esa fila lo tenga VACÍO (un Concepto ya
  /// escrito por el usuario se respeta). null en las demás columnas y con la celda deshabilitada: ENTER avanza el foco igual que TAB (regla 26 de 00_03_02_ABMs).
  VoidCallback? _getFuncAlEnter(int iFila, ClaseCampoAbm oCampo, bool bHabilitado) {
    if (!bHabilitado || oCampo.sClave != sClaveConcepto) return null;
    if (iFila == listDetalles.length - 1) {
      return bPuedeAgregarFila ? () => _agregarFilaConConcepto(iFila, oCampo.sClave) : null;
    }
    return () => _copiarConceptoFilaSiguiente(iFila, oCampo.sClave);
  }

  /// ENTER en el Concepto de una fila que no es la última: copia el Concepto a la fila siguiente solo si esa fila lo tiene vacío (un Concepto ya escrito se respeta) y si el Concepto
  /// de esta fila no está vacío (no se gasta un redibujado para copiar nada).
  void _copiarConceptoFilaSiguiente(int iFila, String sClave) {
    if (iFila >= listDetalles.length - 1) return;
    final String sValor = listDetalles[iFila][sClave] ?? '';
    if (sValor.trim().isEmpty) return;
    if ((listDetalles[iFila + 1][sClave] ?? '').trim().isNotEmpty) return;
    funcAlCambiarFila(iFila + 1, sClave, sValor);
  }

  /// ENTER en el Concepto de la última fila: agrega una fila debajo y copia en su Concepto el valor de la fila anterior. El foco pasa a la primera celda de
  /// la fila nueva (lo hace la celda que disparó la acción, cuando el cuadro ya dibujó la fila nueva).
  void _agregarFilaConConcepto(int iFila, String sClave) {
    final String sValor = listDetalles[iFila][sClave] ?? '';
    funcAgregarFila();
    // La fila nueva puede no agregarse (regla UI/UX: solo si la última fila tiene Cuenta N° escrito): el Concepto se copia únicamente si la fila existe.
    if (listDetalles.length <= iFila + 1) return;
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
      bHabilitado         : bHabilitado,
      bValidarObligatorio : ClaseDetalleValidar.getFilaConImporte(listDetalles[iFila], sClaveDebe, sClaveHaber),
      funcAlCambiar       : (String sClave, String sValor) => funcAlCambiarFila(iFila, sClave, sValor),
      funcValorActual     : () => listDetalles[iFila][oCampo.sClave] ?? '',
      mapValores          : mapBusqueda,
      oCampo              : oCampo,
      oControl            : listControles[iFila][oCampo.sClave]!,
      sIdioma             : sIdioma,
      sValor              : listDetalles[iFila][oCampo.sClave] ?? '',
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
    // muestra pegado al borde izquierdo de la grilla, en la misma fila que TOTALES.
    double dAnchoIzquierda = 0;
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
                onPressed : (bModoEdicion && bPuedeAgregarFila) ? funcAgregarFila : null,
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
/// línea, Flutter desenfoca el campo al confirmar, así que la celda vuelve a pedir el foco y recién entonces avanza. Si la pantalla define funcAlEnter (ej: Concepto, que copia el texto
/// a la fila siguiente y en la última fila agrega una fila con el mismo Concepto, regla 37 de 00_03_01_ABMs), ENTER ejecuta esa acción y el foco avanza recién cuando el cuadro ya
/// dibujó la fila nueva.
class ClaseCeldaTexto extends StatefulWidget {
  const ClaseCeldaTexto({
    super.key,
    required this.bHabilitado,
    this.bValidarObligatorio = true,
    this.dSangriaIzquierda = 0,
    required this.funcAlCambiar,
    this.funcAlEnter,
    required this.funcValorActual,
    required this.oCampo,
    required this.oControl,
    required this.sIdioma,
  });

  final bool                         bHabilitado;

  /// false cuando la fila todavía no tiene importe (el Grabar descarta esas filas): la celda vacía no se marca como obligatoria al salir (regla 27 de 00_03_01_ABMs).
  final bool                         bValidarObligatorio;

  /// Píxeles que se suman al relleno izquierdo del texto (regla 41 de 00_03_01_ABMs: el Nombre de la cuenta de las filas del Haber se ve 2 caracteres a la derecha). Es solo
  /// visual: el recuadro de la celda sigue en su columna y el valor guardado no cambia.
  final double                       dSangriaIzquierda;

  final void Function(String sValor) funcAlCambiar;

  /// Acción de ENTER propia de la celda (opcional). Si es null, ENTER avanza el foco igual que TAB (regla 26).
  final VoidCallback?                funcAlEnter;

  /// Valor interno actual de la celda en la fila (listDetalles[iFila][sClave]): es el que valida el Grabar, ya con las normalizaciones que aplica la pantalla (ej: mayúsculas).
  final String Function()            funcValorActual;

  final ClaseCampoAbm                oCampo;
  final TextEditingController        oControl;
  final String                       sIdioma;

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
    if (bTieneFoco) return;
    _completarCeros();
    if (funcFocoDeLaAplicacion()) return;     // el foco lo movió la aplicación (ventana de aviso o devolución al control con error): no es el usuario saliendo de la celda
    _validarAlSalir();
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

  /// Validación al salir de la celda (regla 27 de 00_03_01_ABMs): la MISMA regla del Grabar (ClaseCapValidar.validarCampoAbm: obligatorio, longitud máxima y la validación propia
  /// del campo) sobre el valor interno de la fila (funcValorActual, el mismo que valida el Grabar). Se espera al próximo frame para saber dónde quedó el foco: se valida solo si el
  /// foco pasó a otra celda o a otro campo de entrada (si quedó en un botón —acciones de la fila, Agregar fila, Grabar, Cancelar—, en una ventana o en ningún lugar no se
  /// interrumpe: el Grabar valida todo igual). Si hay error se muestra la ventana de error y el foco vuelve a esta celda.
  void _validarAlSalir() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted)                              return;
      if (oFoco.hasFocus)                        return;
      if (!widget.bHabilitado)                   return;
      if (!funcFocoEnOtroCampoDeEntrada(widget)) return;
      await funcValidarCampoAlPerderFoco(context, widget.oCampo, widget.funcValorActual(), widget.sIdioma,
          bValidarObligatorio: widget.bValidarObligatorio, oFocoAlCerrar: oFoco);
    });
  }

  @override
  Widget build(BuildContext oContexto) {
    final double dRellenoVertical = ClaseGenMedidasCampo.getRellenoVerticalTexto(oContexto);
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
        contentPadding : EdgeInsets.only(
          left   : ClaseGenEspacios.dEspacio08 + widget.dSangriaIzquierda,   // regla 41 de 00_03_01_ABMs: el Nombre de la cuenta del Haber se ve 2 caracteres a la derecha
          right  : ClaseGenEspacios.dEspacio08,
          top    : dRellenoVertical,
          bottom : dRellenoVertical,
        ),
        border    : const OutlineInputBorder(),
      ),
    );
  }
}


/// Celda numérica de la grilla de detalles: guarda el valor plano y muestra el valor con su máscara siempre que la celda no está en edición (regla 9: el valor plano se ve
/// solo mientras se edita el número).
class ClaseCeldaNumero extends StatefulWidget {
  const ClaseCeldaNumero({
    required this.bHabilitado,
    this.bValidarObligatorio = true,
    required this.funcAlCambiar,
    required this.funcValorActual,
    required this.oCampo,
    required this.oControl,
    required this.sIdioma,
    required this.sValor,
  });

  final bool                         bHabilitado;

  /// false cuando la fila todavía no tiene importe (el Grabar descarta esas filas): la celda vacía no se marca como obligatoria al salir (regla 27 de 00_03_01_ABMs).
  final bool                         bValidarObligatorio;

  final void Function(String sValor) funcAlCambiar;

  /// Valor interno actual de la celda en la fila (listDetalles[iFila][sClave], el número plano): es el que valida el Grabar.
  final String Function()            funcValorActual;

  final ClaseCampoAbm                oCampo;
  final TextEditingController        oControl;
  final String                       sIdioma;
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
    widget.oControl.addListener(_alCambiarControl);
    // Regla UI/UX: la celda muestra el número formateado desde el primer momento; el valor plano solo se ve mientras se edita.
    _mostrarFormateado();
  }

  @override
  void didUpdateWidget(covariant ClaseCeldaNumero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.oControl != widget.oControl) {
      oldWidget.oControl.removeListener(_alCambiarControl);
      widget.oControl.addListener(_alCambiarControl);
    }
    // Regla UI/UX: fuera de la edición el importe siempre se ve con su máscara. Cualquier reconstrucción de la celda (cambio de registro con controles recreados al recargar
    // los detalles, o la sincronización de la fila) vuelve a aplicar la máscara si la celda no está en edición: no alcanza con reaccionar solo cuando cambia el valor, porque
    // dos registros pueden tener el mismo importe en la misma celda y el control nuevo llega con el valor plano.
    if (!oFoco.hasFocus) _mostrarFormateado();
  }

  @override
  void dispose() {
    oFoco.removeListener(_alCambiarFoco);
    widget.oControl.removeListener(_alCambiarControl);
    oFoco.dispose();
    super.dispose();
  }

  /// Regla UI/UX: fuera de la edición el número siempre se ve con su máscara. Si algo escribe el valor plano en el control (la sincronización de la fila al escribir en otra
  /// celda, el completado de ceros de la grabación o la recarga de los detalles), se vuelve a mostrar formateado. Con la celda enfocada no se toca: el usuario está tecleando.
  void _alCambiarControl() {
    if (oFoco.hasFocus) return;
    _mostrarFormateado();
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
    if (funcFocoDeLaAplicacion()) return;     // el foco lo movió la aplicación (ventana de aviso o devolución al control con error): no es el usuario saliendo de la celda
    _validarAlSalir();
  }

  /// Validación al salir de la celda (regla 27 de 00_03_01_ABMs): la MISMA regla del Grabar (ClaseCapValidar.validarCampoAbm: obligatorio, longitud máxima y la validación propia
  /// del campo) sobre el valor interno de la celda (el número plano, que es el que valida el Grabar). Se espera al próximo frame para saber dónde quedó el foco: se valida solo si
  /// el foco pasó a otra celda o a otro campo de entrada (si quedó en un botón —acciones de la fila, Agregar fila, Grabar, Cancelar—, en una ventana o en ningún lugar no se
  /// interrumpe: el Grabar valida todo igual). Si hay error se muestra la ventana de error y el foco vuelve a esta celda.
  void _validarAlSalir() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted)                              return;
      if (oFoco.hasFocus)                        return;
      if (!widget.bHabilitado)                   return;
      if (!funcFocoEnOtroCampoDeEntrada(widget)) return;
      await funcValidarCampoAlPerderFoco(context, widget.oCampo, widget.funcValorActual(), widget.sIdioma,
          bValidarObligatorio: widget.bValidarObligatorio, oFocoAlCerrar: oFoco);
    });
  }

  void _mostrarFormateado() {
    final String? sMascara = widget.oCampo.sMascara;
    if (sMascara == null) return;
    final String sFormato = funcFormatearNumeroConMascara(widget.sValor, sMascara);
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
        contentPadding : EdgeInsets.symmetric(
          horizontal : ClaseGenEspacios.dEspacio08,
          vertical   : ClaseGenMedidasCampo.getRellenoVerticalTexto(oContexto),
        ),
        border    : const OutlineInputBorder(),
      ),
    );
  }
}

/// Celda de lista (combo) de la grilla de detalles: el mismo teclado que los combos de los campos (ClaseComboPorLetra, regla 35 de 00_03_01_ABMs): ENTER avanza a la celda
/// siguiente igual que TAB (regla 26 de 00_03_02_ABMs), la flecha abajo despliega la lista y una letra elige la opción sin abrir la lista y sin mover el foco.
///
/// Lleva su propio nodo de foco, como las demás celdas, para poder avanzar el foco igual que TAB con funcAvanzarFocoComoTab.
class ClaseCeldaLista extends StatefulWidget {
  const ClaseCeldaLista({
    super.key,
    required this.bHabilitado,
    required this.funcAlCambiar,
    required this.iFila,
    required this.oCampo,
    required this.sValor,
  });

  final bool                         bHabilitado;
  final void Function(String sValor) funcAlCambiar;
  final int                          iFila;
  final ClaseCampoAbm                oCampo;
  final String                       sValor;

  @override
  State<ClaseCeldaLista> createState() => ClaseEstadoCeldaLista();

}


class ClaseEstadoCeldaLista extends State<ClaseCeldaLista> {

  final FocusNode oFoco = FocusNode();

  @override
  void dispose() {
    oFoco.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext oContexto) {
    final List<String> listOpciones = widget.oCampo.listOpciones ?? <String>[];
    final List<String> listValores  = widget.oCampo.listValores  ?? listOpciones;
    return ClaseComboPorLetra(
      bHabilitado  : widget.bHabilitado,
      funcAlElegir : widget.funcAlCambiar,                 // la letra NO mueve el foco (regla 35)
      funcAlEnter  : () => funcAvanzarFocoComoTab(oFoco),  // ENTER = TAB (regla 26)
      listOpciones : listOpciones,
      listValores  : listValores,
      oCombo       : DropdownButtonFormField<String>(
        key          : ValueKey<String>('${widget.oCampo.sClave}_${widget.iFila}_${widget.sValor}'),
        initialValue : listValores.contains(widget.sValor) ? widget.sValor : null,
        focusNode    : oFoco,
        isExpanded   : true,
        // isDense en el combo (no solo en la decoración): sin él los ítems se dibujan en una caja de 48 px y la celda quedaba más alta que el resto de la fila.
        isDense      : true,
        style        : widget.bHabilitado
            ? ClaseGenEstilosTexto.textoCampo(oContexto).copyWith(
                color: ClaseGenTemas.colorTextoCampoHabilitado(oContexto))
            : ClaseGenEstilosTexto.textoCampo(oContexto),
        decoration   : InputDecoration(
          isDense   : true,
          filled    : true,
          fillColor : widget.bHabilitado
              ? ClaseGenTemas.colorFondoCampoHabilitado(oContexto)
              : ClaseGenTemas.colorFondoCampoDeshabilitado(oContexto),
          // Alto único de las celdas (ClaseGenMedidasCampo): el relleno vertical de un combo descuenta su piso de contenido.
          contentPadding : EdgeInsets.symmetric(
            horizontal : ClaseGenEspacios.dEspacio08,
            vertical   : ClaseGenMedidasCampo.getRellenoVerticalLista(oContexto),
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
        onChanged: widget.bHabilitado
            ? (String? sNuevo) => widget.funcAlCambiar(sNuevo ?? '')
            : null,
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

  /// Botón Agregar de la búsqueda asistida (ver [funcGetFuncAgregarAsistida]).
  Future<Map<String, String>?> Function()? _getFuncAgregar() => funcGetFuncAgregarAsistida(widget.oCampo, widget.mapValores);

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
    // Con funcAgregarAsistida la ventana abre aunque la lista venga vacía: es cuando más se necesita el botón Agregar y la ventana misma avisa "No se encontró ningún registro".
    if (listOpciones == null || (listOpciones.isEmpty && widget.oCampo.funcAgregarAsistida == null)) {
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
      // Si el campo sabe dar de alta (ClaseCampoAbm.funcAgregarAsistida), la búsqueda muestra el botón Agregar y devuelve la opción del registro grabado como elección.
      funcAgregar      : _getFuncAgregar(),
      sEtiquetaAgregar : widget.oCampo.sEtiquetaAgregar,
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

  /// Aplica a la fila las claves adicionales que trae la opción elegida además de id y etiqueta (ej: subcuenta, nombreCuenta).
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
      contentPadding : EdgeInsets.symmetric(
        horizontal : ClaseGenEspacios.dEspacio08,
        vertical   : ClaseGenMedidasCampo.getRellenoVerticalTexto(oContexto),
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
/// (ej: subcuenta, nombreCuenta). Si la resolución detecta un error (bError), la ventana de aviso ya la mostró la pantalla y el foco vuelve a esta celda: el foco permanece
/// en la celda donde ocurrió el error (no se avanza a la siguiente) para que el usuario lo corrija. Con la celda vacía, ENTER o un toque abren la búsqueda asistida (si la celda no
/// tiene opciones en el contexto, lista vacía: ej: la Subc. de una cuenta asentable, no se muestra aviso y ENTER avanza como TAB); con texto, ENTER
/// avanza a la celda siguiente como TAB (regla 26) y la "X" limpia la celda junto con las claves de limpieza del campo (listClavesLimpieza).
class ClaseCeldaAsistidaEscribible extends StatefulWidget {
  const ClaseCeldaAsistidaEscribible({
    super.key,
    required this.bHabilitado,
    this.bValidarObligatorio = true,
    required this.funcAlCambiar,
    required this.funcValorActual,
    required this.mapValores,
    required this.oCampo,
    required this.oControl,
    required this.sIdioma,
    required this.sValor,
  });

  final bool bHabilitado;

  /// false cuando la fila todavía no tiene importe (el Grabar descarta esas filas): la celda vacía no se marca como obligatoria al salir (regla 27 de 00_03_01_ABMs).
  final bool bValidarObligatorio;

  /// Cambia el valor de una clave de la fila (el código escrito o las claves resueltas).
  final void Function(String sClave, String sValor) funcAlCambiar;

  /// Valor interno actual de la celda en la fila (listDetalles[iFila][sClave], ya resuelto): es el que valida el Grabar.
  final String Function() funcValorActual;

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
      if (funcFocoDeLaAplicacion()) return;     // el foco lo movió la aplicación (ventana de aviso o devolución al control con error): no es el usuario saliendo de la celda
      _resolverYValidar();
    }
  }

  /// Resuelve el código escrito al salir de la celda y, si la resolución no detectó un error (si lo detectó, la pantalla ya mostró el aviso y el foco volvió a la celda),
  /// valida el valor con la MISMA regla del Grabar (regla 27 de 00_03_01_ABMs: ClaseCapValidar.validarCampoAbm: obligatorio, longitud máxima y la validación propia del campo).
  /// Se espera al próximo frame para saber dónde quedó el foco: se valida solo si el foco pasó a otra celda o a otro campo de entrada (si quedó en un botón, en una ventana o en
  /// ningún lugar no se interrumpe: el Grabar valida todo igual). Si hay error se muestra la ventana de error y el foco vuelve a esta celda.
  Future<void> _resolverYValidar() async {
    final bool bError = await _resolver();
    if (bError || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted)                              return;
      if (oFoco.hasFocus)                        return;
      if (!widget.bHabilitado)                   return;
      if (!funcFocoEnOtroCampoDeEntrada(widget)) return;
      await funcValidarCampoAlPerderFoco(context, widget.oCampo, widget.funcValorActual(), widget.sIdioma,
          bValidarObligatorio: widget.bValidarObligatorio, oFocoAlCerrar: oFoco);
    });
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
  /// corrige el error allí mismo (regla UI/UX: si se detecta un error se le muestra el mensaje al usuario y el foco permanece en el campo donde ocurrió). Devuelve true si la
  /// resolución detectó un error (o si no hubo nada que resolver con error): el que llama no encadena otra validación.
  Future<bool> _resolver() async {
    final Future<ClaseResolucionAsistida?> Function(Map<String, String>, String)? funcResolver = widget.oCampo.funcResolverAsistida;
    if (funcResolver == null || _bResolviendo || !widget.bHabilitado || !mounted) return false;
    final String sTexto = widget.oControl.text.trim();
    if (sTexto.isEmpty) return false;
    // El contexto lleva el texto recién escrito en la celda (puede no estar todavía en mapValores si el cuadro no se redibujó).
    final Map<String, String> mapContexto = <String, String>{
      ...widget.mapValores,
      widget.oCampo.sClave: sTexto,
    };
    _bResolviendo = true;
    try {
      final ClaseResolucionAsistida? oResolucion = await funcResolver(mapContexto, sTexto);
      if (!mounted || oResolucion == null) return false;
      final Map<String, String>? mapCambios = oResolucion.mapCambios;
      if (mapCambios != null) {
        for (final MapEntry<String, String> oEntrada in mapCambios.entries) {
          widget.funcAlCambiar(oEntrada.key, oEntrada.value);
        }
      }
      if (oResolucion.bError) {
        _recuperarFoco();
        return true;
      }
      return false;
    } finally {
      _bResolviendo = false;
    }
  }

  /// Foco de vuelta en esta celda cuando la resolución detectó un error: la ventana de aviso ya se cerró (se espera el próximo frame, igual que al volver de la búsqueda asistida) y
  /// el foco queda en la celda del error para que el usuario lo corrija, sin avanzar a la celda siguiente. Si la celda ya no está habilitada (ej: se salió del modo edición), no se
  /// pide el foco. El pedido se hace con funcDevolverFocoAlControl: el control que pierde el foco en ese movimiento no valida al salir (no se encadenan ventanas de error).
  void _recuperarFoco() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.bHabilitado) funcDevolverFocoAlControl(oFoco);
    });
  }
  /// Botón Agregar de la búsqueda asistida (ver [funcGetFuncAgregarAsistida]).
  Future<Map<String, String>?> Function()? _getFuncAgregar() => funcGetFuncAgregarAsistida(widget.oCampo, widget.mapValores);

  /// ENTER: con la celda vacía abre la búsqueda asistida; con texto pasa el foco a la celda siguiente igual que TAB (regla 26, ver [funcAvanzarFocoComoTab]).
  void _alEnter() {
    if (_getPuedeBuscar()) {
      _abrirBusquedaAsistida(bEnter: true);
      return;
    }
    funcAvanzarFocoComoTab(oFoco);
  }

  /// Búsqueda asistida de la celda vacía. [bEnter] es true cuando se llegó con ENTER: si la celda no tiene opciones en este contexto (lista vacía: ej: la Subc. de una cuenta
  /// asentable, que nunca tiene subcuentas) no se muestra aviso y el foco avanza igual que TAB (regla 26). Con null (no hay nada para buscar) se muestra el aviso
  /// "No se encontró ningún registro".
  Future<void> _abrirBusquedaAsistida({bool bEnter = false}) async {
    final List<Map<String, String>>? listOpciones = await widget.oCampo.funcBuscarAsistida!.call(widget.mapValores);
    if (!mounted) return;
    // Con funcAgregarAsistida la ventana abre aunque la lista venga vacía (ver el otro constructor de celda asistida).
    if (listOpciones != null && listOpciones.isEmpty && widget.oCampo.funcAgregarAsistida == null) {
      if (bEnter) funcAvanzarFocoComoTab(oFoco);
      return;
    }
    if (listOpciones == null) {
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
      // Si el campo sabe dar de alta (ClaseCampoAbm.funcAgregarAsistida), la búsqueda muestra el botón Agregar y devuelve la opción del registro grabado como elección.
      funcAgregar      : _getFuncAgregar(),
      sEtiquetaAgregar : widget.oCampo.sEtiquetaAgregar,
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

  /// Limpia la celda: la clave del campo y las claves de limpieza (ej: subcuenta y nombreCuenta al limpiar la cuenta).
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
        contentPadding : EdgeInsets.symmetric(
          horizontal : ClaseGenEspacios.dEspacio08,
          vertical   : ClaseGenMedidasCampo.getRellenoVerticalTexto(oContexto),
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




/// Botón Agregar de la búsqueda asistida de una celda de la grilla: existe solo cuando el campo sabe dar de alta el registro (`ClaseCampoAbm.funcAgregarAsistida`)
/// y recibe los valores de la fila como contexto del alta (ej: el proveedor ya elegido en la cabecera).
Future<Map<String, String>?> Function()? funcGetFuncAgregarAsistida(ClaseCampoAbm oCampo, Map<String, String> mapValores) {
  final Future<Map<String, String>?> Function(Map<String, String>)? funcAgregar = oCampo.funcAgregarAsistida;
  if (funcAgregar == null) return null;
  return () => funcAgregar.call(mapValores);
}

