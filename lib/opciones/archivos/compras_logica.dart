import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/modelos/plan_cuentas.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/listas.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';

/// Auto-cálculos y validaciones cruzadas del Libro Compras (spec 02_03).
///
/// Validaciones cruzadas (validarRegistro):
///   · La Fecha de la compra debe estar dentro del Ejercicio contable.
///   · Cantidad de cuotas: solo se escribe en Factura Crédito (1 a 240); en
///     los demás tipos está deshabilitada y vale 0.
///   · Timbrado: obligatorio de 8 dígitos solo cuando el Tipo de documento
///     lleva la máscara 999-999-9999999; en blanco y deshabilitado en los
///     demás casos.
///   · Formato del N° de documento según el Tipo de documento.
///   · Formato de la identificación según el Tipo de identificación.
///   · La Fecha de fin de vigencia debe ser posterior al inicio.
///   · Total del comprobante = suma del Debe = suma del Haber si se envía a Marangatú.
abstract final class ClaseComprasLogica {

  // ── Auto-cálculos de la cabecera ────────────────────────────────────────

  /// Auto-cálculos según la spec 02_03:
  ///   · Total (Grupo 1) = gravadas 10% + IVA 10% + gravadas 5% + IVA 5%
  ///     + exentas.
  ///   · Importe gravado 10%/5% y exento (Grupo 3, pestaña Resolución 90/2021):
  ///     espejo deshabilitado de los importes del Grupo 1 escritos en la pestaña
  ///     Detalles; se recalculan siempre. I.R.E. Simple, I.R.P. Simple y no
  ///     imputable son manuales (inicialmente 0).
  ///   · Total del comprobante = suma de los 6 importes del Grupo 3.
  ///   · Cantidad de cuotas según el Tipo de documento: en Factura Crédito,
  ///     si está vacía o en 0 se coloca 1 (cualquier otro valor se respeta);
  ///     en los demás tipos vale 0.
  ///   · Timbrado en blanco cuando el Tipo de documento no lleva máscara.
  static Map<String, String>? actualizarCampos(Map<String, String> mapValores) {

    final String sTipoDocumento = mapValores['tipoDocumento'] ?? '';

    final Map<String, String> mapActualizaciones = <String, String>{};

    // Cantidad de cuotas según el Tipo de documento.
    if (ClaseTipoDocumento.esFacturaCredito(sTipoDocumento)) {
      final String sCuotas = (mapValores['cantidadCuotas'] ?? '').trim();
      if (sCuotas.isEmpty || sCuotas == '0') {
        mapActualizaciones['cantidadCuotas'] = '1';
      }
    } else {
      mapActualizaciones['cantidadCuotas'] = '0';
    }

    // Timbrado: en blanco cuando el Tipo de documento no lleva máscara.
    if (!ClaseTipoDocumento.esConMascara(sTipoDocumento)) {
      mapActualizaciones['timbrado'] = '';
    }

    // Total del Grupo 1.
    final double dGravadas10 = funcParsearNumero(mapValores['gravadas10'] ?? '') ?? 0;
    final double dIva10      = funcParsearNumero(mapValores['iva10']      ?? '') ?? 0;
    final double dGravadas5  = funcParsearNumero(mapValores['gravadas5']  ?? '') ?? 0;
    final double dIva5       = funcParsearNumero(mapValores['iva5']       ?? '') ?? 0;
    final double dExentas    = funcParsearNumero(mapValores['exentas']    ?? '') ?? 0;
    final double dTotal      = dGravadas10 + dIva10 + dGravadas5 + dIva5 + dExentas;
    mapActualizaciones['total'] = funcFormatearNumeroPlano(dTotal);

    // Importes de la Resolución 90/2021: espejo deshabilitado de los importes del Grupo 1 escritos en la pestaña Detalles. Se recalculan siempre (COMPRASCAB no guarda
    // estos tres importes: el backend también los deriva de los del Grupo 1).
    mapActualizaciones['importeGravado10'] = funcFormatearNumeroPlano(dGravadas10 + dIva10);
    mapActualizaciones['importeGravado5']  = funcFormatearNumeroPlano(dGravadas5  + dIva5);
    mapActualizaciones['importeExento']    = funcFormatearNumeroPlano(dExentas);

    // Total del comprobante = suma de los 6 importes del Grupo 3 (los tres espejo de arriba + I.R.E. Simple + I.R.P. Simple + no imputable).
    final double dComprobante =
        (funcParsearNumero(mapActualizaciones['importeGravado10'] ?? '') ?? 0) +
        (funcParsearNumero(mapActualizaciones['importeGravado5']  ?? '') ?? 0) +
        (funcParsearNumero(mapActualizaciones['importeExento']    ?? '') ?? 0) +
        (funcParsearNumero(mapValores['importeIreSimple']   ?? '') ?? 0) +
        (funcParsearNumero(mapValores['importeIrpSimple']   ?? '') ?? 0) +
        (funcParsearNumero(mapValores['importeNoImputable'] ?? '') ?? 0);
    mapActualizaciones['totalComprobante'] = funcFormatearNumeroPlano(dComprobante);

    return mapActualizaciones;
  }

