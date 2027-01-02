import '../utilitarios/formatos.dart';
import 'comprobantes_comun.dart';

/// Piezas compartidas del campo «Factura N°» de las pantallas que eligen una factura (una venta) de un cliente: Retenciones a Clientes (spec 02_05_01), que elige la factura
/// del cliente en el ejercicio de la retención, y Cobranzas (spec 02_07_01), que cobra una factura del cliente de CUALQUIER ejercicio (bandera bCualquierEjercicio), y las
/// futuras.
///
/// Una factura es una venta de la caché de GET /api/conta/ventas (registro con 'numero', 'fecha', 'clienteCodigo', 'clienteEtiqueta', 'ejercicio' e 'identificador'): el número
/// se escribe con la máscara 999-999-9999999 y se compara por sus dígitos (la API puede mandarlo sin la máscara), la búsqueda asistida lista las ventas del cliente (y del
/// ejercicio elegido en la cabecera, salvo con bCualquierEjercicio) y la validación (al salir del campo y al grabar) distingue «la factura es de otro cliente» de «la factura no
/// existe». Con bCualquierEjercicio la búsqueda y la validación no miran el ejercicio (la factura puede ser de un ejercicio anterior; en Cobranzas el Ejercicio de la cabecera es
/// el de la cobranza, no el de la factura): el ejercicio puede venir vacío y se ignora.
abstract final class ClaseFacturasComun {

  /// Máscara de entrada de la Factura N°: tres grupos, tres guiones y trece dígitos.
  static const String _sMascaraFactura = '999-999-9999999';

  /// Número de la Factura N° con el último grupo de la máscara relleno de ceros ('001-002-3' → '001-002-0000003', funcCompletarUltimoGrupoMascara con '999-999-9999999'). Es
  /// el número que se guarda en el campo y que se busca en las ventas; el vacío queda vacío.
  static String getNumeroFactura(String sValor) => funcCompletarUltimoGrupoMascara(sValor.trim(), _sMascaraFactura);

  /// Solo los dígitos de un número de Factura N°: la API puede mandar el número de la venta sin la máscara ('0010020000003') y en la pantalla se escribe con ella
  /// ('001-002-0000003'), así que los dos se comparan por sus dígitos ('0010020000003').
  static String getDigitosFactura(String sNumero) => sNumero.replaceAll(RegExp(r'[^0-9]'), '');

  /// Número de la Factura N° listo para el campo y para la etiqueta de la búsqueda: los dígitos con la máscara '999-999-9999999' ('0010020000003' y '001-002-0000003' →
  /// '001-002-0000003'). Si los dígitos no completan la máscara devuelve el valor tal cual (lo que haya mandado la API).
  static String getNumeroConMascaraFactura(String sNumero) {
    final String sDigitos = getDigitosFactura(sNumero);
    if (sDigitos.length != 13) return sNumero.trim();
    return funcAplicarMascara(sDigitos, _sMascaraFactura);
  }

  /// Etiqueta de una factura en la búsqueda asistida de la Factura N°: el número, la fecha y el nombre del cliente ('001-002-0000003 - 15/03/2026 - JUAN PEREZ'; sin fecha o sin
  /// nombre se omiten esas partes). El nombre sale de la etiqueta 'Código - Nombre' que la venta trae de GET /api/conta/ventas (clave 'clienteEtiqueta' = VTC_CNCLIE, 'CL001 -
  /// JUAN PEREZ' → 'JUAN PEREZ'); la regla vive en ClaseComprobantesComun.getEtiquetaComprobante.
  static String getEtiquetaFactura(Map<String, dynamic> oVenta) => ClaseComprobantesComun.getEtiquetaComprobante(
    sNumero  : getNumeroConMascaraFactura((oVenta['numero'] ?? '').toString()),
    sFecha   : (oVenta['fecha']           ?? '').toString(),
    sTercero : (oVenta['clienteEtiqueta'] ?? '').toString(),
  );

  /// Facturas (ventas) del cliente y del ejercicio elegidos en la cabecera, ordenadas por fecha descendente y luego por número: es la lista de la búsqueda asistida de la Factura
  /// N° (así se ve primero la factura más reciente). Solo las ventas de ese cliente (y de ese ejercicio, salvo con bCualquierEjercicio); con el cliente vacío (o el ejercicio
  /// vacío, salvo bCualquierEjercicio) no devuelve ninguna.
  static List<Map<String, dynamic>> listFacturasCliente(List<Map<String, dynamic>> listVentas, String sCliente, String sEjercicio, {bool bCualquierEjercicio = false}) {
    final String sClienteClave   = sCliente.trim();
    final String sEjercicioClave = funcNormalizarEjercicio(sEjercicio.trim());
    if (sClienteClave.isEmpty || (!bCualquierEjercicio && sEjercicioClave.isEmpty)) return <Map<String, dynamic>>[];
    final List<Map<String, dynamic>> listFiltradas = listVentas.where((Map<String, dynamic> o) =>
        (o['clienteCodigo'] ?? '').toString().trim() == sClienteClave &&
        (bCualquierEjercicio || funcNormalizarEjercicio((o['ejercicio'] ?? '').toString().trim()) == sEjercicioClave)).toList();
    listFiltradas.sort((Map<String, dynamic> oA, Map<String, dynamic> oB) {
      final DateTime? fA = funcParsearFecha((oA['fecha'] ?? '').toString());
      final DateTime? fB = funcParsearFecha((oB['fecha'] ?? '').toString());
      if (fA != null && fB != null) {
        final int iOrden = fB.compareTo(fA);
        if (iOrden != 0) return iOrden;
      }
      return (oA['numero'] ?? '').toString().compareTo((oB['numero'] ?? '').toString());
    });
    return listFiltradas;
  }

