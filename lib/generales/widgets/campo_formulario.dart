import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../idiomas/idiomas.dart';
import '../modelos/campo_abm.dart';
import '../temas/espacios.dart';
import '../temas/estilos_textos.dart';
import '../temas/layout.dart';
import '../temas/medidas_campo.dart';
import '../temas/temas.dart';
import '../utilitarios/formatos.dart';
import '../validaciones/cap_validar.dart';
import '../varios/listas.dart';
import 'combo_por_letra.dart';
import 'dialogo_buscar_asistido.dart';
import 'ventana_mensaje.dart';


/// Admite dígitos y, como máximo, un separador decimal (',' o '.').
class ClaseFormateadorImporte extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oViejo, TextEditingValue oNuevo) {
    final StringBuffer oSalida = StringBuffer();
    int iSeparadores = 0;
    for (int i = 0; i < oNuevo.text.length; i++) {
      final String c = oNuevo.text[i];
      if (RegExp(r'[0-9]').hasMatch(c)) {
        oSalida.write(c);
      } else if ((c == ',' || c == '.') && iSeparadores == 0) {
        iSeparadores++;
        oSalida.write(c);
      }
    }
    final String sFinal = oSalida.toString();
    return TextEditingValue(
      text      : sFinal,
      selection : TextSelection.collapsed(offset: sFinal.length),
    );
  }
}


/// Avanza el foco al siguiente campo de entrada igual que TAB (regla 26 de 00_03_02_ABMs: el campo a la derecha si lo hay, si no el de abajo): `nextFocus()` sobre el orden de
/// tabulación del scope. Es el ÚNICO punto de cambio de la regla "ENTER = TAB" para todos los campos de entrada de todos los formularios (campos del ABM y celdas de la grilla de
/// detalles).
///
/// Se pide el foco de este campo y se avanza en una microtarea (después de que el FocusManager aplique ese pedido): el orden de tabulación parte del campo enfocado, así que sin
/// ese re-foco el siguiente sería otro. Hace falta porque al confirmar con ENTER el TextField desenfoca el campo (blur automático) y el foco queda en el primer focusable del
/// scope (el botón back del AppBar). No se usa addPostFrameCallback porque no programa un frame: si nada repinta, el foco nunca se movía. Si el campo ya no existe o quedó
/// deshabilitado, no se avanza.
void funcAvanzarFocoComoTab(FocusNode oFoco) {
  oFoco.requestFocus();
  Future<void>.microtask(() {
    if (oFoco.hasFocus) oFoco.nextFocus();
  });
}


/// true si el foco del teclado quedó en un control de entrada (otro campo del formulario, una celda de la grilla de detalles, un combo) y no en un botón, en una ventana o en ningún
/// lugar. Es la condición POSITIVA para validar al salir de un campo (regla 27 de 00_03_01_ABMs): si el usuario hizo clic en Cancelar, Fin, Grabar o en un ícono, termina o descarta
/// la edición y no se lo interrumpe con una ventana de validación (el Grabar valida todo igual). [oWidgetOrigen] es el campo (o la celda) que perdió el foco: si el foco volvió a él,
/// devuelve false.
bool funcFocoEnOtroCampoDeEntrada(Widget oWidgetOrigen) {
  final BuildContext? oContexto = FocusManager.instance.primaryFocus?.context;
  if (oContexto == null) return false;
  if (funcWidgetEsBoton(oContexto)) return false;
  final ClaseCampoFormulario? oCampo = oContexto.findAncestorWidgetOfExactType<ClaseCampoFormulario>();
  if (oCampo != null) return !identical(oCampo, oWidgetOrigen);
  // Celda de la grilla de detalles (TextField o combo) u otra entrada de texto.
  return (oContexto.widget is EditableText)
      || (oContexto.widget is DropdownButtonFormField<String>)
      || (oContexto.findAncestorWidgetOfExactType<EditableText>() != null)
      || (oContexto.findAncestorWidgetOfExactType<DropdownButton<String>>() != null);
}


/// true si el widget del contexto es un botón (botonera ABM, iconos de los campos, botones de las ventanas), directa o indirectamente.
bool funcWidgetEsBoton(BuildContext oContexto) {
  if (oContexto.widget is ButtonStyleButton || oContexto.widget is IconButton) return true;
  bool bBoton = false;
  oContexto.visitAncestorElements((Element oElement) {
    if (oElement.widget is ButtonStyleButton || oElement.widget is IconButton) {
      bBoton = true;
      return false;
    }
    return true;
  });
  return bBoton;
}


/// Movimientos de foco que hace la aplicación por su cuenta: la ventana de aviso que abre la validación al salir de un campo (o de una celda) y la devolución del foco al
/// control con error. Las pérdidas de foco que provocan no son "el usuario salió del campo": mientras dure la ventana y hasta que el foco vuelve al control, los campos y las
/// celdas no validan al salir ni avisan al formulario (si no, el aviso de error reaparece en cadena: un pop-up por cada ENTER o ESC — regla 27 de 00_03_01_ABMs).
int _iFocoDeLaAplicacion = 0;

/// true si el foco se está moviendo por acción de la aplicación (ventana de aviso abierta o devolución del foco al control con error): el campo o la celda que pierde el foco
/// no valida al salir ni avisa al formulario.
bool funcFocoDeLaAplicacion() => _iFocoDeLaAplicacion > 0;

/// Sostiene la guarda de "el foco lo mueve la aplicación" en un movimiento propio que abarca varios cuadros: el clic en la ficha de una pestaña (el contenido de la pestaña
/// recién se está montando y el foco al primer campo habilitado de esa pestaña se aplica unos cuadros después; ver ClaseEstadoFormularioCampos._alTocarPestana en
/// lib/generales/widgets/abm_comun.dart). Cada llamada tiene su funcSoltarFocoDeLaAplicacion.
void funcSostenerFocoDeLaAplicacion() => _iFocoDeLaAplicacion++;

/// Suelta la guarda que sostuvo funcSostenerFocoDeLaAplicacion (nunca deja el contador en negativo).
void funcSoltarFocoDeLaAplicacion() {
  if (_iFocoDeLaAplicacion > 0) _iFocoDeLaAplicacion--;
}

/// Pide el foco para [oFoco] cuando el foco lo mueve la aplicación (ventana de aviso que se cerró): el control que lo pierde no valida al salir (ver funcFocoDeLaAplicacion).
void funcDevolverFocoAlControl(FocusNode oFoco) {
  if (oFoco.context == null) return;
  _iFocoDeLaAplicacion++;
  try {
    oFoco.requestFocus();
  } finally {
    _iFocoDeLaAplicacion--;
  }
}

/// Muestra una ventana de la aplicación que se lleva el foco (error o aviso) y, al cerrarse, devuelve el foco a [oFocoAlCerrar] (el control con el error). Mientras está
/// abierta y hasta devolver el foco, los movimientos de foco son propios (ver funcFocoDeLaAplicacion; regla 27 de 00_03_01_ABMs).
Future<void> funcMostrarVentanaConFoco(Future<void> Function() funcMostrar, {FocusNode? oFocoAlCerrar}) async {
  _iFocoDeLaAplicacion++;
  try {
    await funcMostrar();
    if (oFocoAlCerrar != null) funcDevolverFocoAlControl(oFocoAlCerrar);
  } finally {
    _iFocoDeLaAplicacion--;
  }
}


/// Valida el valor de un campo (o de una celda de la grilla de detalles) al perder el foco con la MISMA regla del Grabar (ClaseCapValidar.validarCampoAbm: obligatorio, longitud
/// máxima y la validación propia del campo), con los grupos completos del número de documento cuando el campo tiene la máscara 999-999-9999999 ([sMascara] = máscara efectiva del
/// campo, la que puede salir de funcMascara: ClaseCapValidar.validarNumeroDocumentoAlSalir) y, si el campo define funcValidarAlPerderFoco, con esa también (regla 27 de
/// 00_03_01_ABMs), que recibe además los valores actuales del formulario ([mapValores], para las validaciones cruzadas como «la Factura N° es de otro cliente»). Si hay error se
/// muestra la ventana de error y, si se pasó [oFocoAlCerrar], el foco vuelve a ese control (regla 00_00_03: el foco permanece en el campo donde se detectó el error). Devuelve
/// true si el valor pasó la validación.
Future<bool> funcValidarCampoAlPerderFoco(
  BuildContext oContexto,
  ClaseCampoAbm oCampo,
  String       sValor,
  String       sIdioma, {
  bool                   bValidarObligatorio = true,
  FocusNode?             oFocoAlCerrar,
  String?                sMascara,
  Map<String, String>?   mapValores,
}) async {
  if (!oContexto.mounted) return true;
  if (funcFocoDeLaAplicacion()) return true;     // ya hay una ventana de aviso abierta o se está devolviendo el foco: una sola ventana por vez, no se encadenan
  final String? sError = ClaseCapValidar.validarCampoAbm(oCampo, sValor, sIdioma, bValidarObligatorio: bValidarObligatorio)
      ?? ClaseCapValidar.validarNumeroDocumentoAlSalir(sValor, sMascara, oCampo.sEtiqueta, sIdioma)
      ?? oCampo.funcValidarAlPerderFoco?.call(sValor, sIdioma, mapValores ?? const <String, String>{});
  if (sError == null) return true;
  await funcMostrarVentanaConFoco(
    () => funcMostrarError(oContexto, sIdioma, ClaseIdiomas.getTexto('aplicacion', sIdioma), sError),
    oFocoAlCerrar: oFocoAlCerrar,
  );
  return false;
}


