import '../../generales/idiomas/idiomas.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/asiento_automatico.dart';
import '../../generales/varios/facturas_comun.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';

/// Auto-cálculos, asiento automático y validaciones cruzadas de Cobranzas (specs 02_07_01 y 02_07_02).
///
/// Asiento automático del detalle (generarDetallesAsiento): con el Monto cobrado y las Cuentas Asignadas de la pestaña Cobranzas del ejercicio y la sucursal se arman las dos
/// filas del asiento (la grilla ES el asiento de la cobranza): el Debe en la cuenta Debe en Cobranzas y el Haber en la cuenta Haber en Cobranzas, los dos por el Monto
/// cobrado, con el Concepto por defecto 'Cobranza de %C' (getConceptoCobranza).
///
/// Comentario por defecto de la cobranza (comentarioPorDefecto): el campo Comentarios escribe 'Cobranza realizada por %C en fecha %D según recibo N° %N' con la misma regla del
/// comentario por defecto de Compras y Retenciones (el texto escrito por el usuario nunca se pisa).
///
/// Validaciones cruzadas (validarRegistro):
///   · La Fecha de la cobranza tiene que caer dentro del Ejercicio de la cabecera (el Ejercicio es el de la cobranza: validarFechaEnEjercicio, la misma regla de Compras,
///     Ventas y de la API).
///   · Formato de la identificación según el Tipo de identificación.
///   · La Factura N° tiene que ser una venta del cliente elegido, de cualquier ejercicio (el Ejercicio de la cabecera es el de la cobranza, no el de la factura:
///     ClaseFacturasComun.getClaveErrorFactura con bCualquierEjercicio) y la Fecha de la cobranza no puede ser anterior a la Fecha de la factura (validarFechaFactura).
///   · El Monto cobrado tiene que ser mayor que cero (CHECK de COBRANZASCAB).
///   · La suma del Debe y la suma del Haber del detalle tienen que ser iguales al Monto cobrado (la grilla ES el asiento).
abstract final class ClaseCobranzasLogica {

  // ── Comentario y Concepto por defecto de la cobranza ────────────────────

  /// Comentario por defecto de la cobranza (la misma regla del comentario por defecto de Compras, regla 32 de 00_03_01_ABMs). El campo Comentarios es "de la regla" cuando está
  /// VACÍO o cuando tiene el texto de la plantilla de 'cobComentarioCobranza' (en español o en francés, con los comodines %C, %D y %N): en los dos casos se recalcula con el
  /// NOMBRE del cliente (%C, sin el código), la Fecha de la cobranza (dd/mm/aaaa, %D) y el Recibo N° (%N) que llegan en mapValores, y si falta alguno de los tres datos el texto
  /// de la regla se BORRA (''). Un texto escrito por el usuario (no coincide con la plantilla) NUNCA se toca. Devuelve {'comentarios': texto} solo si el valor cambia; null si no
  /// hay nada que hacer (el texto es del usuario, el resultado es igual al que ya está escrito o el campo está vacío y sigue sin datos). La llaman los campos Fecha, Cliente y
  /// Recibo N° al salir del campo (funcAlPerderFocoCampos) y el clic en la ficha de la pestaña Detalles (_alTocarPestana de ClaseCobranzas).
  static Map<String, String>? comentarioPorDefecto(Map<String, String> mapValores, String sNombreCliente, String sIdioma) {
    final String sActual = mapValores['comentarios'] ?? '';
    final bool bVacio    = sActual.trim().isEmpty;
    if (!bVacio && !_esComentarioPorDefecto(sActual)) return null;
    final String? sTexto = _getComentarioPorDefecto(mapValores, sNombreCliente, sIdioma);
    if (sTexto == null) return bVacio ? null : <String, String>{'comentarios': ''};
    if (sTexto == sActual) return null;
    return <String, String>{'comentarios': sTexto};
  }

