import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/campo_subcuenta.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/modelos/resolucion_asistida.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';

/// Campos de Cobranzas (specs 02_07_01 y 02_07_02): cabecera con dos grupos (Generales y Detalles) y columnas de la grilla de detalles.
///
/// La pestaña Generales lleva los datos de la cobranza (Ejercicio, Sucursal, Número del asiento, Fecha, Cliente con su Tipo de identificación e Identificación N° —los dos
/// deshabilitados porque salen de la tabla Clientes—, Recibo N°, Factura N°, Fecha Factura y Total de la factura —también deshabilitados: son de la venta enlazada—) y al final,
/// después de la grilla, el campo Comentarios. La pestaña Detalles lleva el Monto cobrado y, debajo, la grilla editable de filas del asiento.
///
/// La Sucursal y el Cliente son búsquedas asistidas (se ve 'Código - Nombre'; el código viaja en el campo oculto 'sucursalCodigo' / 'clienteCodigo') y el Cliente NO tiene botón
/// Agregar (se da de alta en la pantalla Clientes). La Factura N° es un campo asistido escribible: con el campo vacío ENTER lista las facturas (ventas) del Cliente de CUALQUIER
/// ejercicio (la factura puede ser de un ejercicio anterior, porque el Ejercicio de la cabecera es el de la cobranza); al salir se copian Fecha Factura y Total de la venta y el
/// Monto cobrado arranca con ese Total. La Fecha de la cobranza no puede ser anterior a la Fecha de la factura. El Ejercicio y el Cliente NO son columnas de COBRANZASCAB: el
/// Cliente sale de la factura cobrada (CBC_IDEFAC = VTC_IDENTI) y el Ejercicio es el de la cobranza (el de su asiento).
abstract final class ClaseCobranzasCampos {

  // ── Campos de la cabecera ──────────────────────────────────────────
  //
  // Orden visual = orden de declaración (la fila se coloca donde aparece su primer campo; dentro de la fila, los campos van en orden de declaración).