/// Campo individual de un formulario ABM: etiqueta + control de entrada.
///
/// Cada campo renderiza según su tipo (texto, número, fecha, hora, lista, casillas, comentario, lógico). El texto visible se traduce con ClaseIdiomas; el valor interno es el código 
/// que se guarda en el registro.
class ClaseCampoFormulario extends StatefulWidget {
  const ClaseCampoFormulario({
    super.key,
    this.bAnchoFlexible = false,
    this.bEtiquetaArriba = false,
    required this.bHabilitado,
    required this.funcAlCambiar,
    this.funcAlCambiarConClave,
    this.funcAlPerderFoco,
    this.funcAlPerderFocoCampo,
    required this.mapValores,
    required this.oCampo,
    this.oFocoExterno,
    required this.sIdioma,
    required this.sValor,
  });

  /// true para repartir el ancho disponible entre los campos de una misma fila (la etiqueta se angosta y el control conserva su ancho natural); false = ancho fijo mínimo del campo
  /// solo en su fila.
  final bool                                bAnchoFlexible;
  /// true para mostrar la etiqueta arriba del control, en la misma fila que
  /// el contador de caracteres (campo Comentarios al pie de la grilla), y
  /// dejar que el control ocupe todo el ancho disponible.
  final bool                                bEtiquetaArriba;
  final bool                                bHabilitado;
  final void Function(String sValor)        funcAlCambiar;

  /// Como funcAlCambiar, pero con la clave explícita. Lo usa el campo asistido para guardar dos claves de una vez (ID + etiqueta). Si es null, el campo asistido cae al modo simple 
  /// (solo funcAlCambiar con el ID).
  final void Function(String sClave, String sValor)? funcAlCambiarConClave;

  /// Transformación del valor al salir del campo (devuelve el valor nuevo o null si no cambia). Recibe la clave del campo, el valor actual y los valores internos del formulario. 
  /// Ejemplo: completar el guion y el dígito verificador del RUC ('8003214' → '8003214-5') al salir de la identificación.
  final String? Function(String sClave, String sValor, Map<String, String> mapValores)? funcAlPerderFoco;

  /// Notificación de pérdida de foco (sin transformar el valor). La usa el formulario padre para mover el foco a otro campo (ej: al salir de Sucursal, enfocar Número de la cuenta). Recibe la clave del campo que perdió foco.
  final void Function(String sClave)? funcAlPerderFocoCampo;

  final Map<String, String>                  mapValores;

  final ClaseCampoAbm                        oCampo;

  /// Nodo de foco externo (item 14): permite al formulario colocar el foco en este campo cuando el grabado encuentra un error en él.
  final FocusNode?                           oFocoExterno;
  final String                               sIdioma;
  final String                               sValor;

  @override
  State<ClaseCampoFormulario> createState() => _ClaseEstadoCampoFormulario();

}


class _ClaseEstadoCampoFormulario extends State<ClaseCampoFormulario> {

  late TextEditingController oControl;
  final FocusNode oFocoInterno = FocusNode();
  String sMascaraActual = '';

  /// Máscaras de la fecha (99/99/9999) y de la hora (99:99): el usuario teclea solo dígitos y los separadores se insertan solos (spec 00_00_03).
  static const String _sMascaraFecha = '99/99/9999';
  static const String _sMascaraHora  = '99:99';

  /// Nodo de foco que usa el campo: el externo (item 14) si el formulario lo provee, o el propio. Se elige una sola vez en initState.
  late final FocusNode oFoco;

  /// true si el campo tenía el foco en la última notificación de su FocusNode. El nodo notifica también cambios que no son de foco (ej: canRequestFocus al habilitarse o deshabilitarse el
  /// campo): sin este control, la lógica de "perdió el foco" (formateo, validaciones, funcAlPerderFocoCampo) se disparaba al entrar en modo edición y movía el foco a otro campo.
  bool _bTeniaFoco = false;

  /// Valor interno del campo cuando ganó el foco: el desglose de funcAlPerderFocoCampos (regla 31 de 00_03_01_ABMs) solo se aplica si el usuario cambió el valor mientras
  /// tenía el foco, así no se desglosa de nuevo al pasar por el campo sin editarlo.
  String _sValorAlEntrar = '';

  /// true mientras la ventana del propio campo (búsqueda asistida o aviso de "sin resultados") está abierta: el foco se lo lleva la ventana y eso no es "el usuario salió del
  /// campo", así que no se avisa al formulario (funcAlPerderFocoCampo) ni se mueve el foco a otro campo (sería mover el foco del formulario mientras la ventana está abierta).
  bool _bVentanaAbierta = false;

  @override
  void initState() {
    super.initState();
    oFoco = widget.oFocoExterno ?? oFocoInterno;
    oControl = TextEditingController(text: widget.sValor);
    _sValorAlEntrar = widget.sValor;
    oFoco.addListener(_alCambiarFoco);                       // ← CAMBIO item 9
    // Regla UI/UX: los números con máscara se muestran formateados desde el primer momento (2.200.000 y no 2200000), no solo al salir del campo. Especial para los campos 
    //deshabilitados, que nunca reciben foco (Ejemplo: Total). Al recibir el foco se muestra el valor plano para teclear.
    _mostrarNumeroFormateado();
  }

