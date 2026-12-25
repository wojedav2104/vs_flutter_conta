import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'estilos_textos.dart';


/// Medidas verticales de los campos de los formularios ABM y de las celdas y acciones de la grilla de detalles.
///
/// Único punto de cambio del ALTO de los controles de entrada: todos los campos de una línea (texto, número, fecha, hora, lista y asistido) miden lo
/// mismo, y las celdas y los botones de acción de la grilla de detalles usan la misma medida. El alto acompaña a la escala de la ventana
/// (ClaseGenLayout.dEscala) y al modo texto grande (ClaseGenEstilosTexto.dFactorTexto) en la misma proporción que el texto, así el texto nunca queda
/// recortado.
///
/// Cómo lo calcula Material: alto = contentPadding.top + alto del texto + contentPadding.bottom + visualDensity.baseSizeAdjustment.dy (los combos
/// con isDense tienen un piso de contenido: _kDenseButtonHeight = 24). Para clavar el alto total se miden con un TextPainter el texto del campo
/// (ClaseGenEstilosTexto.textoCampo combinado con el cuerpo de letra del tema, como lo hace el TextField) y la etiqueta
/// (ClaseGenEstilosTexto.etiquetaCampo con el DefaultTextStyle del formulario), y se reparte el resto en el relleno de arriba y abajo. Cuando el alto
/// pedido no alcanza para el piso del combo (ventanas angostas o texto grande), el relleno baja hasta dRespiroMinimoCampo y el campo crece lo justo
/// para que la lista no se recorte.
abstract final class ClaseGenMedidasCampo {

  /// Alto de un campo de una línea a escala 100% y texto normal (1920 px de ancho): 34 px.
  static const double dAltoCampoBase       = 34.0;

  /// Piso base del contenido de un combo con isDense (_kDenseButtonHeight de Material: 24 px). El piso real es el mayor entre este valor, el icono del
  /// combo y la letra escalada con la altura de línea del tema.
  static const double dAltoContenidoLista  = 24.0;

  /// Hueco horizontal del icono de la lupa (prefixIcon) de los buscadores: 44 px, el que ya ocupaba (48 del mínimo táctil menos el ajuste de
  /// densidad compacta de escritorio). Solo se acorta el alto, para que la lupa no empuje el campo por encima de getAltoCampo.
  static const double dAnchoIconoIzquierdo = 44.0;

  /// Respiro mínimo arriba y abajo cuando manda el piso del combo (ventanas angostas o texto grande): 2 px por lado.
  static const double dRespiroMinimoCampo  =  2.0;

  /// Tamaño de letra de ClaseGenEstilosTexto.textoCampo a escala 100% y texto normal: referencia con la que dAltoCampoBase se lleva a la escala y
  /// al modo texto grande vigentes (la misma proporción que el texto).
  static const double dTamanoTextoBase     = 14.0;

  // ── Medidas calculadas: se recalculan solo si cambia el texto, la escala del sistema o la densidad del tema ──

  static _ClaseMedidasCampo? _oMedidas;

  /// Alto total de un campo de una línea con el texto vigente (34 px a escala 100%).
  static double getAltoCampo(BuildContext oContexto) => _getMedidas(oContexto).dAlto;

  /// Restricciones del icono de la izquierda de un buscador (lupa): el ancho del hueco de siempre y el alto del campo.
  static BoxConstraints getRestriccionesIconoIzquierdo(BuildContext oContexto) => BoxConstraints(
    minWidth : dAnchoIconoIzquierdo,
    maxHeight: getAltoCampo(oContexto),
  );

  /// Relleno de arriba y de abajo de los combos (campos de lista): descuenta el piso de contenido del combo (dAltoContenidoLista).
  static double getRellenoVerticalLista(BuildContext oContexto) => _getMedidas(oContexto).dRellenoLista;

  /// Relleno de arriba y de abajo de un campo con un estilo de texto propio (ej: el buscador de la grilla de registros, que usa la letra chica): reparte lo
  /// que falta para llegar a getAltoCampo, midiendo el estilo efectivo (el del campo combinado con el cuerpo de letra del tema, como lo hace el TextField).
  /// La medición es liviana (dos glifos) y no se cachea: cada campo trae su propio estilo.
  static double getRellenoVerticalEstilo(BuildContext oContexto, TextStyle oEstilo) {
    final _ClaseMedidasCampo oMedidas = _getMedidas(oContexto);
    final TextStyle oEstiloEfectivo = (Theme.of(oContexto).textTheme.bodyLarge ?? const TextStyle()).merge(oEstilo);
    final double dLinea = _medirTexto(oEstiloEfectivo, MediaQuery.textScalerOf(oContexto)).dLinea;
    return _noNegativo((oMedidas.dAlto - dLinea - oMedidas.dAjusteDensidad) / 2);
  }

  /// Relleno de arriba y de abajo de los campos de texto, número, fecha, hora y asistido: lo que falta para llegar a getAltoCampo.
  static double getRellenoVerticalTexto(BuildContext oContexto) => _getMedidas(oContexto).dRellenoTexto;

  /// Distancia desde el borde superior del campo hasta la primera línea de la etiqueta de la izquierda: deja la línea base de la etiqueta a la altura
  /// de la línea base del texto del campo (cada línea arranca en su línea base, no en el borde de su caja).
  static double getRellenoSuperiorEtiqueta(BuildContext oContexto) => _getMedidas(oContexto).dMargenEtiqueta;

