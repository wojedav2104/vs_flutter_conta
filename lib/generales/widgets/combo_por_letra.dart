import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../varios/lista_letra.dart';

/// Teclado de un combo (regla 35 de 00_03_01_ABMs): con el foco en un campo de tipo lista (EnumTipoCampoAbm.lista) se atienden tres teclas: ENTER, flecha abajo y las letras.
/// Punto único del comportamiento: lo usan el campo de formulario (lib/generales/widgets/campo_formulario.dart, _construirLista) y las celdas de lista de la grilla de detalles
/// (lib/generales/widgets/grilla_detalles.dart, ClaseCeldaLista).
///
/// - ENTER (y ENTER del teclado numérico): AVANZA el foco al campo siguiente igual que TAB (regla 26 de 00_03_02_ABMs). Nunca abre la lista: se devuelve atendida antes de que
///   llegue al ActivateIntent del DropdownButton, que es quien la abría. El que llama pasa funcAlEnter (funcAvanzarFocoComoTab con el focusNode del campo).
/// - Flecha abajo: DESPLIEGA la lista, igual que un clic en el combo (se invoca la acción de activación del propio DropdownButton).
/// - Una letra: ELIGE la opción que empieza con esa letra y la muestra en el campo, sin abrir la lista y SIN mover el foco (se pueden pulsar varias letras seguidas hasta
///   salir del campo con ENTER, TAB, SHIFT+TAB o un clic en otro campo). Con UNA sola candidata (ej. "Sí"/"No", "Local"/"Exterior") la elige; con VARIAS (ej. "Factura
///   Contado"/"Factura Crédito" o "Directo"/"Directo Exportación"/"Directo Importación") elige la primera y repetir la MISMA letra dentro de fEsperaCiclo va recorriendo las
///   demás con vuelta al principio. Otra letra, o la misma después de la ventana, arranca el ciclo de nuevo por la primera candidata.
///
/// Elegir una opción de la lista desplegada (clic o ENTER dentro de la lista) es el camino del propio dropdown (su onChanged): ahí sí lo decide el que llama si el foco avanza.
///
/// El envoltorio es un Focus que NO toma foco ni entra en el orden del Tab: los Focus ANCESTROS del foco primario reciben las teclas (el combo conserva su propio focusNode), así que no
/// cambia el layout ni el desplazamiento del foco. Se ignoran: el combo deshabilitado, la tecla mantenida (KeyRepeatEvent) y su suelte (KeyUpEvent), las teclas con Ctrl/Alt/Meta
/// (copiar y pegar siguen funcionando), los caracteres que no son letras, las letras sin ninguna opción que empiece así y la flecha abajo de un combo sin opciones (el resto de los
/// atajos sigue funcionando).
class ClaseComboPorLetra extends StatefulWidget {
  const ClaseComboPorLetra({
    super.key,
    required this.bHabilitado,
    required this.funcAlElegir,
    required this.funcAlEnter,
    required this.listOpciones,
    required this.listValores,
    required this.oCombo,
  });

  /// Ventana del ciclo (f de tiempo): repetir la misma letra dentro de este tiempo recorre las opciones candidatas; pasado ese tiempo el ciclo vuelve a empezar por la primera.
  static const Duration fEsperaCiclo = Duration(seconds: 1);

  /// Con el combo deshabilitado (modo consulta, bSiempreDeshabilitado, sin permiso de edición) no se atiende ninguna tecla.
  final bool bHabilitado;

  /// Recibe el valor elegido con la letra pulsada: el foco NO se mueve (el usuario sigue pulsando letras hasta ENTER, TAB, SHIFT+TAB o un clic en otro campo).
  final void Function(String sValor) funcAlElegir;

  /// ENTER con el foco en el combo: el que llama avanza el foco igual que TAB (funcAvanzarFocoComoTab de lib/generales/widgets/campo_formulario.dart).
  final VoidCallback funcAlEnter;

  /// Textos visibles de las opciones, en el orden de la lista: se compara la letra inicial de cada uno.
  final List<String> listOpciones;