  @override
  void didUpdateWidget(covariant ClaseCampoFormulario oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sValor != widget.sValor && oControl.text != widget.sValor) {
      oControl.text = widget.sValor;
      if (!oFoco.hasFocus) _mostrarNumeroFormateado();       // ← CAMBIO item 9
    }
  }

  @override
  void dispose() {
    oFoco.removeListener(_alCambiarFoco);                    // ← CAMBIO item 9
    oControl.dispose();
    oFocoInterno.dispose();
    super.dispose();
  }

  // ── Máscara dinámica ─────────────────────────────────────────────────────

  String? _getMascara() {
    return widget.oCampo.getMascara(widget.mapValores);
  }

  // ── Entrada y salida del foco ────────────────────────────────────────────

  /// Al recibir el foco, los números con máscara muestran el valor plano (item 9). Al perderlo: los números se formatean según la máscara (item 9) y se ejecuta la transformación del 
  /// campo (funcAlPerderFoco, Ejemplo: completar el guion y el dígito verificador del RUC). Solo se reacciona cuando el foco realmente cambia (gana o pierde): las demás notificaciones
  /// del FocusNode (ej: canRequestFocus) se ignoran.
  void _alCambiarFoco() {
    final bool bTieneFoco = oFoco.hasFocus;
    if (bTieneFoco == _bTeniaFoco) return;
    _bTeniaFoco = bTieneFoco;
    if (bTieneFoco) {
      _sValorAlEntrar = widget.sValor;
      if (widget.oCampo.oTipo == EnumTipoCampoAbm.numero
          && _getMascara() != null
          && oControl.text != widget.sValor) {
        oControl.text = widget.sValor;
      }
      return;
    }
    _mostrarNumeroFormateado();
    // Completa la fecha u hora según lo que alcanzó a teclear el usuario.
    if (widget.oCampo.oTipo == EnumTipoCampoAbm.fecha) _completarFecha();
    if (widget.oCampo.oTipo == EnumTipoCampoAbm.hora)  _completarHora();
    // Completa con ceros a la izquierda al salir del campo (regla de subcuentas: '1' → '00001', '23' → '00023'). El campo vacío queda vacío: nunca se convierte en '00000'.
    if (widget.oCampo.bCompletarCeros && widget.sValor.trim().isNotEmpty) {
      final String sCompletado = funcCompletarCeros(widget.sValor, widget.oCampo.iAnchoCaracteres);
      if (sCompletado != widget.sValor) {
        oControl.text = sCompletado;
        widget.funcAlCambiar(sCompletado);
      }
    }
    // Máscara de texto con separadores (ej: '999-999-9999999'): al salir del campo el último grupo se completa con ceros a la izquierda ('001-002-3' → '001-002-0000003').
    // Se lee el texto del control (lo que ve el usuario) para que la regla sea idempotente; si los grupos anteriores no están completos o el último ya está completo, no cambia nada.
    if (widget.oCampo.oTipo == EnumTipoCampoAbm.texto) {
      final String? sMascara = _getMascara();
      if (sMascara != null) {
        final String sCompletado = funcCompletarUltimoGrupoMascara(oControl.text, sMascara);
        if (sCompletado != oControl.text) {
          oControl.text = sCompletado;
          widget.funcAlCambiar(sCompletado);
        }
      }
    }

    // Transformación del campo al salir del foco (ej: completar el RUC, llevar el Ejercicio de 2 dígitos a 4). El número se vuelve a formatear con el valor transformado.
    final String? sNuevo = widget.funcAlPerderFoco
        ?.call(widget.oCampo.sClave, widget.sValor, widget.mapValores);
    if (sNuevo != null && sNuevo != widget.sValor) {
      oControl.text = sNuevo;
      widget.funcAlCambiar(sNuevo);
      _mostrarNumeroFormateado(sNuevo);
    }

    // Desglose del campo al salir del foco (regla 31 de 00_03_01_ABMs): el campo que lo declara (funcAlPerderFocoCampos) devuelve varias claves de una vez, por ejemplo el
    // importe con el I.V.A. incluido repartido en "Gravadas 10%" e "I.V.A. 10%" (ClaseIvaDesglose). Solo se aplica si el usuario cambió el valor mientras tenía el foco (no al
    // teclear y no al pasar por el campo sin editarlo). La clave propia sigue el mismo camino que funcAlPerderFoco (texto del control, formato con máscara, aviso al formulario
    // y valor a validar al salir) y las demás se avisan con funcAlCambiarConClave, así el formulario recalcula los totales y los espejos con funcActualizarCampos.
    String? sValorDesglosado;
    final Map<String, String>? mapDesglose = (widget.sValor != _sValorAlEntrar)
        ? widget.oCampo.funcAlPerderFocoCampos?.call(widget.sValor, widget.mapValores)
        : null;
    if (mapDesglose != null) {
      mapDesglose.forEach((String sClave, String sValor) {
        if (sClave != widget.oCampo.sClave) {
          widget.funcAlCambiarConClave?.call(sClave, sValor);
          return;
        }
        if (sValor == widget.sValor) return;
        sValorDesglosado = sValor;
        oControl.text = sValor;
        widget.funcAlCambiar(sValor);
        _mostrarNumeroFormateado(sValor);
      });
    }

    // Notificar al form que este campo perdió foco (para mover foco a otro campo). No aplica cuando el foco se lo llevó la ventana del propio campo ni cuando el foco lo
    // mueve la aplicación (ventana de aviso de la validación al salir o devolución del foco al control con error): esos movimientos no son el usuario saliendo del campo.
    final bool bFocoDeLaAplicacion = funcFocoDeLaAplicacion();
    if (!_bVentanaAbierta && !bFocoDeLaAplicacion) widget.funcAlPerderFocoCampo?.call(widget.oCampo.sClave);
    if (bFocoDeLaAplicacion) return;

    // Validación al perder el foco (regla 27 de 00_03_01_ABMs): la MISMA regla del Grabar (obligatorio, longitud máxima y la validación propia del campo, más funcValidarAlPerderFoco si
    // el campo lo define). Se espera al próximo frame para saber dónde quedó el foco: se valida SOLO si el foco pasó a otro campo de entrada. Si el usuario hizo clic en un botón
    // (Cancelar, Fin, Grabar, íconos de los campos, selector de fecha), en una ventana o en ningún lugar, no se valida: termina o descarta la edición y el Grabar valida todo igual. La
    // fecha/hora se valida primero: si tiene error ya muestra su ventana y no se encadenan dos avisos. Si hay error se muestra la ventana de error y el foco vuelve a este campo.
    // Valor a validar: el mismo que ve el Grabar, o sea el valor interno del formulario (mapValores, que se actualiza al instante en cada cambio), salvo que funcAlPerderFoco lo haya
    // transformado recién o que el desglose (funcAlPerderFocoCampos) lo haya cambiado: el mapa del formulario todavía no tiene esos valores. No se usa el texto visible: los campos
    // de número, lista y asistidos guardan un valor interno distinto (el número formateado, la opción elegida, la etiqueta).
    final String sValorInterno = widget.mapValores[widget.oCampo.sClave] ?? widget.sValor;
    final String? sValorTransformado = (sNuevo != null && sNuevo != widget.sValor) ? sNuevo : sValorDesglosado;
    final String sValorValidar = sValorTransformado ?? sValorInterno;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted)            return;
      if (oFoco.hasFocus)      return;
      if (!widget.bHabilitado) return;
      if (_bVentanaAbierta)    return;
      if (!funcFocoEnOtroCampoDeEntrada(widget)) return;
      if (!await _validarFechaHora()) return;
      if (!mounted) return;
      await funcValidarCampoAlPerderFoco(context, widget.oCampo, sValorValidar, widget.sIdioma,
          oFocoAlCerrar: oFoco, sMascara: _getMascara(), mapValores: widget.mapValores);
    });
  }

  /// Muestra el número formateado según la máscara. Solo cambia el texto visible: el valor interno queda plano. [sValor] permite formatear un valor recién transformado
  /// (funcAlPerderFoco) sin esperar a que el formulario reconstruya el campo; sin él se usa el valor actual del campo.
  void _mostrarNumeroFormateado([String? sValor]) {
    if (widget.oCampo.oTipo != EnumTipoCampoAbm.numero) return;
    final String? sMascara = _getMascara();
    if (sMascara == null) return;
    final String sFormato = funcFormatearNumeroConMascara(sValor ?? widget.sValor, sMascara);
    if (sFormato != oControl.text) oControl.text = sFormato;
  }

  // ── Ancho del campo según máscara o cantidad de caracteres ──────────────

  /// El ancho lo calcula ClaseCampoAbm.getAnchoCampo con la máscara efectiva
  /// (que puede ser dinámica, de funcMascara). Único punto de cambio.
  double _getAnchoCampo() => widget.oCampo.getAnchoCampo(sMascaraEfectiva: _getMascara());

  // ── Decoración común de los controles ───────────────────────────────────

  /// Borde, padding interior e hint. Un solo punto de cambio para todos los controles del campo.
  ///
  /// El relleno de arriba y abajo sale de ClaseGenMedidasCampo, que fija el ALTO ÚNICO de todos los campos de una línea (bLista = true para los combos,
  /// que tienen un piso de contenido propio).
  InputDecoration _getDecoracion(
    BuildContext oContexto, {
    String? sHint,
    Widget? oIconoDerecha,
    bool bLista = false,
    bool bReservarSufijo = false,
  }) {

    // Regla UI/UX: el relleno del control cambia según esté habilitado o deshabilitado (distinto en ambos casos al fondo del formulario).
    return InputDecoration(
      isDense        : true,
      hintText       : sHint,
      // El texto de ejemplo usa el mismo estilo escalado que el texto del
      // campo: si tomara el estilo del tema (sin escalar), en ventanas menores
      // a 1920 se vería más grande que el texto y se cortaría por abajo.
      hintStyle      : ClaseGenEstilosTexto.textoCampo(oContexto).copyWith(
          color: ClaseGenTemas.colorTextoHintCampo(oContexto)),
      suffixIcon           : oIconoDerecha ?? (bReservarSufijo ? const SizedBox(width: ClaseGenLayout.dAnchoSuffixBorrar) : null),
      suffixIconConstraints : const BoxConstraints(
        minWidth : ClaseGenLayout.dAnchoSuffixBorrar,
        maxWidth : ClaseGenLayout.dAnchoSuffixBorrar,
      ),
      filled               : true,
      // Regla UI/UX: el resultado de una suma (campo Total) lleva un relleno
      // distinto al de los campos sumados, para resaltarlo.
      fillColor      : widget.oCampo.bEsTotal
          ? ClaseGenTemas.colorFondoCampoTotal(oContexto)
          : (widget.bHabilitado
              ? ClaseGenTemas.colorFondoCampoHabilitado(oContexto)
              : ClaseGenTemas.colorFondoCampoDeshabilitado(oContexto)),
      border         : const OutlineInputBorder(),
      // Regla UI/UX (X del campo): con la "X" a la derecha, el padding derecho
      // se reduce a 1 px para que la "X" quede a 4 px del último carácter del
      // texto (1 px de padding + 3 px del hueco) y a 4 px del borde derecho
      // (3 px del hueco + 1 px de borde). Sin "X", mantiene el padding normal.
      contentPadding : EdgeInsets.only(
        bottom : bLista ? ClaseGenMedidasCampo.getRellenoVerticalLista(oContexto) : ClaseGenMedidasCampo.getRellenoVerticalTexto(oContexto),
        left   : ClaseGenEspacios.dEspacio12,
        right  : (oIconoDerecha != null) ? ClaseGenEspacios.dEspacio01 : ClaseGenEspacios.dEspacio12,
        top    : bLista ? ClaseGenMedidasCampo.getRellenoVerticalLista(oContexto) : ClaseGenMedidasCampo.getRellenoVerticalTexto(oContexto),
      ),


    );
  }

  /// Estilo del texto del control: el habilitado usa el forecolor destacado
  /// de la regla UI/UX (nunca gris ni negro); el deshabilitado conserva el
  /// color de texto normal (gris/negro). El resultado de una suma (campo
  /// Total) va siempre en negritas (regla UI/UX).
  TextStyle _estiloTexto(BuildContext oContexto, TextStyle oEstilo) {
    final TextStyle oSalida = widget.bHabilitado
        ? oEstilo.copyWith(
            color: ClaseGenTemas.colorTextoCampoHabilitado(oContexto))
        : oEstilo;
    return widget.oCampo.bEsTotal
        ? oSalida.copyWith(fontWeight: FontWeight.bold)
        : oSalida;
  }

  // ── Etiqueta del campo ──────────────────────────────────────────────────

  /// Etiqueta del campo, con asterisco rojo si el campo es obligatorio (item 4). bAlinearDerecha=false la alinea a la izquierda, para la etiqueta arriba de los campos que no
  /// son numéricos (regla 4 de 00_03_01: la etiqueta acompaña la alineación del valor del control).
  Widget _construirEtiqueta(BuildContext oContexto, {bool bAlinearDerecha = true}) {
    // Regla UI/UX: el texto de la etiqueta se alinea al borde DERECHO de su columna, sin importar cuánto ocupe. El Align garantiza la alineación aunque el texto sea más corto
    // que el ancho reservado (getAnchoEtiqueta): Text.rich con textAlign: right no expande al ancho del padre por sí solo.
    return Align(
      alignment : bAlinearDerecha ? Alignment.topRight : Alignment.topLeft,
      child     : Text.rich(
        TextSpan(
          style : ClaseGenEstilosTexto.etiquetaCampo(oContexto),
          children: <InlineSpan>[
            TextSpan(text: widget.oCampo.sEtiqueta),
            if (widget.oCampo.bObligatorio)
              TextSpan(
                text  : ' *',
                style : ClaseGenEstilosTexto.etiquetaCampo(oContexto).copyWith(color: Theme.of(oContexto).colorScheme.error),
              ),
          ],
        ),
        textAlign : bAlinearDerecha ? TextAlign.right : TextAlign.left,
      ),
    );
  }

  // ── Botón de borrar el contenido del campo ─────────────────────────────

  /// Muestra el botón de borrar solo si el campo está habilitado y tiene contenido (compartido por texto, fecha y hora).
  bool _getMostrarBorrarCampo() =>
      widget.bHabilitado && widget.sValor.isNotEmpty;

  Widget _construirBotonBorrarCampo({bool bCompacto = false}) {
    // X como GestureDetector + Icon chico (16px): el IconButton arrastra un mínimo de 48x48 que forzaba la altura del campo. Tap area 24x24 deja tocar cómodo en desktop sin 
    // empujar la altura.
    return ExcludeFocus(
      excluding : true,
      child     : Tooltip(
        message: ClaseIdiomas.getTexto('borrarCampo', widget.sIdioma),
        child: GestureDetector(
          onTap: () {
            oControl.text = '';
            widget.funcAlCambiar('');
          },
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: bCompacto ? 4 : 6,
              vertical: bCompacto ? 2 : 4,
            ),
            child: const Icon(Icons.close, size: 16),
          ),
        ),
      ),
    );
  }

  // ── Mayúsculas y máscara al cambiar el valor ───────────────────────────

  /// Conversión a mayúsculas y aplicación de la máscara (si existe);
  /// actualiza el display solo si el valor cambió.
  /// bConMascara=false para el comentario (sin máscara) y para los números
  /// (la máscara de números se aplica al salir del campo, item 9).
  void _alCambiarTexto(String sValor, {bool bConMascara = true}) {
    String sSalida = sValor;
    if (widget.oCampo.bMayusculas) {
      sSalida = sValor.toUpperCase();
      if (sSalida != oControl.text) {
        oControl.value = TextEditingValue(
          text      : sSalida,
          selection : TextSelection.collapsed(offset: sSalida.length),
        );
      }
    }
    if (bConMascara) {
      final String? sMascaraNueva = _getMascara();
      if (sMascaraNueva != null) {
        final String sDigitos = sSalida.replaceAll(RegExp(r'[^0-9]'), '');
        final String sConMascara = funcAplicarMascara(sDigitos, sMascaraNueva);
        if (sConMascara != sSalida) {
          sSalida = sConMascara;
          oControl.value = TextEditingValue(
            text      : sSalida,
            selection : TextSelection.collapsed(offset: sSalida.length),
          );
        }
      }
    }
    widget.funcAlCambiar(sSalida);
  }

  // ── Máscara de la fecha y error de fecha/hora ────────────────────────────

  /// Máscara 99/99/9999: el usuario teclea solo dígitos y las barras se
  /// insertan solas mientras escribe (spec 00_00_03).
  void _alCambiarFecha(String sValor) {
    final String sDigitos    = sValor.replaceAll(RegExp(r'[^0-9]'), '');
    final String sConMascara = funcAplicarMascara(sDigitos, _sMascaraFecha);
    if (sConMascara != oControl.text) {
      oControl.value = TextEditingValue(
        text      : sConMascara,
        selection : TextSelection.collapsed(offset: sConMascara.length),
      );
    }
    widget.funcAlCambiar(sConMascara);
    // Con los 8 dígitos escritos se valida la fecha (29022026 → error).
    if (sDigitos.length >= 8) _validarFechaHora();
  }

  /// Muestra la ventana de error si la fecha u hora no es posible, no solo
  /// si no tiene el formato (spec 00_00_03: la ventana error es para avisar

  /// al usuario que se detectó un error). El campo vacío no se valida acá
  /// (lo obligatorio lo controla ClaseCapValidar.validarCampoAbm, al grabar y
  /// también al salir del campo: regla 27 de 00_03_01_ABMs).
  ///
  /// Regla 00_00_03 (Input focus): si se detectó un error, el foco se
  /// mantiene en el campo donde se detectó. La ventana de error se roba el
  /// foco, así que al cerrarla se vuelve a pedir el foco para este campo.
  /// Devuelve true si el valor pasó la validación (o no había nada que
  /// validar); false si se mostró la ventana de error.
  Future<bool> _validarFechaHora() async {
    if (!mounted) return true;
    final String sValor = oControl.text.trim();
    if (sValor.isEmpty) return true;
    final bool bFecha = (widget.oCampo.oTipo == EnumTipoCampoAbm.fecha);
    final bool bHora  = (widget.oCampo.oTipo == EnumTipoCampoAbm.hora);
    if (!bFecha && !bHora) return true;
    final String? sError = bFecha
        ? ClaseCapValidar.validarFechaValida(sValor, widget.oCampo.sEtiqueta, widget.sIdioma)
        : ClaseCapValidar.validarHoraValida(sValor, widget.oCampo.sEtiqueta, widget.sIdioma);
    if (sError == null) return true;
    await funcMostrarVentanaConFoco(
      () => funcMostrarError(context, widget.sIdioma, ClaseIdiomas.getTexto('aplicacion', widget.sIdioma), sError),
      oFocoAlCerrar: oFoco,
    );
    return false;
  }

  /// ENTER completa el campo (fecha u hora) y pasa el foco al siguiente campo de entrada igual que TAB (regla 26 de 00_03_02_ABMs, ver [funcAvanzarFocoComoTab]). Los iconos (picker
  /// y "X") están excluidos del orden de foco, así que el foco nunca cae en ellos (regla UI/UX). Si la fecha u hora no es válida, la ventana de error devuelve el foco a este campo y no
  /// se avanza al siguiente.
  Future<void> _alEnterCampo() async {
    if (widget.oCampo.oTipo == EnumTipoCampoAbm.fecha) _completarFecha();
    if (widget.oCampo.oTipo == EnumTipoCampoAbm.hora)  _completarHora();
    if (!await _validarFechaHora() || !mounted) return;
    funcAvanzarFocoComoTab(oFoco);
  }

  // ── Fecha y hora inteligentes ────────────────────────────────────────────
  /// Completa la fecha según los dígitos que alcanzó a teclear el usuario. Se ejecuta al salir del campo o con [ENTER] (para poder seguir tecleando sin que el campo se 
  ///  complete a mitad de camino):
  ///   16     → 16/mm/aaaa con el mes y el año actuales
  ///   127    → 12/07/aaaa: día de 2, mes de 1 dígito (07), año actual
  ///   1611   → 16/11/aaaa con el año actual
  ///   161126 → 16/11/2026: el año de 2 dígitos lleva "20" delante
  /// El año de 1 o 3 dígitos se completa igual: 2 → 2022, 026 → 2026.
  void _completarFecha() {
    final String sDigitos = oControl.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (sDigitos.isEmpty) return;
    final DateTime fHoy = DateTime.now();
    String sDia;
    String sMes;
    String sAno;
    if (sDigitos.length <= 2) {
      sDia = sDigitos.padLeft(2, '0');
      sMes = fHoy.month.toString().padLeft(2, '0');
      sAno = fHoy.year.toString();
    } else if (sDigitos.length == 3) {
      sDia = sDigitos.substring(0, 2);
      sMes = sDigitos.substring(2).padLeft(2, '0');
      sAno = fHoy.year.toString();
    } else if (sDigitos.length == 4) {
      sDia = sDigitos.substring(0, 2);
      sMes = sDigitos.substring(2, 4);
      sAno = fHoy.year.toString();
    } else {
      sDia = sDigitos.substring(0, 2);
      sMes = sDigitos.substring(2, 4);
      final String sAnoTecleado = (sDigitos.length > 8)
          ? sDigitos.substring(4, 8)
          : sDigitos.substring(4);
      sAno = (sAnoTecleado.length >= 4)
          ? sAnoTecleado
          : '202'.substring(0, 4 - sAnoTecleado.length) + sAnoTecleado;
    }
    final String sFecha = '$sDia/$sMes/$sAno';
    if (sFecha == oControl.text) return;
    oControl.value = TextEditingValue(
      text      : sFecha,
      selection : TextSelection.collapsed(offset: sFecha.length),
    );
    widget.funcAlCambiar(sFecha);
  }

  /// Completa la hora al salir del campo o con Enter: los minutos que
  /// faltan son 00 (16 → 16:00, 163 → 16:03).
  void _completarHora() {
    final String sDigitos = oControl.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (sDigitos.isEmpty) return;
    String sHora;
    if (sDigitos.length <= 2) {
      sHora = '${sDigitos.padLeft(2, '0')}:00';
    } else {
      final String sMinutos = (sDigitos.length > 4)
          ? sDigitos.substring(2, 4)
          : sDigitos.substring(2);
      sHora = '${sDigitos.substring(0, 2)}:${sMinutos.padLeft(2, '0')}';
    }
    if (sHora == oControl.text) return;
    oControl.value = TextEditingValue(
      text      : sHora,
      selection : TextSelection.collapsed(offset: sHora.length),
    );
    widget.funcAlCambiar(sHora);
  }

  // ── Construcción de la interfaz ──────────────────────────────────────────
  @override
  Widget build(BuildContext oContexto) {
    // Etiqueta arriba del control. Dos usos: el campo Comentarios al pie de la grilla (la etiqueta comparte la fila del contador de caracteres y el control ocupa todo el ancho
    // disponible) y los campos que comparten fila con ClaseCampoAbm.bEtiquetaArriba (ej: las filas de la cabecera de Asientos y de Compras): la etiqueta se alinea a la derecha en
    // los campos numéricos (regla 20 de 00_03_01) y a la izquierda en el resto, el control conserva su ancho natural y se centra bajo la etiqueta cuando es más angosto que ella
    // (columnas de ancho = el mayor entre la etiqueta y el control).
    if (widget.bEtiquetaArriba) {
      final bool bAlinearDerecha = (widget.oCampo.oTipo == EnumTipoCampoAbm.numero);
      final bool bComentario     = (widget.oCampo.oTipo == EnumTipoCampoAbm.comentario);
      return Padding(
        padding : EdgeInsets.only(
            bottom: ClaseGenLayout.dSeparacionCampo * ClaseGenLayout.dEscala),
        child   : Column(
          crossAxisAlignment : CrossAxisAlignment.stretch,
          children: <Widget>[
            if (bComentario)
              Row(
                mainAxisAlignment : MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  _construirEtiqueta(oContexto),
                  _construirContador(oContexto),
                ],
              )
            else
              _construirEtiqueta(oContexto, bAlinearDerecha: bAlinearDerecha),
            const SizedBox(height: ClaseGenEspacios.dEspacio04),
            if (bComentario)
              _construirControl(oContexto)
            else
              Center(
                child : SizedBox(
                  width : _getAnchoCampo(),
                  child : _construirControl(oContexto),
                ),
              ),
          ],
        ),
      );
    }
    return Padding(
      padding : EdgeInsets.only(
          bottom: ClaseGenLayout.dSeparacionCampo * ClaseGenLayout.dEscala),
      child   : Row(
        crossAxisAlignment : CrossAxisAlignment.start,
        children: <Widget>[
          // Regla UI/UX (spec 00_03_01, ancho mínimo): la etiqueta ocupa siempre su ancho propio (getAnchoEtiqueta: 240 px por defecto, o iAnchoEtiqueta en caracteres)
          // y su texto queda alineado a la derecha, pegado al control; si la fila compartida no cabe, se angosta la ETIQUETA y el control conserva siempre su ancho
          // natural: el valor del campo nunca queda cortado.
          Flexible(
            child : Padding(
              padding : EdgeInsets.only(
                top   : ClaseGenMedidasCampo.getRellenoSuperiorEtiqueta(oContexto),
                right : ClaseGenEspacios.dEspacio04,
              ),
              child : SizedBox(
                width : widget.oCampo.getAnchoEtiqueta(),
                child : _construirEtiqueta(oContexto),       // ← CAMBIO item 4
              ),
            ),
          ),
          SizedBox(
            width : _getAnchoCampo(),
            child : _construirControl(oContexto),
          ),
        ],
      ),
    );
  }

  Widget _construirControl(BuildContext oContexto) {
    // Si el campo tiene funcBuscarAsistida, se dibuja como asistido sin importar su oTipo. Con bAsistidaEscribible se dibuja escribible: el usuario escribe el valor y, con el
    // campo vacío, ENTER abre la búsqueda asistida (ver ClaseCampoAbm.bAsistidaEscribible).
    if (widget.oCampo.funcBuscarAsistida != null) {
      if (widget.oCampo.bAsistidaEscribible) return _construirTexto(oContexto, bAsistidaEscribible: true);
      return _construirAsistido(oContexto);
    }
    switch (widget.oCampo.oTipo) {
      case EnumTipoCampoAbm.casillas:
        return _construirCasillas(oContexto);
      case EnumTipoCampoAbm.comentario:
        return _construirComentario(oContexto);
      case EnumTipoCampoAbm.fecha:
        return _construirFecha(oContexto);
      case EnumTipoCampoAbm.hora:
        return _construirHora(oContexto);
      case EnumTipoCampoAbm.lista:
        return _construirLista(oContexto);
      case EnumTipoCampoAbm.logico:
        return _construirLogico(oContexto);
      case EnumTipoCampoAbm.numero:
        return _construirTexto(oContexto, bNumero: true);
      case EnumTipoCampoAbm.texto:
        return _construirTexto(oContexto);
    }
  }

  // ── Campo asistido (búsqueda con ENTER sobre campo vacío) ───────────────

  Widget _construirAsistido(BuildContext oContexto) {
    final String sClaveEtiqueta = widget.oCampo.sClaveEtiqueta ?? '${widget.oCampo.sClave}_etiqueta';
    final String sEtiqueta      = widget.mapValores[sClaveEtiqueta] ?? '';
    // El diálogo solo se abre si el campo está vacío. Si ya hay un valor, el usuario debe limpiarlo primero con la X.
    final bool bPuedeBuscar = widget.bHabilitado && sEtiqueta.isEmpty;
    // ENTER se maneja con un atajo de teclado y NO con onFieldSubmitted: el campo es readOnly y, fuera de web/macOS, Flutter no crea conexión de texto para los campos readOnly, así que
    // la acción "done" del teclado nunca llega. Con el atajo, ENTER abre la búsqueda (campo vacío) o pasa el foco al campo siguiente (derecha o abajo).
    // onEditingComplete vacío: en web/macOS el campo readOnly sí tiene conexión de texto y el navegador manda la acción "done" al presionar ENTER; sin este callback, Flutter aplica su
    // acción por defecto (unfocus del campo) y el foco se perdía o quedaba desenfocado.
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.enter)       : () => _alEnterAsistido(oContexto, sClaveEtiqueta, bPuedeBuscar),
        const SingleActivator(LogicalKeyboardKey.numpadEnter) : () => _alEnterAsistido(oContexto, sClaveEtiqueta, bPuedeBuscar),
      },
      child: TextFormField(
        key               : ValueKey<String>('asistido_${widget.oCampo.sClave}_$sEtiqueta'),
        initialValue      : sEtiqueta,
        readOnly          : true,
        enabled           : widget.bHabilitado,
        focusNode         : oFoco,
        onEditingComplete : () {},
        style             : _estiloTexto(oContexto, ClaseGenEstilosTexto.textoCampo(oContexto)),
        onTap             : bPuedeBuscar ? () => _abrirBusquedaAsistida(oContexto, sClaveEtiqueta) : null,
        decoration      : _getDecoracion(oContexto,
                            sHint          : widget.oCampo.sHint ?? ClaseIdiomas.getTexto('campoPresioneEnter', widget.sIdioma),
                            oIconoDerecha  : (widget.bHabilitado && sEtiqueta.isNotEmpty) ? _construirBotonBorrarAsistido(sClaveEtiqueta) : null,
                            bReservarSufijo: widget.bHabilitado),
      ),
    );
  }

  /// ENTER sobre el campo asistido: con el campo vacío abre la búsqueda asistida; con un valor ya elegido pasa el foco al campo siguiente (regla UI/UX: derecha o abajo).
  void _alEnterAsistido(BuildContext oContexto, String sClaveEtiqueta, bool bPuedeBuscar) {
    if (bPuedeBuscar) {
      _abrirBusquedaAsistida(oContexto, sClaveEtiqueta);
      return;
    }
    _alEnterCampo();
  }

  Future<void> _abrirBusquedaAsistida(BuildContext oContexto, String sClaveEtiqueta) async {
    final Map<String, String>? oElegido = await _elegirOpcionAsistida(oContexto);
    if (!mounted || oElegido == null) return;
    if (widget.funcAlCambiarConClave != null) {
      widget.funcAlCambiarConClave!(widget.oCampo.sClave, oElegido['id'] ?? '');
      widget.funcAlCambiarConClave!(sClaveEtiqueta, oElegido['etiqueta'] ?? '');
    } else {
      widget.funcAlCambiar(oElegido['id'] ?? '');
    }
    // Foco al siguiente campo tras elegir (pedido del usuario), con la misma regla que ENTER/TAB (ver [funcAvanzarFocoComoTab]). La ventana ya terminó de cerrarse y el foco
    // volvió a este campo.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) funcAvanzarFocoComoTab(oFoco);
    });
  }

  /// Abre la búsqueda asistida del campo (funcBuscarAsistida) y devuelve la opción elegida (null si se canceló o si no hay nada que listar, en cuyo caso se muestra el aviso del campo:
  /// el de ClaseCampoAbm.funcMensajeSinOpciones con los valores actuales del formulario, si no ClaseCampoAbm.sMensajeSinOpciones y, si tampoco, "No se encontró ningún registro").
  /// Punto único de la apertura del diálogo: lo usan el campo asistido de solo lectura (_abrirBusquedaAsistida) y el asistido escribible (_alEnterAsistidoEscribible). Si el campo sabe
  /// dar de alta (ClaseCampoAbm.funcAgregarAsistida), la ventana abre aunque la lista venga vacía: es el caso en que más se necesita el botón Agregar (todavía no hay nada para elegir)
  /// y la propia ventana avisa "No se encontró ningún registro" en el lugar de la lista.
  Future<Map<String, String>?> _elegirOpcionAsistida(BuildContext oContexto) async {
    final List<Map<String, String>>? lstOpciones = await widget.oCampo.funcBuscarAsistida!.call(widget.mapValores);
    if (!mounted) return null;
    if (lstOpciones == null || (lstOpciones.isEmpty && widget.oCampo.funcAgregarAsistida == null)) {
      final String sMensaje = widget.oCampo.funcMensajeSinOpciones?.call(widget.mapValores)
          ?? widget.oCampo.sMensajeSinOpciones
          ?? ClaseIdiomas.getTexto('abmNoEncontrado', widget.sIdioma);
      _bVentanaAbierta = true;
      try {
        await funcMostrarInformacion(oContexto, widget.sIdioma, ClaseIdiomas.getTexto('aplicacion', widget.sIdioma), sMensaje);
      } finally {
        _bVentanaAbierta = false;
      }
      return null;
    }
    _bVentanaAbierta = true;
    try {
      // Si el campo sabe dar de alta (ClaseCampoAbm.funcAgregarAsistida), la búsqueda muestra el botón Agregar y devuelve la opción del registro grabado como elección.
      final Future<Map<String, String>?> Function()? funcAgregar = (widget.oCampo.funcAgregarAsistida == null)
          ? null
          : () => widget.oCampo.funcAgregarAsistida!.call(widget.mapValores);
      return await funcMostrarDialogoBuscarAsistido(
        oContexto,
        widget.sIdioma,
        widget.oCampo.sTituloBuscar ?? widget.oCampo.sEtiqueta,
        lstOpciones,
        funcAgregar      : funcAgregar,
        sEtiquetaAgregar : widget.oCampo.sEtiquetaAgregar,
      );
    } finally {
      _bVentanaAbierta = false;
    }
  }

  /// ENTER sobre el campo asistido escribible (ClaseCampoAbm.bAsistidaEscribible): con el campo VACÍO y habilitado abre la búsqueda asistida; con texto escrito (o con el campo
  /// deshabilitado) avanza el foco igual que TAB (regla 26 de 00_03_02_ABMs), igual que el resto de los campos. Al elegir una opción se escribe su id en el control, se guarda en
  /// sClave (funcAlCambiar) y el foco avanza al campo siguiente.
  Future<void> _alEnterAsistidoEscribible(BuildContext oContexto) async {
    if (!widget.bHabilitado || oControl.text.trim().isNotEmpty) {
      await _alEnterCampo();
      return;
    }
    final Map<String, String>? oElegido = await _elegirOpcionAsistida(oContexto);
    if (!mounted || oElegido == null) return;
    final String sElegido = oElegido['id'] ?? '';
    oControl.text = sElegido;
    widget.funcAlCambiar(sElegido);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) funcAvanzarFocoComoTab(oFoco);
    });
  }

  Widget _construirBotonBorrarAsistido(String sClaveEtiqueta) {
    return ExcludeFocus(
      excluding : true,
      child     : Tooltip(
        message: ClaseIdiomas.getTexto('borrarCampo', widget.sIdioma),
        child: GestureDetector(
          onTap: () {
            if (widget.funcAlCambiarConClave != null) {
              widget.funcAlCambiarConClave!(widget.oCampo.sClave, '');
              widget.funcAlCambiarConClave!(sClaveEtiqueta, '');
            } else {
              widget.funcAlCambiar('');
            }
          },
          behavior: HitTestBehavior.opaque,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Icon(Icons.close, size: 16),
          ),
        ),
      ),
    );
  }

  // ── Texto y número ──────────────────────────────────────────────────────

  Widget _construirTexto(BuildContext oContexto, {bool bNumero = false, bool bAsistidaEscribible = false}) {

    final String? sMascara = _getMascara();

    // Si hay máscara y cambió, re-aplicarla al valor actual. Solo texto:
    // el número se formatea al salir del campo (item 9).
    if (!bNumero && sMascara != null && sMascara != sMascaraActual) {
      sMascaraActual = sMascara;
      final String sDigitos = widget.sValor.replaceAll(RegExp(r'[^0-9]'), '');
      final String sConMascara = funcAplicarMascara(sDigitos, sMascara);
      if (sConMascara != widget.sValor) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            oControl.text = sConMascara;
            widget.funcAlCambiar(sConMascara);
          }
        });
      }
    }

    return TextField(
      controller      : oControl,
      enabled         : widget.bHabilitado,
      focusNode       : oFoco,
      style           : _estiloTexto(oContexto, ClaseGenEstilosTexto.textoCampo(oContexto)),
      textAlign       : bNumero ? TextAlign.right : TextAlign.left,
      keyboardType    : bNumero
          ? (widget.oCampo.bTieneDecimales
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.number)
          : (widget.oCampo.bSoloDigitos ? TextInputType.number : null),
      inputFormatters : _getFormateadores(bNumero),
      onChanged       : (String sValor) =>
          _alCambiarTexto(sValor, bConMascara: !bNumero),    // ← CAMBIO item 9
      onSubmitted     : (_) => bAsistidaEscribible           // ENTER: campo vacío → búsqueda asistida; con texto → siguiente campo (regla 26)
          ? _alEnterAsistidoEscribible(oContexto)
          : _alEnterCampo(),                                 // Enter → siguiente campo
      decoration      : _getDecoracion(
        oContexto,
        sHint          : widget.oCampo.sHint,
        oIconoDerecha  : _getMostrarBorrarCampo() ? _construirBotonBorrarCampo(bCompacto: true) : null,
        bReservarSufijo: widget.bHabilitado,
      ),
    );
  }

  List<TextInputFormatter>? _getFormateadores(bool bNumero) {
    if (!bNumero) {
      final String? sMascaraTexto = _getMascara();
      final List<TextInputFormatter> listFormatos = <TextInputFormatter>[
        if (widget.oCampo.bSoloDigitos)
          FilteringTextInputFormatter.digitsOnly,
        if (widget.oCampo.iAnchoCaracteres > 0)
          LengthLimitingTextInputFormatter(widget.oCampo.iAnchoCaracteres),
        // Máscara fija de texto (ej: '999-999-9999999'): se aplica al teclear, con la misma regla de BACKSPACE que la fecha y la hora (ver ClaseFormatoMascara).
        if (sMascaraTexto != null)
          ClaseFormatoMascara(sMascara: sMascaraTexto),
      ];
      return listFormatos.isEmpty ? null : listFormatos;
    }
    // Número: decimales o enteros. El límite de dígitos es el de la máscara
    // (el ancho visual incluye los separadores de miles).
    final String? sMascara = _getMascara();
    final int    iLimite   = (sMascara != null && !widget.oCampo.bTieneDecimales)
        ? sMascara.split('').where((String s) => s == '9').length
        : widget.oCampo.iAnchoCaracteres;
    return <TextInputFormatter>[
      if (widget.oCampo.bTieneDecimales)
        ClaseFormateadorImporte()
      else
        FilteringTextInputFormatter.digitsOnly,
      if (iLimite > 0)
        LengthLimitingTextInputFormatter(iLimite),
    ];
  }

  // ── Fecha ────────────────────────────────────────────────────────────────

  Widget _construirFecha(BuildContext oContexto) {
    return Row(
      children: <Widget>[
        Expanded(
          child: TextField(
            controller      : oControl,
            enabled         : widget.bHabilitado,
            focusNode       : oFoco,
            style           : _estiloTexto(oContexto, ClaseGenEstilosTexto.textoCampo(oContexto)),
            keyboardType    : TextInputType.datetime,
            // Máscara 99/99/9999 al teclear, con la regla de BACKSPACE que borra siempre un dígito (regla 28 de 00_03_01_ABMs).
            inputFormatters : <TextInputFormatter>[ClaseFormatoMascara(sMascara: _sMascaraFecha)],
            onChanged       : _alCambiarFecha,
            onSubmitted     : (_) => _alEnterCampo(),   // Enter completa y va al siguiente campo
            decoration      : _getDecoracion(oContexto, sHint: ClaseIdiomas.getTexto('hintFormatoFecha', widget.sIdioma)),
          ),
        ),
        const SizedBox(width: ClaseGenEspacios.dEspacio04),
        // ExcludeFocus: el picker queda fuera del orden de Tab/Enter (el foco pasa al siguiente campo); el clic y el táctil siguen funcionando.
        // Alto del campo (ClaseGenMedidasCampo): el botón conserva su ancho y no empuja la fila más alto que el control de al lado.
        ExcludeFocus(
          excluding : true,
          child     : SizedBox(
            height : ClaseGenMedidasCampo.getAltoCampo(oContexto),
            child  : IconButton(
              tooltip   : ClaseIdiomas.getTexto('campoElegirFecha', widget.sIdioma),
              icon      : const Icon(Icons.calendar_month),
              style     : IconButton.styleFrom(
                tapTargetSize : MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed : widget.bHabilitado
                  ? () async {
                      final DateTime? fElegida = await funcMostrarSelectorFecha(
                        oContexto,
                        widget.sIdioma,
                        funcParsearFecha(widget.sValor) ?? DateTime.now(),
                        DateTime(ClaseFechas.iAnoMinimo, 1, 1),
                        DateTime(
                          widget.oCampo.bVigencia
                              ? ClaseFechas.getAnoMaximoVigencia()
                              : ClaseFechas.getAnoMaximo(),
                          12, 31),
                      );
                      if (fElegida != null) {
                        final String sFecha = funcFormatearFecha(fElegida);
                        oControl.text = sFecha;
                        widget.funcAlCambiar(sFecha);
                      }
                    }
                  : null,
            ),
          ),
        ),
        if (_getMostrarBorrarCampo()) _construirBotonBorrarCampo(),
      ],
    );
  }

  // ── Hora ─────────────────────────────────────────────────────────────────

  Widget _construirHora(BuildContext oContexto) {
    return Row(
      children: <Widget>[
        Expanded(
          child: TextField(
            controller      : oControl,
            enabled         : widget.bHabilitado,
            focusNode       : oFoco,
            style           : _estiloTexto(oContexto, ClaseGenEstilosTexto.textoCampo(oContexto)),
            keyboardType    : TextInputType.datetime,
            // Máscara 99:99 al teclear, con la regla de BACKSPACE que borra siempre un dígito (regla 28 de 00_03_01_ABMs).
            inputFormatters : <TextInputFormatter>[ClaseFormatoMascara(sMascara: _sMascaraHora)],
            onChanged       : _alCambiarHora,
            onSubmitted     : (_) => _alEnterCampo(),   // Enter completa y va al siguiente campo
            decoration      : _getDecoracion(oContexto, sHint: ClaseIdiomas.getTexto('hintFormatoHora', widget.sIdioma)),
          ),
        ),
        const SizedBox(width: ClaseGenEspacios.dEspacio04),
        // ExcludeFocus: el picker queda fuera del orden de Tab/Enter (el foco
        // pasa al siguiente campo); el clic y el táctil siguen funcionando.
        // Alto del campo (ClaseGenMedidasCampo): el botón conserva su ancho y no empuja la fila más alto que el control de al lado.
        ExcludeFocus(
          excluding : true,
          child     : SizedBox(
            height : ClaseGenMedidasCampo.getAltoCampo(oContexto),
            child  : IconButton(
              tooltip   : ClaseIdiomas.getTexto('campoElegirHora', widget.sIdioma),
              icon      : const Icon(Icons.schedule),
              style     : IconButton.styleFrom(
                tapTargetSize : MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed : widget.bHabilitado
                  ? () async {
                      final int? iMinutos = await funcMostrarSelectorHora(
                        oContexto,
                        widget.sIdioma,
                        widget.sValor,
                      );
                      if (iMinutos != null) {
                        final String sHora = funcFormatearHora(iMinutos ~/ 60, iMinutos % 60);
                        oControl.text = sHora;
                        widget.funcAlCambiar(sHora);
                      }
                    }
                  : null,
            ),
          ),
        ),
        if (_getMostrarBorrarCampo()) _construirBotonBorrarCampo(),
      ],
    );
  }

  /// Normaliza la hora mientras se teclea: el valor interno siempre queda
  /// en formato hh:mm. El display solo se corrige cuando los minutos ya
  /// tienen 2 dígitos (hora completa), para no interrumpir al usuario.
  void _alCambiarHora(String sValor) {
    // Máscara 99:99: el usuario teclea solo dígitos y los dos puntos se
    // insertan solos (spec 00_00_03).
    final String sDigitos = sValor.replaceAll(RegExp(r'[^0-9]'), '');
    String sHora = funcAplicarMascara(sDigitos, _sMascaraHora);
    // Normaliza solo con los 4 dígitos escritos: mientras tanto '16:3' se
    // deja como está para poder seguir tecleando (1630 → 16:30). Con menos
    // dígitos la completación ocurre al perder el foco (_completarHora).
    if (sDigitos.length >= 4) {
      final int? iMinutos = funcParsearHora(sHora);
      if (iMinutos != null) {
        sHora = funcFormatearHora(iMinutos ~/ 60, iMinutos % 60);
      }
    }
    if (sHora != oControl.text) {
      oControl.value = TextEditingValue(
        text      : sHora,
        selection : TextSelection.collapsed(offset: sHora.length),
      );
    }
    widget.funcAlCambiar(sHora);
    // Con los 4 dígitos escritos se valida la hora (1630 → 16:30 o error).
    if (sDigitos.length >= 4) _validarFechaHora();
  }

  // ── Lista (dropdown) ─────────────────────────────────────────────────────

  /// Elige un valor del combo: por el propio dropdown o por la letra pulsada (regla 35 de 00_03_01_ABMs, ClaseComboPorLetra). El foco avanza solo al elegir una opción de la lista
  /// desplegada (clic o ENTER dentro del menú); la letra pulsada NO mueve el foco (se pueden pulsar varias letras seguidas hasta ENTER, TAB, SHIFT+TAB o un clic en otro campo).
  void _elegirDeLista(String sNuevo, {required bool bAvanzarFoco}) {
    // Aviso del campo al elegir una opción (funcAlElegirLista): por aquí solo entra la elección del USUARIO (clic o ENTER dentro del menú, o la letra pulsada), nunca la carga
    // de un registro; recibe el valor que mostraba el campo (widget.sValor), el elegido y los valores actuales del formulario.
    widget.oCampo.funcAlElegirLista?.call(widget.sValor, sNuevo, widget.mapValores);
    widget.funcAlCambiar(sNuevo);
    if (!bAvanzarFoco) return;
    // Al elegir del dropdown, el foco vuelve a este campo. Esperar un
    // frame (para que el dropdown termine de cerrarse) y avanzar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      oFoco.requestFocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) oFoco.nextFocus();
      });
    });
  }

  Widget _construirLista(BuildContext oContexto) {
    final List<String> listOpciones = widget.oCampo.listOpciones ?? <String>[];
    final List<String> listValores  = widget.oCampo.listValores  ?? listOpciones;
    return ClaseComboPorLetra(
      bHabilitado  : widget.bHabilitado,
      funcAlElegir : (String sValor) => _elegirDeLista(sValor, bAvanzarFoco: false),   // la letra NO mueve el foco (regla 35)
      funcAlEnter  : () => funcAvanzarFocoComoTab(oFoco),                              // ENTER = TAB (regla 26)
      listOpciones : listOpciones,
      listValores  : listValores,
      oCombo       : DropdownButtonFormField<String> (
        key          : ValueKey<String> ('${widget.oCampo.sClave}_${widget.sValor}'),
        initialValue : listValores.contains(widget.sValor) ? widget.sValor : null,
        isExpanded   : true,
        isDense      : true,
        iconSize     : 20,
        focusNode    : oFoco,
        style        : _estiloTexto(oContexto, ClaseGenEstilosTexto.textoCampo(oContexto)),
        decoration   : _getDecoracion(oContexto, bLista: true),
        items: <DropdownMenuItem<String>>[
          for (int i = 0; i < listOpciones.length; i++)
            DropdownMenuItem<String>(
              value : listValores[i],
              child : Text(listOpciones[i],
                  style: _estiloTexto(oContexto, ClaseGenEstilosTexto.textoCampo(oContexto))),
            ),
        ],
        onChanged: widget.bHabilitado
            ? (String? sNuevo) {
                if (sNuevo == null) return;
                _elegirDeLista(sNuevo, bAvanzarFoco: true);
              }
            : null,
      ),
    );

  }

  // ── Casillas (checkboxes múltiples) ──────────────────────────────────────
  // Varios valores seleccionados se guardan separados por comas, en el orden
  // de listValores (ej: 'FAC,NCR'). Un valor vacío = ninguna casilla marcada.

  Widget _construirCasillas(BuildContext oContexto) {
    final List<String> listOpciones = widget.oCampo.listOpciones ?? <String>[];
    final List<String> listValores  = widget.oCampo.listValores  ?? listOpciones;
    final List<String> listMarcados = widget.sValor.trim().isEmpty
        ? <String>[]
        : widget.sValor.trim().split(',');
    return Wrap(
      spacing    : ClaseGenEspacios.dEspacio16,
      runSpacing : ClaseGenEspacios.dEspacio04,
      children: <Widget>[
        for (int i = 0; i < listOpciones.length; i++)
          Row(
            mainAxisSize : MainAxisSize.min,
            children     : <Widget>[
              Checkbox(
                value    : listMarcados.contains(listValores[i]),
                // Sin área táctil forzada de 48 px: la fila de casillas queda
                // del alto de su texto y la separación visible es la misma.
                materialTapTargetSize : MaterialTapTargetSize.shrinkWrap,
                onChanged: widget.bHabilitado
                    ? (bool? bMarcado) {
                        final Set<String> setNuevos = listMarcados.toSet();
                        if (bMarcado == true) {
                          setNuevos.add(listValores[i]);
                        } else {
                          setNuevos.remove(listValores[i]);
                        }
                        widget.funcAlCambiar(listValores
                            .where((String s) => setNuevos.contains(s))
                            .join(','));
                      }
                    : null,
              ),
              Text(listOpciones[i], style: ClaseGenEstilosTexto.normalMediano(oContexto)),
            ],
          ),
      ],
    );
  }

  // ── Comentario (textarea) ────────────────────────────────────────────────

  Widget _construirComentario(BuildContext oContexto) {
    return Column(
      crossAxisAlignment : CrossAxisAlignment.stretch,
      children: <Widget>[
        // ← CAMBIO item 5: contador de caracteres a la derecha, en la misma
        //   fila que la etiqueta (con la etiqueta arriba, el contador se
        //   muestra en esa fila y no acá).
        if (!widget.bEtiquetaArriba && widget.oCampo.iMaxComentario > 0)
          Padding(
            padding : const EdgeInsets.only(
              top   : ClaseGenEspacios.dEspacio14,
              right : ClaseGenEspacios.dEspacio04,
            ),
            child : _construirContador(oContexto),
          ),
        TextField(
          controller      : oControl,
          enabled         : widget.bHabilitado,
          focusNode       : oFoco,
          maxLines        : 3,
          style           : _estiloTexto(oContexto, ClaseGenEstilosTexto.textoCampo(oContexto)),          
          // El comentario respeta iMaxComentario (antes solo lo mostraba).
          inputFormatters : (widget.oCampo.iMaxComentario > 0)
              ? <TextInputFormatter>[
                  LengthLimitingTextInputFormatter(widget.oCampo.iMaxComentario),
                ]
              : null,
          onChanged       : (String sValor) => _alCambiarTexto(sValor, bConMascara: false),
          decoration      : _getDecoracion(oContexto, sHint: widget.oCampo.sHint),
        ),
      ],
    );
  }

  /// Contador de caracteres del campo Comentarios ('27/500'); vacío si el
  /// campo no tiene máximo.
  Widget _construirContador(BuildContext oContexto) {
    if (widget.oCampo.iMaxComentario <= 0) return const SizedBox.shrink();
    return Text(
      '${widget.sValor.length}/${widget.oCampo.iMaxComentario}',
      textAlign : TextAlign.right,
      style     : ClaseGenEstilosTexto.normalChico(oContexto),
    );
  }

  // ── Lógico (switch Sí/No) ────────────────────────────────────────────────

  Widget _construirLogico(BuildContext oContexto) {
    final bool bActivo = widget.sValor == ClaseSiNo.si;
    return Row(
      children: <Widget>[
        Switch(
          value    : bActivo,
          materialTapTargetSize : MaterialTapTargetSize.shrinkWrap,
          onChanged: widget.bHabilitado
              ? (bool bNuevo) => widget.funcAlCambiar(bNuevo ? ClaseSiNo.si : ClaseSiNo.no)
              : null,
        ),
        const SizedBox(width: ClaseGenEspacios.dEspacio08),
        Text(
          bActivo
              ? ClaseIdiomas.getTexto('si', widget.sIdioma)
              : ClaseIdiomas.getTexto('no', widget.sIdioma),
          style : ClaseGenEstilosTexto.normalMediano(oContexto),
        ),
      ],
    );
  }

}
