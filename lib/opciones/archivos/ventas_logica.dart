import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/asiento_automatico.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';

/// Auto-cálculos y validaciones cruzadas del Libro Ventas (spec 02_06).
///
/// Validaciones cruzadas (validarRegistro):
///   · La Fecha de la venta debe estar dentro del Ejercicio contable.
///   · Cantidad de cuotas: solo se escribe en Factura Crédito (1 a 240); en
///     los demás tipos está deshabilitada y vale 0.
///   · Timbrado: obligatorio de 8 dígitos solo cuando el Tipo de documento
///     lleva la máscara 999-999-9999999; en blanco y deshabilitado en los
///     demás casos.
///   · Formato del N° de documento cuando el Tipo de documento lleva la
///     máscara (13 dígitos). Sin máscara el usuario escribe libremente.
///   · Formato de la identificación según el Tipo de identificación.
///   · La Fecha de fin de vigencia debe ser posterior al inicio.
///   · Los cuatro totales tienen que ser el mismo número: el Total de la pestaña Detalles, el Total del comprobante, la suma del Debe y la suma del Haber.
abstract final class ClaseVentasLogica {

  // ── Auto-cálculos de la cabecera ────────────────────────────────────────

  /// Auto-cálculos según la spec de Ventas (igual que el Libro Compras):
  ///   · Total (Grupo 1) = gravadas 10% + IVA 10% + gravadas 5% + IVA 5% + exentas.
  ///   · Importe gravado 10%/5% y exento (Grupo 3, pestaña Resolución 90/2021): los seis campos son siempre editables. El valor lo pone la aplicación: la sugerencia
  ///     del Grupo 1 (gravadas + I.V.A. de cada tasa y exentas) para los tres primeros y, encima, la regla del régimen de I.R.E. de la Empresa
  ///     (importesCalculadosResolucion). Lo escrito por el usuario se respeta hasta que cambia un importe del Grupo 1 (ver esImporteGrupo1), que recalcula los seis; los
  ///     vacíos se completan siempre.
  ///   · I.R.E. Simple, I.R.P. Simple y no imputable: los calcula la aplicación con los dos regímenes de importesCalculadosResolucion; en los demás quedan en manos del usuario.
  ///   · Total del comprobante = suma de los seis importes del Grupo 3; siempre deshabilitado. Es el que se compara con el Debe y el Haber, y con los dos regímenes calculados
  ///     queda igual al Total del Grupo 1.
  ///   · Cantidad de cuotas según el Tipo de documento: en Factura Crédito, si está vacía o en 0 se coloca 1 (cualquier otro valor se respeta); en los demás tipos vale 0.
  ///   · Timbrado en blanco cuando el Tipo de documento no lleva máscara.
  /// oEmpresa es el registro de la Empresa (clave 'ire': GEN, SIM, RES o NPG): define qué importes del Grupo 3 calcula la aplicación. bRecalcularResolucion = true cuando el
  /// usuario cambió un importe del Grupo 1 (ver esImporteGrupo1): los seis importes calculados se recalculan y pisan lo escrito; con false se respeta lo escrito y solo se
  /// completan los que están vacíos.
  static Map<String, String>? actualizarCampos(Map<String, String> mapValores, {bool bRecalcularResolucion = false, Map<String, dynamic>? oEmpresa}) {

    final String sTipoDocumento = mapValores['tipoDocumento'] ?? '';

    final Map<String, String> mapActualizaciones = <String, String>{};

    // Cantidad de cuotas según el Tipo de documento.
    if (ClaseTipoDocumentoVentas.esFacturaCredito(sTipoDocumento)) {
      final String sCuotas = (mapValores['cantidadCuotas'] ?? '').trim();
      if (sCuotas.isEmpty || sCuotas == '0') {
        mapActualizaciones['cantidadCuotas'] = '1';
      }
    } else {
      mapActualizaciones['cantidadCuotas'] = '0';
    }

    // Timbrado: en blanco cuando el Tipo de documento no lleva máscara.
    if (!ClaseTipoDocumentoVentas.esConMascara(sTipoDocumento)) {
      mapActualizaciones['timbrado'] = '';
    }

    // Total de los importes.
    final double dGravadas10 = funcParsearNumero(mapValores['gravadas10'] ?? '') ?? 0;
    final double dIva10      = funcParsearNumero(mapValores['iva10']      ?? '') ?? 0;
    final double dGravadas5  = funcParsearNumero(mapValores['gravadas5']  ?? '') ?? 0;
    final double dIva5       = funcParsearNumero(mapValores['iva5']       ?? '') ?? 0;
    final double dExentas    = funcParsearNumero(mapValores['exentas']    ?? '') ?? 0;
    final double dTotal      = dGravadas10 + dIva10 + dGravadas5 + dIva5 + dExentas;
    mapActualizaciones['total'] = funcFormatearNumeroPlano(dTotal);

    // Importes de la Resolución 90/2021: los seis campos son siempre editables. El valor lo pone la aplicación: la sugerencia del Grupo 1 para los tres primeros (regímenes
    // sin cálculo) y, encima, la regla del régimen de la Empresa (importesCalculadosResolucion, que pisa la sugerencia). Lo escrito por el usuario se respeta, salvo que haya
    // cambiado un importe del Grupo 1 (bRecalcularResolucion), que recalcula los seis; los vacíos se completan siempre.
    final Map<String, String> mapResolucion = <String, String>{
      'importeGravado10' : funcFormatearNumeroPlano(dGravadas10 + dIva10),
      'importeGravado5'  : funcFormatearNumeroPlano(dGravadas5 + dIva5),
      'importeExento'    : funcFormatearNumeroPlano(dExentas),
      ...importesCalculadosResolucion(mapValores, oEmpresa),
    };
    for (final MapEntry<String, String> oResolucion in mapResolucion.entries) {
      if (bRecalcularResolucion || (mapValores[oResolucion.key] ?? '').trim().isEmpty) {
        mapActualizaciones[oResolucion.key] = oResolucion.value;
      }
    }

    // Total del comprobante = suma de los seis importes del Grupo 3, con los recién sugeridos y los calculados ya aplicados. Siempre deshabilitado.
    final Map<String, String> mapConResolucion = <String, String>{...mapValores, ...mapActualizaciones};
    double dTotalComprobante = 0;
    for (final String sClave in listClavesResolucion) {
      dTotalComprobante += funcParsearNumero(mapConResolucion[sClave] ?? '') ?? 0;
    }
    mapActualizaciones['totalComprobante'] = funcFormatearNumeroPlano(dTotalComprobante);

    return mapActualizaciones;
  }