  // ── Comentario por defecto de la compra ─────────────────────────────────

  /// Comentario por defecto de la compra (regla 32 de 00_03_01_ABMs). El campo Comentarios es "de la regla" cuando está VACÍO o cuando tiene el texto de la plantilla de
  /// 'comComentarioCompra' (en español o en francés, con los comodines %P, %N y %D): en los dos casos se recalcula con el NOMBRE del proveedor (%P), el N° de comprobante (%N)
  /// y la Fecha de la compra (dd/mm/aaaa, %D) que llegan en mapValores, y si falta alguno de los tres datos el texto de la regla se BORRA (''). Un texto escrito por el
  /// usuario (no coincide con la plantilla) NUNCA se toca. Devuelve {'comentarios': texto} solo si el valor cambia; null si no hay nada que hacer (el texto es del usuario, el
  /// resultado es igual al que ya está escrito o el campo está vacío y sigue sin datos). La llaman los campos Fecha, N° de comprobante y Proveedor al salir del campo
  /// (funcAlPerderFocoCampos) y el clic en la ficha de la pestaña Detalles (_comentarCompra de ClaseCompras).
  static Map<String, String>? comentarioPorDefecto(Map<String, String> mapValores, String sNombreProveedor, String sIdioma) {
    final String sActual = mapValores['comentarios'] ?? '';
    final bool bVacio    = sActual.trim().isEmpty;
    if (!bVacio && !_esComentarioPorDefecto(sActual)) return null;
    final String? sTexto = _getComentarioPorDefecto(mapValores, sNombreProveedor, sIdioma);
    if (sTexto == null) return bVacio ? null : <String, String>{'comentarios': ''};
    if (sTexto == sActual) return null;
    return <String, String>{'comentarios': sTexto};
  }

  /// Texto de la regla con el nombre del proveedor (%P), el N° de comprobante (%N) y la Fecha de la compra (%D) de mapValores; null si falta alguno de los tres (la Fecha
  /// tiene que ser una fecha válida: una Fecha vacía o a medio escribir no se completa). Los reemplazos se hacen en una sola pasada, así un nombre que contenga '%N' o '%D'
  /// no se sustituye dos veces.
  static String? _getComentarioPorDefecto(Map<String, String> mapValores, String sNombreProveedor, String sIdioma) {
    final String sProveedor = sNombreProveedor.trim();
    final String sNumero    = (mapValores['numero'] ?? '').trim();
    final String sFecha     = (mapValores['fecha']  ?? '').trim();
    if (sProveedor.isEmpty || sNumero.isEmpty || funcParsearFecha(sFecha) == null) return null;
    final Map<String, String> mapReemplazos = <String, String>{
      '%P' : sProveedor,
      '%N' : sNumero,
      '%D' : sFecha,
    };
    final String sPlantilla = ClaseIdiomas.getTexto('comComentarioCompra', sIdioma);
    return sPlantilla.replaceAllMapped(RegExp(r'%[PND]'), (Match oMatch) => mapReemplazos[oMatch.group(0)] ?? oMatch.group(0)!);
  }

  /// ¿El texto es el de la regla? Se compara con la plantilla de 'comComentarioCompra' de los DOS idiomas (es y fr), así un comentario escrito con el otro idioma también se
  /// reconoce: los comodines %P, %N y %D valen cualquier texto y el resto tiene que coincidir tal cual (no se confunde con un comentario del usuario que por casualidad
  /// mencione 'comprobante': tiene que decir la frase completa).
  static bool _esComentarioPorDefecto(String sTexto) {
    for (final String sCodigo in <String>['es', 'fr']) {
      final String sPlantilla = ClaseIdiomas.getTexto('comComentarioCompra', sCodigo);
      final String sPatron    = '^${sPlantilla.split(RegExp(r'%[PND]')).map(RegExp.escape).join('.+')}\$';
      if (RegExp(sPatron).hasMatch(sTexto)) return true;
    }
    return false;
  }

  // ── Asiento automático de la compra (Cuentas Asignadas) ─────────────────

