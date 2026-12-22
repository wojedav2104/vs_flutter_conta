// ============================================================================
//  ARCHIVO: lib/generales/validaciones/can_validar.dart
//  TODAS las validaciones que SÍ requieren acceso a la Base de Datos
//
//  Ejemplos de validaciones que irán aquí:
//    · Verificar que un código/registro NO exista antes de agregar (alta)
//    · Verificar que un código/registro SÍ exista antes de modificar/borrar
//    · Extraer datos relacionados de la BD para validar
//    · Verificar que no haya asientos que referencien una cuenta antes de borrarla
//
//  NOTA: Estos métodos son async porque consultan Firebird (hoy reciben la lista
//  ya cargada por el servicio; cuando la BD esté conectada, la consultan ellos).
//  Las validaciones en memoria (sin BD) viven en cap_validar.dart (ClaseCapValidar).
// ============================================================================

import '../idiomas/idiomas.dart';
import '../varios/listas.dart';

/// Validaciones que requieren datos de la Base de Datos (Firebird).
///
/// Hoy devuelven null (sin error) porque no hay BD conectada; cuando se
/// implemente cada query, se reemplaza el cuerpo de la función.
abstract final class ClaseCanValidar {

  // ── Unicidad ─────────────────────────────────────────────────────────────

  /// Valida que el N° de timbrado no exista en la tabla Timbrados Propios.
  static Future<String?> validarTimbradoPropioUnico(
    String sTimbradoNumero,
    String? sClaveActual,
    String  sIdioma,
  ) async {
    // TODO: SELECT 1 FROM TIMBRADOS_PROPIOS WHERE TIMBRADO_NUMERO = ?
    return null;
  }

  /// Valida que el N° de timbrado no exista en Timbrados de Proveedores.
  static Future<String?> validarTimbradoProveedorUnico(
    String sTimbradoNumero,
    String? sClaveActual,
    String  sIdioma,
  ) async {
    // TODO: SELECT 1 FROM TIMBRADOS_PROVEEDORES WHERE TIMBRADO_NUMERO = ?
    return null;
  }

  /// Valida que Ejercicio + Sucursal no exista en Cuentas Asignadas.
  static Future<String?> validarCuentaAsignadaUnica(
    String sEjercicio,
    String sSucursal,
    String? sClaveActual,
    String  sIdioma,
  ) async {
    // TODO: SELECT 1 FROM CUENTAS_ASIGNADAS WHERE EJERCICIO = ? AND SUCURSAL = ?
    return null;
  }

  /// Valida que Ejercicio + Sucursal + Cuenta no exista en Plan de Cuentas.
  static Future<String?> validarCuentaUnica(
    String sEjercicio,
    String sSucursal,
    String sCuenta,
    String? sClaveActual,
    String  sIdioma,
  ) async {
    // TODO: SELECT 1 FROM PLAN_CUENTAS WHERE EJERCICIO = ? AND SUCURSAL = ? AND CUENTA = ?
    return null;
  }

  /// Valida que el N° de comprobante no exista en Libro Compras.
  static Future<String?> validarCompraUnica(
    String sTipoDocumento,
    String sNumero,
    String? sClaveActual,
    String  sIdioma,
  ) async {
    // TODO: SELECT 1 FROM LIBRO_COMPRAS WHERE TIPO_DOCUMENTO = ? AND NUMERO = ?
    return null;
  }

  /// Valida que el N° de asiento no exista en Asientos.
  static Future<String?> validarAsientoUnico(
    String sNumero,
    String? sClaveActual,
    String  sIdioma,
  ) async {
    // TODO: SELECT 1 FROM ASIENTOS WHERE NUMERO = ?
    return null;
  }

  // ── Claves foráneas ──────────────────────────────────────────────────────

  /// Valida que la sucursal exista en Sucursales.
  static Future<String?> validarSucursalExiste(
    String sSucursal,
    String sIdioma,
  ) async {
    // TODO: SELECT 1 FROM SUCURSAL WHERE SUCURSAL = ?
    return null;
  }

  /// Valida que la cuenta exista en el Plan de Cuentas del ejercicio.
  static Future<String?> validarCuentaExiste(
    String sEjercicio,
    String sCuenta,
    String sIdioma,
  ) async {
    // TODO: SELECT 1 FROM PLAN_CUENTAS WHERE EJERCICIO = ? AND CUENTA = ?
    return null;
  }

