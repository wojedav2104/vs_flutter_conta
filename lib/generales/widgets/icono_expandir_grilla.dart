import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Icono del botón que expande/contrae la grilla lateral (regla 31 de 00_03_02_ABMs): dos flechas sobre la diagonal, con las puntas hacia afuera cuando la grilla está en su
/// ancho mínimo (la acción del botón es agrandarla) y hacia adentro cuando está maximizada (la acción es achicarla).
///
/// Se dibuja con CustomPaint y NO con el font de iconos: el font recortado de cada compilación web (MaterialIcons-Regular.otf, con el mismo nombre de archivo en todas) puede
/// quedar cacheado en el navegador o no reemplazarse al desplegar, y los glifos nuevos salían en blanco (el botón existía, con su tooltip, pero sin dibujo). Dibujado, el icono
/// se ve siempre. Toma el tamaño y el color del IconTheme que le pone el IconButton, así respeta el color de habilitado/deshabilitado y el escalado de texto del sistema.
class ClaseIconoExpandirGrilla extends StatelessWidget {

  const ClaseIconoExpandirGrilla({
    super.key,
    required this.bExpandida,
    this.dTamano,
    this.oColor,
  });

  /// true si la grilla está maximizada: el icono muestra las flechas hacia adentro (la acción del botón es contraerla).
  final bool bExpandida;

  /// Tamaño del icono en píxeles; si es null se usa el del IconTheme escalado por el texto del sistema, igual que el widget Icon.
  final double? dTamano;

  /// Color del trazo; si es null se usa el del IconTheme (o onSurfaceVariant del tema).
  final Color? oColor;

  @override
  Widget build(BuildContext oContexto) {
    final IconThemeData oTemaIcono   = IconTheme.of(oContexto);
    final double        dTamanoIcono = dTamano ?? MediaQuery.textScalerOf(oContexto).scale(oTemaIcono.size ?? 24.0);
    final Color         oColorIcono  = oColor ?? oTemaIcono.color ?? Theme.of(oContexto).colorScheme.onSurfaceVariant;
    return SizedBox(
      width  : dTamanoIcono,
      height : dTamanoIcono,
      child  : CustomPaint(
        painter : ClasePintorIconoExpandirGrilla(
          bExpandida : bExpandida,
          dTamano    : dTamanoIcono,
          oColor     : oColorIcono,
        ),
      ),
    );
  }

}


/// Pinta el icono de ClaseIconoExpandirGrilla: dos flechas sobre la misma diagonal (abajo-izquierda ↔ arriba-derecha), cada una con su punta de flecha (dos brazos a 45°).
/// Con bExpandida en false las puntas quedan en los extremos exteriores (agrandar); con bExpandida en true las puntas miran al centro (achicar). Las dos flechas no se tocan: queda
/// un hueco en el centro que deja ver que son dos.
class ClasePintorIconoExpandirGrilla extends CustomPainter {

  ClasePintorIconoExpandirGrilla({
    required this.bExpandida,
    required this.dTamano,
    required this.oColor,
  });

  /// true si la grilla está maximizada: las puntas de las flechas miran al centro.
  final bool   bExpandida;
  final double dTamano;
  final Color  oColor;

  /// Largo de cada flecha, medido desde el centro del icono hacia su esquina (fracción del tamaño).
  static const double _dLargo = 0.44;

  /// Distancia del centro del icono al extremo interior de cada flecha (fracción del tamaño): el hueco central.
  static const double _dHueco = 0.10;

  /// Brazo de la punta de flecha, a 45° respecto del eje (fracción del tamaño).
  static const double _dBrazo = 0.12;

  /// Grosor del trazo (fracción del tamaño).
  static const double _dTrazo = 0.085;

  @override
  void paint(Canvas oCanvas, Size oTamano) {
    final double dLado = math.min(oTamano.width, oTamano.height);
    if (dLado <= 0) return;
    final Paint oPincel = Paint()
      ..color       = oColor
      ..style       = PaintingStyle.stroke
      ..strokeWidth = dLado * _dTrazo
      ..strokeCap   = StrokeCap.round;
    // Dirección de la diagonal hacia arriba y a la derecha (en pantalla la Y crece hacia abajo).
    final Offset oDiagonal = Offset(1, -1) / math.sqrt2;
    _dibujarFlecha(oCanvas, oPincel, oTamano, oDiagonal);
    _dibujarFlecha(oCanvas, oPincel, oTamano, -oDiagonal);
  }

  /// Dibuja una flecha sobre el eje que pasa por el centro del icono con dirección oDireccion: el extremo exterior queda a _dLargo del centro y el interior a _dHueco. La punta
  /// de flecha va en el extremo exterior al expandir y en el interior al contraer.
  void _dibujarFlecha(Canvas oCanvas, Paint oPincel, Size oTamano, Offset oDireccion) {
    final double dLado     = math.min(oTamano.width, oTamano.height);
    final Offset oCentro   = Offset(oTamano.width / 2, oTamano.height / 2);
    final Offset oExterior = oCentro + oDireccion * (dLado * _dLargo);
    final Offset oInterior = oCentro + oDireccion * (dLado * _dHueco);
    final Offset oPunta    = bExpandida ? oInterior : oExterior;
    final Offset oCola     = bExpandida ? oExterior : oInterior;
    final Offset oEje      = oPunta - oCola;
    if (oEje.distance == 0) return;
    final Offset oRecorrido     = oEje / oEje.distance;
    final Offset oPerpendicular = Offset(-oRecorrido.dy, oRecorrido.dx);
    final double dBrazo         = dLado * _dBrazo;
    oCanvas.drawLine(oCola, oPunta, oPincel);
    oCanvas.drawLine(oPunta, oPunta - oRecorrido * dBrazo + oPerpendicular * dBrazo, oPincel);
    oCanvas.drawLine(oPunta, oPunta - oRecorrido * dBrazo - oPerpendicular * dBrazo, oPincel);
  }

  @override
  bool shouldRepaint(covariant ClasePintorIconoExpandirGrilla oAnterior) {
    return oAnterior.bExpandida != bExpandida || oAnterior.dTamano != dTamano || oAnterior.oColor != oColor;
  }

}