  /// Texto de la regla con el nombre del cliente (%C), la Fecha de la cobranza (%D) y el Recibo N° (%N) de mapValores; null si falta alguno de los tres (la Fecha tiene que
  /// ser una fecha válida: una Fecha vacía o a medio escribir no se completa). Los reemplazos se hacen en una sola pasada, así un nombre que contenga '%D' o '%N' no se sustituye
  /// dos veces.
  static String? _getComentarioPorDefecto(Map<String, String> mapValores, String sNombreCliente, String sIdioma) {
    final String sCliente = sNombreCliente.trim();
    final String sRecibo  = (mapValores['recibo'] ?? '').trim();
    final String sFecha   = (mapValores['fecha']  ?? '').trim();
    if (sCliente.isEmpty || sRecibo.isEmpty || funcParsearFecha(sFecha) == null) return null;
    final Map<String, String> mapReemplazos = <String, String>{
      '%C' : sCliente,
      '%D' : sFecha,
      '%N' : sRecibo,
    };
    final String sPlantilla = ClaseIdiomas.getTexto('cobComentarioCobranza', sIdioma);
    return sPlantilla.replaceAllMapped(RegExp(r'%[CDN]'), (Match oMatch) => mapReemplazos[oMatch.group(0)] ?? oMatch.group(0)!);
  }

  /// ¿El texto es el de la regla? Se compara con la plantilla de 'cobComentarioCobranza' de los DOS idiomas (es y fr), así un comentario escrito con el otro idioma también se
  /// reconoce: los comodines %C, %D y %N valen cualquier texto y el resto tiene que coincidir tal cual (no se confunde con un comentario del usuario que por casualidad mencione
  /// 'recibo': tiene que decir la frase completa).
  static bool _esComentarioPorDefecto(String sTexto) {
    for (final String sCodigo in <String>['es', 'fr']) {
      final String sPlantilla = ClaseIdiomas.getTexto('cobComentarioCobranza', sCodigo);
      final String sPatron    = '^${sPlantilla.split(RegExp(r'%[CDN]')).map(RegExp.escape).join('.+')}\$';
      if (RegExp(sPatron).hasMatch(sTexto)) return true;
    }
    return false;
  }

  /// Concepto por defecto de cada fila del asiento automático de la cobranza: 'Cobranza de %C' con el nombre del cliente (clave 'cobConceptoCobranza'; en francés
  /// 'Encaissement de %C'). El nombre del cliente va SIN el código (lo que la pantalla muestra como 'Código - Nombre'). Sin nombre (cliente sin elegir) devuelve '' y la fila
  /// queda con el Concepto en blanco, como en Compras y Ventas. Es solo el texto inicial: después lo puede cambiar el usuario en la grilla.
  static String getConceptoCobranza(String sNombreCliente, String sIdioma) {
    final String sCliente = sNombreCliente.trim();
    if (sCliente.isEmpty) return '';
    final String sPlantilla = ClaseIdiomas.getTexto('cobConceptoCobranza', sIdioma);
    return sPlantilla.replaceAllMapped(RegExp(r'%[CDN]'), (Match oMatch) => oMatch.group(0) == '%C' ? sCliente : oMatch.group(0)!);
  }

  // ── Asiento automático de la cobranza (Cuentas Asignadas) ───────────────

  /// Asiento automático de la cobranza: arma las filas del detalle desde el Monto cobrado (ya escrito por el usuario) y las Cuentas Asignadas de la pestaña Cobranzas del
  /// ejercicio y la sucursal (las dos claves son las de GET /api/conta/cuentas-asignadas):
  ///   · Un Debe por el Monto cobrado en la cuenta Debe en Cobranzas ('debeCobranza').
  ///   · Un Haber por el Monto cobrado en la cuenta Haber en Cobranzas ('haberCobranza').
  /// El Concepto de las dos filas sale del texto opcional sConcepto: la pantalla pasa el de getConceptoCobranza ('Cobranza de %C') y el usuario lo puede cambiar en la grilla;
  /// sin sConcepto queda en blanco, como en Compras y Ventas (regla 37 de 00_03_01_ABMs). La cuenta de cada fila se busca en el Plan por el identificador de su Cuenta
  /// Asignada (0 = sin asignar). Devuelve lista vacía si no hay Cuentas Asignadas, si el Plan está vacío, si el Monto cobrado es 0 o si falta alguna de las dos cuentas.
  static List<Map<String, String>> generarDetallesAsiento(Map<String, String> mapValores, Map<String, dynamic>? oAsignadas, List<Map<String, dynamic>> lstPlan, {String sConcepto = ''}) {
    if (oAsignadas == null || lstPlan.isEmpty) return <Map<String, String>>[];
    final double dMonto = funcParsearNumero(mapValores['monto'] ?? '') ?? 0;
    if (dMonto <= 0) return <Map<String, String>>[];
    final Map<String, dynamic>? oCuentaDebe  = ClaseAsientoAutomatico.getCuentaAsignada(oAsignadas, lstPlan, 'debeCobranza');
    final Map<String, dynamic>? oCuentaHaber = ClaseAsientoAutomatico.getCuentaAsignada(oAsignadas, lstPlan, 'haberCobranza');
    if (oCuentaDebe == null || oCuentaHaber == null) return <Map<String, String>>[];
    // El importe de las filas es el mismo número que se compara en el Grabar (el Monto cobrado redondeado como lo guarda la grilla).
    final double dMontoFila = funcParsearNumero(funcFormatearNumeroPlano(dMonto)) ?? 0;
    return <Map<String, String>>[
      ClaseAsientoAutomatico.crearFila(oCuentaDebe,  dMontoFila, 0, sConcepto: sConcepto),
      ClaseAsientoAutomatico.crearFila(oCuentaHaber, 0, dMontoFila, sConcepto: sConcepto),
    ];
  }

