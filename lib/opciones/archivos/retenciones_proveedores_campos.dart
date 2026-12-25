import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/campo_subcuenta.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/modelos/resolucion_asistida.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';

/// Campos de Retenciones a Proveedores (specs 02_04_01 y 02_04_02): cabecera
/// con dos grupos (Generales y Detalles) y columnas de la grilla de detalles.
///
/// Disposición: la pestaña Generales lleva los datos de la cabecera y al
/// final, después de la grilla de la pestaña Detalles, el campo Comentarios.
/// Los importes de la factura (Fecha Factura, Exentas, Gravadas, I.V.A.,
/// Imponible Renta y Total) se escriben a mano hasta que la búsqueda de
/// Facturas los coloque automáticamente; los porcentajes y los importes
/// retenidos de la retención son manuales (solo los dos totales son suma).
abstract final class ClaseRetencionesProveedoresCampos {

  // ── Campos de la cabecera ──────────────────────────────────────────
  //
  // Orden visual = orden de declaración (la fila se coloca donde aparece su
  // primer campo; dentro de la fila, los campos van en orden de declaración).

  /// Cabecera: recibe la búsqueda asistida del Proveedor (el código viaja en el campo 'proveedor' y lo que se ve es 'Código - Nombre' en 'proveedorEtiqueta') y el alta rápida de un
  /// proveedor desde el botón Agregar de esa búsqueda (ClaseProveedoresAsistido).
  static List<ClaseCampoAbm> crearCamposCabecera(
    String sIdioma, {
    required Future<Map<String, String>?> Function(Map<String, String> mapValores) funcAgregarProveedor,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarProveedores,
  }) {

    final int iAnchoEtiquetasPrimeraColumna = 29;

    return <ClaseCampoAbm>[

      // ── Generales ──────────────────────────────────────────────────
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarEjercicio(sValor, ClaseIdiomas.getTexto('retEjercicio', sIdioma), sIdioma),
        iAnchoCaracteres : 4,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 1,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ejercicio',
        sEtiqueta        : ClaseIdiomas.getTexto('retEjercicio', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('retGrillaEjercicio', sIdioma),
        sMascara         : '9.999',
        sGrupo           : 'retGenerales',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : 47,
        iAnchoEtiqueta   : 13,
        iFila            : 1,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'sucursal',
        sEtiqueta        : ClaseIdiomas.getTexto('retSucursal', sIdioma),
        sGrupo           : 'retGenerales',
        sHint            : ClaseIdiomas.getTexto('retHintSucursal', sIdioma),
      ),
      ClaseCampoAbm(
        bEnGrilla             : false,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 6,
        iAnchoEtiqueta        : 18,
        iFila                 : 1,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'numeroAsiento',
        sEtiqueta             : ClaseIdiomas.getTexto('retNumeroAsiento', sIdioma),
        sGrupo                : 'retGenerales',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarFechaAnoActualOAnterior(sValor, ClaseIdiomas.getTexto('retFecha', sIdioma), sIdioma),
        iAnchoCaracteres : 10,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 2,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fecha',
        sEtiqueta        : ClaseIdiomas.getTexto('retFecha', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('retGrillaFecha', sIdioma),
        sGrupo           : 'retGenerales',
      ),
      ClaseCampoAbm(
        bObligatorio        : true,
        funcAgregarAsistida : funcAgregarProveedor,
        funcBuscarAsistida  : funcBuscarProveedores,
        iAnchoCaracteres    : 48,
        iAnchoEtiqueta      : iAnchoEtiquetasPrimeraColumna,
        iFila               : 3,
        oTipo               : EnumTipoCampoAbm.texto,
        sClave              : 'proveedor',
        sClaveEtiqueta      : 'proveedorEtiqueta',
        sEtiqueta           : ClaseIdiomas.getTexto('retProveedor', sIdioma),
        sEtiquetaAgregar    : ClaseIdiomas.getTexto('catAgregarProveedor', sIdioma),
        sGrupo              : 'retGenerales',
        sHint               : ClaseIdiomas.getTexto('retHintProveedor', sIdioma),
        sTituloBuscar       : ClaseIdiomas.getTexto('retProveedor', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseTipoIdentificacion.getListOpciones(sIdioma)),
        iAnchoEtiqueta   : 21,
        iFila            : 3,
        listOpciones     : ClaseTipoIdentificacion.getListOpciones(sIdioma),
        listValores      : ClaseTipoIdentificacion.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'tipoIdentificacion',
        sEtiqueta        : ClaseIdiomas.getTexto('retTipoIdentificacion', sIdioma),
        sGrupo           : 'retGenerales',
        sValorDefecto    : ClaseTipoIdentificacion.ruc,
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : 17,
        iFila                 : 3,
        oTipo                 : EnumTipoCampoAbm.texto,
        sClave                : 'identificacion',
        sEtiqueta             : ClaseIdiomas.getTexto('retIdentificacion', sIdioma),
        sGrupo                : 'retGenerales',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarNumeroDocumento(sValor, ClaseIdiomas.getTexto('retComprobanteRetencion', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 4,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'comprobanteRetencion',
        sEtiqueta        : ClaseIdiomas.getTexto('retComprobanteRetencion', sIdioma),
        sGrupo           : 'retGenerales',
        sMascara         : '999-999-9999999',
      ),
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarDigitosExactosOpcional(sValor, ClaseIdiomas.getTexto('retTimbrado', sIdioma), 8, sIdioma),
        iAnchoCaracteres : 8,
        iAnchoEtiqueta   : 12,
        iFila            : 4,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'timbrado',
        sEtiqueta        : ClaseIdiomas.getTexto('retTimbrado', sIdioma),
        sGrupo           : 'retGenerales',
        sMascara         : '99999999',
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        iAnchoEtiqueta        : 20,
        iFila                 : 4,
        oTipo                 : EnumTipoCampoAbm.fecha,
        sClave                : 'vigenteDesde',
        sEtiqueta             : ClaseIdiomas.getTexto('retVigenteDesde', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('retGrillaVigenteDesde', sIdioma),
        sGrupo                : 'retGenerales',
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        iAnchoEtiqueta        : 20,
        iFila                 : 4,
        oTipo                 : EnumTipoCampoAbm.fecha,
        sClave                : 'vigenteHasta',
        sEtiqueta             : ClaseIdiomas.getTexto('retVigenteHasta', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('retGrillaVigenteHasta', sIdioma),
        sGrupo                : 'retGenerales',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarNumeroDocumento(sValor, ClaseIdiomas.getTexto('retFactura', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 5,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'factura',
        sEtiqueta        : ClaseIdiomas.getTexto('retFactura', sIdioma),
        sGrupo           : 'retGenerales',
        sMascara         : '999-999-9999999',
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 10,
        iAnchoEtiqueta   : 13,
        iFila            : 5,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fechaFactura',
        sEtiqueta        : ClaseIdiomas.getTexto('retFechaFactura', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('retGrillaFechaFactura', sIdioma),
        sGrupo           : 'retGenerales',
      ),

      // Importes de la factura
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 6,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'exentas',
        sEtiqueta        : ClaseIdiomas.getTexto('retExentas', sIdioma),
        sGrupo           : 'retGenerales',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 7,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'gravadas',
        sEtiqueta        : ClaseIdiomas.getTexto('retGravadas', sIdioma),
        sGrupo           : 'retGenerales',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 8,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'iva',
        sEtiqueta        : ClaseIdiomas.getTexto('retIva', sIdioma),
        sGrupo           : 'retGenerales',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 9,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'imponibleRenta',
        sEtiqueta        : ClaseIdiomas.getTexto('retImponibleRenta', sIdioma),
        sGrupo           : 'retGenerales',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        bEsTotal         : true,
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 10,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'total',
        sEtiqueta        : ClaseIdiomas.getTexto('retTotal', sIdioma),
        sGrupo           : 'retGenerales',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 60,
        iMaxComentario   : 500,
        oTipo            : EnumTipoCampoAbm.comentario,
        sClave           : 'comentarios',
        sEtiqueta        : ClaseIdiomas.getTexto('retComentarios', sIdioma),
        sGrupo           : 'retGenerales',
        sHint            : ClaseIdiomas.getTexto('retHintComentarios', sIdioma),
      ),

      // ── Detalles: los 8 campos (filas 1 a 8) y, debajo, la grilla ────
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('retValorTransaccionSinIva', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 1,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'valorTransaccionSinIva',
        sEtiqueta        : ClaseIdiomas.getTexto('retValorTransaccionSinIva', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('retGrillaValorSinIva', sIdioma),
        sGrupo           : 'retDetalles',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('retIvaIncluido', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 2,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ivaIncluido',
        sEtiqueta        : ClaseIdiomas.getTexto('retIvaIncluido', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('retGrillaIvaIncluido', sIdioma),
        sGrupo           : 'retDetalles',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        bEsTotal              : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 3,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'valorTotalTransaccion',
        sEtiqueta             : ClaseIdiomas.getTexto('retValorTotalTransaccion', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('retGrillaValorTotal', sIdioma),
        sGrupo                : 'retDetalles',
        sMascara              : '999.999.999.999',
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 2,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 4,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'retencionIvaPorcentaje',
        sEtiqueta        : ClaseIdiomas.getTexto('retRetencionIva', sIdioma),
        sGrupo           : 'retDetalles',
        sMascara         : '99',
        sValorDefecto    : '30',
      ),
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('retImporteRetenidoIva', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 5,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'importeRetenidoIva',
        sEtiqueta        : ClaseIdiomas.getTexto('retImporteRetenidoIva', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('retGrillaIvaRetenido', sIdioma),
        sGrupo           : 'retDetalles',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 2,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 6,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'retencionRentaPorcentaje',
        sEtiqueta        : ClaseIdiomas.getTexto('retRetencionRenta', sIdioma),
        sGrupo           : 'retDetalles',
        sMascara         : '99',
      ),
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('retImporteRetenidoRenta', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 7,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'importeRetenidoRenta',
        sEtiqueta        : ClaseIdiomas.getTexto('retImporteRetenidoRenta', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('retGrillaRentaRetenida', sIdioma),
        sGrupo           : 'retDetalles',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        bEsTotal              : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 8,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'importeTotalRetencion',
        sEtiqueta             : ClaseIdiomas.getTexto('retImporteTotalRetencion', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('retGrillaTotalRetenido', sIdioma),
        sGrupo                : 'retDetalles',
        sMascara              : '999.999.999.999',
      ),
    ];
  }

  // ── Columnas de la grilla de detalles ───────────────────────────────────

  /// Columnas de la grilla de detalles. Las dos primeras (Cuenta N° y Subc.) son asistidas escribibles: se escribe el número y se resuelve al salir de la celda, y con la
  /// celda vacía ENTER o un toque abren la búsqueda asistida en el Plan de Cuentas del ejercicio y la sucursal de la cabecera (ver ClasePlanCuentasAsistido).
  static List<ClaseCampoAbm> crearCamposDetalle({
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarCuentas,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarSubcuentas,
    required Future<ClaseResolucionAsistida?> Function(Map<String, String> mapValores, String sTexto) funcResolverCuenta,
    required Future<ClaseResolucionAsistida?> Function(Map<String, String> mapValores, String sTexto) funcResolverSubcuenta,
    required String sIdioma,
  }) {

    return <ClaseCampoAbm>[
      ClaseCampoAbm(
        funcBuscarAsistida   : funcBuscarCuentas,
        funcResolverAsistida : funcResolverCuenta,
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarFormatoCuenta(sValor, ClaseIdiomas.getTexto('detCuenta', sIdioma), sIdioma),
        iAnchoCaracteres     : 16,
        listClavesLimpieza   : const <String>['subcuenta', 'nombreCuenta'],
        oTipo                : EnumTipoCampoAbm.texto,
        sClave               : 'cuenta',
        sEtiqueta            : ClaseIdiomas.getTexto('detCuenta', sIdioma),
        sHint                : ClaseIdiomas.getTexto('detHintCuenta', sIdioma),
        sTituloBuscar        : ClaseIdiomas.getTexto('detCuenta', sIdioma),
      ),
      ClaseCampoSubcuenta.crear(
        funcBuscarAsistida   : funcBuscarSubcuentas,
        funcResolverAsistida : funcResolverSubcuenta,
        listClavesLimpieza   : const <String>['nombreCuenta'],
        sClave               : 'subcuenta',
        sEtiqueta            : ClaseIdiomas.getTexto('detSubcuenta', sIdioma),
        sHint                : ClaseIdiomas.getTexto('detHintSubcuenta', sIdioma),
        sTituloBuscar        : ClaseIdiomas.getTexto('detSubcuenta', sIdioma),
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 40,
        oTipo                 : EnumTipoCampoAbm.texto,
        sClave                : 'nombreCuenta',
        sEtiqueta             : ClaseIdiomas.getTexto('detNombreCuenta', sIdioma),
        sHint                 : ClaseIdiomas.getTexto('detHintNombreCuenta', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'debe',
        sEtiqueta        : ClaseIdiomas.getTexto('detDebe', sIdioma),
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'haber',
        sEtiqueta        : ClaseIdiomas.getTexto('detHaber', sIdioma),
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        bColumnaExpansible: true,
        iAnchoCaracteres  : 60,
        iAnchoVisible     : 15,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'concepto',
        sEtiqueta         : ClaseIdiomas.getTexto('detConcepto', sIdioma),
        sHint             : ClaseIdiomas.getTexto('detHintConcepto', sIdioma),
      ),
    ];
  }

}
