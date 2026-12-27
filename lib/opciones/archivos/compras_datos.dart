import '../../generales/utilitarios/formatos.dart';
import '../../generales/varios/listas.dart';

/// Conversión de datos entre el backend (Firebird, /api/conta/compras) y los registros internos del formulario de Compras.
///
/// Registro interno: la cabecera (ejercicio, sucursalCodigo + sucursal, numeroAsiento, fecha, hora, tipoDocumento, numero, cantidadCuotas, proveedorCodigo + proveedor,
/// tipoIdentificacion, identificacion, timbrado, vigenteDesde, vigenteHasta, esFacturaElectronica, tipoAfectacion, mostrarEnLibro, los importes del Grupo 1 y del Grupo 3,
/// enviarMarangatu, yaEnviado, comentarios) más 'detalles' con las filas { cuenta, subcuenta, nombreCuenta, debe, haber, concepto }.
///
/// Las claves 'sucursalCodigo' y 'proveedorCodigo' (códigos de la pantalla) son el id de las búsquedas asistidas; lo que el usuario ve en esos campos es el texto
/// 'Código - Nombre' que guardan 'sucursal' y 'proveedor' (columnas SUC_CNSUCU y PRO_CNPROV): al usuario nunca se le muestra un identificador interno. Al backend viajan
/// siempre los IDENTIFICADORES de los registros relacionados (sucursal, proveedor, tipo de documento, timbrado y cuenta de cada fila), nunca códigos ni nombres: los resuelve
/// ClaseCompras._grabarCompra desde sus cachés y del Plan de Cuentas.
abstract final class ClaseComprasDatos {

