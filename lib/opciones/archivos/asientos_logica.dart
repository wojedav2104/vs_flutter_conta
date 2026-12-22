import '../../generales/idiomas/idiomas.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';

/// Lógica contable y validaciones de la pantalla Asientos (spec 02_02_Archivo_Asientos), separada de la interfaz.
///
/// El Plan de cuentas asentable del ejercicio + sucursal se consulta una sola vez y se guarda en memoria (caché de la pantalla): estas funciones trabajan sobre esa lista.
abstract final class ClaseAsientosLogica {

  // ── Validación del registro completo ─────────────────────────────────────

  /// Valida la cabecera contra la spec 02_02: el Ejercicio contable va de 2020 al año actual y la Fecha del asiento debe estar entre el 1 de enero del Ejercicio contable y la fecha
  /// de hoy (si el ejercicio es el año actual) o el 31 de diciembre del ejercicio (si es anterior). Las filas de detalle (al menos una, un solo lado del Debe o del Haber por fila y
  /// suma del Debe = suma del Haber) las valida ClaseFormularioCabeceraDetalle.
  static String? validarRegistro(Map<String, dynamic> oRegistro, String sIdioma) {
    final String sEjercicio = normalizarEjercicio((oRegistro['ejercicio'] ?? '').toString());
    final String? sErrorEjercicio = ClaseCapValidar.validarEjercicio(sEjercicio, ClaseIdiomas.getTexto('asiEjercicio', sIdioma), sIdioma);
    if (sErrorEjercicio != null) return sErrorEjercicio;
    return ClaseCapValidar.validarFechaEnEjercicio(
      (oRegistro['fecha'] ?? '').toString(),
      sEjercicio,
      ClaseIdiomas.getTexto('asiFecha', sIdioma),
      sIdioma,
    );
  }

  // ── Ejercicio ─────────────────────────────────────────────────────────────

  /// Completa el Ejercicio tecleado con 2 dígitos al año de 4 dígitos ('26' → '2026'; spec 02_02: el ejercicio va de 2020 al año actual). También devuelve el valor plano cuando
  /// llega con el separador de miles ('2.026' → '2026'). Devuelve null si no hay nada que cambiar (vacío, 4 dígitos u otra cantidad: el rango lo valida ClaseCapValidar.validarEjercicio).
  static String? completarEjercicio(String sValor) {
    final String sDigitos = sValor.replaceAll(RegExp(r'[^0-9]'), '');
    if (sDigitos.length == 2) return '20$sDigitos';
    return (sDigitos.isNotEmpty && sDigitos != sValor) ? sDigitos : null;
  }

  /// Valor del Ejercicio listo para validar y grabar ('26' → '2026', '2.026' → '2026'); cualquier otro valor queda tal cual (sin espacios).
  static String normalizarEjercicio(String sValor) => completarEjercicio(sValor) ?? sValor.trim();

  // ── Plan de cuentas: búsqueda de la cuenta de una fila ───────────────────

  /// Busca la cuenta en el Plan asentable por número de cuenta y, si se indicó, por número de subcuenta (la subcuenta se guarda con 5 dígitos: '1' → '00001').
  ///
  /// Sin subcuenta escrita: prefiere la cuenta sin subcuenta; si no hay, devuelve la única coincidencia de ese número; si hay varias, devuelve null (ambiguo: el usuario debe
  /// escribir la subcuenta). Devuelve null si la cuenta no existe en el Plan.
  static Map<String, dynamic>? buscarCuentaEnPlan(
      List<Map<String, dynamic>> listPlan, String sNumeroCuenta, String sNumeroSubcuenta) {
    final String sCuenta = _texto(sNumeroCuenta);
    if (sCuenta.isEmpty) return null;
    final List<Map<String, dynamic>> listCuenta = listPlan
        .where((Map<String, dynamic> o) => _texto(o['numeroCuenta']) == sCuenta)
        .toList();
    if (listCuenta.isEmpty) return null;
    final String sSub = _texto(sNumeroSubcuenta);
    if (sSub.isNotEmpty) {
      final String sSub5 = funcCompletarCeros(sSub, 5);
      for (final Map<String, dynamic> o in listCuenta) {
        if (_texto(o['numeroSubcuenta']) == sSub5) return o;
      }
      return null;
    }
    for (final Map<String, dynamic> o in listCuenta) {
      if (_texto(o['numeroSubcuenta']).isEmpty) return o;
    }
    return (listCuenta.length == 1) ? listCuenta.first : null;
  }

  /// true si el número de cuenta existe en el Plan asentable con alguna subcuenta (aunque la subcuenta escrita en la fila no esté en ella): permite distinguir la subcuenta
  /// inexistente de la cuenta inexistente en el mensaje de error.
  static bool getCuentaEnPlan(List<Map<String, dynamic>> listPlan, String sNumeroCuenta) {
    final String sCuenta = _texto(sNumeroCuenta);
    if (sCuenta.isEmpty) return false;
    return listPlan.any((Map<String, dynamic> o) => _texto(o['numeroCuenta']) == sCuenta);
  }

  /// Claves de la fila de detalle que completa la cuenta encontrada en el Plan: número de cuenta, número de subcuenta, nombre de la cuenta y el identificador que viaja al backend.
  static Map<String, String> mapFilaDesdePlan(Map<String, dynamic> oCuenta) {
    return <String, String>{
      'cuenta'       : _texto(oCuenta['numeroCuenta']),
      'subcuenta'    : _texto(oCuenta['numeroSubcuenta']),
      'nombreCuenta' : (oCuenta['nombre'] ?? '').toString(),
      'cuentaId'     : _texto(oCuenta['identificador']),
    };
  }

  /// Claves de la fila que se limpian cuando una cuenta o subcuenta escrita no existe en el Plan (la ventana de aviso ya se mostró al salir de la celda; al grabar, el mismo error
  /// se informa como "Fila N: …").
  static Map<String, String> getMapSinCuenta() => const <String, String>{
    'nombreCuenta' : '',
    'cuentaId'     : '',
  };

  static String _texto(dynamic oValor) => (oValor == null) ? '' : oValor.toString().trim();

}
