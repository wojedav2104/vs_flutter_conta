import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/asiento_automatico.dart';
import '../../generales/varios/comprobantes_comun.dart';
import '../../generales/varios/timbrados_comun.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';

/// Auto-cálculos y validaciones cruzadas de Retenciones a Proveedores (specs 02_04_01 y 02_04_02).
///
/// Asiento automático del detalle (generarDetallesAsiento): con los importes retenidos y las Cuentas Asignadas de la pestaña Retenciones a Proveedores del ejercicio y la
/// sucursal se arman las filas del asiento (la grilla ES el asiento de la retención): un Haber por cada importe retenido distinto de 0 (Retención I.V.A. Crédito Fiscal e
/// Importe retenido de renta, al contado o a crédito según la factura enlazada) y un solo Debe, al final, por la suma de esos Haber. El Concepto por defecto es
/// 'Retención de %C' (getConceptoRetencion).
///
/// Comentario por defecto de la retención (comentarioPorDefecto): el campo Comentarios escribe 'Retención realizada a %C en fecha %D según comprobante N° %N' con la misma
/// regla del comentario por defecto de Compras y de Retenciones a Clientes (el texto escrito por el usuario nunca se pisa).
///
/// Validaciones cruzadas (validarRegistro):
///   · Formato de la identificación según el Tipo de identificación.
///   · La Factura N° tiene que ser una compra del proveedor y del ejercicio de la retención (getClaveErrorFactura).
///   · La fecha de fin de vigencia debe ser posterior al inicio.
///   · Importe retenido del I.V.A. + Importe retenido de renta mayor que cero (CHECK de RETPROCAB).
///   · La suma del Debe y la suma del Haber del detalle tienen que ser iguales al Importe total de la retención (la grilla ES el asiento de la retención).
abstract final class ClaseRetencionesProveedoresLogica {

  /// Máscara de entrada de la Factura N° (la misma del Comprobante de Retención N°): tres grupos, tres guiones y trece dígitos.
  static const String _sMascaraFactura = '999-999-9999999';

  // ── Auto-cálculos del Grupo 2 ────────────────────────────────────────────

  /// Auto-cálculos según la spec de Retenciones a Proveedores (02_04_02):
  ///   · Valor total de la transacción = valor sin I.V.A. + I.V.A. incluido.
  ///   · Importe retenido del I.V.A. = I.V.A. incluido * Retención I.V.A. % / 100 (con el porcentaje vacío vale 0: el valor por defecto lo pone la
  ///     Configuración en el campo, ver ClaseConfiguracionComun.getPorcentajesRetencion).
  ///   · Importe retenido de renta = valor sin I.V.A. * Retención Renta % / 100.
  ///   · Importe total de la retención = importe retenido del I.V.A. +
  ///     importe retenido de renta.
  static Map<String, String>? actualizarCampos(Map<String, String> mapValores) {

    final double dSinIva   = funcParsearNumero(mapValores['valorTransaccionSinIva']  ?? '') ?? 0;
    final double dIva      = funcParsearNumero(mapValores['ivaIncluido']             ?? '') ?? 0;
    final double dPorcIva  = funcParsearNumero(mapValores['retencionIvaPorcentaje']  ?? '') ?? 0;
    final double dPorcRenta= funcParsearNumero(mapValores['retencionRentaPorcentaje'] ?? '') ?? 0;

    final double dRetIva   = dIva * dPorcIva / 100;
    final double dRetRenta = dSinIva * dPorcRenta / 100;
    // Los dos importes retenidos se redondean primero y el total es la suma de los YA redondeados: las filas del asiento automático se arman con esos mismos dos importes, así la
    // suma del Debe, la del Haber y el Importe total de la retención son siempre el mismo número (sin esto, 0,005 + 0,005 daba 0,02 en las filas y 0,01 en el total y la retención
    // no se podía grabar).
    final double dRetIvaRed   = funcParsearNumero(funcFormatearNumeroPlano(dRetIva))   ?? 0;
    final double dRetRentaRed = funcParsearNumero(funcFormatearNumeroPlano(dRetRenta)) ?? 0;

    return <String, String>{
      'valorTotalTransaccion' : funcFormatearNumeroPlano(dSinIva + dIva),
      'importeRetenidoIva'    : funcFormatearNumeroPlano(dRetIvaRed),
      'importeRetenidoRenta'  : funcFormatearNumeroPlano(dRetRentaRed),
      'importeTotalRetencion' : funcFormatearNumeroPlano(dRetIvaRed + dRetRentaRed),
    };
  }

