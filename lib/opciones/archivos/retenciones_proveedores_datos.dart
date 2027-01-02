import '../../generales/utilitarios/formatos.dart';

/// Conversión de datos entre el backend (Firebird, /api/conta/retenciones-proveedores) y los registros internos del formulario de Retenciones a Proveedores.
///
/// Registro interno: la cabecera (ejercicio, sucursalCodigo + sucursal, numeroAsiento, fecha, proveedor + proveedorEtiqueta, tipoIdentificacion, identificacion,
/// comprobanteRetencion, timbrado, vigenteDesde, vigenteHasta, factura, compraId, los cinco importes de la factura —fechaFactura, exentas, gravadas, iva y total—, los ocho
/// campos del Grupo 2 y comentarios) más 'detalles' con las filas { cuenta, subcuenta, nombreCuenta, debe, haber, concepto }.
///
/// Las claves 'sucursalCodigo' y 'proveedor' (códigos de la pantalla) son el id de las búsquedas asistidas; lo que el usuario ve en esos campos es el texto
/// 'Código - Nombre' que guardan 'sucursal' y 'proveedorEtiqueta' (columnas SUC_CNSUCU y PRO_CNPROV): al usuario nunca se le muestra un identificador interno. Al backend
/// viajan siempre los IDENTIFICADORES de los registros relacionados (sucursal, proveedor, timbrado, factura y cuenta de cada fila), nunca códigos ni nombres.
///
/// Los cinco importes de la factura NO son columnas de RETPROCAB: salen de la compra enlazada (RPC_IDECOM = CMC_IDENTI), así que la pantalla los muestra deshabilitados, no
/// viajan al backend y al grabar lo que viaja es el identificador de la compra ('factura' = CMC_IDENTI, guardado en el campo oculto 'compraId'). El Valor de la transacción
/// sin I.V.A. (Exentas + Gravadas de la factura) y el I.V.A. incluido en la transacción (el I.V.A. de la compra) sí son columnas de RETPROCAB (RPC_SINIVA y RPC_IVATRA) y se
/// graban desde esos importes de la compra.
abstract final class ClaseRetencionesProveedoresDatos {

  /// Retención del backend (GET /api/conta/retenciones-proveedores) → registro interno del formulario.
  static Map<String, dynamic> retencionDesdeApi(Map<String, dynamic> o) {
    final dynamic oDetalles = o['detalles'];
    final double dSinIva = (o['valorTransaccionSinIva'] is num) ? (o['valorTransaccionSinIva'] as num).toDouble() : (funcParsearNumero('${o['valorTransaccionSinIva'] ?? ''}') ?? 0);
    final double dIvaTra = (o['ivaIncluido'] is num) ? (o['ivaIncluido'] as num).toDouble() : (funcParsearNumero('${o['ivaIncluido'] ?? ''}') ?? 0);
    return <String, dynamic>{
      'servidor'                 : o['servidor'],
      'identificador'            : o['identificador'],
      'ejercicio'                : (o['ejercicio']                ?? '').toString(),
      'sucursalCodigo'           : (o['sucursalCodigo']           ?? '').toString().trim(),
      'sucursal'                 : (o['sucursalEtiqueta']         ?? '').toString(),
      'numeroAsiento'            : (o['numeroAsiento']            ?? '').toString(),
      'fecha'                    : (o['fecha']                    ?? '').toString(),
      'proveedor'                : (o['proveedorCodigo']          ?? '').toString().trim(),
      'proveedorEtiqueta'        : (o['proveedorEtiqueta']        ?? '').toString(),
      'tipoIdentificacion'       : (o['tipoIdentificacion']       ?? '').toString().trim(),
      'identificacion'           : (o['identificacion']           ?? '').toString().trim(),
      'comprobanteRetencion'     : (o['comprobanteRetencion']     ?? '').toString().trim(),
      'timbrado'                 : (o['timbradoNumero']           ?? '').toString().trim(),
      'vigenteDesde'             : (o['vigenteDesde']             ?? '').toString(),
      'vigenteHasta'             : (o['vigenteHasta']             ?? '').toString(),
      'factura'                  : (o['factura']                  ?? '').toString().trim(),
      'compraId'                 : (o['compraId']                 ?? '').toString(),
      'fechaFactura'             : (o['fechaFactura']             ?? '').toString(),
      'exentas'                  : funcImporteATexto(o['exentas']),
      'gravadas'                 : funcImporteATexto(o['gravadas']),
      'iva'                      : funcImporteATexto(o['iva']),
      'total'                    : funcImporteATexto(o['total']),
      'valorTransaccionSinIva'   : funcImporteATexto(dSinIva),
      'ivaIncluido'              : funcImporteATexto(dIvaTra),
      'valorTotalTransaccion'    : funcImporteATexto(dSinIva + dIvaTra),
      'retencionIvaPorcentaje'   : (o['retencionIvaPorcentaje']   ?? '').toString(),
      'importeRetenidoIva'       : funcImporteATexto(o['importeRetenidoIva']),
      'retencionRentaPorcentaje' : (o['retencionRentaPorcentaje'] ?? '').toString(),
      'importeRetenidoRenta'     : funcImporteATexto(o['importeRetenidoRenta']),
      'importeTotalRetencion'    : funcImporteATexto(o['importeTotalRetencion']),
      'comentarios'              : (o['comentarios']              ?? '').toString(),
      'detalles'                 : <Map<String, String>>[
        if (oDetalles is List)
          for (final dynamic oFila in oDetalles) detalleDesdeApi(oFila as Map<String, dynamic>),
      ],
    };
  }