  /// Pares (campo de la cabecera, Cuenta Asignada) del Debe del asiento de la compra, en el orden de la suma del Total: Gravadas 10%, I.V.A. 10%, Gravadas 5%, I.V.A. 5% y
  /// Exentas. El Haber se resuelve aparte según el tipo de documento (al contado o a crédito).
  static const List<List<String>> listCuentasDebeCompra = <List<String>>[
    <String>['gravadas10', 'mercaderiasGravadas10'],
    <String>['iva10',      'ivaCredito10'],
    <String>['gravadas5',  'mercaderiasGravadas5'],
    <String>['iva5',       'ivaCredito5'],
    <String>['exentas',    'mercaderiasExentas'],
  ];

  /// Asiento automático de la compra (NOTA 26-dic-2026 de 02_03_01_Archivo_Compras): arma las filas del detalle desde los importes del Grupo 1 (ya desglosados) y las Cuentas
  /// Asignadas del ejercicio y la sucursal:
  ///   · Un Debe por cada importe distinto de 0: Gravadas 10% → Mercaderías Gravadas 10%, I.V.A. 10% → I.V.A. Crédito Fiscal 10%, Gravadas 5% → Mercaderías Gravadas 5%,
  ///     I.V.A. 5% → I.V.A. Crédito Fiscal 5% y Exentas → Mercaderías Exentas (ver [listCuentasDebeCompra]).
  ///   · Un solo Haber por la SUMA de esos Debe (no por el campo Total: así las dos columnas coinciden siempre): Haber en Compras a crédito en Factura Crédito y Haber en
  ///     Compras al contado en los demás tipos de documento.
  /// El Concepto de cada fila es el comentario de la compra. La cuenta de cada fila se busca en el Plan por el identificador de su Cuenta Asignada (0 = sin asignar). Devuelve
  /// lista vacía si no hay Cuentas Asignadas, si el Plan está vacío, si no hay ningún importe, o si falta la cuenta de un importe distinto de 0 o la del Haber.
  static List<Map<String, String>> generarDetallesAsiento(Map<String, String> mapValores, Map<String, dynamic>? oAsignadas, List<Map<String, dynamic>> lstPlan) {
    if (oAsignadas == null || lstPlan.isEmpty) return <Map<String, String>>[];
    final String sConcepto = mapValores['comentarios'] ?? '';
    final List<Map<String, String>> listFilas = <Map<String, String>>[];
    double dHaber = 0;
    for (final List<String> listPar in listCuentasDebeCompra) {
      final double dImporte = funcParsearNumero(mapValores[listPar[0]] ?? '') ?? 0;
      if (dImporte == 0) continue;
      final Map<String, dynamic>? oCuenta = _getCuentaAsignada(oAsignadas, lstPlan, listPar[1]);
      if (oCuenta == null) return <Map<String, String>>[];
      listFilas.add(_crearFilaAsiento(oCuenta, dImporte, 0, sConcepto));
      dHaber += dImporte;
    }
    if (listFilas.isEmpty) return <Map<String, String>>[];
    final String sClaveHaber = ClaseTipoDocumento.esFacturaCredito(mapValores['tipoDocumento'] ?? '') ? 'haberCompraCredito' : 'haberCompraContado';
    final Map<String, dynamic>? oCuentaHaber = _getCuentaAsignada(oAsignadas, lstPlan, sClaveHaber);
    if (oCuentaHaber == null) return <Map<String, String>>[];
    listFilas.add(_crearFilaAsiento(oCuentaHaber, 0, dHaber, sConcepto));
    return listFilas;
  }

  /// Cuenta del Plan que corresponde a una Cuenta Asignada, por su identificador: null si está sin asignar (0) o si el identificador no está en el Plan (el usuario cambió el
  /// ejercicio o la sucursal y la cuenta asignada no pertenece al Plan nuevo).
  static Map<String, dynamic>? _getCuentaAsignada(Map<String, dynamic> oAsignadas, List<Map<String, dynamic>> lstPlan, String sClave) {
    final dynamic oValor = oAsignadas[sClave];
    final int iCuenta = (oValor is num) ? oValor.toInt() : int.tryParse('${oValor ?? ''}') ?? 0;
    if (iCuenta <= 0) return null;
    for (final Map<String, dynamic> oCuenta in lstPlan) {
      final dynamic oId = oCuenta['identificador'];
      final int iId = (oId is num) ? oId.toInt() : int.tryParse('${oId ?? ''}') ?? 0;
      if (iId == iCuenta) return oCuenta;
    }
    return null;
  }