  // ── Comentario y Concepto por defecto de la retención ────────────────────

  /// Comentario por defecto de la retención (la misma regla que el comentario por defecto de Compras, regla 32 de 00_03_01_ABMs). El campo Comentarios es "de la regla" cuando
  /// está VACÍO o cuando tiene el texto de la plantilla de 'retComentarioRetencionProveedor' (en español o en francés, con los comodines %C, %D y %N): en los dos casos se
  /// recalcula con el NOMBRE del proveedor (%C, sin el código), la Fecha de la retención (dd/mm/aaaa, %D) y el Comprobante de Retención N° (%N) que llegan en mapValores, y si
  /// falta alguno de los tres datos el texto de la regla se BORRA (''). Un texto escrito por el usuario (no coincide con la plantilla) NUNCA se toca. Devuelve
  /// {'comentarios': texto} solo si el valor cambia; null si no hay nada que hacer (el texto es del usuario, el resultado es igual al que ya está escrito o el campo está vacío
  /// y sigue sin datos). La llaman los campos Fecha, Proveedor y Comprobante de Retención N° al salir del campo (funcAlPerderFocoCampos) y el clic en la ficha de la pestaña
  /// Detalles (_alTocarPestana de ClaseRetencionesProveedores).
  static Map<String, String>? comentarioPorDefecto(Map<String, String> mapValores, String sNombreProveedor, String sIdioma) {
    final String sActual = mapValores['comentarios'] ?? '';
    final bool bVacio    = sActual.trim().isEmpty;
    if (!bVacio && !_esComentarioPorDefecto(sActual)) return null;
    final String? sTexto = _getComentarioPorDefecto(mapValores, sNombreProveedor, sIdioma);
    if (sTexto == null) return bVacio ? null : <String, String>{'comentarios': ''};
    if (sTexto == sActual) return null;
    return <String, String>{'comentarios': sTexto};
  }

  /// Texto de la regla con el nombre del proveedor (%C), la Fecha de la retención (%D) y el Comprobante de Retención N° (%N) de mapValores; null si falta alguno de los tres
  /// (la Fecha tiene que ser una fecha válida: una Fecha vacía o a medio escribir no se completa). Los reemplazos se hacen en una sola pasada, así un nombre que contenga '%D' o
  /// '%N' no se sustituye dos veces.
  static String? _getComentarioPorDefecto(Map<String, String> mapValores, String sNombreProveedor, String sIdioma) {
    final String sProveedor = sNombreProveedor.trim();
    final String sNumero    = (mapValores['comprobanteRetencion'] ?? '').trim();
    final String sFecha     = (mapValores['fecha'] ?? '').trim();
    if (sProveedor.isEmpty || sNumero.isEmpty || funcParsearFecha(sFecha) == null) return null;
    final Map<String, String> mapReemplazos = <String, String>{
      '%C' : sProveedor,
      '%D' : sFecha,
      '%N' : sNumero,
    };
    final String sPlantilla = ClaseIdiomas.getTexto('retComentarioRetencionProveedor', sIdioma);
    return sPlantilla.replaceAllMapped(RegExp(r'%[CDN]'), (Match oMatch) => mapReemplazos[oMatch.group(0)] ?? oMatch.group(0)!);
  }

  /// ¿El texto es el de la regla? Se compara con la plantilla de 'retComentarioRetencionProveedor' de los DOS idiomas (es y fr), así un comentario escrito con el otro idioma
  /// también se reconoce: los comodines %C, %D y %N valen cualquier texto y el resto tiene que coincidir tal cual (no se confunde con un comentario del usuario que por
  /// casualidad mencione 'comprobante': tiene que decir la frase completa).
  static bool _esComentarioPorDefecto(String sTexto) {
    for (final String sCodigo in <String>['es', 'fr']) {
      final String sPlantilla = ClaseIdiomas.getTexto('retComentarioRetencionProveedor', sCodigo);
      final String sPatron    = '^${sPlantilla.split(RegExp(r'%[CDN]')).map(RegExp.escape).join('.+')}\$';
      if (RegExp(sPatron).hasMatch(sTexto)) return true;
    }
    return false;
  }