  // ── Validación cruzada del registro completo ────────────────────────────

  /// La Fecha de la cobranza no puede ser anterior a la Fecha de la factura cobrada: la factura puede ser de cualquier ejercicio (el Ejercicio de la cabecera es el de la
  /// cobranza), pero se cobra en su fecha o después. Con la fecha de la factura vacía o ilegible no avisa nada; la Fecha de la cobranza vacía o inválida la controla el
  /// obligatorio y el formato del campo (validarFechaNoAnterior devuelve el aviso de formato inválido). Punto único de la regla: la usan la validación de la Factura N° y del
  /// campo Fecha al salir (ClaseCobranzas._validarFacturaAlSalir / _validarFechaAlSalir), el Grabar (validarRegistro y _grabarCobranza) y el backend (/api/conta/cobranzas).
  static String? validarFechaFactura(String sFecha, String sFechaFactura, String sIdioma) {
    final DateTime? fFactura = funcParsearFecha(sFechaFactura.trim());
    if (fFactura == null) return null;
    return ClaseCapValidar.validarFechaNoAnterior(sFecha, ClaseIdiomas.getTexto('cobFecha', sIdioma), fFactura, sIdioma);
  }

  /// La Fecha de la cobranza tiene que caer dentro del Ejercicio de la cabecera (el Ejercicio es el de la COBRANZA, el de su asiento, y el mismo que usa la API): desde el
  /// 01/01 del ejercicio hasta hoy si el ejercicio es el año en curso, o hasta el 31/12 del ejercicio si es anterior (ClaseCapValidar.validarFechaEnEjercicio). Es la MISMA
  /// regla de Compras y Ventas. Punto único de la regla: la usan la validación del campo Fecha al salir (ClaseCobranzas._validarFechaAlSalir), el Grabar (validarRegistro y
  /// _grabarCobranza) y el backend (/api/conta/cobranzas). Con la fecha o el ejercicio vacíos o ilegibles no avisa nada (los controla el obligatorio y el formato del campo).
  static String? validarFechaEnEjercicio(String sFecha, String sEjercicio, String sIdioma) {
    return ClaseCapValidar.validarFechaEnEjercicio(
      sFecha,
      funcNormalizarEjercicio(sEjercicio),
      ClaseIdiomas.getTexto('cobFecha', sIdioma),
      sIdioma,
    );
  }