  // ── Importes de la Resolución 90/2021 calculados según el régimen de la Empresa ──

  /// Claves de los seis importes del Grupo 3 de la pestaña Resolución 90/2021, en el orden de la suma del Total del comprobante.
  static const List<String> listClavesResolucion = <String>[
    'importeGravado10', 'importeGravado5', 'importeExento', 'importeIreSimple', 'importeIrpSimple', 'importeNoImputable',
  ];

  /// Claves de los cinco importes del Grupo 1 escritos en la pestaña Detalles (Gravadas 10%, I.V.A. 10%, Gravadas 5%, I.V.A. 5% y Exentas), en el orden de la suma del Total.
  static const List<String> listClavesGrupo1 = <String>['gravadas10', 'iva10', 'gravadas5', 'iva5', 'exentas'];

  /// Código de la Empresa que indica que no paga I.R.E. (clave 'ire' de EMPRESA: GEN, SIM, RES o NPG; ver lib/opciones/tablas/empresa.dart).
  static const String _ireNoPaga = 'NPG';

  /// Código de la Empresa que paga I.R.E. simple (clave 'ire' de EMPRESA: GEN, SIM, RES o NPG; ver lib/opciones/tablas/empresa.dart).
  static const String _ireSimple = 'SIM';

  /// Código de la clave 'ire' de la Empresa en mayúsculas y sin espacios ('' si no hay registro de Empresa).
  static String _getIre(Map<String, dynamic>? oEmpresa) => (oEmpresa?['ire'] ?? '').toString().trim().toUpperCase();