  /// Concepto por defecto de cada fila del asiento automático de la retención: 'Retención de %C' con el nombre del proveedor (clave 'retConceptoRetencion', la misma de
  /// Retenciones a Clientes; en francés 'Retenue de %C'). El nombre va SIN el código (lo que la pantalla muestra como 'Código - Nombre'). Sin nombre (proveedor sin elegir)
  /// devuelve '' y la fila queda con el Concepto en blanco, como en Compras y Ventas. Es solo el texto inicial: después lo puede cambiar el usuario en la grilla.
  static String getConceptoRetencion(String sNombreProveedor, String sIdioma) {
    final String sProveedor = sNombreProveedor.trim();
    if (sProveedor.isEmpty) return '';
    final String sPlantilla = ClaseIdiomas.getTexto('retConceptoRetencion', sIdioma);
    return sPlantilla.replaceAllMapped(RegExp(r'%[CDN]'), (Match oMatch) => oMatch.group(0) == '%C' ? sProveedor : oMatch.group(0)!);
  }

  // ── Asiento automático de la retención (Cuentas Asignadas) ───────────────

  /// Campos de la cabecera que son importes retenidos y alimentan el asiento automático, en el orden en que se lee: Importe retenido del I.V.A. e Importe retenido de renta
  /// (los dos importes que la pantalla suma para la firma de la cabecera).
  static const List<String> listClavesImportesRetencion = <String>['importeRetenidoIva', 'importeRetenidoRenta'];

  /// Cuenta Asignada de la renta retenida (el Haber del Importe retenido de renta): al contado o a crédito según la factura enlazada a la retención (la compra es Factura
  /// Crédito o no). Son de la pestaña Retenciones a Proveedores de Cuentas Asignadas.
  static String getClaveCuentaRentaRetencion(bool bCredito) => bCredito ? 'retencionRentaProveedorCredito' : 'retencionRentaProveedorContado';

  /// Cuenta Asignada del Debe del asiento (la contrapartida por la SUMA de los Haber): al contado o a crédito según la factura enlazada. Son de la pestaña Retenciones a
  /// Proveedores de Cuentas Asignadas.
  static String getClaveCuentaDebeRetencion(bool bCredito) => bCredito ? 'debeRetencionProveedorCredito' : 'debeRetencionProveedorContado';

