import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/campo_subcuenta.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/modelos/resolucion_asistida.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';

/// Campos de Retenciones a Proveedores (specs 02_04_01 y 02_04_02): cabecera con dos grupos (Generales y Detalles) y columnas de la grilla de detalles.
///
/// Disposición: la pestaña Generales lleva los datos de la cabecera y al final, después de la grilla de la pestaña Detalles, el campo Comentarios. La Sucursal y el Proveedor
/// se eligen con búsqueda asistida (se ve el texto 'Código - Nombre'; el código viaja en el campo oculto 'sucursalCodigo' / 'proveedor') y al elegir el proveedor se copian su
/// Tipo de identificación y su Identificación N°, que se muestran deshabilitados porque salen de la tabla Proveedores.
///
/// La Factura N° es la compra del proveedor: es un campo asistido escribible que, con el campo vacío, ENTER abre la lista de las facturas (compras) del proveedor y del
/// Ejercicio de la cabecera. Al salir del campo se busca en las compras del ejercicio (mismo número, proveedor y ejercicio), se guarda su identificador (CMC_IDENTI) en el
/// campo oculto 'compraId' y se copian los cinco importes de la factura —Fecha Factura, Exentas, Gravadas, I.V.A. y Total—, que NO son columnas de la retención: salen siempre
/// de la compra enlazada (RPC_IDECOM), por eso están deshabilitados.
/// El Timbrado N° es un campo asistido escribible que lista los timbrados PROPIOS activos que afectan a retenciones y están vigentes en la Fecha de la retención (sin botón
/// Agregar: el timbrado propio se da de alta en la pantalla Timbrados Propios) y de él salen Vigente desde el día y Vigente hasta el día; al grabar se resuelve por su número
/// entre los timbrados propios activos. Los porcentajes son editables (arrancan con el de la Configuración), el Valor de la transacción sin I.V.A. y el I.V.A. incluido salen
/// de la factura, y los importes retenidos y los totales del Grupo 2 los calcula la aplicación.
/// funcComentario es la regla del comentario por defecto de la retención ("Retención realizada a %C en fecha %D según comprobante N° %N"): se aplica al salir de los campos
/// Fecha, Proveedor y Comprobante de Retención N° (funcAlPerderFocoCampos) para que el texto se regenere en el instante en que cambia uno de los tres datos.
abstract final class ClaseRetencionesProveedoresCampos {

  // ── Campos de la cabecera ──────────────────────────────────────────
  //
  // Orden visual = orden de declaración (la fila se coloca donde aparece su
  // primer campo; dentro de la fila, los campos van en orden de declaración).