  /// Valores internos que se guardan, en el mismo orden que listOpciones.
  final List<String> listValores;

  /// El combo ya construido (DropdownButtonFormField o DropdownButton).
  final Widget oCombo;

  @override
  State<ClaseComboPorLetra> createState() => _ClaseEstadoComboPorLetra();

}


class _ClaseEstadoComboPorLetra extends State<ClaseComboPorLetra> {

  String _sUltimaLetra = '';
  int _iUltimoCandidato = -1;
  DateTime _fUltimaPulsacion = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  Widget build(BuildContext oContexto) {
    return Focus(
      canRequestFocus : false,
      skipTraversal   : true,
      onKeyEvent      : _alPresionarTecla,
      child           : widget.oCombo,
    );
  }

  /// Atiende las teclas con el foco en el combo: ENTER avanza el foco como TAB (regla 26 de 00_03_02_ABMs), la flecha abajo despliega la lista y una letra elige su candidata
  /// (funcAlElegir) sin mover el foco. Devuelve handled cuando atendió la tecla.
  KeyEventResult _alPresionarTecla(FocusNode oNodo, KeyEvent oEvento) {
    if (!widget.bHabilitado) return KeyEventResult.ignored;
    if (oEvento is! KeyDownEvent) return KeyEventResult.ignored;      // la tecla mantenida (KeyRepeatEvent) y su suelte (KeyUpEvent) no eligen ni ciclan
    final HardwareKeyboard oTeclado = HardwareKeyboard.instance;
    if (oTeclado.isControlPressed || oTeclado.isAltPressed || oTeclado.isMetaPressed) return KeyEventResult.ignored;
    final LogicalKeyboardKey oTecla = oEvento.logicalKey;
    if (oTecla == LogicalKeyboardKey.enter || oTecla == LogicalKeyboardKey.numpadEnter) {
      widget.funcAlEnter();                                         // ENTER = TAB: devuelto handled, no llega al ActivateIntent del DropdownButton, que abriría la lista
      return KeyEventResult.handled;
    }
    if (oTecla == LogicalKeyboardKey.arrowDown) return _abrirLista();
    final String? sLetra = ClaseListaLetra.getLetra(oEvento.character ?? '');
    if (sLetra == null) return KeyEventResult.ignored;
    final List<int> listCandidatos = ClaseListaLetra.getIndicesPorLetra(widget.listOpciones, sLetra);
    if (listCandidatos.isEmpty) return KeyEventResult.ignored;

    final DateTime fAhora = DateTime.now();
    final bool bMismoCiclo = sLetra == _sUltimaLetra && fAhora.difference(_fUltimaPulsacion) <= ClaseComboPorLetra.fEsperaCiclo;
    final int iDestino = (bMismoCiclo ? ClaseListaLetra.getSiguienteCandidato(listCandidatos, _iUltimoCandidato) : null) ?? listCandidatos.first;
    _sUltimaLetra = sLetra;
    _iUltimoCandidato = iDestino;
    _fUltimaPulsacion = fAhora;
    if (iDestino < widget.listValores.length) widget.funcAlElegir(widget.listValores[iDestino]);
    return KeyEventResult.handled;
  }

  /// Despliega la lista con la flecha abajo, igual que un clic en el combo: invoca la acción de activación (ActivateIntent) del propio DropdownButton, que vive en el Actions que
  /// envuelve a su Focus (el foco primario). Devuelve handled para que la flecha abajo no se convierta en DirectionalFocusIntent y el foco no se vaya al campo de abajo. Si el combo
  /// no tiene opciones o no hay acción de activación, la tecla sigue su camino.
  KeyEventResult _abrirLista() {
    if (widget.listValores.isEmpty) return KeyEventResult.ignored;
    final BuildContext? oContexto = FocusManager.instance.primaryFocus?.context;
    if (oContexto == null) return KeyEventResult.ignored;
    if (Actions.maybeFind<ActivateIntent>(oContexto) == null) return KeyEventResult.ignored;
    Actions.maybeInvoke(oContexto, const ActivateIntent());
    return KeyEventResult.handled;
  }

}