  /// Asiento automático de la retención (NOTA 31-dic-2026 de 02_04_01_Archivo_Retenciones_Proveedores): arma las filas del detalle desde los importes retenidos (ya calculados)
  /// y las Cuentas Asignadas de la pestaña Retenciones a Proveedores del ejercicio y la sucursal:
  ///   · Un Haber por cada importe retenido distinto de 0: Importe retenido del I.V.A. → Retención I.V.A. Crédito Fiscal e Importe retenido de renta → Retención Renta al
  ///     contado o a crédito (getClaveCuentaRentaRetencion).
  ///   · Un solo Debe, en la fila 1 del detalle (regla 42 de 00_03_01_ABMs: todas las filas del Debe antes que las del Haber), por la SUMA de esos Haber (no por el campo
  ///     Importe total de la retención: así las dos columnas coinciden
  ///     siempre): debeRetencionProveedorContado o debeRetencionProveedorCredito cuando la factura enlazada es Factura Crédito (ClaseTipoDocumento.esFacturaCredito con el tipo
  ///     de documento de la compra, en la clave 'tipoDocumento').
  /// Quedan asignadas en Cuentas Asignadas sin uso las cuentas Retención a Proveedores Impuestos, Haber Retención Renta a Proveedores y Haber Artículo 10 Ley 125: la retención
  /// no tiene un importe para ellas. El Concepto de cada fila sale del texto opcional sConcepto: la pantalla pasa el de getConceptoRetencion ('Retención de %C'), así las filas
  /// nacen con ese Concepto y el usuario lo puede cambiar en la grilla; sin sConcepto queda en blanco. La cuenta de cada fila se busca en el Plan por el identificador de su
  /// Cuenta Asignada (0 = sin asignar). Devuelve lista vacía si no hay Cuentas Asignadas, si el Plan está vacío, si no hay ningún importe retenido distinto de 0, o si falta la
  /// cuenta de un importe o la del Debe.
  static List<Map<String, String>> generarDetallesAsiento(Map<String, String> mapValores, Map<String, dynamic>? oAsignadas, List<Map<String, dynamic>> lstPlan, {String sConcepto = ''}) {
    if (oAsignadas == null || lstPlan.isEmpty) return <Map<String, String>>[];
    final bool bCredito = ClaseTipoDocumento.esFacturaCredito(mapValores['tipoDocumento'] ?? '');
    final List<List<String>> listCuentasHaber = <List<String>>[
      <String>['importeRetenidoIva',   'retencionProveedorIvaCreditoFiscal'],
      <String>['importeRetenidoRenta', getClaveCuentaRentaRetencion(bCredito)],
    ];
    final List<Map<String, String>> listHaber = <Map<String, String>>[];
    double dTotalHaber = 0;
    for (final List<String> listPar in listCuentasHaber) {
      final double dImporte = funcParsearNumero(mapValores[listPar[0]] ?? '') ?? 0;
      if (dImporte == 0) continue;
      final Map<String, dynamic>? oCuenta = ClaseAsientoAutomatico.getCuentaAsignada(oAsignadas, lstPlan, listPar[1]);
      if (oCuenta == null) return <Map<String, String>>[];
      listHaber.add(ClaseAsientoAutomatico.crearFila(oCuenta, 0, dImporte, sConcepto: sConcepto));
      dTotalHaber += dImporte;
    }
    if (listHaber.isEmpty) return <Map<String, String>>[];
    final Map<String, dynamic>? oCuentaDebe = ClaseAsientoAutomatico.getCuentaAsignada(oAsignadas, lstPlan, getClaveCuentaDebeRetencion(bCredito));
    if (oCuentaDebe == null) return <Map<String, String>>[];
    return <Map<String, String>>[
      ClaseAsientoAutomatico.crearFila(oCuentaDebe, dTotalHaber, 0, sConcepto: sConcepto),
      ...listHaber,
    ];
  }

  // ── Validación cruzada del registro completo ────────────────────────────

