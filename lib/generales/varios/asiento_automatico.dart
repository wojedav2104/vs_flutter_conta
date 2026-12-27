import '../modelos/plan_cuentas.dart';
import '../utilitarios/formatos.dart';

/// Piezas compartidas del asiento automático de las pantallas con cabecera y detalle (Libro Compras y Libro Ventas): la cuenta del Plan que corresponde a una Cuenta Asignada
/// por su identificador y la fila del detalle con esa cuenta, el importe en su lado y el Concepto en blanco. Las reglas de cada pantalla (qué Cuenta Asignada va en cada lado,
/// según los importes del Grupo 1 y el tipo de documento) viven en ClaseComprasLogica y ClaseVentasLogica.
abstract final class ClaseAsientoAutomatico {

  /// Cuenta del Plan que corresponde a una Cuenta Asignada, por su identificador: null si está sin asignar (0) o si el identificador no está en el Plan (el usuario cambió el
  /// ejercicio o la sucursal y la cuenta asignada no pertenece al Plan nuevo).
  static Map<String, dynamic>? getCuentaAsignada(Map<String, dynamic> oAsignadas, List<Map<String, dynamic>> lstPlan, String sClave) {
    final dynamic oValor  = oAsignadas[sClave];
    final int iCuenta     = (oValor is num) ? oValor.toInt() : int.tryParse('${oValor ?? ''}') ?? 0;
    if (iCuenta <= 0) return null;
    for (final Map<String, dynamic> oCuenta in lstPlan) {
      final dynamic oId = oCuenta['identificador'];
      final int iId     = (oId is num) ? oId.toInt() : int.tryParse('${oId ?? ''}') ?? 0;
      if (iId == iCuenta) return oCuenta;
    }
    return null;
  }

  /// Fila del detalle: la cuenta del Plan (número, subcuenta y nombre) con el importe en el lado que corresponda; el otro lado queda vacío, como en la grilla (una fila sin
  /// importe en ese lado) y el Concepto en blanco (lo escribe el usuario).
  static Map<String, String> crearFila(Map<String, dynamic> oCuenta, double dDebe, double dHaber) {
    return <String, String>{
      ...ClasePlanCuentas.mapFilaDesdePlan(oCuenta),
      'debe'     : dDebe  == 0 ? '' : funcFormatearNumeroPlano(dDebe),
      'haber'    : dHaber == 0 ? '' : funcFormatearNumeroPlano(dHaber),
      'concepto' : '',
    };
  }

}
