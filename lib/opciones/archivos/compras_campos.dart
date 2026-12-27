import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/campo_subcuenta.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/modelos/resolucion_asistida.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/iva_desglose.dart';
import '../../generales/varios/listas.dart';
import 'compras_logica.dart';

/// Campos del Libro Compras (spec 02_03): cabecera con tres grupos
/// (Generales, Detalles y Resolución 90/2021) y columnas de la grilla de
/// detalles.
///
/// Disposición de la cabecera: el grupo Generales ocupa cinco filas de 3 a 5
/// campos con la etiqueta arriba de cada control; los importes del Grupo 1
/// (Gravadas 10%, I.V.A. 10%, Gravadas 5%, I.V.A. 5%, Exentas y Total) se
/// escriben en la pestaña Detalles, uno debajo del otro (en columna, con la
/// etiqueta a la izquierda y los controles alineados) encima de la grilla
/// editable, y la Resolución 90/2021 conserva la etiqueta a la izquierda.
abstract final class ClaseComprasCampos {

  // ── Campos de la cabecera ──────────────────────────────────────────
  //
  // Orden visual = orden de declaración (la fila se coloca donde aparece su
  // primer campo; dentro de la fila, los campos van en orden de declaración).

  /// Cabecera: cinco filas de 3 a 5 campos con la etiqueta arriba de cada control (bEtiquetaArriba) y el control centrado bajo su etiqueta. iAnchoEtiqueta es la cantidad de
  /// caracteres de la etiqueta más larga entre el español y el francés más 2 (el asterisco rojo de los obligatorios). Los importes del Grupo 1 viven en la pestaña Detalles, uno por
  /// fila (uno debajo del otro) con la etiqueta a la izquierda y el mismo iAnchoEtiqueta (los controles alineados), encima de la grilla editable; los campos de la Resolución 90/2021
  /// conservan la etiqueta a la izquierda. Recibe el ejercicio y el código de la sucursal por defecto (los del alta), las búsquedas asistidas de sucursales, proveedores y
  /// timbrados del proveedor (Timbrado N°) y los altas rápidas de un proveedor y de un timbrado (botones Agregar de las
  /// búsquedas del Proveedor y del Timbrado N°). funcComentario es la regla del comentario por defecto de la compra (regla 32 de 00_03_01_ABMs): se aplica al salir de los
  /// campos Fecha, N° de comprobante y Proveedor (funcAlPerderFocoCampos) para que el texto se regenere en el instante en que cambia uno de los tres datos.
  /// funcRecordarMarangatu es el recordatorio de verificar "Enviar a Marangatú" en la pestaña Resolución 90/2021 cuando el usuario pasa Factura electrónica de Sí a No
  /// (regla 38 de 00_03_01_ABMs).
  static List<ClaseCampoAbm> crearCamposCabecera({
    required Future<Map<String, String>?> Function(Map<String, String> mapValores) funcAgregarProveedor,
    required Future<Map<String, String>?> Function(Map<String, String> mapValores) funcAgregarTimbrado,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarProveedores,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarSucursales,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarTimbrados,
    required Map<String, String>? Function(Map<String, String> mapValores) funcComentario,
    required void Function() funcRecordarMarangatu,
    required String sEjercicio,
    required String sIdioma,
    required String sSucursal,
  }) {

    // Ancho de etiqueta común de los seis importes del Grupo 1: la etiqueta más larga ("Gravadas 10%") mide 12 caracteres en español y en francés; 14 = 12 + 2 de reserva.
    // Al compartir el ancho, las etiquetas quedan alineadas a la derecha y los seis controles arrancan en la misma columna.
    const int iAnchoEtiquetaImportes = 14;

    return <ClaseCampoAbm>[

      // ── Generales · fila 1: Ejercicio, Sucursal, Fecha, Hora y N° asiento ────────────────────────────────
      ClaseCampoAbm(
        bEtiquetaArriba  : true,
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarEjercicio(sValor, ClaseIdiomas.getTexto('comEjercicio', sIdioma), sIdioma),
        iAnchoCaracteres : 4,
        iAnchoEtiqueta   : 11,
        iFila            :  1,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ejercicio',
        sEtiqueta        : ClaseIdiomas.getTexto('comEjercicio', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('comGrillaEjercicio', sIdioma),
        sGrupo           : 'comGenerales',
        sMascara         : '9.999',
        sValorDefecto    : sEjercicio,
      ),
      ClaseCampoAbm(
        bEtiquetaArriba    : true,
        bObligatorio       : true,
        funcBuscarAsistida : funcBuscarSucursales,
        iAnchoCaracteres   : 47,
        iAnchoEtiqueta     : 12,
        iFila              :  1,
        oTipo              : EnumTipoCampoAbm.texto,
        sClave             : 'sucursalCodigo',
        sClaveEtiqueta     : 'sucursal',
        sEtiqueta          : ClaseIdiomas.getTexto('comSucursal', sIdioma),
        sGrupo             : 'comGenerales',
        sHint              : ClaseIdiomas.getTexto('comHintSucursal', sIdioma),
        sTituloBuscar      : ClaseIdiomas.getTexto('comSucursal', sIdioma),
        sValorDefecto      : sSucursal,
      ),
      ClaseCampoAbm(
        bEtiquetaArriba        : true,
        bObligatorio           : true,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        funcValidarCampo       : (sValor, sIdioma) => ClaseCapValidar.validarFechaNoAnterior(sValor, ClaseIdiomas.getTexto('comFecha', sIdioma), DateTime(ClaseFechas.iAnoMinimo, 1, 1), sIdioma),
        iAnchoCaracteres       : 10,
        iAnchoEtiqueta         :  7,
        iFila                  :  1,
        oAlineacion            : EnumAlineacion.centro,
        oTipo                  : EnumTipoCampoAbm.fecha,
        sClave                 : 'fecha',
        sEtiqueta              : ClaseIdiomas.getTexto('comFecha', sIdioma),
        sEtiquetaGrilla        : ClaseIdiomas.getTexto('comGrillaFecha', sIdioma),
        sGrupo                 : 'comGenerales',
      ),
      ClaseCampoAbm(
        bEtiquetaArriba  : true,
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarHoraValida(sValor, ClaseIdiomas.getTexto('comHora', sIdioma), sIdioma),
        iAnchoCaracteres : 5,
        iAnchoEtiqueta   : 7,
        iFila            : 1,
        oTipo            : EnumTipoCampoAbm.hora,
        sClave           : 'hora',
        sEtiqueta        : ClaseIdiomas.getTexto('comHora', sIdioma),
        sGrupo           : 'comGenerales',
      ),
      ClaseCampoAbm(
        bEnGrilla             : false,
        bEtiquetaArriba       : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 6,
        iAnchoEtiqueta        : 13,
        iFila                 : 1,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'numeroAsiento',
        sEtiqueta             : ClaseIdiomas.getTexto('comNumeroAsiento', sIdioma),
        sGrupo                : 'comGenerales',
      ),

      // ── Generales · fila 2: Tipo de comprobante, N° comprobante y Cuotas ────────────────────────────────
      ClaseCampoAbm(
        bEtiquetaArriba  : true,
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(ClaseTipoDocumento.getListOpciones(sIdioma)),
        iAnchoEtiqueta   : 22,
        iFila            :  2,
        listOpciones     : ClaseTipoDocumento.getListOpciones(sIdioma),
        listValores      : ClaseTipoDocumento.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'tipoDocumento',
        sEtiqueta        : ClaseIdiomas.getTexto('comTipoDocumento', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('comGrillaTipoDocumento', sIdioma),
        sGrupo           : 'comGenerales',
        sValorDefecto    : '01',
      ),
      ClaseCampoAbm(
        bEtiquetaArriba        : true,
        bMayusculas            : true,
        bObligatorio           : true,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        funcMascara            : (mapValores) => ClaseTipoDocumento.esConMascara(mapValores['tipoDocumento'] ?? '') ? ClaseTipoDocumento.sMascaraNumero : null,
        iAnchoCaracteres       : 16,
        iAnchoEtiqueta         : 17,
        iFila                  :  2,
        oTipo                  : EnumTipoCampoAbm.texto,
        sClave                 : 'numero',
        sEtiqueta              : ClaseIdiomas.getTexto('comNumero', sIdioma),
        sEtiquetaGrilla        : ClaseIdiomas.getTexto('comGrillaNumeroDocumento', sIdioma),
        sGrupo                 : 'comGenerales',
      ),
      ClaseCampoAbm(
        bEtiquetaArriba      : true,
        funcActualizarEstado : (mapValores) => ClaseTipoDocumento.esFacturaCredito(mapValores['tipoDocumento'] ?? ''),
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarSoloEntero(sValor, ClaseIdiomas.getTexto('comCantidadCuotas', sIdioma), sIdioma),
        iAnchoCaracteres     :  3,
        iAnchoEtiqueta       : 12,
        iFila                : 2,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'cantidadCuotas',
        sEtiqueta            : ClaseIdiomas.getTexto('comCantidadCuotas', sIdioma),
        sEtiquetaGrilla      : ClaseIdiomas.getTexto('comGrillaCuotas', sIdioma),
        sGrupo               : 'comGenerales',
        sValorDefecto        : '0',
      ),

      // ── Generales · fila 3: Proveedor, Tipo de identificación e Identificación N° ───────────────────────
      ClaseCampoAbm(
        bEtiquetaArriba        : true,
        bObligatorio           : true,
        funcAgregarAsistida    : funcAgregarProveedor,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        funcBuscarAsistida     : funcBuscarProveedores,
        iAnchoCaracteres       : 48,
        iAnchoEtiqueta         : 22,
        iFila                  :  3,
        oTipo                  : EnumTipoCampoAbm.texto,
        sClave                 : 'proveedorCodigo',
        sClaveEtiqueta         : 'proveedor',
        sEtiqueta              : ClaseIdiomas.getTexto('comProveedor', sIdioma),
        sEtiquetaAgregar       : ClaseIdiomas.getTexto('catAgregarProveedor', sIdioma),
        sGrupo                 : 'comGenerales',
        sHint                  : ClaseIdiomas.getTexto('comHintProveedor', sIdioma),
        sTituloBuscar          : ClaseIdiomas.getTexto('comProveedor', sIdioma),
      ),
      ClaseCampoAbm(
        bEtiquetaArriba       : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : funcAnchoOpcion(ClaseTipoIdentificacion.getListOpciones(sIdioma)),
        iAnchoEtiqueta        : 24,
        iFila                 :  3,
        listOpciones          : ClaseTipoIdentificacion.getListOpciones(sIdioma),
        listValores           : ClaseTipoIdentificacion.listValores,
        oTipo                 : EnumTipoCampoAbm.lista,
        sClave                : 'tipoIdentificacion',
        sEtiqueta             : ClaseIdiomas.getTexto('comTipoIdentificacion', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('comGrillaTipoIdentificacion', sIdioma),
        sGrupo                : 'comGenerales',
        sValorDefecto         : ClaseTipoIdentificacion.ruc,
      ),
      ClaseCampoAbm(
        bEtiquetaArriba       : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : 19,
        iFila                 :  3,
        oTipo                 : EnumTipoCampoAbm.texto,
        sClave                : 'identificacion',
        sEtiqueta             : ClaseIdiomas.getTexto('comIdentificacion', sIdioma),
        sGrupo                : 'comGenerales',
      ),

      // ── Generales · fila 4: Timbrado N°, Vigente desde y Vigente hasta ──────────────────────────────────
      // Timbrado N° es un campo asistido ESCRIBIBLE (bAsistidaEscribible): se escribe el número de 8 dígitos y, con el campo vacío, ENTER abre la lista de los timbrados activos
      // del proveedor elegido que están vigentes en la Fecha de la compra (ver ClaseCompras._buscarTimbrados). Esa lista trae el botón Agregar, que abre el alta rápida del
      // timbrado del proveedor (funcAgregarTimbrado, ver ClaseCompras._agregarTimbrado) sin salir de la compra. Sin Proveedor o sin Fecha de la compra la lista no se abre: se muestra
      // el aviso propio del campo (sMensajeSinOpciones, 'comFaltaProveedorFecha').
      ClaseCampoAbm(
        bAsistidaEscribible  : true,
        bEtiquetaArriba      : true,
        funcActualizarEstado : (mapValores) => ClaseTipoDocumento.esConMascara(mapValores['tipoDocumento'] ?? ''),
        funcAgregarAsistida  : funcAgregarTimbrado,
        funcBuscarAsistida   : funcBuscarTimbrados,
        iAnchoCaracteres     :  8,
        iAnchoEtiqueta       : 13,
        iFila                :  4,
        oTipo                : EnumTipoCampoAbm.texto,
        sClave               : 'timbrado',
        sEtiqueta            : ClaseIdiomas.getTexto('comTimbrado', sIdioma),
        sEtiquetaAgregar     : ClaseIdiomas.getTexto('comAgregarTimbrado', sIdioma),
        sGrupo               : 'comGenerales',
        sMensajeSinOpciones  : ClaseIdiomas.getTexto('comFaltaProveedorFecha', sIdioma),
        sTituloBuscar        : ClaseIdiomas.getTexto('comTimbrado', sIdioma),
      ),
      ClaseCampoAbm(
        bEtiquetaArriba       : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        iAnchoEtiqueta        : 15,
        iFila                 :  4,
        oTipo                 : EnumTipoCampoAbm.fecha,
        sClave                : 'vigenteDesde',
        sEtiqueta             : ClaseIdiomas.getTexto('comVigenteDesde', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('comGrillaVigenteDesde', sIdioma),
        sGrupo                : 'comGenerales',
      ),
      ClaseCampoAbm(
        bEtiquetaArriba       : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        iAnchoEtiqueta        : 16,
        iFila                 :  4,
        oTipo                 : EnumTipoCampoAbm.fecha,
        sClave                : 'vigenteHasta',
        sEtiqueta             : ClaseIdiomas.getTexto('comVigenteHasta', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('comGrillaVigenteHasta', sIdioma),
        sGrupo                : 'comGenerales',
      ),


      // ── Generales · fila 5: Factura electrónica, Tipo de afectación y Mostrar en Libro Compras ──────────
      ClaseCampoAbm(
        bEtiquetaArriba   : true,
        funcAlElegirLista : (sValorAnterior, sValorNuevo, mapValores) {
          if (ClaseComprasLogica.avisarMarangatu(sValorAnterior, sValorNuevo)) funcRecordarMarangatu();
        },
        iAnchoCaracteres  : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        iAnchoEtiqueta    : 21,
        iFila             : 5,
        listOpciones      : ClaseSiNo.getListOpciones(sIdioma),
        listValores       : ClaseSiNo.listValores,
        oTipo             : EnumTipoCampoAbm.lista,
        sClave            : 'esFacturaElectronica',
        sEtiqueta         : ClaseIdiomas.getTexto('comEsFacturaElectronica', sIdioma),
        sEtiquetaGrilla   : ClaseIdiomas.getTexto('comGrillaFacturaElectronica', sIdioma),
        sGrupo            : 'comGenerales',
        sValorDefecto     : ClaseSiNo.si,
      ),
      ClaseCampoAbm(
        bEtiquetaArriba  : true,
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(ClaseTipoAfectacion.getListOpciones(sIdioma)),
        iAnchoEtiqueta   : 20,
        iFila            : 5,
        listOpciones     : ClaseTipoAfectacion.getListOpciones(sIdioma),
        listValores      : ClaseTipoAfectacion.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'tipoAfectacion',
        sEtiqueta        : ClaseIdiomas.getTexto('comTipoAfectacion', sIdioma),
        sGrupo           : 'comGenerales',
        sValorDefecto    : ClaseTipoAfectacion.directo,
      ),
      ClaseCampoAbm(
        bEtiquetaArriba  : true,
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        iAnchoEtiqueta   : 34,
        iFila            : 5,
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'mostrarEnLibro',
        sEtiqueta        : ClaseIdiomas.getTexto('comMostrarEnLibro', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('comGrillaLibroCompras', sIdioma),
        sGrupo           : 'comGenerales',
        sValorDefecto    : ClaseSiNo.si,
      ),

      // ── Comentarios: al pie de la grilla de detalles (sClaveCampoAlPie de ClaseFormularioCabeceraDetalle) ──
      ClaseCampoAbm(
        iAnchoCaracteres : 60,
        iMaxComentario   : 500,
        oTipo            : EnumTipoCampoAbm.comentario,
        sClave           : 'comentarios',
        sEtiqueta        : ClaseIdiomas.getTexto('comComentarios', sIdioma),
        sGrupo           : 'comGenerales',
        sHint            : ClaseIdiomas.getTexto('comHintComentarios', sIdioma),
      ),


      // ── Detalles: los importes del Grupo 1, uno por fila con la etiqueta a la izquierda y los controles alineados, encima de la grilla editable ──
      // El orden es el de la suma del Total (Gravadas 10% + I.V.A. 10% + Gravadas 5% + I.V.A. 5% + Exentas): el usuario los recorre de arriba abajo con TAB o ENTER.
      // Gravadas 10% y Gravadas 5% se escriben CON el I.V.A. incluido y al salir del campo se desglosan en la base gravada y su I.V.A. (regla 31 de 00_03_01_ABMs).
      ClaseCampoAbm(
        funcAlPerderFocoCampos : (sValor, mapValores) => ClaseIvaDesglose.desglosarGravadas10(sValor),
        funcValidarCampo       : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('comGravadas10', sIdioma), sIdioma),
        iAnchoCaracteres       : 15,
        iAnchoEtiqueta         : iAnchoEtiquetaImportes,
        iFila                  :  1,
        oTipo                  : EnumTipoCampoAbm.numero,
        sClave                 : 'gravadas10',
        sEtiqueta              : ClaseIdiomas.getTexto('comGravadas10', sIdioma),
        sGrupo                 : 'comDetalles',
        sMascara               : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('comIva10', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetaImportes,
        iFila            :  2,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'iva10',
        sEtiqueta        : ClaseIdiomas.getTexto('comIva10', sIdioma),
        sGrupo           : 'comDetalles',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcAlPerderFocoCampos : (sValor, mapValores) => ClaseIvaDesglose.desglosarGravadas5(sValor),
        funcValidarCampo       : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('comGravadas5', sIdioma), sIdioma),
        iAnchoCaracteres       : 15,
        iAnchoEtiqueta         : iAnchoEtiquetaImportes,
        iFila                  :  3,
        oTipo                  : EnumTipoCampoAbm.numero,
        sClave                 : 'gravadas5',
        sEtiqueta              : ClaseIdiomas.getTexto('comGravadas5', sIdioma),
        sGrupo                 : 'comDetalles',
        sMascara               : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('comIva5', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetaImportes,
        iFila            :  4,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'iva5',
        sEtiqueta        : ClaseIdiomas.getTexto('comIva5', sIdioma),
        sGrupo           : 'comDetalles',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('comExentas', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetaImportes,
        iFila            :  5,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'exentas',
        sEtiqueta        : ClaseIdiomas.getTexto('comExentas', sIdioma),
        sGrupo           : 'comDetalles',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        bEsTotal              : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetaImportes,
        iFila                 :  6,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'total',
        sEtiqueta             : ClaseIdiomas.getTexto('comTotal', sIdioma),
        sGrupo                : 'comDetalles',
        sMascara              : '999.999.999.999',
      ),


      // ── Resolución 90/2021: etiqueta a la izquierda, como en los demás formularios ABM ──────────────────
      // El Estado actual es la marca de envío al Marangatú de la compra (COMPRASCAB.CMC_YAENVI): 'S' ya fue enviado, 'N' aún no fue enviado.
      ClaseCampoAbm(
        funcActualizarEstado : (mapValores) => (mapValores['esFacturaElectronica'] ?? '') != ClaseSiNo.si,
        iAnchoCaracteres     : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones         : ClaseSiNo.getListOpciones(sIdioma),
        listValores          : ClaseSiNo.listValores,
        oTipo                : EnumTipoCampoAbm.lista,
        sClave               : 'enviarMarangatu',
        sEtiqueta            : ClaseIdiomas.getTexto('comEnviarMarangatu', sIdioma),
        sGrupo               : 'comResolucion',
        sValorDefecto        : ClaseSiNo.si,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres  : funcAnchoOpcion(ClaseEstadoMarangatu.getListOpciones(sIdioma)),
        listOpciones      : ClaseEstadoMarangatu.getListOpciones(sIdioma),
        listValores       : ClaseEstadoMarangatu.listValores,
        oTipo             : EnumTipoCampoAbm.lista,
        sClave            : 'yaEnviado',
        sEtiqueta         : ClaseIdiomas.getTexto('catEstadoMarangatu', sIdioma),
        sGrupo            : 'comResolucion',
        sValorDefecto     : ClaseEstadoMarangatu.noEnviado,
      ),
      // Los seis importes del Grupo 3 son siempre editables: el valor lo pone la aplicación al cambiar un campo de la cabecera o del Grupo 1 (ClaseComprasLogica.actualizarCampos).
      // Los tres primeros se sugieren con los del Grupo 1 cuando están vacíos y, con la Empresa que no paga I.R.E. (NPG) o con I.R.E. simple (SIM), los seis son de la regla
      // del régimen (ClaseComprasLogica.importesCalculadosResolucion); lo escrito por el usuario se respeta hasta que cambia un importe del Grupo 1 (esImporteGrupo1).
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('comImporteGravado10', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeGravado10',
        sEtiqueta            : ClaseIdiomas.getTexto('comImporteGravado10', sIdioma),
        sGrupo               : 'comResolucion',
        sMascara             : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('comImporteGravado5', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeGravado5',
        sEtiqueta            : ClaseIdiomas.getTexto('comImporteGravado5', sIdioma),
        sGrupo               : 'comResolucion',
        sMascara             : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('comImporteExento', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeExento',
        sEtiqueta            : ClaseIdiomas.getTexto('comImporteExento', sIdioma),
        sGrupo               : 'comResolucion',
        sMascara             : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('comImporteIreSimple', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeIreSimple',
        sEtiqueta            : ClaseIdiomas.getTexto('comImporteIreSimple', sIdioma),
        sGrupo               : 'comResolucion',
        sMascara             : '999.999.999.999',
        sValorDefecto        : '0',
      ),
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('comImporteIrpSimple', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeIrpSimple',
        sEtiqueta            : ClaseIdiomas.getTexto('comImporteIrpSimple', sIdioma),
        sGrupo               : 'comResolucion',
        sMascara             : '999.999.999.999',
        sValorDefecto        : '0',
      ),
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('comImporteNoImputable', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeNoImputable',
        sEtiqueta            : ClaseIdiomas.getTexto('comImporteNoImputable', sIdioma),
        sGrupo               : 'comResolucion',
        sMascara             : '999.999.999.999',
        sValorDefecto        : '0',
      ),
      // Total del comprobante = suma de los seis importes de arriba; siempre deshabilitado (es el que se compara con la suma del Debe y la del Haber cuando se envía a Marangatú).
      ClaseCampoAbm(
        bEsTotal              : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'totalComprobante',
        sEtiqueta             : ClaseIdiomas.getTexto('comTotalComprobante', sIdioma),
        sGrupo                : 'comResolucion',
        sMascara              : '999.999.999.999',
      ),
    ];
  }


  // ── Columnas de la grilla de detalles ───────────────────────────────────

  /// Columnas de la grilla de detalles. Las dos primeras (Cuenta N° y Subc.) son asistidas escribibles: se escribe el número y se resuelve al salir de la celda, y con la celda
  /// vacía ENTER o un toque abren la búsqueda asistida en el Plan de Cuentas del ejercicio y la sucursal de la cabecera (ver ClasePlanCuentasAsistido).
  static List<ClaseCampoAbm> crearCamposDetalle({
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarCuentas,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarSubcuentas,
    required Future<ClaseResolucionAsistida?> Function(Map<String, String> mapValores, String sTexto) funcResolverCuenta,
    required Future<ClaseResolucionAsistida?> Function(Map<String, String> mapValores, String sTexto) funcResolverSubcuenta,
    required String sIdioma,
  }) {

    return <ClaseCampoAbm>[
      ClaseCampoAbm(
        bObligatorio         : true,
        funcBuscarAsistida   : funcBuscarCuentas,
        funcResolverAsistida : funcResolverCuenta,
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