  static List<ClaseCampoAbm> crearCamposCabecera({
    required Future<Map<String, String>?> Function(Map<String, String> mapValores) funcAgregarProveedor,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarFacturas,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarProveedores,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarSucursales,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarTimbrados,
    required Map<String, String>? Function(Map<String, String> mapValores) funcComentario,
    required Map<String, String>? Function(String sValor, Map<String, String> mapValores) funcCompletarFactura,
    required String? Function(Map<String, String> mapValores) funcMensajeSinFacturas,
    required String? Function(Map<String, String> mapValores) funcMensajeSinTimbrados,
    required String? Function(String sValor, String sIdioma, Map<String, String> mapValores) funcValidarFactura,
    required String sEjercicio,
    required String sIdioma,
    required String sRetencionIvaPorcentaje,
    required String sRetencionRentaPorcentaje,
    required String sSucursal,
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
        sGrupo           : 'retGenerales',
        sMascara         : '9.999',
        sValorDefecto    : sEjercicio,
      ),
      ClaseCampoAbm(
        bObligatorio       : true,
        funcBuscarAsistida : funcBuscarSucursales,
        iAnchoCaracteres   : 47,
        iAnchoEtiqueta     : 13,
        iFila              : 1,
        oTipo              : EnumTipoCampoAbm.texto,
        sClave             : 'sucursalCodigo',
        sClaveEtiqueta     : 'sucursal',
        sEtiqueta          : ClaseIdiomas.getTexto('retSucursal', sIdioma),
        sGrupo             : 'retGenerales',
        sHint              : ClaseIdiomas.getTexto('retHintSucursal', sIdioma),
        sTituloBuscar      : ClaseIdiomas.getTexto('retSucursal', sIdioma),
        sValorDefecto      : sSucursal,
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
        bObligatorio           : true,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        funcValidarCampo       : (sValor, sIdioma) => ClaseCapValidar.validarFechaAnoActualOAnterior(sValor, ClaseIdiomas.getTexto('retFecha', sIdioma), sIdioma),
        iAnchoCaracteres       : 10,
        iAnchoEtiqueta         : iAnchoEtiquetasPrimeraColumna,
        iFila                  : 2,
        oAlineacion            : EnumAlineacion.centro,
        oTipo                  : EnumTipoCampoAbm.fecha,
        sClave                 : 'fecha',
        sEtiqueta              : ClaseIdiomas.getTexto('retFecha', sIdioma),
        sEtiquetaGrilla        : ClaseIdiomas.getTexto('retGrillaFecha', sIdioma),
        sGrupo                 : 'retGenerales',
      ),
      ClaseCampoAbm(
        bObligatorio           : true,
        funcAgregarAsistida    : funcAgregarProveedor,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        funcBuscarAsistida     : funcBuscarProveedores,
        iAnchoCaracteres       : 48,
        iAnchoEtiqueta         : iAnchoEtiquetasPrimeraColumna,
        iFila                  : 3,
        oTipo                  : EnumTipoCampoAbm.texto,
        sClave                 : 'proveedor',
        sClaveEtiqueta         : 'proveedorEtiqueta',
        sEtiqueta              : ClaseIdiomas.getTexto('retProveedor', sIdioma),
        sEtiquetaAgregar       : ClaseIdiomas.getTexto('catAgregarProveedor', sIdioma),
        sGrupo                 : 'retGenerales',
        sHint                  : ClaseIdiomas.getTexto('retHintProveedor', sIdioma),
        sTituloBuscar          : ClaseIdiomas.getTexto('retProveedor', sIdioma),
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : funcAnchoOpcion(ClaseTipoIdentificacion.getListOpciones(sIdioma)),
        iAnchoEtiqueta        : 21,
        iFila                 : 3,
        listOpciones          : ClaseTipoIdentificacion.getListOpciones(sIdioma),
        listValores           : ClaseTipoIdentificacion.listValores,
        oTipo                 : EnumTipoCampoAbm.lista,
        sClave                : 'tipoIdentificacion',
        sEtiqueta             : ClaseIdiomas.getTexto('retTipoIdentificacion', sIdioma),
        sGrupo                : 'retGenerales',
        sValorDefecto         : ClaseTipoIdentificacion.ruc,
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
        bObligatorio           : true,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        funcValidarCampo       : (sValor, sIdioma) => ClaseCapValidar.validarNumeroDocumento(sValor, ClaseIdiomas.getTexto('retComprobanteRetencion', sIdioma), sIdioma),
        iAnchoCaracteres       : 15,
        iAnchoEtiqueta         : iAnchoEtiquetasPrimeraColumna,
        iFila                  : 4,
        oTipo                  : EnumTipoCampoAbm.texto,
        sClave                 : 'comprobanteRetencion',
        sEtiqueta              : ClaseIdiomas.getTexto('retComprobanteRetencion', sIdioma),
        sGrupo                 : 'retGenerales',
        sMascara               : '999-999-9999999',
      ),
      // Timbrado N° es un campo asistido ESCRIBIBLE (bAsistidaEscribible): se escribe el número de 8 dígitos o, con el campo vacío, ENTER abre la lista de los timbrados
      // PROPIOS ACTIVOS que afectan a retenciones y están vigentes en la Fecha de la retención (ver ClaseRetencionesProveedores._buscarTimbrados). La búsqueda NO tiene el
      // botón Agregar: el timbrado propio se da de alta en la pantalla Timbrados Propios. El aviso propio del campo lo decide funcMensajeSinTimbrados
      // (ClaseRetencionesProveedoresLogica.getClaveMensajeSinTimbrados): sin Fecha de la retención válida 'retFaltaFecha' y con Fecha pero sin timbrados propios de retención
      // vigentes 'retSinTimbradosRetencion'.
      ClaseCampoAbm(
        bAsistidaEscribible    : true,
        bObligatorio           : true,
        funcBuscarAsistida     : funcBuscarTimbrados,
        funcMensajeSinOpciones : funcMensajeSinTimbrados,
        funcValidarCampo       : (sValor, sIdioma) => ClaseCapValidar.validarDigitosExactos(sValor, ClaseIdiomas.getTexto('retTimbrado', sIdioma), 8, sIdioma),
        iAnchoCaracteres       : 8,
        iAnchoEtiqueta         : 12,
        iFila                  : 4,
        oTipo                  : EnumTipoCampoAbm.texto,
        sClave                 : 'timbrado',
        sEtiqueta              : ClaseIdiomas.getTexto('retTimbrado', sIdioma),
        sGrupo                 : 'retGenerales',
        sMascara               : '99999999',
        sTituloBuscar          : ClaseIdiomas.getTexto('retTimbrado', sIdioma),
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
      // Factura N° es un campo asistido ESCRIBIBLE (bAsistidaEscribible): se escribe el número con la máscara o, con el campo vacío, ENTER abre la lista de las facturas
      // (compras) del proveedor y del Ejercicio elegidos en la cabecera (ver ClaseRetencionesProveedores._buscarFacturas). Sin Proveedor o sin Ejercicio válido la lista no se
      // abre y el campo muestra el aviso de funcMensajeSinOpciones ('retFaltaProveedorEjercicio'); con los dos datos y ninguna factura del proveedor en el Ejercicio, avisa que
      // no tiene ninguna ('retSinFacturasProveedor'). Al salir del campo se valida que la factura sea una compra del proveedor y del ejercicio (funcValidarAlPerderFoco →
      // 'retErrFacturaOtroProveedor' / 'retErrFacturaProveedorNoExiste') y se copian los cinco importes de la factura (con el Valor de la transacción sin I.V.A. = Exentas +
      // Gravadas y el I.V.A. incluido en la transacción = el I.V.A. de la compra) y el identificador de la compra (funcAlPerderFocoCampos → funcCompletarFactura).
      ClaseCampoAbm(
        bAsistidaEscribible     : true,
        bObligatorio            : true,
        funcAlPerderFocoCampos  : (sValor, mapValores) => funcCompletarFactura(sValor, mapValores),
        funcBuscarAsistida      : funcBuscarFacturas,
        funcMensajeSinOpciones  : funcMensajeSinFacturas,
        funcValidarAlPerderFoco : funcValidarFactura,
        funcValidarCampo        : (sValor, sIdioma) => ClaseCapValidar.validarNumeroDocumento(sValor, ClaseIdiomas.getTexto('retFactura', sIdioma), sIdioma),
        iAnchoCaracteres        : 15,
        iAnchoEtiqueta          : iAnchoEtiquetasPrimeraColumna,
        iFila                   : 5,
        oTipo                   : EnumTipoCampoAbm.texto,
        sClave                  : 'factura',
        sEtiqueta               : ClaseIdiomas.getTexto('retFactura', sIdioma),
        sGrupo                  : 'retGenerales',
        sMascara                : '999-999-9999999',
        sTituloBuscar           : ClaseIdiomas.getTexto('retFactura', sIdioma),
      ),

      // Campo oculto: transporta el IDENTIFICADOR de la compra de la Factura N° (CMC_IDENTI) al backend (RPC_IDECOM es una FK a COMPRASCAB y la existencia de un registro se
      // valida siempre por su identificador). Lo escribe _completarFactura al salir de la Factura N°; es un campo técnico: no lo escribe el usuario y no se valida
      // (ClaseCapValidar.validarCampoAbm); los 10 caracteres son solo la referencia de un IDENTI INTEGER.
      ClaseCampoAbm(
        bEnGrilla             : false,
        bOculto               : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        oTipo                 : EnumTipoCampoAbm.texto,
        sClave                : 'compraId',
        sEtiqueta             : ClaseIdiomas.getTexto('retCompraId', sIdioma),
        sGrupo                : 'retGenerales',
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        iAnchoEtiqueta        : 13,
        iFila                 : 5,
        oTipo                 : EnumTipoCampoAbm.fecha,
        sClave                : 'fechaFactura',
        sEtiqueta             : ClaseIdiomas.getTexto('retFechaFactura', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('retGrillaFechaFactura', sIdioma),
        sGrupo                : 'retGenerales',
      ),

      // Importes de la factura: los cinco salen de la compra enlazada (RPC_IDECOM → CMC_IDENTI) al elegir la Factura N° y no son columnas de RETPROCAB, por eso se muestran
      // deshabilitados (spec 02_04_01, NOTA 31-dic-2026).
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 6,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'exentas',
        sEtiqueta             : ClaseIdiomas.getTexto('retExentas', sIdioma),
        sGrupo                : 'retGenerales',
        sMascara              : '999.999.999.999',
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 7,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'gravadas',
        sEtiqueta             : ClaseIdiomas.getTexto('retGravadas', sIdioma),
        sGrupo                : 'retGenerales',
        sMascara              : '999.999.999.999',
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 8,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'iva',
        sEtiqueta             : ClaseIdiomas.getTexto('retIva', sIdioma),
        sGrupo                : 'retGenerales',
        sMascara              : '999.999.999.999',
      ),
      ClaseCampoAbm(
        bEsTotal              : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 9,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'total',
        sEtiqueta             : ClaseIdiomas.getTexto('retTotal', sIdioma),
        sGrupo                : 'retGenerales',
        sMascara              : '999.999.999.999',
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
      // El Valor de la transacción sin I.V.A. y el I.V.A. incluido salen de la factura enlazada (Exentas + Gravadas y el I.V.A. de la compra), así que están deshabilitados;
      // los porcentajes se cargan con el valor por defecto de la Configuración (CON_RETIVA y CON_RETREN, ver ClaseConfiguracionComun.getPorcentajesRetencion) y son editables;
      // los importes retenidos y los dos totales los calcula la aplicación (ClaseRetencionesProveedoresLogica.actualizarCampos) y también están deshabilitados.
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 1,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'valorTransaccionSinIva',
        sEtiqueta             : ClaseIdiomas.getTexto('retValorTransaccionSinIva', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('retGrillaValorSinIva', sIdioma),
        sGrupo                : 'retDetalles',
        sMascara              : '999.999.999.999',
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 2,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'ivaIncluido',
        sEtiqueta             : ClaseIdiomas.getTexto('retIvaIncluido', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('retGrillaIvaIncluido', sIdioma),
        sGrupo                : 'retDetalles',
        sMascara              : '999.999.999.999',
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
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarRangoEntero(sValor, ClaseIdiomas.getTexto('retRetencionIva', sIdioma), 0, 100, sIdioma),
        iAnchoCaracteres : 3,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 4,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'retencionIvaPorcentaje',
        sEtiqueta        : ClaseIdiomas.getTexto('retRetencionIva', sIdioma),
        sGrupo           : 'retDetalles',
        sMascara         : '999',
        sValorDefecto    : sRetencionIvaPorcentaje,
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 5,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'importeRetenidoIva',
        sEtiqueta             : ClaseIdiomas.getTexto('retImporteRetenidoIva', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('retGrillaIvaRetenido', sIdioma),
        sGrupo                : 'retDetalles',
        sMascara              : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarRangoEntero(sValor, ClaseIdiomas.getTexto('retRetencionRenta', sIdioma), 0, 100, sIdioma),
        iAnchoCaracteres : 3,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 6,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'retencionRentaPorcentaje',
        sEtiqueta        : ClaseIdiomas.getTexto('retRetencionRenta', sIdioma),
        sGrupo           : 'retDetalles',
        sMascara         : '999',
        sValorDefecto    : sRetencionRentaPorcentaje,
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 7,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'importeRetenidoRenta',
        sEtiqueta             : ClaseIdiomas.getTexto('retImporteRetenidoRenta', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('retGrillaRentaRetenida', sIdioma),
        sGrupo                : 'retDetalles',
        sMascara              : '999.999.999.999',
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
