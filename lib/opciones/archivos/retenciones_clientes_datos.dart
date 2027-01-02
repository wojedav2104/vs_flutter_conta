import '../../generales/utilitarios/formatos.dart';

/// Conversión de datos entre el backend (Firebird, /api/conta/retenciones-clientes) y los registros internos del formulario de Retenciones a Clientes.
///
/// Registro interno: la cabecera (ejercicio, sucursalCodigo + sucursal, numeroAsiento, fecha, clienteCodigo + cliente, tipoIdentificacion, identificacion,
/// comprobanteRetencion, timbrado, vigenteDesde, vigenteHasta, factura, ventaId, los cinco importes de la factura —fechaFactura, exentas, gravadas, iva y
/// total—, los ocho campos del Grupo 2 y comentarios) más 'detalles' con las filas { cuenta, subcuenta, nombreCuenta, debe, haber, concepto }.
///
/// Las claves 'sucursalCodigo' y 'clienteCodigo' (códigos de la pantalla) son el id de las búsquedas asistidas; lo que el usuario ve en esos campos es el texto
/// 'Código - Nombre' que guardan 'sucursal' y 'cliente' (columnas SUC_CNSUCU y CLI_CNCLIE): al usuario nunca se le muestra un identificador interno. Al backend viajan
/// siempre los IDENTIFICADORES de los registros relacionados (sucursal, cliente, timbrado, factura y cuenta de cada fila), nunca códigos ni nombres.
///
/// Los cinco importes de la factura NO son columnas de RETCLICAB: salen de la venta enlazada (RCC_IDEVEN = VTC_IDENTI), así que la pantalla los muestra
/// deshabilitados, no viajan al backend y al grabar lo que viaja es el identificador de la venta ('factura' = VTC_IDENTI, guardado en el campo oculto 'ventaId'). El Valor de
/// la transacción sin I.V.A. (Exentas + Gravadas de la factura) y el I.V.A. incluido en la transacción (el I.V.A. de la factura) sí son columnas de RETCLICAB (RCC_SINIVA y
/// RCC_IVATRA) y se graban desde esos importes de la venta.
abstract final class ClaseRetencionesClientesDatos {

  /// Retención del backend (GET /api/conta/retenciones-clientes) → registro interno del formulario.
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
      'clienteCodigo'            : (o['clienteCodigo']            ?? '').toString().trim(),
      'cliente'                  : (o['clienteEtiqueta']          ?? '').toString(),
      'tipoIdentificacion'       : (o['tipoIdentificacion']       ?? '').toString().trim(),
      'identificacion'           : (o['identificacion']           ?? '').toString().trim(),
      'comprobanteRetencion'     : (o['comprobanteRetencion']     ?? '').toString().trim(),
      'timbrado'                 : (o['timbradoNumero']           ?? '').toString().trim(),
      'vigenteDesde'             : (o['vigenteDesde']             ?? '').toString(),
      'vigenteHasta'             : (o['vigenteHasta']             ?? '').toString(),
      'factura'                  : (o['factura']                  ?? '').toString().trim(),
      'ventaId'                  : (o['ventaId']                  ?? '').toString(),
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

  /// Cuerpo del POST /api/conta/retenciones-clientes a partir de la cabecera del formulario, de los identificadores de los registros relacionados y de las filas ya resueltas
  /// (ver detalleGrabar). Los registros de tablas relacionadas viajan SIEMPRE por su identificador: 'sucursal' (SUC_IDENTI), 'cliente' (CLI_IDENTI), 'timbrado' (TIM_IDENTI
  /// de TIMBRADOS_PROV), 'factura' (VTC_IDENTI de VENTASCAB) y, en cada fila del detalle, 'cuenta' (CUE_IDENTI) — nunca códigos ni nombres. Los cinco importes de la factura no
  /// se envían: son de la venta enlazada. El Valor de la transacción sin I.V.A. (RCC_SINIVA) y el I.V.A. incluido en la transacción (RCC_IVATRA) sí se envían: son columnas de
  /// RETCLICAB, copiadas de esa venta en el formulario (Exentas + Gravadas y el I.V.A.).
  static Map<String, dynamic> cuerpoGrabar(
      Map<String, dynamic> oRegistro, int iEjercicio, int iSucursal, int iCliente, int iTimbradoId, int iFacturaId,
      List<Map<String, dynamic>> listDetalles) {
    return <String, dynamic>{
      'identificador'            : int.tryParse((oRegistro['_pk_identificador'] ?? 0).toString()) ?? 0,
      'ejercicio'                : iEjercicio,
      'sucursal'                 : iSucursal,
      'fecha'                    : (oRegistro['fecha']                    ?? '').toString().trim(),
      'cliente'                  : iCliente,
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
  /// existencia de un registro se valida siempre por identificador, jamás por el número (el backend vuelve a comprobar que sea una cuenta asentable del ejercicio y la sucursal).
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