  static String? validarRegistro(Map<String, dynamic> oRegistro, String sIdioma, {List<Map<String, dynamic>>? listCompras}) {

    // Identificación según el Tipo de identificación.
    final String? sErrorIdent = ClaseCapValidar.validarIdentificacion(
      (oRegistro['identificacion']     ?? '').toString(),
      (oRegistro['tipoIdentificacion'] ?? '').toString(),
      ClaseIdiomas.getTexto('retIdentificacion', sIdioma),
      sIdioma,
    );
    if (sErrorIdent != null) return sErrorIdent;

    // Factura N°: la compra tiene que ser del proveedor y del ejercicio de la retención, con la MISMA regla de la validación al salir del campo (getClaveErrorFactura). Con
    // listCompras (la caché de GET /api/conta/compras de la pantalla) se distingue «la factura no existe» de «la factura es de otro proveedor»; sin listCompras (null) esta
    // comprobación no corre.
    if (listCompras != null) {
      final String? sClaveErrorFactura = getClaveErrorFactura(
        listCompras,
        (oRegistro['factura']   ?? '').toString(),
        (oRegistro['proveedor'] ?? '').toString(),
        (oRegistro['ejercicio'] ?? '').toString(),
      );
      if (sClaveErrorFactura != null) return ClaseIdiomas.getTexto(sClaveErrorFactura, sIdioma);
    }

    // Vigencia del timbrado: el fin debe ser posterior al inicio.
    final String? sErrorVigencia = ClaseCapValidar.validarFechaFinPosterior(
      (oRegistro['vigenteDesde'] ?? '').toString(),
      (oRegistro['vigenteHasta'] ?? '').toString(),
      sIdioma,
    );
    if (sErrorVigencia != null) return sErrorVigencia;

    // Lo retenido tiene que ser mayor que cero: RETPROCAB exige RPC_RETIVA + RPC_RETREN > 0 (CHECK de la tabla).
    final double dRetIva   = funcParsearNumero((oRegistro['importeRetenidoIva']   ?? '').toString()) ?? 0;
    final double dRetRenta = funcParsearNumero((oRegistro['importeRetenidoRenta'] ?? '').toString()) ?? 0;
    if (dRetIva + dRetRenta <= 0) return ClaseIdiomas.getTexto('retErrSinRetencion', sIdioma);

    // Cuadre de la grilla: la suma del Debe, la del Haber y el Importe total de la retención tienen que ser el mismo número y mayores que cero. La grilla del detalle ES el
    // asiento de la retención, así que las dos columnas tienen que cuadrar con lo retenido.
    double dDebe  = 0;
    double dHaber = 0;
    final dynamic oDetalles = oRegistro[ClaseFormularioCabeceraDetalle.sClaveDetalles];
    if (oDetalles is List) {
      for (final dynamic oFila in oDetalles) {
        final Map<String, dynamic> mapFila = (oFila as Map).cast<String, dynamic>();
        dDebe  += funcParsearNumero((mapFila['debe']  ?? '').toString()) ?? 0;
        dHaber += funcParsearNumero((mapFila['haber'] ?? '').toString()) ?? 0;
      }
    }
    final double dTotalRetencion = funcParsearNumero((oRegistro['importeTotalRetencion'] ?? '').toString()) ?? 0;
    final String? sErrorCuadre = ClaseCapValidar.validarDetalleIgualTotalRetencion(dDebe, dHaber, dTotalRetencion, sIdioma);
    if (sErrorCuadre != null) return sErrorCuadre;

    return null;
  }

  // ── Timbrados propios elegibles en una retención ─────────────────────────

  /// Timbrados propios que se pueden usar en una retención: ACTIVOS (estado 'A'), que AFECTAN A RETENCIONES (TIM_AFERET = 'T', ClaseTimbradosComun.esDeRetencion) y
  /// VIGENTES en la Fecha de la retención (ClaseTimbradosComun.esVigenteEnFecha), ordenados por fecha de inicio descendente y luego por número. Es la lista de la búsqueda
  /// asistida del Timbrado N° de la cabecera. Con la Fecha vacía o nula ninguno es elegible. La regla vive en ClaseTimbradosComun.listDeRetencionVigentes (la misma de
  /// Retenciones a Clientes, que trabaja con los timbrados de proveedores).
  static List<Map<String, dynamic>> listTimbradosRetencion(List<Map<String, dynamic>> listTimbrados, DateTime? fFecha) =>
      ClaseTimbradosComun.listDeRetencionVigentes(listTimbrados, fFecha);

  /// Timbrados propios ACTIVOS cuyo número coincide con el escrito: por defecto SOLO los que afectan a retenciones (la resolución del Timbrado N° de la cabecera: la
  /// vigencia que se muestra, la ambigüedad y el identificador que viaja al backend). Con bSoloDeRetencion: false devuelve también los demás, para distinguir al grabar
  /// «el Timbrado N° no existe» de «el Timbrado N° no afecta a las retenciones». La regla vive en ClaseTimbradosComun.listDeRetencionPorNumero.
  static List<Map<String, dynamic>> listTimbradosPorNumero(List<Map<String, dynamic>> listTimbrados, String sNumero, {bool bSoloDeRetencion = true}) =>
      ClaseTimbradosComun.listDeRetencionPorNumero(listTimbrados, sNumero, bSoloDeRetencion: bSoloDeRetencion);