  /// Importes del Grupo 3 de la pestaña Resolución 90/2021 que calcula la aplicación según el régimen de I.R.E. de la Empresa (clave → valor; el I.R.P. no influye). Es el único
  /// punto de la regla y es la MISMA que ClaseComprasLogica.importesCalculadosResolucion: las claves que devuelve valen el importe calculado; las que no devuelve las escribe el
  /// usuario (las tres primeras se sugieren con los importes del Grupo 1 cuando están vacías). Los seis campos son siempre editables: lo escrito por el usuario se respeta
  /// hasta que cambia un importe del Grupo 1 (bRecalcularResolucion), que recalcula los seis. En los dos regímenes el Total del comprobante queda igual al Total del Grupo 1
  /// (suma del Debe y del Haber del asiento):
  ///   · Empresa que no paga I.R.E. (ire = NPG): Importe gravado 10%, Importe gravado 5% e Importe exento son SIEMPRE el espejo de Gravadas 10% + I.V.A. 10%, Gravadas 5% +
  ///     I.V.A. 5% y Exentas, e Importe I.R.E. Simple, Importe I.R.P. Simple e Importe no imputable valen 0.
  ///   · Empresa con I.R.E. simple (ire = SIM): Importe gravado 10% = I.V.A. 10% e Importe gravado 5% = I.V.A. 5% de la pestaña Detalles, Importe exento = 0, Importe I.R.E.
  ///     Simple = Gravadas 10% + Gravadas 5% + Exentas, Importe I.R.P. Simple = 0 e Importe no imputable = 0.
  /// Con los demás I.R.E. (general, resimple) o sin registro de Empresa los importes quedan en manos del usuario (no aparecen en el mapa) hasta que se definan sus reglas.
  static Map<String, String> importesCalculadosResolucion(Map<String, String> mapValores, Map<String, dynamic>? oEmpresa) {
    final String sIre = _getIre(oEmpresa);
    if (sIre != _ireNoPaga && sIre != _ireSimple) return <String, String>{};
    final double dGravadas10 = funcParsearNumero(mapValores['gravadas10'] ?? '') ?? 0;
    final double dIva10      = funcParsearNumero(mapValores['iva10']      ?? '') ?? 0;
    final double dGravadas5  = funcParsearNumero(mapValores['gravadas5']  ?? '') ?? 0;
    final double dIva5       = funcParsearNumero(mapValores['iva5']       ?? '') ?? 0;
    final double dExentas    = funcParsearNumero(mapValores['exentas']    ?? '') ?? 0;

    // Empresa que no paga I.R.E. (ire = NPG): los tres espejos del Grupo 1 y los tres últimos en 0.
    if (sIre == _ireNoPaga) {
      return <String, String>{
        'importeGravado10'   : funcFormatearNumeroPlano(dGravadas10 + dIva10),
        'importeGravado5'    : funcFormatearNumeroPlano(dGravadas5 + dIva5),
        'importeExento'      : funcFormatearNumeroPlano(dExentas),
        'importeIreSimple'   : '0',
        'importeIrpSimple'   : '0',
        'importeNoImputable' : '0',
      };
    }

    // Empresa con I.R.E. simple (ire = SIM): Importe gravado 10%/5% = I.V.A. 10%/5%, Importe exento = 0, Importe I.R.E. Simple = Gravadas 10% + Gravadas 5% + Exentas,
    // Importe I.R.P. Simple = 0 e Importe no imputable = 0. La suma de los seis es el Total del Grupo 1 (Total de la pestaña Detalles).
    return <String, String>{
      'importeGravado10'   : funcFormatearNumeroPlano(dIva10),
      'importeGravado5'    : funcFormatearNumeroPlano(dIva5),
      'importeExento'      : '0',
      'importeIreSimple'   : funcFormatearNumeroPlano(dGravadas10 + dGravadas5 + dExentas),
      'importeIrpSimple'   : '0',
      'importeNoImputable' : '0',
    };
  }

  /// Importes del Grupo 3 y Total del comprobante que se imponen al CARGAR una venta cuando la Empresa tiene un régimen calculado: los dos regímenes de
  /// importesCalculadosResolucion (NPG y SIM) se aplican siempre y pisan lo que trajo el backend o lo que hubiera escrito el usuario; el Total del comprobante es la suma de
  /// los seis importes. Con los demás regímenes (I.R.E. general o resimple, o sin registro de Empresa) devuelve {} y lo cargado se respeta. Lo usa
  /// ClaseVentas._ajustarResolucionAlCargar (lib/opciones/archivos/ventas.dart).
  static Map<String, String> importesRegimenAlCargar(Map<String, String> mapValores, Map<String, dynamic>? oEmpresa) {
    final Map<String, String> mapResolucion = importesCalculadosResolucion(mapValores, oEmpresa);
    if (mapResolucion.isEmpty) return <String, String>{};
    double dTotalComprobante = 0;
    for (final String sClave in listClavesResolucion) {
      dTotalComprobante += funcParsearNumero(mapResolucion[sClave] ?? '') ?? 0;
    }
    return <String, String>{
      ...mapResolucion,
      'totalComprobante': funcFormatearNumeroPlano(dTotalComprobante),
    };
  }

