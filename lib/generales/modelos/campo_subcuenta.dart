import '../validaciones/cap_validar.dart';
import 'campo_abm.dart';
import 'resolucion_asistida.dart';

/// Regla única del número de subcuenta (specs 02_01_Archivo_Cuentas y 02_02_Archivo_Asientos): es un campo de CARÁCTER de 5 posiciones que acepta solo dígitos entre "0" y
/// "9", se completa con ceros a la izquierda al salir del campo o al grabar y admite exactamente dos valores válidos: (a) el campo totalmente vacío, que queda vacío
/// (nunca "00000", que no es un valor válido) o (b) entre "00001" y "99999", ambos incluidos.
///
/// Todos los formularios que piden el número de subcuenta (Cuentas, Asientos, Compras, Ventas y Retenciones) deben crear el campo con [crear]: así la regla completa
/// (tipo carácter, ancho 5, solo dígitos, ceros a la izquierda y validación del rango) vive en un solo lugar y ningún formulario nuevo puede ignorarla.
abstract final class ClaseCampoSubcuenta {

  /// Crea la especificación del campo del número de subcuenta con la regla completa aplicada. [sEtiqueta] es el texto visible del campo (ej: "Subc." o "N° de subcuenta") y se
  /// usa también en el mensaje de error de rango. Las funciones de búsqueda asistida se pasan solo cuando la celda es asistida (Asientos).
  static ClaseCampoAbm crear({
    required String sClave,
    required String sEtiqueta,
    List<String> listClavesLimpieza = const <String>[],
    String? sEtiquetaGrilla,
    String? sGrupo,
    String? sHint,
    String? sTituloBuscar,
    Future<List<Map<String, String>>?> Function(Map<String, String> mapValores)? funcBuscarAsistida,
    Future<ClaseResolucionAsistida?> Function(Map<String, String> mapValores, String sTexto)? funcResolverAsistida,
  }) {
    return ClaseCampoAbm(
      oTipo                : EnumTipoCampoAbm.texto,
      sClave               : sClave,
      sEtiqueta            : sEtiqueta,
      sEtiquetaGrilla      : sEtiquetaGrilla,
      bCompletarCeros      : true,
      bSoloDigitos         : true,
      funcBuscarAsistida   : funcBuscarAsistida,
      funcResolverAsistida : funcResolverAsistida,
      funcValidarCampo     : (String sValor, String sIdioma) => ClaseCapValidar.validarNumeroSubcuenta(sValor, sEtiqueta, sIdioma),
      iAnchoCaracteres     : 5,
      listClavesLimpieza   : listClavesLimpieza,
      oAlineacion          : EnumAlineacion.izquierda,
      sGrupo               : sGrupo,
      sHint                : sHint,
      sTituloBuscar        : sTituloBuscar,
    );
  }
}