  /// Valida que el proveedor exista en Proveedores.
  static Future<String?> validarProveedorExiste(
    String sProveedor,
    String sIdioma,
  ) async {
    // TODO: SELECT 1 FROM PROVEEDORES WHERE NOMBRE = ?
    return null;
  }

  // ── Vigencia de timbrados ────────────────────────────────────────────────

  /// Valida que la fecha de compra esté dentro de la vigencia del timbrado.
  static Future<String?> validarCompraDentroVigencia(
    String sTimbradoNumero,
    String sFechaCompra,
    String sIdioma,
  ) async {
    // TODO: SELECT 1 FROM TIMBRADOS_PROVEEDORES WHERE TIMBRADO_NUMERO = ?
    //          AND FECHA_INICIO <= ? AND (FECHA_FIN IS NULL OR FECHA_FIN >= ?)
    return null;
  }

  /// Valida que la fecha de venta esté dentro de la vigencia del timbrado.
  static Future<String?> validarVentaDentroVigencia(
    String sTimbradoNumero,
    String sFechaVenta,
    String sIdioma,
  ) async {
    // TODO: SELECT 1 FROM TIMBRADOS_PROPIOS WHERE TIMBRADO_NUMERO = ?
    //          AND FECHA_INICIO <= ? AND (FECHA_FIN IS NULL OR FECHA_FIN >= ?)
    return null;
  }

  // ── Cuentas contra el Plan asentable del ejercicio y la sucursal ─────────

  /// Valida que las cuentas elegidas en Cuentas Asignadas pertenezcan al Plan de Cuentas asentable del ejercicio y la sucursal del registro.
  ///
  /// [listIdsAsignadas]: identificadores (> 0) de las cuentas elegidas.
  /// [listCuentasPlan]: filas del Plan ya cargadas (ContaService.listarCuentas del ejercicio y la sucursal).
  static Future<String?> validarCuentasAsignadasEnPlan(
    List<int> listIdsAsignadas,
    List<Map<String, dynamic>> listCuentasPlan,
    String sIdioma,
  ) async {
    if (listIdsAsignadas.isEmpty || listCuentasPlan.isEmpty) return null;
    final Set<int> setIdsPlan = listCuentasPlan
        .where((Map<String, dynamic> o) => (o['asentable'] ?? ClaseSiNo.no).toString().trim() == ClaseSiNo.si)
        .map((Map<String, dynamic> o) => (o['identificador'] as num?)?.toInt() ?? 0)
        .toSet();
    if (!listIdsAsignadas.every(setIdsPlan.contains)) {
      return ClaseIdiomas.getTexto('ctaErrCuentaNoPertenece', sIdioma);
    }
    return null;
  }

  /// Valida que la cuenta (y la subcuenta, si se indicó) de una fila del asiento exista en el Plan asentable del ejercicio y la sucursal.
  ///
  /// [oCuenta]: fila del Plan que devuelve ClaseAsientosLogica.buscarCuentaEnPlan (null si no existe o si es ambigua en el Plan).
  /// [bCuentaEnPlan]: true si el número de cuenta existe en el Plan asentable con alguna subcuenta (permite distinguir la subcuenta inexistente de la cuenta inexistente).
  /// [sNumeroCuenta] y [sNumeroSubcuenta]: lo escrito en la fila, solo para el texto del mensaje.
  /// Devuelve el texto del error o null: cuenta inexistente o no asentable (asiErrCuentaNoExiste), subcuenta que no está en esa cuenta (asiErrSubcNoValida) o cuenta con varias
  /// subcuentas sin indicar cuál (asiErrCuentaAmbigua).
  static Future<String?> validarCuentaEnPlan(
    Map<String, dynamic>? oCuenta,
    String sIdioma, {
    bool   bCuentaEnPlan     = false,
    String sNumeroCuenta     = '',
    String sNumeroSubcuenta  = '',
  }) async {
    if (oCuenta != null) return null;
    final String sCuenta = sNumeroCuenta.trim();
    if (!bCuentaEnPlan) {
      return ClaseIdiomas.getTexto('asiErrCuentaNoExiste', sIdioma).replaceAll('{0}', sCuenta);
    }
    final String sSub = sNumeroSubcuenta.trim();
    if (sSub.isNotEmpty) {
      return ClaseIdiomas.getTexto('asiErrSubcNoValida', sIdioma)
          .replaceAll('{0}', sSub)
          .replaceAll('{1}', sCuenta);
    }
    return ClaseIdiomas.getTexto('asiErrCuentaAmbigua', sIdioma).replaceAll('{0}', sCuenta);
  }

}