  /// true cuando la clave es uno de los cinco importes del Grupo 1 escritos en la pestaña Detalles (Gravadas 10%, I.V.A. 10%, Gravadas 5%, I.V.A. 5% y Exentas); al cambiar uno
  /// de ellos la aplicación recalcula los seis importes de la pestaña Resolución 90/2021 (actualizarCampos con bRecalcularResolucion), pisando lo que hubiera escrito el usuario.
  /// Lo usa ClaseVentas._actualizarCamposAlCambiar (lib/opciones/archivos/ventas.dart).
  static bool esImporteGrupo1(String sClave) => listClavesGrupo1.any((String sClaveGrupo1) => sClaveGrupo1 == sClave);

  // ── Timbrado N°: aviso de la búsqueda asistida ──────────────────────────

  /// Clave del aviso del campo Timbrado N° cuando la búsqueda asistida no tiene nada que listar (ClaseCampoAbm.funcMensajeSinOpciones): 'venFaltaFecha' si la Fecha de la venta
  /// falta o está a medio escribir (la lista no se abre: sin Fecha no se puede comprobar la vigencia) y 'venSinTimbradosVigentes' cuando la Fecha es válida pero ningún
  /// timbrado propio activo está vigente en esa Fecha (la lista llega vacía). Las claves viven en ClaseIdiomasVentas.
  static String getClaveMensajeSinTimbrados(Map<String, String> mapValores) =>
      (funcParsearFecha(mapValores['fecha'] ?? '') == null) ? 'venFaltaFecha' : 'venSinTimbradosVigentes';

  // ── Comentario por defecto de la venta ──────────────────────────────────

  /// Comentario por defecto de la venta (regla 32 de 00_03_01_ABMs). El campo Comentarios es "de la regla" cuando está VACÍO o cuando tiene el texto de la plantilla de
  /// 'venComentarioVenta' (en español o en francés, con los comodines %P, %N y %D): en los dos casos se recalcula con el NOMBRE del cliente (%P), el N° de documento (%N) y la
  /// Fecha de la venta (dd/mm/aaaa, %D) que llegan en mapValores, y si falta alguno de los tres datos el texto de la regla se BORRA (''). Un texto escrito por el usuario (no
  /// coincide con la plantilla) NUNCA se toca. Devuelve {'comentarios': texto} solo si el valor cambia; null si no hay nada que hacer (el texto es del usuario, el resultado es
  /// igual al que ya está escrito o el campo está vacío y sigue sin datos). La llaman los campos Fecha, N° y Cliente al salir del campo (funcAlPerderFocoCampos) y el clic en la
  /// ficha de la pestaña Detalles (_comentarVenta de ClaseVentas).
  static Map<String, String>? comentarioPorDefecto(Map<String, String> mapValores, String sNombreCliente, String sIdioma) {
    final String sActual = mapValores['comentarios'] ?? '';
    final bool bVacio    = sActual.trim().isEmpty;
    if (!bVacio && !_esComentarioPorDefecto(sActual)) return null;
    final String? sTexto = _getComentarioPorDefecto(mapValores, sNombreCliente, sIdioma);
    if (sTexto == null) return bVacio ? null : <String, String>{'comentarios': ''};
    if (sTexto == sActual) return null;
    return <String, String>{'comentarios': sTexto};
  }

  /// Texto de la regla con el nombre del cliente (%P), el N° de documento (%N) y la Fecha de la venta (%D) de mapValores; null si falta alguno de los tres (la Fecha tiene
  /// que ser una fecha válida: una Fecha vacía o a medio escribir no se completa). Los reemplazos se hacen en una sola pasada, así un nombre que contenga '%N' o '%D' no se
  /// sustituye dos veces.
  static String? _getComentarioPorDefecto(Map<String, String> mapValores, String sNombreCliente, String sIdioma) {
    final String sCliente = sNombreCliente.trim();
    final String sNumero  = (mapValores['numero'] ?? '').trim();
    final String sFecha   = (mapValores['fecha']  ?? '').trim();
    if (sCliente.isEmpty || sNumero.isEmpty || funcParsearFecha(sFecha) == null) return null;
    final Map<String, String> mapReemplazos = <String, String>{
      '%P' : sCliente,
      '%N' : sNumero,
      '%D' : sFecha,
    };
    final String sPlantilla = ClaseIdiomas.getTexto('venComentarioVenta', sIdioma);
    return sPlantilla.replaceAllMapped(RegExp(r'%[PND]'), (Match oMatch) => mapReemplazos[oMatch.group(0)] ?? oMatch.group(0)!);
  }