  /// Clave del aviso del campo Timbrado N° cuando la búsqueda asistida no tiene nada que listar (ClaseCampoAbm.funcMensajeSinOpciones): 'retFaltaFecha' si la Fecha de la
  /// retención falta o está a medio escribir (la lista no se abre: sin Fecha no se puede comprobar la vigencia) y 'retSinTimbradosRetencion' cuando la Fecha es válida pero
  /// ningún timbrado propio activo que afecta a retenciones está vigente en esa Fecha (la lista llega vacía). Las claves viven en ClaseIdiomasRetenciones.
  static String getClaveMensajeSinTimbrados(Map<String, String> mapValores) =>
      (funcParsearFecha(mapValores['fecha'] ?? '') == null) ? 'retFaltaFecha' : 'retSinTimbradosRetencion';

  // ── Factura N°: la compra del proveedor en el ejercicio ──────────────────

  /// Número de la Factura N° con el último grupo de la máscara relleno de ceros ('001-002-3' → '001-002-0000003', funcCompletarUltimoGrupoMascara con '999-999-9999999'). Es el
  /// número que se guarda en el campo y que se busca en las compras; el vacío queda vacío.
  static String getNumeroFactura(String sValor) => funcCompletarUltimoGrupoMascara(sValor.trim(), _sMascaraFactura);

  /// Solo los dígitos de un número de Factura N°: la API puede mandar el número de la compra sin la máscara ('0010020000003') y en la pantalla se escribe con ella
  /// ('001-002-0000003'), así que los dos se comparan por sus dígitos ('0010020000003').
  static String getDigitosFactura(String sNumero) => sNumero.replaceAll(RegExp(r'[^0-9]'), '');

  /// Número de la Factura N° listo para el campo y para la etiqueta de la búsqueda: los dígitos con la máscara '999-999-9999999' ('0010020000003' y '001-002-0000003' →
  /// '001-002-0000003'). Si los dígitos no completan la máscara devuelve el valor tal cual (lo que haya mandado la API).
  static String getNumeroConMascaraFactura(String sNumero) {
    final String sDigitos = getDigitosFactura(sNumero);
    if (sDigitos.length != 13) return sNumero.trim();
    return funcAplicarMascara(sDigitos, _sMascaraFactura);
  }

  /// Etiqueta de una factura en la búsqueda asistida de la Factura N°: el número, la fecha y el nombre del proveedor ('001-002-0000003 - 15/03/2026 - PROVEEDOR SA'; sin fecha
  /// o sin nombre se omiten esas partes). El nombre sale de la etiqueta 'Código - Nombre' que la compra trae de GET /api/conta/compras (clave 'proveedorEtiqueta' = CMC_CNPROV,
  /// 'PR001 - PROVEEDOR SA' → 'PROVEEDOR SA'); la regla vive en ClaseComprobantesComun.getEtiquetaComprobante.
  static String getEtiquetaFactura(Map<String, dynamic> oCompra) => ClaseComprobantesComun.getEtiquetaComprobante(
    sNumero  : getNumeroConMascaraFactura((oCompra['numero'] ?? '').toString()),
    sFecha   : (oCompra['fecha']             ?? '').toString(),
    sTercero : (oCompra['proveedorEtiqueta'] ?? '').toString(),
  );

  /// Facturas (compras) del proveedor y del ejercicio elegidos en la cabecera, ordenadas por fecha descendente y luego por número: es la lista de la búsqueda asistida de
  /// la Factura N° (así se ve primero la factura más reciente). Solo las compras de ese proveedor en ese ejercicio; con el proveedor o el ejercicio vacíos no devuelve
  /// ninguna.
  static List<Map<String, dynamic>> listFacturasProveedor(List<Map<String, dynamic>> listCompras, String sProveedor, String sEjercicio) {
    final String sProveedorClave = sProveedor.trim();
    final String sEjercicioClave = funcNormalizarEjercicio(sEjercicio.trim());
    if (sProveedorClave.isEmpty || sEjercicioClave.isEmpty) return <Map<String, dynamic>>[];
    final List<Map<String, dynamic>> listFiltradas = listCompras.where((Map<String, dynamic> o) =>
        (o['proveedorCodigo'] ?? '').toString().trim() == sProveedorClave &&
        funcNormalizarEjercicio((o['ejercicio'] ?? '').toString().trim()) == sEjercicioClave).toList();
    listFiltradas.sort((Map<String, dynamic> oA, Map<String, dynamic> oB) {
      final DateTime? fA = funcParsearFecha((oA['fecha'] ?? '').toString());
      final DateTime? fB = funcParsearFecha((oB['fecha'] ?? '').toString());
      if (fA != null && fB != null) {
        final int iOrden = fB.compareTo(fA);
        if (iOrden != 0) return iOrden;
      }
      return (oA['numero'] ?? '').toString().compareTo((oB['numero'] ?? '').toString());
    });
    return listFiltradas;
  }

