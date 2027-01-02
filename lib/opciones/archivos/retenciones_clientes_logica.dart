import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/asiento_automatico.dart';
import '../../generales/varios/facturas_comun.dart';
import '../../generales/varios/timbrados_comun.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';

/// Auto-cálculos y validaciones cruzadas de Retenciones a Clientes
/// (specs 02_05_01 y 02_05_02).
///
/// Asiento automático del detalle (generarDetallesAsiento): con los importes retenidos y las Cuentas Asignadas de la pestaña Retenciones a Clientes del ejercicio y la sucursal
/// se arman las filas del asiento (la grilla ES el asiento de la retención), con el Concepto por defecto 'Retención de %C' (getConceptoRetencion).
///
/// Comentario por defecto de la retención (comentarioPorDefecto): el campo Comentarios escribe 'Retención realizada por %C en fecha %D según comprobante N° %N' con la misma
/// regla del comentario por defecto de Compras (el texto escrito por el usuario nunca se pisa).
///
/// Validaciones cruzadas (validarRegistro):
///   · Formato de la identificación según el Tipo de identificación.
///   · La Factura N° tiene que ser una venta del cliente y del ejercicio de la retención (getClaveErrorFactura).
///   · La fecha de fin de vigencia debe ser posterior al inicio.
///   · Importe retenido del I.V.A. + Importe retenido de renta mayor que cero (CHECK de RETCLICAB).
///   · La suma del Debe y la suma del Haber del detalle tienen que ser iguales al Importe total de la retención (la grilla ES el asiento de la retención).
abstract final class ClaseRetencionesClientesLogica {

  // ── Auto-cálculos del Grupo 2 ────────────────────────────────────────────

  /// Auto-cálculos según la spec de Retenciones a Clientes (02_05_02):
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
  /// está VACÍO o cuando tiene el texto de la plantilla de 'retComentarioRetencion' (en español o en francés, con los comodines %C, %D y %N): en los dos casos se recalcula con
  /// el NOMBRE del cliente (%C, sin el código), la Fecha de la retención (dd/mm/aaaa, %D) y el Comprobante de Retención N° (%N) que llegan en mapValores, y si falta alguno de
  /// los tres datos el texto de la regla se BORRA (''). Un texto escrito por el usuario (no coincide con la plantilla) NUNCA se toca. Devuelve {'comentarios': texto} solo si
  /// el valor cambia; null si no hay nada que hacer (el texto es del usuario, el resultado es igual al que ya está escrito o el campo está vacío y sigue sin datos). La llaman
  /// los campos Fecha, Cliente y Comprobante de Retención N° al salir del campo (funcAlPerderFocoCampos) y el clic en la ficha de la pestaña Detalles (_alTocarPestana de
  /// ClaseRetencionesClientes).
  static Map<String, String>? comentarioPorDefecto(Map<String, String> mapValores, String sNombreCliente, String sIdioma) {
    final String sActual = mapValores['comentarios'] ?? '';
    final bool bVacio    = sActual.trim().isEmpty;
    if (!bVacio && !_esComentarioPorDefecto(sActual)) return null;
    final String? sTexto = _getComentarioPorDefecto(mapValores, sNombreCliente, sIdioma);
    if (sTexto == null) return bVacio ? null : <String, String>{'comentarios': ''};
    if (sTexto == sActual) return null;
    return <String, String>{'comentarios': sTexto};
  }

  /// Texto de la regla con el nombre del cliente (%C), la Fecha de la retención (%D) y el Comprobante de Retención N° (%N) de mapValores; null si falta alguno de los tres (la
  /// Fecha tiene que ser una fecha válida: una Fecha vacía o a medio escribir no se completa). Los reemplazos se hacen en una sola pasada, así un nombre que contenga '%D' o
  /// '%N' no se sustituye dos veces.
  static String? _getComentarioPorDefecto(Map<String, String> mapValores, String sNombreCliente, String sIdioma) {
    final String sCliente = sNombreCliente.trim();
    final String sNumero  = (mapValores['comprobanteRetencion'] ?? '').trim();
    final String sFecha   = (mapValores['fecha'] ?? '').trim();
    if (sCliente.isEmpty || sNumero.isEmpty || funcParsearFecha(sFecha) == null) return null;
    final Map<String, String> mapReemplazos = <String, String>{
      '%C' : sCliente,
      '%D' : sFecha,
      '%N' : sNumero,
    };
    final String sPlantilla = ClaseIdiomas.getTexto('retComentarioRetencion', sIdioma);
    return sPlantilla.replaceAllMapped(RegExp(r'%[CDN]'), (Match oMatch) => mapReemplazos[oMatch.group(0)] ?? oMatch.group(0)!);
  }