  static List<ClaseCampoAbm> crearCamposCabecera({
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarClientes,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarFacturas,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarSucursales,
    required Map<String, String>? Function(Map<String, String> mapValores) funcComentario,
    required Map<String, String>? Function(String sValor, Map<String, String> mapValores) funcCompletarFactura,
    required String? Function(Map<String, String> mapValores) funcMensajeSinFacturas,
    required String? Function(String sValor, String sIdioma, Map<String, String> mapValores) funcValidarFactura,
    required String? Function(String sValor, String sIdioma, Map<String, String> mapValores) funcValidarFecha,
    required String sEjercicio,
    required String sIdioma,
    required String sSucursal,
  }) {

    final int iAnchoEtiquetasPrimeraColumna = 29;

    return <ClaseCampoAbm>[
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarEjercicio(sValor, ClaseIdiomas.getTexto('cobEjercicio', sIdioma), sIdioma),
        iAnchoCaracteres : 4,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 1,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ejercicio',
        sEtiqueta        : ClaseIdiomas.getTexto('cobEjercicio', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('cobGrillaEjercicio', sIdioma),
        sGrupo           : 'cobGenerales',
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
        sEtiqueta          : ClaseIdiomas.getTexto('cobSucursal', sIdioma),
        sGrupo             : 'cobGenerales',
        sHint              : ClaseIdiomas.getTexto('cobHintSucursal', sIdioma),
        sTituloBuscar      : ClaseIdiomas.getTexto('cobSucursal', sIdioma),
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
        sEtiqueta             : ClaseIdiomas.getTexto('cobNumeroAsiento', sIdioma),
        sGrupo                : 'cobGenerales',
      ),
      // Fecha de la cobranza: no puede ser anterior a la Fecha Factura de la factura enlazada (funcValidarFecha → ClaseCobranzasLogica.validarFechaFactura), porque la factura
      // puede ser de un ejercicio anterior; al salir se rehace el comentario por defecto.
      ClaseCampoAbm(
        bObligatorio           : true,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        funcValidarAlPerderFoco: funcValidarFecha,
        funcValidarCampo       : (sValor, sIdioma) => ClaseCapValidar.validarFechaAnoActualOAnterior(sValor, ClaseIdiomas.getTexto('cobFecha', sIdioma), sIdioma),
        iAnchoCaracteres       : 10,
        iAnchoEtiqueta         : iAnchoEtiquetasPrimeraColumna,
        iFila                  : 2,
        oAlineacion            : EnumAlineacion.centro,
        oTipo                  : EnumTipoCampoAbm.fecha,
        sClave                 : 'fecha',
        sEtiqueta              : ClaseIdiomas.getTexto('cobFecha', sIdioma),
        sEtiquetaGrilla        : ClaseIdiomas.getTexto('cobGrillaFecha', sIdioma),
        sGrupo                 : 'cobGenerales',
      ),
      ClaseCampoAbm(
        bObligatorio           : true,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        funcBuscarAsistida     : funcBuscarClientes,
        iAnchoCaracteres       : 48,
        iAnchoEtiqueta         : iAnchoEtiquetasPrimeraColumna,
        iFila                  : 3,
        oTipo                  : EnumTipoCampoAbm.texto,
        sClave                 : 'clienteCodigo',
        sClaveEtiqueta         : 'cliente',
        sEtiqueta              : ClaseIdiomas.getTexto('cobCliente', sIdioma),
        sGrupo                 : 'cobGenerales',
        sHint                  : ClaseIdiomas.getTexto('cobHintCliente', sIdioma),
        sTituloBuscar          : ClaseIdiomas.getTexto('cobCliente', sIdioma),
      ),
      ClaseCampoAbm(
        bEnGrilla             : false,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : funcAnchoOpcion(ClaseTipoIdentificacion.getListOpciones(sIdioma)),
        iAnchoEtiqueta        : 21,
        iFila                 : 3,
        listOpciones          : ClaseTipoIdentificacion.getListOpciones(sIdioma),
        listValores           : ClaseTipoIdentificacion.listValores,
        oTipo                 : EnumTipoCampoAbm.lista,
        sClave                : 'tipoIdentificacion',
        sEtiqueta             : ClaseIdiomas.getTexto('cobTipoIdentificacion', sIdioma),
        sGrupo                : 'cobGenerales',
        sValorDefecto         : ClaseTipoIdentificacion.ruc,
      ),
      ClaseCampoAbm(
        bEnGrilla             : false,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : 17,
        iFila                 : 3,
        oTipo                 : EnumTipoCampoAbm.texto,
        sClave                : 'identificacion',
        sEtiqueta             : ClaseIdiomas.getTexto('cobIdentificacion', sIdioma),
        sGrupo                : 'cobGenerales',
      ),
      ClaseCampoAbm(
        bObligatorio           : true,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        iAnchoCaracteres       : 15,
        iAnchoEtiqueta         : iAnchoEtiquetasPrimeraColumna,
        iFila                  : 4,
        oTipo                  : EnumTipoCampoAbm.texto,
        sClave                 : 'recibo',
        sEtiqueta              : ClaseIdiomas.getTexto('cobRecibo', sIdioma),
        sGrupo                 : 'cobGenerales',
        sHint                  : ClaseIdiomas.getTexto('cobHintRecibo', sIdioma),
      ),
      // Factura N°: la venta del cliente, de cualquier ejercicio (la factura puede ser de un ejercicio anterior; el Ejercicio de la cabecera es el de la cobranza). Campo asistido
      // ESCRIBIBLE (bAsistidaEscribible): se escribe el número con la máscara o, con el campo vacío, ENTER abre la lista de las facturas del cliente (ver
      // ClaseCobranzas._buscarFacturas). Sin Cliente la lista no se abre y el campo muestra su aviso (funcMensajeSinOpciones). Al salir del campo se valida que sea una venta del
      // cliente y que la Fecha de la cobranza no sea anterior a la Fecha de la factura (funcValidarAlPerderFoco) y se copian la Fecha Factura y el Total de la venta y el Monto
      // cobrado (funcCompletarFactura).
      ClaseCampoAbm(
        bAsistidaEscribible     : true,
        bObligatorio            : true,
        funcAlPerderFocoCampos  : (sValor, mapValores) => funcCompletarFactura(sValor, mapValores),
        funcBuscarAsistida      : funcBuscarFacturas,
        funcMensajeSinOpciones  : funcMensajeSinFacturas,
        funcValidarAlPerderFoco : funcValidarFactura,
        funcValidarCampo        : (sValor, sIdioma) => ClaseCapValidar.validarNumeroDocumento(sValor, ClaseIdiomas.getTexto('cobFactura', sIdioma), sIdioma),
        iAnchoCaracteres        : 15,
        iAnchoEtiqueta          : iAnchoEtiquetasPrimeraColumna,
        iFila                   : 5,
        oTipo                   : EnumTipoCampoAbm.texto,
        sClave                  : 'factura',
        sEtiqueta               : ClaseIdiomas.getTexto('cobFactura', sIdioma),
        sGrupo                  : 'cobGenerales',
        sMascara                : '999-999-9999999',
        sTituloBuscar           : ClaseIdiomas.getTexto('cobFactura', sIdioma),
      ),
      // Campo oculto: transporta el IDENTIFICADOR de la venta de la Factura N° (VTC_IDENTI) al backend (CBC_IDEFAC es una FK a VENTASCAB y la existencia de un registro se
      // valida siempre por su identificador). Lo escribe _completarFactura al salir de la Factura N°; es un campo técnico: no lo escribe el usuario y no se valida
      // (ClaseCapValidar.validarCampoAbm); los 10 caracteres son solo la referencia de un IDENTI INTEGER.
      ClaseCampoAbm(
        bEnGrilla             : false,
        bOculto               : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        oTipo                 : EnumTipoCampoAbm.texto,
        sClave                : 'ventaId',
        sEtiqueta             : ClaseIdiomas.getTexto('cobVentaId', sIdioma),
        sGrupo                : 'cobGenerales',
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        iAnchoEtiqueta        : 13,
        iFila                 : 5,
        oTipo                 : EnumTipoCampoAbm.fecha,
        sClave                : 'fechaFactura',
        sEtiqueta             : ClaseIdiomas.getTexto('cobFechaFactura', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('cobGrillaFechaFactura', sIdioma),
        sGrupo                : 'cobGenerales',
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 6,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'total',
        sEtiqueta             : ClaseIdiomas.getTexto('cobTotalFactura', sIdioma),
        sGrupo                : 'cobGenerales',
        sMascara              : '999.999.999.999',
      ),

      // ── Detalles: el Monto cobrado (fila 1) y, debajo, la grilla ────
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('cobMontoCobrado', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 1,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'monto',
        sEtiqueta        : ClaseIdiomas.getTexto('cobMontoCobrado', sIdioma),
        sGrupo           : 'cobDetalles',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 60,
        iMaxComentario   : 500,
        oTipo            : EnumTipoCampoAbm.comentario,
        sClave           : 'comentarios',
        sEtiqueta        : ClaseIdiomas.getTexto('cobComentarios', sIdioma),
        sGrupo           : 'cobGenerales',
        sHint            : ClaseIdiomas.getTexto('cobHintComentarios', sIdioma),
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