  /// Venta (la factura cobrada) de la cabecera dentro de la caché de GET /api/conta/ventas: la del campo oculto 'ventaId' (VTC_IDENTI, que es lo que viaja al backend) si está
  /// en la caché y, si no, la del número, el cliente y el ejercicio de la cabecera (el ejercicio se ignora: la factura puede ser de cualquier ejercicio). Null si no está (el
  /// error de la Factura N° ya lo devuelve ClaseFacturasComun.getClaveErrorFactura).
  static Map<String, dynamic>? _getVentaDeRegistro(Map<String, dynamic> oRegistro, List<Map<String, dynamic>> listVentas) {
    final int iVentaId = int.tryParse((oRegistro['ventaId'] ?? '').toString().trim()) ?? 0;
    if (iVentaId > 0) {
      for (final Map<String, dynamic> o in listVentas) {
        final dynamic oId = o['identificador'];
        final int iId = (oId is num) ? oId.toInt() : (int.tryParse('$oId') ?? 0);
        if (iId == iVentaId) return o;
      }
    }
    return ClaseFacturasComun.getVentaDeFactura(
      listVentas,
      (oRegistro['factura']       ?? '').toString(),
      (oRegistro['clienteCodigo'] ?? '').toString(),
      (oRegistro['ejercicio']     ?? '').toString(),
      bCualquierEjercicio: true,
    );
  }

  static String? validarRegistro(Map<String, dynamic> oRegistro, String sIdioma, {List<Map<String, dynamic>>? listVentas}) {

    // Fecha de la cobranza dentro del Ejercicio contable (el Ejercicio de la cabecera es el de la cobranza): la misma regla y el mismo aviso que la API.
    final String? sErrorFechaEjercicio = validarFechaEnEjercicio(
      (oRegistro['fecha']     ?? '').toString(),
      (oRegistro['ejercicio'] ?? '').toString(),
      sIdioma,
    );
    if (sErrorFechaEjercicio != null) return sErrorFechaEjercicio;

    // Identificación según el Tipo de identificación.
    final String? sErrorIdent = ClaseCapValidar.validarIdentificacion(
      (oRegistro['identificacion']     ?? '').toString(),
      (oRegistro['tipoIdentificacion'] ?? '').toString(),
      ClaseIdiomas.getTexto('cobIdentificacion', sIdioma),
      sIdioma,
    );
    if (sErrorIdent != null) return sErrorIdent;

    // Factura N°: la venta tiene que ser del cliente elegido, de cualquier ejercicio (el Ejercicio de la cabecera es el de la cobranza), y la Fecha de la cobranza no puede ser
    // anterior a la Fecha de la factura; es la MISMA regla de la validación al salir del campo (ClaseFacturasComun con bCualquierEjercicio). Con listVentas (la caché de
    // GET /api/conta/ventas de la pantalla) se distingue «la factura no existe» de «la factura es de otro cliente»; sin listVentas (null) no corre.
    if (listVentas != null) {
      final String? sClaveErrorFactura = ClaseFacturasComun.getClaveErrorFactura(
        listVentas,
        (oRegistro['factura']       ?? '').toString(),
        (oRegistro['clienteCodigo'] ?? '').toString(),
        (oRegistro['ejercicio']     ?? '').toString(),
        sClaveOtroCliente  : 'cobErrFacturaOtroCliente',
        sClaveNoExiste     : 'cobErrFacturaNoExiste',
        bCualquierEjercicio: true,
      );
      if (sClaveErrorFactura != null) return ClaseIdiomas.getTexto(sClaveErrorFactura, sIdioma);
      final Map<String, dynamic>? oVenta = _getVentaDeRegistro(oRegistro, listVentas);
      if (oVenta != null) {
        final String? sErrorFecha = validarFechaFactura(
          (oRegistro['fecha'] ?? '').toString(),
          (oVenta['fecha']    ?? '').toString(),
          sIdioma,
        );
        if (sErrorFecha != null) return sErrorFecha;
      }
    }

    // El Monto cobrado tiene que ser mayor que cero: COBRANZASCAB exige CBC_MONTOX > 0 (CHECK de la tabla).
    final double dMonto = funcParsearNumero((oRegistro['monto'] ?? '').toString()) ?? 0;
    if (dMonto <= 0) return ClaseIdiomas.getTexto('cobErrMontoCero', sIdioma);

    // Cuadre de la grilla: la suma del Debe, la del Haber y el Monto cobrado tienen que ser el mismo número y mayores que cero. La grilla del detalle ES el asiento de la
    // cobranza, así que las dos columnas tienen que cuadrar con lo cobrado.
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
    final String? sErrorCuadre = ClaseCapValidar.validarDetalleIgualTotalCobranza(dDebe, dHaber, dMonto, sIdioma);
    if (sErrorCuadre != null) return sErrorCuadre;

    return null;
  }

}