  /// ¿El texto es el de la regla? Se compara con la plantilla de 'retComentarioRetencion' de los DOS idiomas (es y fr), así un comentario escrito con el otro idioma también se
  /// reconoce: los comodines %C, %D y %N valen cualquier texto y el resto tiene que coincidir tal cual (no se confunde con un comentario del usuario que por casualidad
  /// mencione 'comprobante': tiene que decir la frase completa).
  static bool _esComentarioPorDefecto(String sTexto) {
    for (final String sCodigo in <String>['es', 'fr']) {
      final String sPlantilla = ClaseIdiomas.getTexto('retComentarioRetencion', sCodigo);
      final String sPatron    = '^${sPlantilla.split(RegExp(r'%[CDN]')).map(RegExp.escape).join('.+')}\$';
      if (RegExp(sPatron).hasMatch(sTexto)) return true;
    }
    return false;
  }

  /// Concepto por defecto de cada fila del asiento automático de la retención: 'Retención de %C' con el nombre del cliente (clave 'retConceptoRetencion'; en francés
  /// 'Retenue de %C').
  /// El nombre del cliente va SIN el código (lo que la pantalla muestra como 'Código - Nombre'). Sin nombre (cliente sin elegir) devuelve '' y la fila queda con el Concepto en
  /// blanco, como en Compras y Ventas. Es solo el texto inicial: después lo puede cambiar el usuario en la grilla.
  static String getConceptoRetencion(String sNombreCliente, String sIdioma) {
    final String sCliente = sNombreCliente.trim();
    if (sCliente.isEmpty) return '';
    final String sPlantilla = ClaseIdiomas.getTexto('retConceptoRetencion', sIdioma);
    return sPlantilla.replaceAllMapped(RegExp(r'%[CDN]'), (Match oMatch) => oMatch.group(0) == '%C' ? sCliente : oMatch.group(0)!);
  }

  // ── Asiento automático de la retención (Cuentas Asignadas) ───────────────

  /// Pares (campo de la cabecera, Cuenta Asignada) del Debe del asiento de la retención, en el orden en que se lee: Importe retenido del I.V.A. → Retención I.V.A. Crédito
  /// Fiscal e Importe retenido de renta → Retención Renta (las dos de la pestaña Retenciones a Clientes de Cuentas Asignadas). El Haber se resuelve aparte según la factura
  /// enlazada (al contado o a crédito).
  static const List<List<String>> listCuentasDebeRetencion = <List<String>>[
    <String>['importeRetenidoIva',   'retencionIvaCreditoFiscal'],
    <String>['importeRetenidoRenta', 'retencionRenta'],
  ];

