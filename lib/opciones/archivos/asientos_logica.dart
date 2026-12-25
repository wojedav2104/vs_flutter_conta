import '../../generales/idiomas/idiomas.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';

/// Lógica contable y validaciones de la pantalla Asientos (spec 02_02_Archivo_Asientos), separada de la interfaz.
///
/// El Plan de cuentas lo maneja ClasePlanCuentasAsistido (lib/generales/modelos/plan_cuentas_asistido.dart), el mismo que usan las demás pantallas que piden una cuenta.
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

  /// Completa el Ejercicio tecleado con 2 dígitos al año de 4 dígitos ('26' → '2026'). La regla vive en funcCompletarEjercicio (lib/generales/utilitarios/formatos.dart), compartida
  /// con Compras y con el Plan de Cuentas.
  static String? completarEjercicio(String sValor) => funcCompletarEjercicio(sValor);

  /// Valor del Ejercicio listo para validar y grabar ('26' → '2026', '2.026' → '2026'). La regla vive en funcNormalizarEjercicio (lib/generales/utilitarios/formatos.dart).
  static String normalizarEjercicio(String sValor) => funcNormalizarEjercicio(sValor);

  // El Plan de cuentas (búsqueda asistida, claves de presentación, búsqueda y resolución de la cuenta de una fila y validación contra el Plan) vive en ClasePlanCuentas
  // (lib/generales/modelos/plan_cuentas.dart) y ClasePlanCuentasAsistido (lib/generales/modelos/plan_cuentas_asistido.dart): es el mismo para todas las pantallas que piden una cuenta.

}
