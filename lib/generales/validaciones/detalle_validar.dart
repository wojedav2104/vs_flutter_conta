import '../modelos/campo_abm.dart';
import '../utilitarios/formatos.dart';
import 'cap_validar.dart';

/// Filas de detalle de ClaseFormularioCabeceraDetalle (spec 02_02, 02_03 y 02_04).
///
/// Las reglas están en ClaseCapValidar (validarDetalleConFilas, validarDebeOHaber, validarCampoAbm, funcMensajeFila y validarSumaDebeHaber):
///   · Al menos una fila de detalle con importe (las filas vacías y las de importe cero se descartan al grabar).
///   · Cada fila con importe valida sus campos ("Fila N: …").
///   · Debe o Haber: uno solo de los dos por fila.
///   · La suma del Debe debe ser igual a la suma del Haber y, al descartarse las filas sin importe, ambas sumas quedan mayores que cero (spec 02_02: el asiento solo se graba si
///     las sumas son iguales y mayores que cero).
/// Acá solo está el recorrido de las filas y las utilidades de copia/clonado.
abstract final class ClaseDetalleValidar {

  /// true si la fila tiene importe en el Debe o en el Haber (distinto de cero): las filas sin importe —vacías o con ambos importes en cero— no se validan ni se graban.
  static bool getFilaConImporte(
      Map<String, String> mapFila, String sClaveDebe, String sClaveHaber) {
    final double dDebe  = funcParsearNumero(mapFila[sClaveDebe]  ?? '') ?? 0;
    final double dHaber = funcParsearNumero(mapFila[sClaveHaber] ?? '') ?? 0;
    return dDebe != 0 || dHaber != 0;
  }

  /// true si el importe de la fila está en el Haber (cuenta acreedora): Haber distinto de cero y Debe en cero. La grilla de detalles usa este punto único para dibujar
  /// el Nombre de la cuenta de las filas del Haber 2 caracteres a la derecha (regla 41 de 00_03_01_ABMs); cambiarlo cambia el dibujo de todas las grillas a la vez.
  static bool esFilaHaber(
      Map<String, String> mapFila, String sClaveDebe, String sClaveHaber) {
    final double dDebe  = funcParsearNumero(mapFila[sClaveDebe]  ?? '') ?? 0;
    final double dHaber = funcParsearNumero(mapFila[sClaveHaber] ?? '') ?? 0;
    return dHaber != 0 && dDebe == 0;
  }

  /// Orden del detalle asiento por asiento (regla 42 de 00_03_01_ABMs): primero TODAS las filas del Debe, después TODAS las del Haber y al final las filas sin importe
  /// (la fila vacía de Agregar). La partición es ESTABLE: dentro de cada grupo se conserva el orden de las filas. Devuelve una lista nueva con las mismas filas (no las
  /// clona). Punto único: lo usan los generadores del asiento automático y ClaseFormularioCabeceraDetalle al reemplazar el detalle y al grabar, así el orden «Debe antes
  /// que Haber» vale para las cinco grillas de detalles (Asientos, Compras, Ventas, Retenciones a Clientes y Retenciones a Proveedores) y para las futuras.
  static List<Map<String, String>> ordenarDebeAntesDeHaber(
      List<Map<String, String>> listFilas, String sClaveDebe, String sClaveHaber) {
    final List<Map<String, String>> listDebe   = <Map<String, String>>[];
    final List<Map<String, String>> listHaber  = <Map<String, String>>[];
    final List<Map<String, String>> listVacias = <Map<String, String>>[];
    for (final Map<String, String> mapFila in listFilas) {
      if (!getFilaConImporte(mapFila, sClaveDebe, sClaveHaber)) {
        listVacias.add(mapFila);
      } else if (esFilaHaber(mapFila, sClaveDebe, sClaveHaber)) {
        listHaber.add(mapFila);
      } else {
        listDebe.add(mapFila);
      }
    }
    return <Map<String, String>>[...listDebe, ...listHaber, ...listVacias];
  }

  /// Valida las filas de detalle; devuelve el mensaje de error o null.
  static String? validarDetalles(
    List<Map<String, String>> listDetalles,
    List<ClaseCampoAbm>        listCamposDetalle,
    String                     sClaveDebe,
    String                     sClaveHaber,
    String                     sIdioma,
  ) {

    // Al menos una fila de detalle con importe: las filas vacías y las de importe cero se descartan al grabar, así que no cuentan.
    final List<Map<String, String>> listConImporte = listDetalles
        .where((Map<String, String> mapFila) => getFilaConImporte(mapFila, sClaveDebe, sClaveHaber))
        .toList();
    final String? sErrorVacio = ClaseCapValidar.validarDetalleConFilas(listConImporte, sIdioma);
    if (sErrorVacio != null) return sErrorVacio;

    int iFila = 0;
    for (final Map<String, String> mapFila in listDetalles) {
      iFila++;
      // El número de la fila es el de la grilla: las filas que se descartan se cuentan igual.
      if (!getFilaConImporte(mapFila, sClaveDebe, sClaveHaber)) continue;

      // Validación de cada campo de la fila.
      for (final ClaseCampoAbm oCampo in listCamposDetalle) {
        final String? sError =
            ClaseCapValidar.validarCampoAbm(oCampo, mapFila[oCampo.sClave] ?? '', sIdioma);
        if (sError != null) {
          return ClaseCapValidar.funcMensajeFila(sIdioma, iFila, sError);
        }
      }

      // Debe o Haber: uno solo de los dos.
      final String? sErrorLado = ClaseCapValidar.validarDebeOHaber(
          mapFila[sClaveDebe] ?? '', mapFila[sClaveHaber] ?? '', sIdioma);
      if (sErrorLado != null) {
        return ClaseCapValidar.funcMensajeFila(sIdioma, iFila, sErrorLado);
      }
    }

    // La suma del Debe debe ser igual a la suma del Haber.
    double dDebe  = 0;
    double dHaber = 0;
    for (final Map<String, String> mapFila in listConImporte) {
      dDebe  += funcParsearNumero(mapFila[sClaveDebe]  ?? '') ?? 0;
      dHaber += funcParsearNumero(mapFila[sClaveHaber] ?? '') ?? 0;
    }
    return ClaseCapValidar.validarSumaDebeHaber(dDebe, dHaber, sIdioma);
  }

  /// Filas con importe, clonadas (para grabar sin las filas vacías ni las de importe cero).
  static List<Map<String, String>> listDetallesLimpias(
      List<Map<String, String>> listDetalles, String sClaveDebe, String sClaveHaber) {
    return clonarDetalles(listDetalles
        .where((Map<String, String> mapFila) => getFilaConImporte(mapFila, sClaveDebe, sClaveHaber))
        .toList());
  }

  /// Copia profunda de las filas de detalle.
  static List<Map<String, String>> clonarDetalles(
      List<Map<String, String>> listOrigen) {
    return <Map<String, String>>[
      for (final Map<String, String> mapFila in listOrigen)
        Map<String, String>.from(mapFila),
    ];
  }

}