  /// Asiento automático de la retención (NOTA 30-dic-2026 de 02_05_01_Archivo_Retenciones_Clientes): arma las filas del detalle desde los importes retenidos (ya calculados) y
  /// las Cuentas Asignadas de la pestaña Retenciones a Clientes del ejercicio y la sucursal:
  ///   · Un Debe por cada importe retenido distinto de 0: Importe retenido del I.V.A. → Retención I.V.A. Crédito Fiscal e Importe retenido de renta → Retención Renta (ver
  ///     [listCuentasDebeRetencion]).
  ///   · Un solo Haber por la SUMA de esos Debe (no por el campo Importe total de la retención: así las dos columnas coinciden siempre): Haber en Retenciones de Clientes a
  ///     crédito cuando la factura enlazada es Factura Crédito (ClaseTipoDocumentoVentas.esFacturaCredito con el tipo de documento de la venta, en la clave 'tipoDocumento') y
  ///     Haber en Retenciones de Clientes al contado en los demás casos. El Haber va al final del detalle, como se lee el asiento.
  /// La cuenta Retención Ley 3439/07 sigue asignada en Cuentas Asignadas pero todavía no se usa: la retención no tiene un importe para ella. El Concepto de cada fila sale del
  /// texto opcional sConcepto: la pantalla pasa el de getConceptoRetencion ('Retención de %C'), así las filas nacen con ese Concepto y el usuario lo puede cambiar en la grilla;
  /// sin sConcepto queda en blanco, como en Compras y Ventas (regla 37 de 00_03_01_ABMs). La cuenta de cada fila se busca en el Plan por el identificador de su Cuenta Asignada
  /// (0 = sin asignar). Devuelve lista vacía si no hay Cuentas Asignadas, si el Plan está vacío, si no hay ningún importe retenido distinto de 0, o si falta la cuenta de un importe
  /// o la del Haber.
  static List<Map<String, String>> generarDetallesAsiento(Map<String, String> mapValores, Map<String, dynamic>? oAsignadas, List<Map<String, dynamic>> lstPlan, {String sConcepto = ''}) {
    if (oAsignadas == null || lstPlan.isEmpty) return <Map<String, String>>[];
    final List<Map<String, String>> listDebe = <Map<String, String>>[];
    double dTotalDebe = 0;
    for (final List<String> listPar in listCuentasDebeRetencion) {
      final double dImporte = funcParsearNumero(mapValores[listPar[0]] ?? '') ?? 0;
      if (dImporte == 0) continue;
      final Map<String, dynamic>? oCuenta = ClaseAsientoAutomatico.getCuentaAsignada(oAsignadas, lstPlan, listPar[1]);
      if (oCuenta == null) return <Map<String, String>>[];
      listDebe.add(ClaseAsientoAutomatico.crearFila(oCuenta, dImporte, 0, sConcepto: sConcepto));
      dTotalDebe += dImporte;
    }
    if (listDebe.isEmpty) return <Map<String, String>>[];
    final String sClaveHaber = ClaseTipoDocumentoVentas.esFacturaCredito(mapValores['tipoDocumento'] ?? '') ? 'haberRetencionClienteCredito' : 'haberRetencionClienteContado';
    final Map<String, dynamic>? oCuentaHaber = ClaseAsientoAutomatico.getCuentaAsignada(oAsignadas, lstPlan, sClaveHaber);
    if (oCuentaHaber == null) return <Map<String, String>>[];
    return <Map<String, String>>[
      ...listDebe,
      ClaseAsientoAutomatico.crearFila(oCuentaHaber, 0, dTotalDebe, sConcepto: sConcepto),
    ];
  }

  // ── Validación cruzada del registro completo ────────────────────────────

