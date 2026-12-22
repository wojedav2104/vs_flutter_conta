import '../../generales/utilitarios/formatos.dart';

/// Conversión de datos entre el backend (Firebird, /api/conta/asientos) y los registros internos del formulario de Asientos.
///
/// Registro interno: la cabecera (ejercicio, sucursal, sucursalEtiqueta, fecha, numero, comentarios) más 'detalles' con las filas { cuenta (número visible),
/// subcuenta, nombreCuenta, debe, haber, concepto, cuentaId (identificador de la cuenta) }.
abstract final class ClaseAsientosDatos {

  /// Asiento del backend (GET /api/conta/asientos) → registro interno del formulario.
  static Map<String, dynamic> asientoDesdeApi(Map<String, dynamic> o) {
    final dynamic oDetalles = o['detalles'];
    return <String, dynamic>{
      'servidor'         : o['servidor'],
      'identificador'    : o['identificador'],
      'ejercicio'        : (o['ejercicio']        ?? '').toString(),
      'sucursal'         : (o['sucursal']         ?? '').toString(),
      'sucursalEtiqueta' : (o['sucursalEtiqueta'] ?? '').toString(),
      'fecha'            : (o['fecha']            ?? '').toString(),
      'numero'           : (o['numero']           ?? '').toString(),
      'comentarios'      : (o['comentarios']      ?? '').toString(),
      'detalles'         : <Map<String, String>>[
        if (oDetalles is List)
          for (final dynamic oFila in oDetalles) detalleDesdeApi(oFila as Map<String, dynamic>),
      ],
    };
  }

  /// Fila de detalle del backend → fila interna. 'cuenta' es el número visible (numeroCuenta) y el identificador de la cuenta viaja en 'cuentaId'; los importes en cero se
  /// muestran vacíos (en la grilla, un cero es una fila sin importe en ese lado).
  static Map<String, String> detalleDesdeApi(Map<String, dynamic> o) {
    return <String, String>{
      'cuenta'       : (o['numeroCuenta']    ?? '').toString().trim(),
      'subcuenta'    : (o['numeroSubcuenta'] ?? '').toString().trim(),
      'nombreCuenta' : (o['nombreCuenta']    ?? '').toString(),
      'debe'         : _importeATexto(o['debe']),
      'haber'        : _importeATexto(o['haber']),
      'concepto'     : (o['concepto']        ?? '').toString(),
      'cuentaId'     : (o['cuenta']          ?? '').toString().trim(),
    };
  }

  /// Importe del backend → texto plano del formulario ('2000000' o '2000000.5'); un importe en cero queda vacío.
  static String _importeATexto(dynamic oValor) {
    final double dValor = (oValor is num)
        ? oValor.toDouble()
        : (funcParsearNumero('$oValor') ?? 0);
    if (dValor == 0) return '';
    return funcFormatearNumeroPlano(dValor);
  }

  /// Filas de detalle limpias del backend → lista de asientos internos, para recargar la pantalla desde el servidor.
  static List<Map<String, dynamic>> listAsientosDesdeApi(List<Map<String, dynamic>> listDatos) {
    return listDatos.map(asientoDesdeApi).toList();
  }

  /// Cuerpo del POST /api/conta/asientos a partir de la cabecera del formulario y de las filas ya resueltas (ver detalleGrabar).
  static Map<String, dynamic> cuerpoGrabar(
      Map<String, dynamic> oRegistro, int iEjercicio, int iSucursal, List<Map<String, dynamic>> listDetalles) {
    return <String, dynamic>{
      'identificador' : int.tryParse((oRegistro['_pk_identificador'] ?? 0).toString()) ?? 0,
      'ejercicio'     : iEjercicio,
      'sucursal'      : iSucursal,
      'fecha'         : (oRegistro['fecha']       ?? '').toString().trim(),
      'comentarios'   : (oRegistro['comentarios'] ?? '').toString().trim(),
      'detalles'      : listDetalles,
    };
  }

  /// Fila de detalle del POST: { cuenta (identificador de la cuenta en el Plan), debe, haber, concepto }.
  static Map<String, dynamic> detalleGrabar(Map<String, String> mapFila, Map<String, dynamic> oCuenta) {
    final dynamic oIdentificador = oCuenta['identificador'];
    return <String, dynamic>{
      'cuenta'   : (oIdentificador is num) ? oIdentificador.toInt() : (int.tryParse('$oIdentificador') ?? 0),
      'debe'     : funcParsearNumero(mapFila['debe']  ?? '') ?? 0,
      'haber'    : funcParsearNumero(mapFila['haber'] ?? '') ?? 0,
      'concepto' : (mapFila['concepto'] ?? '').toString().trim(),
    };
  }

  /// Identificador numérico de un registro (0 si no lo tiene).
  static int getIdentificador(Map<String, dynamic> oRegistro) {
    final dynamic oValor = oRegistro['identificador'];
    return (oValor is num) ? oValor.toInt() : (int.tryParse('$oValor') ?? 0);
  }

  /// Servidor numérico de un registro (0 si no lo tiene).
  static int getServidor(Map<String, dynamic> oRegistro) {
    final dynamic oValor = oRegistro['servidor'];
    return (oValor is num) ? oValor.toInt() : (int.tryParse('$oValor') ?? 0);
  }

}