  /// Fila del detalle: la cuenta del Plan (número, subcuenta y nombre) con el importe en el lado que corresponda; el otro lado queda vacío, como en la grilla (una fila sin
  /// importe en ese lado).
  static Map<String, String> _crearFilaAsiento(Map<String, dynamic> oCuenta, double dDebe, double dHaber, String sConcepto) {
    return <String, String>{
      ...ClasePlanCuentas.mapFilaDesdePlan(oCuenta),
      'debe'     : dDebe  == 0 ? '' : funcFormatearNumeroPlano(dDebe),
      'haber'    : dHaber == 0 ? '' : funcFormatearNumeroPlano(dHaber),
      'concepto' : sConcepto,
    };
  }

  // ── Validación cruzada del registro completo ────────────────────────────

  static String? validarRegistro(Map<String, dynamic> oRegistro, String sIdioma) {

    // Fecha de la compra dentro del Ejercicio contable.
    final String? sErrorFecha = ClaseCapValidar.validarFechaEnEjercicio(
      (oRegistro['fecha']     ?? '').toString(),
      (oRegistro['ejercicio'] ?? '').toString(),
      ClaseIdiomas.getTexto('comFecha', sIdioma),
      sIdioma,
    );
    if (sErrorFecha != null) return sErrorFecha;

    final String sTipoDoc = (oRegistro['tipoDocumento'] ?? '').toString();

    // Cantidad de cuotas: solo se escribe en Factura Crédito (1 a 240).
    // En los demás tipos el campo está deshabilitado y vale 0.
    final String? sErrorCuotas = ClaseCapValidar.validarCuotasCredito(
      (oRegistro['cantidadCuotas'] ?? '').toString(),
      ClaseTipoDocumento.esFacturaCredito(sTipoDoc),
      ClaseIdiomas.getTexto('comCantidadCuotas', sIdioma),
      sIdioma,
    );
    if (sErrorCuotas != null) return sErrorCuotas;

    // Timbrado: obligatorio de 8 dígitos solo si el Tipo de documento lleva la máscara 999-999-9999999; en blanco y deshabilitado en los demás casos.
    final String? sErrorTimbrado = ClaseCapValidar.validarTimbradoConMascara(
      (oRegistro['timbrado'] ?? '').toString(),
      ClaseTipoDocumento.esConMascara(sTipoDoc),
      ClaseIdiomas.getTexto('comTimbrado', sIdioma),
      sIdioma,
    );
    if (sErrorTimbrado != null) return sErrorTimbrado;

    // N° de documento según el Tipo de documento.
    final String? sErrorNumero = ClaseCapValidar.validarNumeroDocumentoPorTipo(
      (oRegistro['numero'] ?? '').toString(),
      sTipoDoc,
      ClaseIdiomas.getTexto('comNumero', sIdioma),
      sIdioma,
    );
    if (sErrorNumero != null) return sErrorNumero;

    // Identificación según el Tipo de identificación.
    final String? sErrorIdent = ClaseCapValidar.validarIdentificacion(
      (oRegistro['identificacion']      ?? '').toString(),
      (oRegistro['tipoIdentificacion']  ?? '').toString(),
      ClaseIdiomas.getTexto('comIdentificacion', sIdioma),
      sIdioma,
    );
    if (sErrorIdent != null) return sErrorIdent;

    // Vigencia del timbrado: el fin debe ser posterior al inicio.
    final String? sErrorVigencia = ClaseCapValidar.validarFechaFinPosterior(
      (oRegistro['vigenteDesde'] ?? '').toString(),
      (oRegistro['vigenteHasta'] ?? '').toString(),
      sIdioma,
    );
    if (sErrorVigencia != null) return sErrorVigencia;

    // Marangatú: el Total del comprobante debe ser igual a la suma del Debe y a la suma del Haber del detalle (si hay diferencias, no se graba).
    if ((oRegistro['enviarMarangatu'] ?? '') == ClaseSiNo.si) {
      double dDebe  = 0;
      double dHaber = 0;
      final dynamic oDetalles =
          oRegistro[ClaseFormularioCabeceraDetalle.sClaveDetalles];
      if (oDetalles is List) {
        for (final dynamic oFila in oDetalles) {
          final Map<String, dynamic> mapFila = (oFila as Map).cast<String, dynamic>();
          dDebe  += funcParsearNumero((mapFila['debe']  ?? '').toString()) ?? 0;
          dHaber += funcParsearNumero((mapFila['haber'] ?? '').toString()) ?? 0;
        }
      }
      final double dTotal = funcParsearNumero(
          (oRegistro['totalComprobante'] ?? '').toString()) ?? 0;
      final String? sErrorTotal = ClaseCapValidar.validarTotalIgualDebeHaber(dTotal, dDebe, dHaber, sIdioma);
      if (sErrorTotal != null) return sErrorTotal;
    }
    return null;
  }

}