  /// Compra de la Factura N°: la compra del proveedor y del ejercicio con ese número (comparado por sus dígitos: getDigitosFactura). Null si no está en la caché.
  static Map<String, dynamic>? getCompraDeFactura(List<Map<String, dynamic>> listCompras, String sNumero, String sProveedor, String sEjercicio) {
    final String sDigitos        = getDigitosFactura(sNumero);
    final String sProveedorClave = sProveedor.trim();
    final String sEjercicioClave = funcNormalizarEjercicio(sEjercicio.trim());
    if (sDigitos.isEmpty || sProveedorClave.isEmpty || sEjercicioClave.isEmpty) return null;
    for (final Map<String, dynamic> o in listCompras) {
      if (getDigitosFactura((o['numero'] ?? '').toString()) != sDigitos) continue;
      if ((o['proveedorCodigo'] ?? '').toString().trim() != sProveedorClave) continue;
      if (funcNormalizarEjercicio((o['ejercicio'] ?? '').toString().trim()) != sEjercicioClave) continue;
      return o;
    }
    return null;
  }

  /// Compra con ese número en el ejercicio que es de OTRO proveedor (null si no hay): sirve para distinguir «la Factura N° no existe» de «la Factura N° es de otro
  /// proveedor».
  static Map<String, dynamic>? getCompraDeFacturaDeOtroProveedor(List<Map<String, dynamic>> listCompras, String sNumero, String sProveedor, String sEjercicio) {
    final String sDigitos        = getDigitosFactura(sNumero);
    final String sEjercicioClave = funcNormalizarEjercicio(sEjercicio.trim());
    if (sDigitos.isEmpty || sEjercicioClave.isEmpty) return null;
    final String sProveedorClave = sProveedor.trim();
    for (final Map<String, dynamic> o in listCompras) {
      if (getDigitosFactura((o['numero'] ?? '').toString()) != sDigitos) continue;
      if (funcNormalizarEjercicio((o['ejercicio'] ?? '').toString().trim()) != sEjercicioClave) continue;
      if ((o['proveedorCodigo'] ?? '').toString().trim() == sProveedorClave) continue;
      return o;
    }
    return null;
  }

  /// Clave de idioma del error de la Factura N° de la retención (null si la factura es válida o si falta el número, el Proveedor o el Ejercicio: esos los controlan el
  /// obligatorio y el formato de cada campo): 'retErrFacturaOtroProveedor' si el número existe en el ejercicio pero es de otro proveedor y
  /// 'retErrFacturaProveedorNoExiste' si ninguna compra del ejercicio tiene ese número. Es la regla única de la Factura N°: la usan la validación al salir del campo
  /// (funcValidarAlPerderFoco) y el Grabar (validarRegistro).
  static String? getClaveErrorFactura(List<Map<String, dynamic>> listCompras, String sNumero, String sProveedor, String sEjercicio) {
    final String sDigitos        = getDigitosFactura(sNumero);
    final String sProveedorClave = sProveedor.trim();
    final String sEjercicioClave = funcNormalizarEjercicio(sEjercicio.trim());
    if (sDigitos.isEmpty || sProveedorClave.isEmpty || sEjercicioClave.isEmpty) return null;
    if (getCompraDeFactura(listCompras, sNumero, sProveedorClave, sEjercicioClave) != null) return null;
    if (getCompraDeFacturaDeOtroProveedor(listCompras, sNumero, sProveedorClave, sEjercicioClave) != null) return 'retErrFacturaOtroProveedor';
    return 'retErrFacturaProveedorNoExiste';
  }

}
