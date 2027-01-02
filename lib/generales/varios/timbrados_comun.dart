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

  /// Los campos de un timbrado de PROVEEDOR sin el Proveedor (cada consumidor agrega el suyo): N° de timbrado, Fecha de inicio, Fecha de fin, Medio de generación y las seis
  /// afectaciones (Sí/No), con las mismas etiquetas, anchos y validaciones que la pantalla Timbrados de Proveedores. Los usan esa pantalla (que antepone el campo Proveedor), el
  /// alta rápida desde Archivo Compras (ver ClaseCompras._agregarTimbrado) y el alta rápida desde Retenciones a Clientes (que pide «Afecta a Retenciones» = Sí por defecto con
  /// sAfectaRetencionDefecto), así las vistas muestran lo mismo y validan con las mismas reglas.
  static List<ClaseCampoAbm> crearCamposProveedor(String sIdioma, {String sAfectaRetencionDefecto = ClaseSiNo.no}) {
    return <ClaseCampoAbm>[
      // 1. Número de Timbrado.
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarNumeroTimbrado(sValor, ClaseIdiomas.getTexto('timNumeroTimbrado', sIdioma), sIdioma),
        iAnchoCaracteres : 8,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'numero',
        sEtiqueta        : ClaseIdiomas.getTexto('timNumeroTimbrado', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaTimbrado', sIdioma),
      ),
      // 2. Fecha de Inicio (obligatoria; no puede ser anterior al 01/01/2020).
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseTimbradosComun.validarFechaVigencia('timFechaInicio', sValor, sIdioma),
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fechaInicio',
        sEtiqueta        : ClaseIdiomas.getTexto('timFechaInicio', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaFechaInicio', sIdioma),
      ),
      // 3. Fecha de Fin (opcional: vacía = NULL en la base, como en la Facturación Electrónica).
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseTimbradosComun.validarFechaVigencia('timFechaFin', sValor, sIdioma),
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fechaFin',
        sEtiqueta        : ClaseIdiomas.getTexto('timFechaFin', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaFechaFin', sIdioma),
      ),
      // 4. Medio de Generación.
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(ClaseMedioGeneracion.getListOpciones(sIdioma)),
        listOpciones     : ClaseMedioGeneracion.getListOpciones(sIdioma),
        listValores      : ClaseMedioGeneracion.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'medioGeneracion',
        sEtiqueta        : ClaseIdiomas.getTexto('timMedioGeneracion', sIdioma),
        sValorDefecto    : ClaseMedioGeneracion.autoImpresores,
      ),
      // 5-10. Afectaciones (Sí/No): al menos una tiene que estar en "Sí".
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaAutofactura',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaAutoFactura', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaAutoFactura', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaFactura',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaFactura', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaFactura', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaNotaCredito',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaNotaCredito', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaNotaCredito', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaNotaDebito',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaNotaDebito', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaNotaDebito', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaNotaRemision',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaNotaRemision', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaNotaRemision', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaRetencion',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaRetencion', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaRetencion', sIdioma),
        sValorDefecto    : sAfectaRetencionDefecto,
      ),
    ];
  }

  /// Valida una fecha de vigencia de un timbrado (Fecha de Inicio o Fecha de Fin): del 01/01/2020 al 31/12 del año siguiente (ClaseFechas). El valor vacío se acepta
  /// porque la Fecha de Fin es opcional: en la Facturación Electrónica (MEDGEN=7) la vigencia no tiene fecha de fin y en la base queda NULL.
  static String? validarFechaVigencia(String sClaveEtiqueta, String sValor, String sIdioma) {
    return ClaseCapValidar.validarFechaEnRango(sValor, ClaseIdiomas.getTexto(sClaveEtiqueta, sIdioma),
        DateTime(ClaseFechas.iAnoMinimo, 1, 1), DateTime(ClaseFechas.getAnoMaximoVigencia(), 12, 31), sIdioma);
  }

  /// Fecha de fin de vigencia que se asume para la validación cuando un timbrado no tiene Fecha de fin (vacía o NULL): el 31/12/2099.
  static DateTime getFechaFinPorDefecto() => DateTime(2099, 12, 31);

  /// Vigencia de un timbrado en una fecha (specs 01_06 y 01_07: la Fecha de inicio es obligatoria y la Fecha de fin es opcional; en los Documentos Electrónicos la vigencia no tiene
  /// fecha de fin). Devuelve true SOLO si la fecha cae dentro de la vigencia: desde la Fecha de inicio (inclusive) y hasta la Fecha de fin (inclusive) cuando la tiene; sin Fecha de fin
  /// (vacía o NULL) la vigencia llega hasta el 31/12/2099 (getFechaFinPorDefecto). Sin fecha (nula o ilegible: la Fecha de la compra vacía, NULL o a medio escribir) o sin Fecha de
  /// inicio la vigencia no se puede comprobar, así que devuelve false: ningún timbrado es elegible.
  static bool esVigenteEnFecha(Map<String, dynamic> oTimbrado, DateTime? fFecha) {
    if (fFecha == null) return false;
    final DateTime? fInicio = funcParsearFecha((oTimbrado['fechaInicio'] ?? '').toString());
    if (fInicio == null) return false;
    if (fFecha.isBefore(DateTime(fInicio.year, fInicio.month, fInicio.day))) return false;
    final DateTime fFin = funcParsearFecha((oTimbrado['fechaFin'] ?? '').toString()) ?? getFechaFinPorDefecto();
    if (fFecha.isAfter(DateTime(fFin.year, fFin.month, fFin.day))) return false;
    return true;
  }

  /// Un timbrado es de retenciones cuando AFECTA A RETENCIONES: TIM_AFERET = 'T' en la base (la API lo devuelve como 'afectaRetencion' = 'S'). Punto único de la regla: la
  /// búsqueda asistida del Timbrado N° de Retenciones a Clientes lista solo estos timbrados (junto con el estado activo y la vigencia) y al grabar se rechaza cualquier otro.
  static bool esDeRetencion(Map<String, dynamic> oTimbrado) =>
      (oTimbrado['afectaRetencion'] ?? ClaseSiNo.no).toString().trim().toUpperCase() == ClaseSiNo.si;

  /// Timbrados que se pueden usar en una retención: ACTIVOS (estado 'A'), que AFECTAN A RETENCIONES (esDeRetencion) y VIGENTES en la fecha de la retención
  /// (esVigenteEnFecha). Los devuelve ordenados por fecha de inicio descendente y luego por número: es la lista de la búsqueda asistida del Timbrado N° de Retenciones a
  /// Clientes (timbrados de proveedores) y de Retenciones a Proveedores (timbrados propios). Con la fecha vacía o nula ninguno es elegible (esVigenteEnFecha devuelve false).
  static List<Map<String, dynamic>> listDeRetencionVigentes(List<Map<String, dynamic>> listTimbrados, DateTime? fFecha) {
    final List<Map<String, dynamic>> listFiltrados = listTimbrados.where((Map<String, dynamic> o) =>
        (o['estado'] ?? 'A').toString() == 'A' && esDeRetencion(o) && esVigenteEnFecha(o, fFecha)).toList();
    listFiltrados.sort((Map<String, dynamic> oA, Map<String, dynamic> oB) {
      final DateTime? fInicioA = funcParsearFecha((oA['fechaInicio'] ?? '').toString());
      final DateTime? fInicioB = funcParsearFecha((oB['fechaInicio'] ?? '').toString());
      if (fInicioA != null && fInicioB != null) {
        final int iOrden = fInicioB.compareTo(fInicioA);
        if (iOrden != 0) return iOrden;
      }
      return (oA['numero'] ?? '').toString().compareTo((oB['numero'] ?? '').toString());
    });
    return listFiltrados;
  }

  /// Timbrados ACTIVOS cuyo número coincide con el escrito: por defecto SOLO los que afectan a retenciones (la resolución del Timbrado N° de la cabecera de las dos
  /// pantallas de retenciones: la vigencia que se muestra, la ambigüedad y el identificador que viaja al backend). Con bSoloDeRetencion: false devuelve también los demás,
  /// para distinguir al grabar «el Timbrado N° no existe» de «el Timbrado N° no afecta a las retenciones».
  static List<Map<String, dynamic>> listDeRetencionPorNumero(List<Map<String, dynamic>> listTimbrados, String sNumero, {bool bSoloDeRetencion = true}) {
    final String sClave = sNumero.trim();
    if (sClave.isEmpty) return <Map<String, dynamic>>[];
    return listTimbrados.where((Map<String, dynamic> o) =>
        (o['estado'] ?? 'A').toString() == 'A' &&
        (o['numero'] ?? '').toString().trim() == sClave &&
        (!bSoloDeRetencion || esDeRetencion(o))).toList();
  }

  /// Etiqueta visible de un timbrado en las búsquedas asistidas: el número y su vigencia traducida ('00123456 - Vigente desde 01/01/2026 - Vigente hasta 31/12/2026'; sin Fecha de
  /// fin, solo 'Vigente desde', como en los Documentos Electrónicos). Con bConProveedor se intercala el nombre del proveedor después del número ('00123456 - PROVEEDOR S.A. -
  /// Vigente desde …'): la búsqueda del Timbrado N° de Retenciones a Clientes lista los timbrados de TODOS los proveedores y así se distingue uno de otro. Punto único de la
  /// etiqueta (Archivo Compras y Retenciones a Clientes); las claves de la vigencia viven en idiomas_catalogos.dart (catVigenteDesde / catVigenteHasta), compartidas por las dos.
  static String getEtiquetaTimbrado(Map<String, dynamic> oTimbrado, String sIdioma, {bool bConProveedor = false}) {
    final String sNumero    = (oTimbrado['numero']          ?? '').toString().trim();
    final String sProveedor = (oTimbrado['proveedorNombre'] ?? '').toString().trim();
    final String sInicio    = (oTimbrado['fechaInicio']     ?? '').toString().trim();
    final String sFin       = (oTimbrado['fechaFin']        ?? '').toString().trim();
    final List<String> listPartes = <String>[
      sNumero,
      if (bConProveedor && sProveedor.isNotEmpty) sProveedor,
      if (sInicio.isNotEmpty) '${ClaseIdiomas.getTexto('catVigenteDesde', sIdioma)} $sInicio',
      if (sFin.isNotEmpty)    '${ClaseIdiomas.getTexto('catVigenteHasta', sIdioma)} $sFin',
    ];
    return listPartes.join(' - ');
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