  /// ¿El texto es el de la regla? Se compara con la plantilla de 'venComentarioVenta' de los DOS idiomas (es y fr), así un comentario escrito con el otro idioma también se
  /// reconoce: los comodines %P, %N y %D valen cualquier texto y el resto tiene que coincidir tal cual (no se confunde con un comentario del usuario que por casualidad
  /// mencione 'comprobante': tiene que decir la frase completa).
  static bool _esComentarioPorDefecto(String sTexto) {
    for (final String sCodigo in <String>['es', 'fr']) {
      final String sPlantilla = ClaseIdiomas.getTexto('venComentarioVenta', sCodigo);
      final String sPatron    = '^${sPlantilla.split(RegExp(r'%[PND]')).map(RegExp.escape).join('.+')}\$';
      if (RegExp(sPatron).hasMatch(sTexto)) return true;
    }
    return false;
  }

  // ── Asiento automático de la venta (Cuentas Asignadas) ───────────────────

  /// Pares (campo de la cabecera, Cuenta Asignada) del Haber del asiento de la venta, en el orden en que se lee el asiento: Gravadas 10%, Gravadas 5%, Exentas, I.V.A. Débito
  /// Fiscal 10% e I.V.A. Débito Fiscal 5%. El Debe se resuelve aparte según el tipo de documento (al contado o a crédito).
  static const List<List<String>> listCuentasHaberVenta = <List<String>>[
    <String>['gravadas10', 'ventasGravadas10'],
    <String>['gravadas5',  'ventasGravadas5'],
    <String>['exentas',    'ventasExentas'],
    <String>['iva10',      'ivaDebito10'],
    <String>['iva5',       'ivaDebito5'],
  ];

  /// Asiento automático de la venta (NOTA 27-dic-2026 de 02_06_01_Archivo_Ventas): arma las filas del detalle desde los importes del Grupo 1 (ya desglosados) y las Cuentas
  /// Asignadas del ejercicio y la sucursal:
  ///   · Un Haber por cada importe distinto de 0: Gravadas 10% → Ventas Gravadas 10%, Gravadas 5% → Ventas Gravadas 5%, Exentas → Ventas Exentas, I.V.A. 10% → I.V.A.
  ///     Débito Fiscal 10% e I.V.A. 5% → I.V.A. Débito Fiscal 5% (ver [listCuentasHaberVenta]).
  ///   · Un solo Debe por la SUMA de esos Haber (no por el campo Total: así las dos columnas coinciden siempre): Debe en Ventas a crédito en Factura Crédito y Debe en Ventas al
  ///     contado en los demás tipos de documento. El Debe va en la fila 1 del detalle, como se lee el asiento.
  /// El Concepto de cada fila queda EN BLANCO: lo escribe el usuario (regla 37 de 00_03_01_ABMs). La cuenta de cada fila se busca en el Plan por el identificador de su Cuenta
  /// Asignada (0 = sin asignar). Devuelve lista vacía si no hay Cuentas Asignadas, si el Plan está vacío, si no hay ningún importe, o si falta la cuenta de un importe distinto
  /// de 0 o la del Debe.
  static List<Map<String, String>> generarDetallesAsiento(Map<String, String> mapValores, Map<String, dynamic>? oAsignadas, List<Map<String, dynamic>> lstPlan) {
    if (oAsignadas == null || lstPlan.isEmpty) return <Map<String, String>>[];
    final List<Map<String, String>> listHaber = <Map<String, String>>[];
    double dDebe = 0;
    for (final List<String> listPar in listCuentasHaberVenta) {
      final double dImporte = funcParsearNumero(mapValores[listPar[0]] ?? '') ?? 0;
      if (dImporte == 0) continue;
      final Map<String, dynamic>? oCuenta = ClaseAsientoAutomatico.getCuentaAsignada(oAsignadas, lstPlan, listPar[1]);
      if (oCuenta == null) return <Map<String, String>>[];
      listHaber.add(ClaseAsientoAutomatico.crearFila(oCuenta, 0, dImporte));
      dDebe += dImporte;
    }
    if (listHaber.isEmpty) return <Map<String, String>>[];
    final String sClaveDebe = ClaseTipoDocumentoVentas.esFacturaCredito(mapValores['tipoDocumento'] ?? '') ? 'debeVentaCredito' : 'debeVentaContado';
    final Map<String, dynamic>? oCuentaDebe = ClaseAsientoAutomatico.getCuentaAsignada(oAsignadas, lstPlan, sClaveDebe);
    if (oCuentaDebe == null) return <Map<String, String>>[];
    return <Map<String, String>>[
      ClaseAsientoAutomatico.crearFila(oCuentaDebe, dDebe, 0),
      ...listHaber,
    ];
  }