  /// Venta de la Factura N°: la venta del cliente (y del ejercicio, salvo con bCualquierEjercicio) con ese número (comparado por sus dígitos: getDigitosFactura). Null si no
  /// está en la caché.
  static Map<String, dynamic>? getVentaDeFactura(List<Map<String, dynamic>> listVentas, String sNumero, String sCliente, String sEjercicio, {bool bCualquierEjercicio = false}) {
    final String sDigitos        = getDigitosFactura(sNumero);
    final String sClienteClave   = sCliente.trim();
    final String sEjercicioClave = funcNormalizarEjercicio(sEjercicio.trim());
    if (sDigitos.isEmpty || sClienteClave.isEmpty || (!bCualquierEjercicio && sEjercicioClave.isEmpty)) return null;
    for (final Map<String, dynamic> o in listVentas) {
      if (getDigitosFactura((o['numero'] ?? '').toString()) != sDigitos) continue;
      if ((o['clienteCodigo'] ?? '').toString().trim() != sClienteClave) continue;
      if (!bCualquierEjercicio && funcNormalizarEjercicio((o['ejercicio'] ?? '').toString().trim()) != sEjercicioClave) continue;
      return o;
    }
    return null;
  }

  /// Venta con ese número en el ejercicio (en cualquier ejercicio, con bCualquierEjercicio) que es de OTRO cliente (null si no hay): sirve para distinguir «la Factura N° no
  /// existe» de «la Factura N° es de otro cliente».
  static Map<String, dynamic>? getVentaDeFacturaDeOtroCliente(List<Map<String, dynamic>> listVentas, String sNumero, String sCliente, String sEjercicio, {bool bCualquierEjercicio = false}) {
    final String sDigitos        = getDigitosFactura(sNumero);
    final String sEjercicioClave = funcNormalizarEjercicio(sEjercicio.trim());
    if (sDigitos.isEmpty || (!bCualquierEjercicio && sEjercicioClave.isEmpty)) return null;
    final String sClienteClave = sCliente.trim();
    for (final Map<String, dynamic> o in listVentas) {
      if (getDigitosFactura((o['numero'] ?? '').toString()) != sDigitos) continue;
      if (!bCualquierEjercicio && funcNormalizarEjercicio((o['ejercicio'] ?? '').toString().trim()) != sEjercicioClave) continue;
      if ((o['clienteCodigo'] ?? '').toString().trim() == sClienteClave) continue;
      return o;
    }
    return null;
  }

  /// Clave de idioma del error de la Factura N° (null si la factura es válida o si falta el número o el Cliente —y el Ejercicio, salvo con bCualquierEjercicio—: esos los
  /// controlan el obligatorio y el formato de cada campo): sClaveOtroCliente si el número existe pero es de otro cliente y sClaveNoExiste si ninguna venta tiene ese número. Cada
  /// pantalla pasa sus claves (Retenciones a Clientes: 'retErrFacturaOtroCliente' / 'retErrFacturaNoExiste'; Cobranzas: 'cobErrFacturaOtroCliente' / 'cobErrFacturaNoExiste').
  /// Es la regla única de la Factura N°: la usan la validación al salir del campo (funcValidarAlPerderFoco) y el Grabar (validarRegistro).
  static String? getClaveErrorFactura(List<Map<String, dynamic>> listVentas, String sNumero, String sCliente, String sEjercicio,
      {required String sClaveOtroCliente, required String sClaveNoExiste, bool bCualquierEjercicio = false}) {
    final String sDigitos        = getDigitosFactura(sNumero);
    final String sClienteClave   = sCliente.trim();
    final String sEjercicioClave = funcNormalizarEjercicio(sEjercicio.trim());
    if (sDigitos.isEmpty || sClienteClave.isEmpty || (!bCualquierEjercicio && sEjercicioClave.isEmpty)) return null;
    if (getVentaDeFactura(listVentas, sNumero, sClienteClave, sEjercicioClave, bCualquierEjercicio: bCualquierEjercicio) != null) return null;
    if (getVentaDeFacturaDeOtroCliente(listVentas, sNumero, sClienteClave, sEjercicioClave, bCualquierEjercicio: bCualquierEjercicio) != null) return sClaveOtroCliente;
    return sClaveNoExiste;
  }

}