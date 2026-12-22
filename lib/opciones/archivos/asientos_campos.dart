import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';

/// Especificación de los campos de la pantalla Asientos (spec 02_02_Archivo_Asientos).
///
/// Cabecera: Ejercicio, Sucursal, Fecha y Asiento N°, los cuatro en una sola fila (iFila: 1) con la etiqueta arriba de cada campo (bEtiquetaArriba: el ancho de cada campo es el
/// mayor entre el de su control y el de su etiqueta, y la etiqueta se alinea a la derecha en los numéricos y a la izquierda en el resto); Comentarios va al final del formulario,
/// después de los detalles (sClaveCampoAlPie de ClaseFormularioCabeceraDetalle).
///
/// Detalle: Cuenta N° (asistida escribible: se escribe el número y se resuelve al salir, o ENTER/tap con la celda vacía abre la búsqueda), Subc. (numérica, igual que en Cuentas:
/// solo dígitos, se completa con ceros a la izquierda y se valida entre 00001 y 99999), Nombre de la cuenta (deshabilitado, lo completa la cuenta), Debe, Haber y Concepto (columna
/// expansible). El ID de la cuenta (cuentaId) viaja al backend en una columna oculta.
abstract final class ClaseAsientosCampos {

  /// Cabecera. Recibe los valores por defecto del ejercicio y de la sucursal (los del encabezado de la pantalla) y la búsqueda asistida de sucursales.
  static List<ClaseCampoAbm> crearCamposCabecera({
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarSucursales,
    required String sEjercicio,
    required String sIdioma,
    required String sSucursal,
  }) {

    return <ClaseCampoAbm>[
      ClaseCampoAbm(
        bEtiquetaArriba  : true,
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarEjercicio(sValor, ClaseIdiomas.getTexto('asiEjercicio', sIdioma), sIdioma),
        iAnchoCaracteres : 4,
        iAnchoEtiqueta   : 11,
        iFila            : 1,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ejercicio',
        sEtiqueta        : ClaseIdiomas.getTexto('asiEjercicio', sIdioma),
        sMascara         : '9.999',
        sValorDefecto    : sEjercicio,
      ),

      ClaseCampoAbm(
        bEtiquetaArriba    : true,
        bObligatorio       : true,
        funcBuscarAsistida : funcBuscarSucursales,
        iAnchoCaracteres   : 47,
        iAnchoEtiqueta     : 10,
        iFila              : 1,
        oTipo              : EnumTipoCampoAbm.texto,
        sClave             : 'sucursal',
        sClaveEtiqueta     : 'sucursalEtiqueta',
        sEtiqueta          : ClaseIdiomas.getTexto('asiSucursal', sIdioma),
        sHint              : ClaseIdiomas.getTexto('asiHintSucursal', sIdioma),
        sTituloBuscar      : ClaseIdiomas.getTexto('asiSucursal', sIdioma),
        sValorDefecto      : sSucursal,
      ),

      ClaseCampoAbm(
        bEtiquetaArriba  : true,
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarFechaNoAnterior(sValor, ClaseIdiomas.getTexto('asiFecha', sIdioma),
            DateTime(ClaseFechas.iAnoMinimo, 1, 1), sIdioma),
        iAnchoCaracteres : 10,
        iAnchoEtiqueta   : 8,
        iFila            : 1,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fecha',
        sEtiqueta        : ClaseIdiomas.getTexto('asiFecha', sIdioma),
      ),

      ClaseCampoAbm(
        bEtiquetaArriba       : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 6,
        iAnchoEtiqueta        : 11,
        iFila                 : 1,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'numero',
        sEtiqueta             : ClaseIdiomas.getTexto('asiNumero', sIdioma),
      ),

      ClaseCampoAbm(
        iAnchoCaracteres : 60,
        iMaxComentario   : 500,
        oTipo            : EnumTipoCampoAbm.comentario,
        sClave           : 'comentarios',
        sEtiqueta        : ClaseIdiomas.getTexto('asiComentarios', sIdioma),
        sHint            : ClaseIdiomas.getTexto('asiHintComentarios', sIdioma),
      ),
    ];

  }

  /// Columnas de la grilla de detalles. Las dos primeras (Cuenta N° y Subc.) son asistidas escribibles: se escribe el número y se resuelve al salir de la celda.
  static List<ClaseCampoAbm> crearCamposDetalle({
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarCuentas,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarSubcuentas,
    required Future<Map<String, String>?> Function(Map<String, String> mapValores, String sTexto) funcResolverCuenta,
    required Future<Map<String, String>?> Function(Map<String, String> mapValores, String sTexto) funcResolverSubcuenta,
    required String sIdioma,
  }) {

    return <ClaseCampoAbm>[
      ClaseCampoAbm(
        bObligatorio         : true,
        funcBuscarAsistida   : funcBuscarCuentas,
        funcResolverAsistida : funcResolverCuenta,
        iAnchoCaracteres     : 16,
        listClavesLimpieza   : const <String>['subcuenta', 'nombreCuenta', 'cuentaId'],
        oTipo                : EnumTipoCampoAbm.texto,
        sClave               : 'cuenta',
        sEtiqueta            : ClaseIdiomas.getTexto('detCuenta', sIdioma),
        sHint                : ClaseIdiomas.getTexto('detHintCuenta', sIdioma),
        sTituloBuscar        : ClaseIdiomas.getTexto('detCuenta', sIdioma),
      ),

      ClaseCampoAbm(
        bCompletarCeros      : true,
        funcBuscarAsistida   : funcBuscarSubcuentas,
        funcResolverAsistida : funcResolverSubcuenta,
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarNumeroSubcuenta(sValor, ClaseIdiomas.getTexto('detSubcuenta', sIdioma), sIdioma),
        iAnchoCaracteres     : 5,
        listClavesLimpieza   : const <String>['nombreCuenta'],
        oAlineacion          : EnumAlineacion.izquierda,
        oTipo                : EnumTipoCampoAbm.numero,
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

      // Columna oculta: transporta el IDENTIFICADOR de la cuenta al backend (la existencia de un registro siempre se valida por identificador, jamás por el número).
      ClaseCampoAbm(
        bEnGrilla             : false,
        bOculto               : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        oTipo                 : EnumTipoCampoAbm.texto,
        sClave                : 'cuentaId',
        sEtiqueta             : 'ID de la cuenta',
      ),
    ];

  }

}