  // ── Validación cruzada del registro completo ────────────────────────────

  static String? validarRegistro(Map<String, dynamic> oRegistro, String sIdioma) {

    // Fecha de la venta dentro del Ejercicio contable.
    final String? sErrorFecha = ClaseCapValidar.validarFechaEnEjercicio(
      (oRegistro['fecha']     ?? '').toString(),
      (oRegistro['ejercicio'] ?? '').toString(),
      ClaseIdiomas.getTexto('venFecha', sIdioma),
      sIdioma,
    );
    if (sErrorFecha != null) return sErrorFecha;

    final String sTipoDoc = (oRegistro['tipoDocumento'] ?? '').toString();

    // Cantidad de cuotas: solo se escribe en Factura Crédito (1 a 240).
    // En los demás tipos el campo está deshabilitado y vale 0.
    final String? sErrorCuotas = ClaseCapValidar.validarCuotasCredito(
      (oRegistro['cantidadCuotas'] ?? '').toString(),
      ClaseTipoDocumentoVentas.esFacturaCredito(sTipoDoc),
      ClaseIdiomas.getTexto('venCantidadCuotas', sIdioma),
      sIdioma,
    );
    if (sErrorCuotas != null) return sErrorCuotas;

    // Timbrado: obligatorio de 8 dígitos solo si el Tipo de documento lleva la máscara 999-999-9999999; en blanco y deshabilitado en los demás casos.
    final String? sErrorTimbrado = ClaseCapValidar.validarTimbradoConMascara(
      (oRegistro['timbrado'] ?? '').toString(),
      ClaseTipoDocumentoVentas.esConMascara(sTipoDoc),
      ClaseIdiomas.getTexto('venTimbrado', sIdioma),
      sIdioma,
    );
    if (sErrorTimbrado != null) return sErrorTimbrado;

    // N° de documento: con máscara debe tener los 13 dígitos de
    // 999-999-9999999. Sin máscara el usuario escribe libremente
    // (mayúsculas, dígitos y caracteres especiales) y no se valida formato.
    if (ClaseTipoDocumentoVentas.esConMascara(sTipoDoc)) {
      final String? sErrorNumero = ClaseCapValidar.validarNumeroDocumento(
        (oRegistro['numero'] ?? '').toString(),
        ClaseIdiomas.getTexto('venNumero', sIdioma),
        sIdioma,
      );
      if (sErrorNumero != null) return sErrorNumero;
    }

    // Identificación según el Tipo de identificación.
    final String? sErrorIdent = ClaseCapValidar.validarIdentificacion(
      (oRegistro['identificacion']      ?? '').toString(),
      (oRegistro['tipoIdentificacion']  ?? '').toString(),
      ClaseIdiomas.getTexto('venIdentificacion', sIdioma),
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

    // Cuadre de los cuatro totales (regla general, con Enviar a Marangatú = Sí o No): el Total de la pestaña Detalles (los cinco importes del Grupo 1), el Total del comprobante
    // (la suma de los seis importes del Grupo 3) y las sumas del Debe y del Haber del detalle tienen que ser el mismo número; si hay diferencias, no se graba.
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
    final double dTotal            = funcParsearNumero((oRegistro['total']            ?? '').toString()) ?? 0;
    final double dTotalComprobante = funcParsearNumero((oRegistro['totalComprobante'] ?? '').toString()) ?? 0;
    final String? sErrorTotal = ClaseCapValidar.validarCuatroTotalesIguales(dTotal, dTotalComprobante, dDebe, dHaber, sIdioma);
    if (sErrorTotal != null) return sErrorTotal;
    return null;
  }

}

