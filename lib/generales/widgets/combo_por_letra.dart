import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../varios/lista_letra.dart';

/// Selección por letra en un combo (regla 35 de 00_03_01_ABMs): con el foco en el campo de tipo lista, pulsar una letra elige la opción que empieza con esa letra, sin abrir la lista.
/// Punto único del comportamiento: lo usan el campo de formulario (lib/generales/widgets/campo_formulario.dart, _construirLista) y las celdas de lista de la grilla de detalles
/// (lib/generales/widgets/grilla_detalles.dart).
///
/// - Letra con UNA sola opción candidata (ej. "Sí"/"No", "Local"/"Exterior"): se elige esa opción y el foco avanza al campo siguiente (funcAlElegir recibe bAvanzarFoco: true).
/// - Letra con VARIAS opciones candidatas (ej. "Factura Contado"/"Factura Crédito" o "Directo"/"Directo Exportación"/"Directo Importación"): se elige la primera y el foco se queda en el
///   combo; repetir la MISMA letra dentro de fEsperaCiclo va recorriendo las demás con vuelta al principio. Otra letra, o la misma después de la ventana, arranca el ciclo de nuevo por la
///   primera candidata. El foco avanza recién con TAB (ENTER abre la lista como siempre).
///
/// El envoltorio es un Focus que NO toma foco ni entra en el orden del Tab: los Focus ANCESTROS del foco primario reciben las teclas (el combo conserva su propio focusNode), así que no
/// cambia el layout ni el desplazamiento del foco. Se ignoran: el combo deshabilitado, la tecla mantenida (KeyRepeatEvent) y su suelte (KeyUpEvent), las letras con Ctrl/Alt/Meta (copiar
/// y pegar siguen funcionando), los caracteres que no son letras y las letras sin ninguna opción que empiece así (el resto de los atajos sigue funcionando).
class ClaseComboPorLetra extends StatefulWidget {
  const ClaseComboPorLetra({
    super.key,
    required this.bHabilitado,
    required this.funcAlElegir,
    required this.listOpciones,
    required this.listValores,
    required this.oCombo,
  });

  /// Ventana del ciclo (f de tiempo): repetir la misma letra dentro de este tiempo recorre las opciones candidatas; pasado ese tiempo el ciclo vuelve a empezar por la primera.
  static const Duration fEsperaCiclo = Duration(seconds: 1);

  /// Con el combo deshabilitado (modo consulta, bSiempreDeshabilitado, sin permiso de edición) no se atiende ninguna letra.
  final bool bHabilitado;

  /// Recibe el valor elegido y si el foco debe avanzar: true solo cuando la letra identificaba a una sola opción (al recorrer con la misma letra el foco se queda en el combo).
  final void Function(String sValor, bool bAvanzarFoco) funcAlElegir;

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

  /// Atiende la letra pulsada con el foco en el combo: elige la candidata (primera o la que sigue en el ciclo) y avisa con funcAlElegir. Devuelve handled solo cuando eligió algo.
  KeyEventResult _alPresionarTecla(FocusNode oNodo, KeyEvent oEvento) {
    if (!widget.bHabilitado) return KeyEventResult.ignored;
    if (oEvento is! KeyDownEvent) return KeyEventResult.ignored;      // la tecla mantenida (KeyRepeatEvent) y su suelte (KeyUpEvent) no eligen ni ciclan
    final HardwareKeyboard oTeclado = HardwareKeyboard.instance;
    if (oTeclado.isControlPressed || oTeclado.isAltPressed || oTeclado.isMetaPressed) return KeyEventResult.ignored;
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
    if (iDestino < widget.listValores.length) widget.funcAlElegir(widget.listValores[iDestino], listCandidatos.length == 1);
    return KeyEventResult.handled;
  }

}