  static _ClaseMedidasCampo _getMedidas(BuildContext oContexto) {
    final ThemeData oTema = Theme.of(oContexto);
    // Estilo EFECTIVO del texto del campo: Material le agrega el cuerpo de letra del tema (bodyLarge) al estilo del campo, y ese cuerpo trae su propia
    // altura de línea (height). La etiqueta, además, hereda el DefaultTextStyle del formulario. Medir el estilo ya combinado es lo único que da el alto
    // exacto: el estilo suelto no trae height y daría una línea más baja que la que se dibuja.
    final TextStyle  oEstiloTexto    = (oTema.textTheme.bodyLarge ?? const TextStyle()).merge(ClaseGenEstilosTexto.textoCampo(oContexto));
    final TextStyle  oEstiloEtiqueta = DefaultTextStyle.of(oContexto).style.merge(ClaseGenEstilosTexto.etiquetaCampo(oContexto));
    final double     dTamanoTexto    = oEstiloTexto.fontSize ?? dTamanoTextoBase;
    final TextScaler oTextoScaler    = MediaQuery.textScalerOf(oContexto);
    // El ajuste de densidad del tema (compacta en escritorio, estándar en móvil) lo sigue sumando Material: se descuenta del relleno.
    final double dAjuste = oTema.visualDensity.baseSizeAdjustment.dy;

    final _ClaseMedidasCampo? oCache = _oMedidas;
    if (oCache != null
        && oCache.dAjusteDensidad == dAjuste
        && oCache.dTextoScaler     == oTextoScaler.scale(1.0)
        && oCache.oEstiloEtiqueta  == oEstiloEtiqueta
        && oCache.oEstiloTexto     == oEstiloTexto) {
      return oCache;
    }

    // Medición real del texto y de la etiqueta: alto de la línea y distancia del borde superior a la línea base.
    final _ClaseMedidasTexto oTexto    = _medirTexto(oEstiloTexto, oTextoScaler);
    final _ClaseMedidasTexto oEtiqueta = _medirTexto(oEstiloEtiqueta, oTextoScaler);

    // Piso del contenido de un combo con isDense: el mayor entre la letra escalada con la altura de línea del tema (el combo usa la de titleMedium cuando su
    // estilo no la trae), el icono (20/24) y 24 (_kDenseButtonHeight de Material).
    final double dLineaTema = oTema.textTheme.titleMedium?.height ?? 1.0;
    final double dAltoLista = math.max(dAltoContenidoLista, oTextoScaler.scale(dTamanoTexto * dLineaTema));

    // Alto pedido: la proporción de dAltoCampoBase llevada al texto vigente, pero nunca menos que el piso del combo más el respiro mínimo.
    final double dAltoProporcional = dAltoCampoBase / dTamanoTextoBase * dTamanoTexto;
    final double dAltoMinimo       = math.max(oTexto.dLinea, dAltoLista);
    final double dAlto = (dAltoProporcional > dAltoMinimo + dRespiroMinimoCampo * 2)
        ? dAltoProporcional
        : dAltoMinimo + dRespiroMinimoCampo * 2;

    final double dRellenoTexto = _noNegativo((dAlto - oTexto.dLinea - dAjuste) / 2);
    final double dRellenoLista = _noNegativo((dAlto - dAltoLista - dAjuste) / 2);
    // La etiqueta arranca en el borde del campo y su texto se centra en la altura: se descuenta la diferencia de línea base con el texto del campo.
    final double dMargenEtiqueta = _noNegativo((dAlto - oTexto.dLinea) / 2 + oTexto.dLineaBase - oEtiqueta.dLineaBase);

    _oMedidas = _ClaseMedidasCampo(
      dAjusteDensidad : dAjuste,
      dAlto           : dAlto,
      dMargenEtiqueta : dMargenEtiqueta,
      dRellenoLista   : dRellenoLista,
      dRellenoTexto   : dRellenoTexto,
      dTextoScaler    : oTextoScaler.scale(1.0),
      oEstiloEtiqueta : oEstiloEtiqueta,
      oEstiloTexto    : oEstiloTexto,
    );
    return _oMedidas!;
  }

  /// Alto de la línea y distancia del borde superior a la línea base de un estilo ('Ag' alcanza: tiene ascendente y descendente).
  static _ClaseMedidasTexto _medirTexto(TextStyle oEstilo, TextScaler oTextoScaler) {
    final TextPainter oMedidor = TextPainter(
      text          : TextSpan(text: 'Ag', style: oEstilo),
      textDirection : TextDirection.ltr,
      textScaler    : oTextoScaler,
    )..layout();
    final double dLinea     = oMedidor.height;
    final double dLineaBase = oMedidor.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    oMedidor.dispose();
    return _ClaseMedidasTexto(dLinea: dLinea, dLineaBase: dLineaBase);
  }

  static double _noNegativo(double dValor) => (dValor < 0) ? 0 : dValor;

}


/// Alto de la línea y distancia del borde superior a la línea base de un estilo medido.
class _ClaseMedidasTexto {

  const _ClaseMedidasTexto({required this.dLinea, required this.dLineaBase});

  final double dLinea;
  final double dLineaBase;

}


/// Medidas verticales calculadas para un estado del texto, la escala y la densidad.
class _ClaseMedidasCampo {

  const _ClaseMedidasCampo({
    required this.dAjusteDensidad,
    required this.dAlto,
    required this.dMargenEtiqueta,
    required this.dRellenoLista,
    required this.dRellenoTexto,
    required this.dTextoScaler,
    required this.oEstiloEtiqueta,
    required this.oEstiloTexto,
  });

  final double   dAjusteDensidad;
  final double   dAlto;
  final double   dMargenEtiqueta;
  final double   dRellenoLista;
  final double   dRellenoTexto;
  final double   dTextoScaler;
  final TextStyle oEstiloEtiqueta;
  final TextStyle oEstiloTexto;

}
