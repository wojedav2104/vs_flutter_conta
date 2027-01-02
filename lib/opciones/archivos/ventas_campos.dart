import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/campo_subcuenta.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/modelos/resolucion_asistida.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/iva_desglose.dart';
import '../../generales/varios/listas.dart';

/// Campos del Libro Ventas (spec 02_04): cabecera con tres grupos
/// (Generales, Detalles y Resolución 90/2021) y columnas de la grilla de
/// detalles.
///
/// Disposición de los importes: los cinco del Grupo 1 se escriben en la pestaña Detalles (encima de la grilla); los seis del Grupo 3 son siempre editables y el Total del
/// comprobante (la suma de los seis) siempre está deshabilitado, igual que en el Libro Compras. El valor de los seis lo pone la aplicación al cambiar un campo de la cabecera o
/// un importe del Grupo 1 (ClaseVentasLogica.actualizarCampos), según el régimen de I.R.E. de la Empresa.
abstract final class ClaseVentasCampos {

  // ── Campos de la cabecera ──────────────────────────────────────────
  //
  // Orden visual = orden de declaración (la fila se coloca donde aparece su
  // primer campo; dentro de la fila, los campos van en orden de declaración).

  static List<ClaseCampoAbm> crearCamposCabecera({
    required Future<Map<String, String>?> Function(Map<String, String> mapValores) funcAgregarCliente,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarClientes,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarSucursales,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarTimbrados,
    required Map<String, String>? Function(Map<String, String> mapValores) funcComentario,
    required String? Function(Map<String, String> mapValores) funcMensajeSinTimbrados,
    required String sEjercicio,
    required String sIdioma,
    required String sSucursal,
  }) {

    final int iAnchoEtiquetasPrimeraColumna = 29;

    return <ClaseCampoAbm>[

      // ── Generales ──────────────────────────────────────────────────
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarEjercicio(sValor, ClaseIdiomas.getTexto('venEjercicio', sIdioma), sIdioma),
        iAnchoCaracteres : 4,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 1,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ejercicio',
        sEtiqueta        : ClaseIdiomas.getTexto('venEjercicio', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('venGrillaEjercicio', sIdioma),
        sGrupo           : 'venGenerales',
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
        sEtiqueta          : ClaseIdiomas.getTexto('venSucursal', sIdioma),
        sGrupo             : 'venGenerales',
        sHint              : ClaseIdiomas.getTexto('venHintSucursal', sIdioma),
        sTituloBuscar      : ClaseIdiomas.getTexto('venSucursal', sIdioma),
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
        sEtiqueta             : ClaseIdiomas.getTexto('venNumeroAsiento', sIdioma),
        sGrupo                : 'venGenerales',
      ),
      ClaseCampoAbm(
        bObligatorio           : true,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        funcValidarCampo       : (sValor, sIdioma) => ClaseCapValidar.validarFechaNoAnterior(sValor, ClaseIdiomas.getTexto('venFecha', sIdioma), DateTime(ClaseFechas.iAnoMinimo, 1, 1), sIdioma),
        iAnchoCaracteres       : 10,
        iAnchoEtiqueta         : iAnchoEtiquetasPrimeraColumna,
        iFila                  : 2,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fecha',
        sEtiqueta        : ClaseIdiomas.getTexto('venFecha', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('venGrillaFecha', sIdioma),
        sGrupo           : 'venGenerales',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarHoraValida(sValor, ClaseIdiomas.getTexto('venHora', sIdioma), sIdioma),
        iAnchoCaracteres : 5,
        iFila            : 2,
        oTipo            : EnumTipoCampoAbm.hora,
        sClave           : 'hora',
        sEtiqueta        : ClaseIdiomas.getTexto('venHora', sIdioma),
        sGrupo           : 'venGenerales',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(ClaseTipoDocumentoVentas.getListOpciones(sIdioma)),
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            :  3,
        listOpciones     : ClaseTipoDocumentoVentas.getListOpciones(sIdioma),
        listValores      : ClaseTipoDocumentoVentas.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'tipoDocumento',
        sEtiqueta        : ClaseIdiomas.getTexto('venTipoDocumento', sIdioma),
        sGrupo           : 'venGenerales',
        sValorDefecto    : '01',
      ),
      ClaseCampoAbm(
        bMayusculas            : true,
        bObligatorio           : true,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        funcMascara            : (mapValores) => ClaseTipoDocumentoVentas.esConMascara(mapValores['tipoDocumento'] ?? '') ? ClaseTipoDocumentoVentas.sMascaraNumero : null,
        iAnchoCaracteres       : 15,
        iFila                  : 3,
        oTipo                  : EnumTipoCampoAbm.texto,
        sClave                 : 'numero',
        sEtiqueta              : ClaseIdiomas.getTexto('venNumero', sIdioma),
        sEtiquetaGrilla        : ClaseIdiomas.getTexto('venGrillaNumeroDocumento', sIdioma),
        sGrupo                 : 'venGenerales',
      ),
      ClaseCampoAbm(
        funcActualizarEstado : (mapValores) => ClaseTipoDocumentoVentas.esFacturaCredito(mapValores['tipoDocumento'] ?? ''),
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarSoloEntero(sValor, ClaseIdiomas.getTexto('venCantidadCuotas', sIdioma), sIdioma),
        iAnchoCaracteres     :  3,
        iAnchoEtiqueta       : iAnchoEtiquetasPrimeraColumna,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'cantidadCuotas',
        sEtiqueta            : ClaseIdiomas.getTexto('venCantidadCuotas', sIdioma),
        sEtiquetaGrilla      : ClaseIdiomas.getTexto('venGrillaCuotas', sIdioma),
        sGrupo               : 'venGenerales',
        sValorDefecto        : '0',
      ),
      ClaseCampoAbm(
        bObligatorio           : true,
        funcAgregarAsistida    : funcAgregarCliente,
        funcAlPerderFocoCampos : (sValor, mapValores) => funcComentario(mapValores),
        funcBuscarAsistida     : funcBuscarClientes,
        iAnchoCaracteres       : 48,
        iAnchoEtiqueta         : iAnchoEtiquetasPrimeraColumna,
        iFila                  : 4,
        oTipo                  : EnumTipoCampoAbm.texto,
        sClave                 : 'clienteCodigo',
        sClaveEtiqueta         : 'cliente',
        sEtiqueta              : ClaseIdiomas.getTexto('venCliente', sIdioma),
        sEtiquetaAgregar       : ClaseIdiomas.getTexto('catAgregarCliente', sIdioma),
        sGrupo                 : 'venGenerales',
        sHint                  : ClaseIdiomas.getTexto('venHintCliente', sIdioma),
        sTituloBuscar          : ClaseIdiomas.getTexto('venCliente', sIdioma),
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : funcAnchoOpcion(ClaseTipoIdentificacion.getListOpciones(sIdioma)),
        iAnchoEtiqueta        : 13,
        iFila                 : 4,
        listOpciones          : ClaseTipoIdentificacion.getListOpciones(sIdioma),
        listValores           : ClaseTipoIdentificacion.listValores,
        oTipo                 : EnumTipoCampoAbm.lista,
        sClave                : 'tipoIdentificacion',
        sEtiqueta             : ClaseIdiomas.getTexto('venTipoIdentificacion', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('venGrillaTipoIdentificacion', sIdioma),
        sGrupo                : 'venGenerales',
        sValorDefecto         : ClaseTipoIdentificacion.ruc,
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : 17,
        iFila                 :  4,
        oTipo                 : EnumTipoCampoAbm.texto,
        sClave                : 'identificacion',
        sEtiqueta             : ClaseIdiomas.getTexto('venIdentificacion', sIdioma),
        sGrupo                : 'venGenerales',
      ),
      // Timbrado N° (timbrado propio) es un campo asistido ESCRIBIBLE: con el campo vacío ENTER abre la lista de los timbrados propios activos vigentes en la Fecha de la venta
      // (ver ClaseVentas._buscarTimbrados) y la búsqueda NO tiene botón Agregar (el timbrado propio se da de alta en la pantalla Timbrados Propios). El aviso propio del campo
      // lo decide funcMensajeSinTimbrados (ClaseVentasLogica.getClaveMensajeSinTimbrados): sin Fecha de la venta válida 'venFaltaFecha' y con Fecha pero sin timbrados propios
      // vigentes 'venSinTimbradosVigentes'.
      ClaseCampoAbm(
        bAsistidaEscribible    : true,
        funcActualizarEstado   : (mapValores) => ClaseTipoDocumentoVentas.esConMascara(mapValores['tipoDocumento'] ?? ''),
        funcBuscarAsistida     : funcBuscarTimbrados,
        funcMensajeSinOpciones : funcMensajeSinTimbrados,
        iAnchoCaracteres       : 8,
        iAnchoEtiqueta         : iAnchoEtiquetasPrimeraColumna,
        iFila                  : 5,
        oTipo                  : EnumTipoCampoAbm.texto,
        sClave                 : 'timbrado',
        sEtiqueta              : ClaseIdiomas.getTexto('venTimbrado', sIdioma),
        sGrupo                 : 'venGenerales',
        sTituloBuscar          : ClaseIdiomas.getTexto('venTimbrado', sIdioma),
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        iFila                 : 5,
        oTipo                 : EnumTipoCampoAbm.fecha,
        sClave                : 'vigenteDesde',
        sEtiqueta             : ClaseIdiomas.getTexto('venVigenteDesde', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('venGrillaVigenteDesde', sIdioma),
        sGrupo                : 'venGenerales',
      ),
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        iFila                 : 5,
        oTipo                 : EnumTipoCampoAbm.fecha,
        sClave                : 'vigenteHasta',
        sEtiqueta             : ClaseIdiomas.getTexto('venVigenteHasta', sIdioma),
        sEtiquetaGrilla       : ClaseIdiomas.getTexto('venGrillaVigenteHasta', sIdioma),
        sGrupo                : 'venGenerales',
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 6,
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'mostrarEnLibro',
        sEtiqueta        : ClaseIdiomas.getTexto('venMostrarEnLibro', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('venGrillaLibroVentas', sIdioma),
        sGrupo           : 'venGenerales',
        sValorDefecto    : ClaseSiNo.si,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 60,
        iMaxComentario   : 500,
        oTipo            : EnumTipoCampoAbm.comentario,
        sClave           : 'comentarios',
        sEtiqueta        : ClaseIdiomas.getTexto('venComentarios', sIdioma),
        sGrupo           : 'venGenerales',
        sHint            : ClaseIdiomas.getTexto('venHintComentarios', sIdioma),
      ),

      // ── Detalles: los importes (filas 6 a 11) y, debajo, la grilla ────
      // Mismas claves que usan los cálculos y los registros; la grilla
      // editable de detalles se muestra debajo, en esta misma pestaña.
      // Gravadas 10% y Gravadas 5% se escriben CON el I.V.A. incluido y al salir del campo se desglosan en la base gravada y su I.V.A. (regla 31 de 00_03_01_ABMs).
      ClaseCampoAbm(
        funcAlPerderFocoCampos : (sValor, mapValores) => ClaseIvaDesglose.desglosarGravadas10(sValor),
        funcValidarCampo       : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('venGravadas10', sIdioma), sIdioma),
        iAnchoCaracteres       : 15,
        iAnchoEtiqueta         : iAnchoEtiquetasPrimeraColumna,
        iFila                  :  6,
        oTipo                  : EnumTipoCampoAbm.numero,
        sClave                 : 'gravadas10',
        sEtiqueta              : ClaseIdiomas.getTexto('venGravadas10', sIdioma),
        sGrupo                 : 'venDetalles',
        sMascara               : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('venIva10', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            :  7,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'iva10',
        sEtiqueta        : ClaseIdiomas.getTexto('venIva10', sIdioma),
        sGrupo           : 'venDetalles',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcAlPerderFocoCampos : (sValor, mapValores) => ClaseIvaDesglose.desglosarGravadas5(sValor),
        funcValidarCampo       : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('venGravadas5', sIdioma), sIdioma),
        iAnchoCaracteres       : 15,
        iAnchoEtiqueta         : iAnchoEtiquetasPrimeraColumna,
        iFila                  :  8,
        oTipo                  : EnumTipoCampoAbm.numero,
        sClave                 : 'gravadas5',
        sEtiqueta              : ClaseIdiomas.getTexto('venGravadas5', sIdioma),
        sGrupo                 : 'venDetalles',
        sMascara               : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('venIva5', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            :  9,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'iva5',
        sEtiqueta        : ClaseIdiomas.getTexto('venIva5', sIdioma),
        sGrupo           : 'venDetalles',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('venExentas', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        iAnchoEtiqueta   : iAnchoEtiquetasPrimeraColumna,
        iFila            : 10,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'exentas',
        sEtiqueta        : ClaseIdiomas.getTexto('venExentas', sIdioma),
        sGrupo           : 'venDetalles',
        sMascara         : '999.999.999.999',
      ),
      ClaseCampoAbm(
        bEsTotal              : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        iAnchoEtiqueta        : iAnchoEtiquetasPrimeraColumna,
        iFila                 : 11,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'total',
        sEtiqueta             : ClaseIdiomas.getTexto('venTotal', sIdioma),
        sGrupo                : 'venDetalles',
        sMascara              : '999.999.999.999',
      ),

      // ── Resolución 90/2021 ─────────────────────────────────────────
      // El Estado actual es la marca de envío al Marangatú de la venta (VENTASCAB.VTC_YAENVI): 'S' ya fue enviado, 'N' aún no fue enviado. A diferencia de Compras, siempre está
      // habilitado (Ventas no tiene Factura electrónica que lo fuerce a No).
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'enviarMarangatu',
        sEtiqueta        : ClaseIdiomas.getTexto('venEnviarMarangatu', sIdioma),
        sGrupo           : 'venResolucion',
        sValorDefecto    : ClaseSiNo.si,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseEstadoMarangatu.getListOpciones(sIdioma)),
        listOpciones     : ClaseEstadoMarangatu.getListOpciones(sIdioma),
        listValores      : ClaseEstadoMarangatu.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'yaEnviado',
        sEtiqueta        : ClaseIdiomas.getTexto('catEstadoMarangatu', sIdioma),
        sGrupo           : 'venResolucion',
        sValorDefecto    : ClaseEstadoMarangatu.noEnviado,
      ),

      // Los seis importes del Grupo 3 son siempre editables: el valor lo pone la aplicación al cambiar un campo de la cabecera o del Grupo 1 (ClaseVentasLogica.actualizarCampos).
      // Los tres primeros se sugieren con los del Grupo 1 cuando están vacíos y, con la Empresa que no paga I.R.E. (NPG) o con I.R.E. simple (SIM), los seis son de la regla
      // del régimen (ClaseVentasLogica.importesCalculadosResolucion); lo escrito por el usuario se respeta hasta que cambia un importe del Grupo 1 (esImporteGrupo1).
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('venImporteGravado10', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeGravado10',
        sEtiqueta            : ClaseIdiomas.getTexto('venImporteGravado10', sIdioma),
        sGrupo               : 'venResolucion',
        sMascara             : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('venImporteGravado5', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeGravado5',
        sEtiqueta            : ClaseIdiomas.getTexto('venImporteGravado5', sIdioma),
        sGrupo               : 'venResolucion',
        sMascara             : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('venImporteExento', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeExento',
        sEtiqueta            : ClaseIdiomas.getTexto('venImporteExento', sIdioma),
        sGrupo               : 'venResolucion',
        sMascara             : '999.999.999.999',
      ),
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('venImporteIreSimple', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeIreSimple',
        sEtiqueta            : ClaseIdiomas.getTexto('venImporteIreSimple', sIdioma),
        sGrupo               : 'venResolucion',
        sMascara             : '999.999.999.999',
        sValorDefecto        : '0',
      ),
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('venImporteIrpSimple', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeIrpSimple',
        sEtiqueta            : ClaseIdiomas.getTexto('venImporteIrpSimple', sIdioma),
        sGrupo               : 'venResolucion',
        sMascara             : '999.999.999.999',
        sValorDefecto        : '0',
      ),
      ClaseCampoAbm(
        funcValidarCampo     : (sValor, sIdioma) => ClaseCapValidar.validarImporteNoNegativo(sValor, ClaseIdiomas.getTexto('venImporteNoImputable', sIdioma), sIdioma),
        iAnchoCaracteres     : 15,
        oTipo                : EnumTipoCampoAbm.numero,
        sClave               : 'importeNoImputable',
        sEtiqueta            : ClaseIdiomas.getTexto('venImporteNoImputable', sIdioma),
        sGrupo               : 'venResolucion',
        sMascara             : '999.999.999.999',
        sValorDefecto        : '0',
      ),
      ClaseCampoAbm(
        bEsTotal              : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 15,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : 'totalComprobante',
        sEtiqueta             : ClaseIdiomas.getTexto('venTotalComprobante', sIdioma),
        sGrupo                : 'venResolucion',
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

