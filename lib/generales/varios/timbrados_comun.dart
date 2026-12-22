import '../idiomas/idiomas.dart';
import '../modelos/campo_abm.dart';
import '../utilitarios/formatos.dart';
import '../validaciones/cap_validar.dart';
import 'listas.dart';

/// Campos, validaciones y auto-cálculos compartidos por Timbrados Propios y
/// Timbrados de Proveedores (los 5 campos comunes de la spec).
abstract final class ClaseTimbradosComun {

  /// Los 5 campos comunes, en el orden de la spec: N° de timbrado,
  /// Fecha de inicio, Fecha de fin, Afecta a, Medio de generación.
  static List<ClaseCampoAbm> crearCampos(String sIdioma) {
    return <ClaseCampoAbm>[
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarDigitosExactos(sValor, ClaseIdiomas.getTexto('timTimbrado', sIdioma), 8, sIdioma),
        iAnchoCaracteres : 8,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'timbradoNumero',
        sEtiqueta        : ClaseIdiomas.getTexto('timTimbrado', sIdioma),
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        bVigencia        : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarFechaEnRango(sValor, ClaseIdiomas.getTexto('timFechaInicio', sIdioma),
            DateTime(ClaseFechas.iAnoMinimo, 1, 1),
            DateTime(ClaseFechas.getAnoMaximoVigencia(), 12, 31), sIdioma),
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fechaInicio',
        sEtiqueta        : ClaseIdiomas.getTexto('timFechaInicio', sIdioma),
      ),
      ClaseCampoAbm(
        bVigencia        : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarFechaEnRango(sValor, ClaseIdiomas.getTexto('timFechaFin', sIdioma),
            DateTime(ClaseFechas.iAnoMinimo, 1, 1),
            DateTime(ClaseFechas.getAnoMaximoVigencia(), 12, 31), sIdioma),
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fechaFin',
        sEtiqueta        : ClaseIdiomas.getTexto('timFechaFin', sIdioma),
      ),
      // Varios tipos de documento pueden compartir el mismo timbrado cuando
      // se piden en la misma fecha: por eso se pueden marcar varios. Se
      // guardan los códigos separados por comas (ej: 'FAC,NCR').
      ClaseCampoAbm(
        bEnGrilla        : false,
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarAlMenosUnoSeleccionado(sValor, ClaseIdiomas.getTexto('timAfectaA', sIdioma), sIdioma),
        iAnchoCaracteres : funcAnchoOpcion(ClaseAfectaA.getListOpciones(sIdioma)),
        listOpciones     : ClaseAfectaA.getListOpciones(sIdioma),
        listValores      : ClaseAfectaA.listValores,
        oTipo            : EnumTipoCampoAbm.casillas,
        sClave           : 'afectaA',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaA', sIdioma),
        sValorDefecto    : ClaseAfectaA.factura,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseMedioGeneracion.getListOpciones(sIdioma)),
        listOpciones     : ClaseMedioGeneracion.getListOpciones(sIdioma),
        listValores      : ClaseMedioGeneracion.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'medioGeneracion',
        sEtiqueta        : ClaseIdiomas.getTexto('timMedioGeneracion', sIdioma),
        sValorDefecto    : ClaseMedioGeneracion.preImpresos,
      ),
    ];
  }

  /// Validación cruzada del registro completo, común a Timbrados Propios y Timbrados de Proveedores.
  /// Las reglas están en ClaseCapValidar:
  ///   · Al menos un flag de afectación en "Sí".
  ///   · Con MEDGEN=7 (Documentos Electrónicos) la Fecha de Fin debe estar vacía.
  ///   · La Fecha de Fin no puede ser anterior a la Fecha de Inicio.
  static String? validarRegistro(Map<String, dynamic> oRegistro, String sIdioma) {
    final List<String> listAfecta = <String>[
      (oRegistro['afectaAutofactura']  ?? ClaseSiNo.no).toString(),
      (oRegistro['afectaFactura']      ?? ClaseSiNo.no).toString(),
      (oRegistro['afectaNotaCredito']  ?? ClaseSiNo.no).toString(),
      (oRegistro['afectaNotaDebito']   ?? ClaseSiNo.no).toString(),
      (oRegistro['afectaNotaRemision'] ?? ClaseSiNo.no).toString(),
      (oRegistro['afectaRetencion']    ?? ClaseSiNo.no).toString(),
    ];
    final String? sErrorAfecta = ClaseCapValidar.validarAlMenosUnSi(listAfecta, sIdioma);
    if (sErrorAfecta != null) return sErrorAfecta;

    final String sFechaIni = (oRegistro['fechaInicio']     ?? '').toString();
    final String sFechaFin = (oRegistro['fechaFin']        ?? '').toString();
    final String sMedGen   = (oRegistro['medioGeneracion'] ?? '').toString();

    final String? sErrorElectronico = ClaseCapValidar.validarFechaFinVaciaSiElectronico(
        sFechaFin, sMedGen == ClaseMedioGeneracion.documentosElectronicos, sIdioma);
    if (sErrorElectronico != null) return sErrorElectronico;

    return ClaseCapValidar.validarFechaFinPosterior(sFechaIni, sFechaFin, sIdioma);
  }

  /// Sugiere la Fecha de fin cuando está vacía y el Medio de generación es
  /// PreImpresos: el último día del mismo mes del año siguiente al de la
  /// Fecha de inicio (lo más común para esos talonarios).
  /// Ejemplo de la SET: inicio 13/11/2025 → fin 30/11/2026.
  /// El valor sugerido es editable y nunca pisa uno ya cargado.
  static Map<String, String>? actualizarCampos(Map<String, String> mapValores) {
    final String sInicio = mapValores['fechaInicio']     ?? '';
    final String sFin    = mapValores['fechaFin']        ?? '';
    final String sMedio  = mapValores['medioGeneracion'] ?? '';
    if (sFin.trim().isNotEmpty)                     return null;
    if (sMedio != ClaseMedioGeneracion.preImpresos) return null;
    final DateTime? fInicio = funcParsearFecha(sInicio);
    if (fInicio == null) return null;
    final DateTime fFin = DateTime(fInicio.year + 1, fInicio.month + 1, 0);
    return <String, String>{'fechaFin': funcFormatearFecha(fFin)};
  }

}
