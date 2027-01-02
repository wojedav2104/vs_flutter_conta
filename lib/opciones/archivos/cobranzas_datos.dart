import '../../generales/utilitarios/formatos.dart';
import '../../generales/varios/facturas_comun.dart';

/// Conversión de datos entre el backend (Firebird, /api/conta/cobranzas) y los registros internos del formulario de Cobranzas.
///
/// Registro interno: la cabecera (ejercicio, sucursalCodigo + sucursal, numeroAsiento, fecha, recibo, clienteCodigo + cliente, tipoIdentificacion, identificacion, factura,
/// ventaId, fechaFactura, total —el de la factura—, monto —el Monto cobrado— y comentarios) más 'detalles' con las filas { cuenta, subcuenta, nombreCuenta, debe, haber,
/// concepto }.
///
/// Las claves 'sucursalCodigo' y 'clienteCodigo' (códigos de la pantalla) son el id de las búsquedas asistidas; lo que el usuario ve en esos campos es el texto 'Código -
/// Nombre' que guardan 'sucursal' y 'cliente' (columnas SUC_CNSUCU y CLI_CNCLIE): al usuario nunca se le muestra un identificador interno. Al backend viajan siempre los
/// IDENTIFICADORES de los registros relacionados (sucursal, cliente, factura y cuenta de cada fila), nunca códigos ni nombres.
///
/// El Ejercicio y el Cliente NO son columnas de COBRANZASCAB: el Cliente sale de la factura cobrada (la venta enlazada, CBC_IDEFAC = VTC_IDENTI), igual que el Total de la
/// factura (que no se guarda: llega en el campo 'total', que la pantalla completa desde la caché de GET /api/conta/ventas), y el Ejercicio de la cabecera es el de la COBRANZA
/// (el de su asiento, ASIENTOSCAB.ASC_ANOEJE), el que se usa para la Fecha, el Plan de Cuentas y las Cuentas Asignadas. La factura cobrada puede ser de cualquier ejercicio
/// anterior: solo tiene que ser del cliente y no ser posterior a la Fecha de la cobranza.
abstract final class ClaseCobranzasDatos {

  /// Cobranza del backend (GET /api/conta/cobranzas) → registro interno del formulario.
  static Map<String, dynamic> cobranzaDesdeApi(Map<String, dynamic> o) {
    final dynamic oDetalles = o['detalles'];
    return <String, dynamic>{
      'servidor'           : o['servidor'],
      'identificador'      : o['identificador'],
      'ejercicio'          : (o['ejercicio']          ?? '').toString(),
      'sucursalCodigo'     : (o['sucursalCodigo']     ?? '').toString().trim(),
      'sucursal'           : (o['sucursalEtiqueta']   ?? '').toString(),
      'numeroAsiento'      : (o['numeroAsiento']      ?? '').toString(),
      'fecha'              : (o['fecha']              ?? '').toString(),
      'recibo'             : (o['recibo']             ?? '').toString().trim(),
      'clienteCodigo'      : (o['clienteCodigo']      ?? '').toString().trim(),
      'cliente'            : (o['clienteEtiqueta']    ?? '').toString(),
      'tipoIdentificacion' : (o['tipoIdentificacion'] ?? '').toString().trim(),
      'identificacion'     : (o['identificacion']     ?? '').toString().trim(),
      'factura'            : ClaseFacturasComun.getNumeroConMascaraFactura((o['factura'] ?? '').toString()),
      'ventaId'            : (o['ventaId']            ?? '').toString(),
      'fechaFactura'       : (o['fechaFactura']       ?? '').toString(),
      'total'              : funcImporteATexto(o['total']),
      'monto'              : funcImporteATexto(o['monto']),
      'comentarios'        : (o['comentarios']        ?? '').toString(),
      'detalles'           : <Map<String, String>>[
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

  /// Filas limpias del backend → lista de cobranzas internas, para recargar la pantalla desde el servidor.
  static List<Map<String, dynamic>> listCobranzasDesdeApi(List<Map<String, dynamic>> listDatos) {
    return listDatos.map(cobranzaDesdeApi).toList();
  }

  /// Cuerpo del POST /api/conta/cobranzas a partir de la cabecera del formulario, de los identificadores de los registros relacionados y de las filas ya resueltas (ver
  /// detalleGrabar). Los registros de tablas relacionadas viajan SIEMPRE por su identificador: 'sucursal' (SUC_IDENTI), 'cliente' (CLI_IDENTI), 'factura' (VTC_IDENTI de
  /// VENTASCAB) y, en cada fila del detalle, 'cuenta' (CUE_IDENTI) — nunca códigos ni nombres. El Ejercicio no es columna de COBRANZASCAB, pero viaja porque es el de la
  /// cobranza (el de su asiento) y el backend valida con él la Fecha (dentro del ejercicio), el Plan de Cuentas y las cuentas asentables; la factura tiene que ser del cliente y
  /// no posterior a la Fecha de la cobranza (puede ser de cualquier ejercicio).
  static Map<String, dynamic> cuerpoGrabar(
      Map<String, dynamic> oRegistro, int iEjercicio, int iSucursal, int iCliente, int iFacturaId, List<Map<String, dynamic>> listDetalles) {
    return <String, dynamic>{
      'identificador' : int.tryParse((oRegistro['_pk_identificador'] ?? 0).toString()) ?? 0,
      'ejercicio'     : iEjercicio,
      'sucursal'      : iSucursal,
      'fecha'         : (oRegistro['fecha']       ?? '').toString().trim(),
      'cliente'       : iCliente,
      'recibo'        : (oRegistro['recibo']      ?? '').toString().trim(),
      'factura'       : iFacturaId,
      'monto'         : funcParsearNumero((oRegistro['monto'] ?? '').toString()) ?? 0,
      'comentarios'   : (oRegistro['comentarios'] ?? '').toString().trim(),
      'detalles'      : listDetalles,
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