  /// Compra del backend (GET /api/conta/compras) → registro interno del formulario.
  static Map<String, dynamic> compraDesdeApi(Map<String, dynamic> o) {
    final dynamic oDetalles = o['detalles'];
    return <String, dynamic>{
      'servidor'             : o['servidor'],
      'identificador'        : o['identificador'],
      'ejercicio'            : (o['ejercicio']            ?? '').toString(),
      'sucursalCodigo'       : (o['sucursalCodigo']       ?? '').toString().trim(),
      'sucursal'             : (o['sucursalEtiqueta']     ?? '').toString(),
      'numeroAsiento'        : (o['numeroAsiento']        ?? '').toString(),
      'fecha'                : (o['fecha']                ?? '').toString(),
      'hora'                 : (o['hora']                 ?? '').toString(),
      'tipoDocumento'        : (o['tipoDocumento']        ?? '').toString(),
      'numero'               : (o['numero']               ?? '').toString(),
      'cantidadCuotas'       : (o['cantidadCuotas']       ?? '').toString(),
      'proveedorCodigo'      : (o['proveedorCodigo']      ?? '').toString().trim(),
      'proveedor'            : (o['proveedorEtiqueta']    ?? '').toString(),
      'tipoIdentificacion'   : (o['tipoIdentificacion']   ?? '').toString().trim(),
      'identificacion'       : (o['identificacion']       ?? '').toString().trim(),
      'timbrado'             : (o['timbradoNumero']       ?? '').toString().trim(),
      'vigenteDesde'         : (o['vigenteDesde']         ?? '').toString(),
      'vigenteHasta'         : (o['vigenteHasta']         ?? '').toString(),
      'esFacturaElectronica' : (o['esFacturaElectronica'] ?? '').toString(),
      'tipoAfectacion'       : (o['tipoAfectacion']       ?? '').toString(),
      'mostrarEnLibro'       : (o['mostrarEnLibro']       ?? '').toString(),
      'exentas'              : funcImporteATexto(o['exentas']),
      'gravadas10'           : funcImporteATexto(o['gravadas10']),
      'iva10'                : funcImporteATexto(o['iva10']),
      'gravadas5'            : funcImporteATexto(o['gravadas5']),
      'iva5'                 : funcImporteATexto(o['iva5']),
      'total'                : funcImporteATexto(o['total']),
      'enviarMarangatu'      : (o['enviarMarangatu']      ?? '').toString(),
      'yaEnviado'            : ClaseEstadoMarangatu.listValores.contains((o['yaEnviado'] ?? '').toString()) ? (o['yaEnviado'] ?? '').toString() : ClaseEstadoMarangatu.noEnviado,
      'importeGravado10'     : funcImporteATexto(o['importeGravado10']),
      'importeGravado5'      : funcImporteATexto(o['importeGravado5']),
      'importeExento'        : funcImporteATexto(o['importeExento']),
      'importeIreSimple'     : funcImporteATexto(o['importeIreSimple']),
      'importeIrpSimple'     : funcImporteATexto(o['importeIrpSimple']),
      'importeNoImputable'   : funcImporteATexto(o['importeNoImputable']),
      'totalComprobante'     : funcImporteATexto(o['totalComprobante']),
      'comentarios'          : (o['comentarios']          ?? '').toString(),
      'detalles'             : <Map<String, String>>[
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

  /// Filas limpias del backend → lista de compras internas, para recargar la pantalla desde el servidor.
  static List<Map<String, dynamic>> listComprasDesdeApi(List<Map<String, dynamic>> listDatos) {
    return listDatos.map(compraDesdeApi).toList();
  }

  /// Cuerpo del POST /api/conta/compras a partir de la cabecera del formulario, de los identificadores de los registros relacionados y de las filas ya resueltas (ver detalleGrabar).
  /// Los registros de tablas relacionadas viajan SIEMPRE por su identificador: 'sucursal' (SUC_IDENTI), 'proveedor' (PRO_IDENTI), 'tipoDocumento' (DOC_IDENTI), 'timbrado'
  /// (TIM_IDENTI, 0 = sin timbrado) y, en cada fila del detalle, 'cuenta' (CUE_IDENTI) — nunca códigos ni nombres.
  /// Los importes gravado 10%, gravado 5% y exento no se envían: no son columnas de COMPRASCAB (el backend los deriva de los importes del Grupo 1); el Total del comprobante (la
  /// suma de los seis importes del Grupo 3) sí viaja porque es el que se compara con la suma del Debe y la del Haber cuando la compra se envía a Marangatú.
  static Map<String, dynamic> cuerpoGrabar(
      Map<String, dynamic> oRegistro, int iEjercicio, int iSucursal, int iProveedor, int iTipoDocumentoId, int iTimbradoId,
      List<Map<String, dynamic>> listDetalles) {
    return <String, dynamic>{
      'identificador'       : int.tryParse((oRegistro['_pk_identificador'] ?? 0).toString()) ?? 0,
      'ejercicio'           : iEjercicio,
      'sucursal'            : iSucursal,
      'fecha'               : (oRegistro['fecha']                ?? '').toString().trim(),
      'hora'                : (oRegistro['hora']                 ?? '').toString().trim(),
      'tipoDocumento'       : iTipoDocumentoId,
      'numero'              : (oRegistro['numero']               ?? '').toString().trim(),
      'cantidadCuotas'      : funcParsearEnteroMiles((oRegistro['cantidadCuotas'] ?? '').toString()),
      'proveedor'           : iProveedor,
      'timbrado'            : iTimbradoId,
      'esFacturaElectronica': (oRegistro['esFacturaElectronica'] ?? '').toString(),
      'tipoAfectacion'      : (oRegistro['tipoAfectacion']       ?? '').toString(),
      'mostrarEnLibro'      : (oRegistro['mostrarEnLibro']       ?? '').toString(),
      'enviarMarangatu'     : (oRegistro['enviarMarangatu']      ?? '').toString(),
      'yaEnviado'           : (oRegistro['yaEnviado']            ?? '').toString(),
      'exentas'             : funcParsearNumero((oRegistro['exentas']             ?? '').toString()) ?? 0,
      'gravadas10'          : funcParsearNumero((oRegistro['gravadas10']          ?? '').toString()) ?? 0,
      'iva10'               : funcParsearNumero((oRegistro['iva10']               ?? '').toString()) ?? 0,
      'gravadas5'           : funcParsearNumero((oRegistro['gravadas5']           ?? '').toString()) ?? 0,
      'iva5'                : funcParsearNumero((oRegistro['iva5']                ?? '').toString()) ?? 0,
      'importeIreSimple'    : funcParsearNumero((oRegistro['importeIreSimple']    ?? '').toString()) ?? 0,
      'importeIrpSimple'    : funcParsearNumero((oRegistro['importeIrpSimple']    ?? '').toString()) ?? 0,
      'importeNoImputable'  : funcParsearNumero((oRegistro['importeNoImputable']  ?? '').toString()) ?? 0,
      'totalComprobante'    : funcParsearNumero((oRegistro['totalComprobante']    ?? '').toString()) ?? 0,
      'comentarios'         : (oRegistro['comentarios']          ?? '').toString().trim(),
      'detalles'            : listDetalles,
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