  static String? validarRegistro(Map<String, dynamic> oRegistro, String sIdioma, {List<Map<String, dynamic>>? listVentas}) {

    // Identificación según el Tipo de identificación.
    final String? sErrorIdent = ClaseCapValidar.validarIdentificacion(
      (oRegistro['identificacion']     ?? '').toString(),
      (oRegistro['tipoIdentificacion'] ?? '').toString(),
      ClaseIdiomas.getTexto('retIdentificacion', sIdioma),
      sIdioma,
    );
    if (sErrorIdent != null) return sErrorIdent;

    // Factura N°: la venta tiene que ser del cliente y del ejercicio de la retención, con la MISMA regla de la validación al salir del campo (getClaveErrorFactura). Con listVentas
    // (la caché de GET /api/conta/ventas de la pantalla) se distingue «la factura no existe» de «la factura es de otro cliente»; sin listVentas (null) esta comprobación no corre.
    if (listVentas != null) {
      final String? sClaveErrorFactura = getClaveErrorFactura(
        listVentas,
        (oRegistro['factura']       ?? '').toString(),
        (oRegistro['clienteCodigo'] ?? '').toString(),
        (oRegistro['ejercicio']     ?? '').toString(),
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

    // Lo retenido tiene que ser mayor que cero: RETCLICAB exige RCC_RETIVA + RCC_RETREN > 0 (CHECK de la tabla).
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

  // ── Timbrados de proveedores elegibles en una retención ──────────────────

  /// Timbrados que se pueden usar en una retención: ACTIVOS (estado 'A'), que AFECTAN A RETENCIONES (TIM_AFERET = 'T', ClaseTimbradosComun.esDeRetencion) y VIGENTES en la
  /// Fecha de la retención (ClaseTimbradosComun.esVigenteEnFecha). Los devuelve ordenados por fecha de inicio descendente y luego por número: es la lista de la búsqueda
  /// asistida del Timbrado N° de la cabecera. Con la Fecha vacía o nula ninguno es elegible (esVigenteEnFecha devuelve false). La regla vive en
  /// ClaseTimbradosComun.listDeRetencionVigentes (la comparte con Retenciones a Proveedores).
  static List<Map<String, dynamic>> listTimbradosRetencion(List<Map<String, dynamic>> listTimbrados, DateTime? fFecha) =>
      ClaseTimbradosComun.listDeRetencionVigentes(listTimbrados, fFecha);

  /// Timbrados ACTIVOS cuyo número coincide con el escrito: por defecto SOLO los que afectan a retenciones (la resolución del Timbrado N° de la cabecera: la vigencia que se
  /// muestra, la ambigüedad y el identificador que viaja al backend). Con bSoloDeRetencion: false devuelve también los demás, para distinguir al grabar «el Timbrado N° no
  /// existe» de «el Timbrado N° no afecta a las retenciones». La regla vive en ClaseTimbradosComun.listDeRetencionPorNumero (la comparte con Retenciones a Proveedores).
  static List<Map<String, dynamic>> listTimbradosPorNumero(List<Map<String, dynamic>> listTimbrados, String sNumero, {bool bSoloDeRetencion = true}) =>
      ClaseTimbradosComun.listDeRetencionPorNumero(listTimbrados, sNumero, bSoloDeRetencion: bSoloDeRetencion);

  // ── Factura N°: la venta del cliente en el ejercicio (ClaseFacturasComun) ─────────────────
  // La regla vive en ClaseFacturasComun (lib/generales/varios/facturas_comun.dart), común con Cobranzas; acá quedan los nombres que usa la pantalla de Retenciones a Clientes.

  /// Número de la Factura N° con el último grupo de la máscara relleno de ceros ('001-002-3' → '001-002-0000003'); ver ClaseFacturasComun.getNumeroFactura.
  static String getNumeroFactura(String sValor) => ClaseFacturasComun.getNumeroFactura(sValor);

  /// Solo los dígitos de un número de Factura N°; ver ClaseFacturasComun.getDigitosFactura.
  static String getDigitosFactura(String sNumero) => ClaseFacturasComun.getDigitosFactura(sNumero);

  /// Número de la Factura N° con la máscara '999-999-9999999'; ver ClaseFacturasComun.getNumeroConMascaraFactura.
  static String getNumeroConMascaraFactura(String sNumero) => ClaseFacturasComun.getNumeroConMascaraFactura(sNumero);

  /// Etiqueta de la Factura N° en la búsqueda asistida ('número - fecha - cliente'); ver ClaseFacturasComun.getEtiquetaFactura.
  static String getEtiquetaFactura(Map<String, dynamic> oVenta) => ClaseFacturasComun.getEtiquetaFactura(oVenta);

  /// Facturas (ventas) del cliente y del ejercicio elegidos, por fecha descendente y luego por número; ver ClaseFacturasComun.listFacturasCliente.
  static List<Map<String, dynamic>> listFacturasCliente(List<Map<String, dynamic>> listVentas, String sCliente, String sEjercicio) =>
      ClaseFacturasComun.listFacturasCliente(listVentas, sCliente, sEjercicio);

  /// Venta de la Factura N° (del cliente y del ejercicio, comparando el número por sus dígitos); ver ClaseFacturasComun.getVentaDeFactura.
  static Map<String, dynamic>? getVentaDeFactura(List<Map<String, dynamic>> listVentas, String sNumero, String sCliente, String sEjercicio) =>
      ClaseFacturasComun.getVentaDeFactura(listVentas, sNumero, sCliente, sEjercicio);

  /// Venta con ese número en el ejercicio que es de OTRO cliente; ver ClaseFacturasComun.getVentaDeFacturaDeOtroCliente.
  static Map<String, dynamic>? getVentaDeFacturaDeOtroCliente(List<Map<String, dynamic>> listVentas, String sNumero, String sCliente, String sEjercicio) =>
      ClaseFacturasComun.getVentaDeFacturaDeOtroCliente(listVentas, sNumero, sCliente, sEjercicio);

  /// Clave de idioma del error de la Factura N° de la retención: 'retErrFacturaOtroCliente' si el número existe en el ejercicio pero es de otro cliente y
  /// 'retErrFacturaNoExiste' si ninguna venta del ejercicio tiene ese número (null si la factura es válida o si falta el número, el Cliente o el Ejercicio). La regla vive en
  /// ClaseFacturasComun.getClaveErrorFactura (común con Cobranzas); la usan la validación al salir del campo (funcValidarAlPerderFoco) y el Grabar (validarRegistro).
  static String? getClaveErrorFactura(List<Map<String, dynamic>> listVentas, String sNumero, String sCliente, String sEjercicio) =>
      ClaseFacturasComun.getClaveErrorFactura(listVentas, sNumero, sCliente, sEjercicio,
          sClaveOtroCliente: 'retErrFacturaOtroCliente', sClaveNoExiste: 'retErrFacturaNoExiste');

}