  /// Fila de detalle del backend → fila interna de la grilla ('cuenta' es el número visible y los importes en cero se muestran vacíos).
  static Map<String, String> detalleDesdeApi(Map<String, dynamic> o) {
    return <String, String>{
      'cuenta'       : (o['numeroCuenta']    ?? '').toString().trim(),
      'subcuenta'    : (o['numeroSubcuenta'] ?? '').toString().trim(),
      'nombreCuenta' : (o['nombreCuenta']    ?? '').toString(),
      'debe'         : funcImporteATexto(o['debe']),
      'haber'        : funcImporteATexto(o['haber']),
      'concepto'     : (o['concepto']        ?? '').toString().trim(),
    };
  }

  /// Filas limpias del backend → lista de retenciones internas, para recargar la pantalla desde el servidor.
  static List<Map<String, dynamic>> listRetencionesDesdeApi(List<Map<String, dynamic>> listDatos) {
    return listDatos.map(retencionDesdeApi).toList();
  }

  /// Cuerpo del POST /api/conta/retenciones-proveedores a partir de la cabecera del formulario, de los identificadores de los registros relacionados y de las filas ya
  /// resueltas (ver detalleGrabar). Los registros de tablas relacionadas viajan SIEMPRE por su identificador: 'sucursal' (SUC_IDENTI), 'proveedor' (PRO_IDENTI), 'timbrado'
  /// (TIM_IDENTI de TIMBRADOS_PROP), 'factura' (CMC_IDENTI de COMPRASCAB) y, en cada fila del detalle, 'cuenta' (CUE_IDENTI) — nunca códigos ni nombres. Los cinco importes
  /// de la factura no se envían: son de la compra enlazada. El Valor de la transacción sin I.V.A. (RPC_SINIVA) y el I.V.A. incluido en la transacción (RPC_IVATRA) sí se
  /// envían: son columnas de RETPROCAB, copiadas de esa compra en el formulario (Exentas + Gravadas y el I.V.A.).
  static Map<String, dynamic> cuerpoGrabar(
      Map<String, dynamic> oRegistro, int iEjercicio, int iSucursal, int iProveedor, int iTimbradoId, int iFacturaId,
      List<Map<String, dynamic>> listDetalles) {
    return <String, dynamic>{
      'identificador'            : int.tryParse((oRegistro['_pk_identificador'] ?? 0).toString()) ?? 0,
      'ejercicio'                : iEjercicio,
      'sucursal'                 : iSucursal,
      'fecha'                    : (oRegistro['fecha']                    ?? '').toString().trim(),
      'proveedor'                : iProveedor,
      'comprobanteRetencion'     : (oRegistro['comprobanteRetencion']     ?? '').toString().trim(),
      'timbrado'                 : iTimbradoId,
      'factura'                  : iFacturaId,
      'valorTransaccionSinIva'   : funcParsearNumero((oRegistro['valorTransaccionSinIva']        ?? '').toString()) ?? 0,
      'ivaIncluido'              : funcParsearNumero((oRegistro['ivaIncluido']                   ?? '').toString()) ?? 0,
      'retencionIvaPorcentaje'   : funcParsearEnteroMiles((oRegistro['retencionIvaPorcentaje']   ?? '').toString()),
      'importeRetenidoIva'       : funcParsearNumero((oRegistro['importeRetenidoIva']            ?? '').toString()) ?? 0,
      'retencionRentaPorcentaje' : funcParsearEnteroMiles((oRegistro['retencionRentaPorcentaje'] ?? '').toString()),
      'importeRetenidoRenta'     : funcParsearNumero((oRegistro['importeRetenidoRenta']          ?? '').toString()) ?? 0,
      'importeTotalRetencion'    : funcParsearNumero((oRegistro['importeTotalRetencion']         ?? '').toString()) ?? 0,
      'comentarios'              : (oRegistro['comentarios']              ?? '').toString().trim(),
      'detalles'                 : listDetalles,
    };
  }

  /// Fila de detalle del POST: { cuenta (identificador de la cuenta en el Plan), debe, haber, concepto }. La cuenta viaja por su identificador, igual que en Asientos: la
  /// existencia de un registro se valida siempre por identificador, jamás por el número (el backend vuelve a comprobar que sea una cuenta asentable del ejercicio y la
  /// sucursal).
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
