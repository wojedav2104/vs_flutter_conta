import '../servicios/conta_service.dart';
import '../utilitarios/formatos.dart';
import '../validaciones/can_validar.dart';
import 'plan_cuentas.dart';
import 'resolucion_asistida.dart';

/// Plan de Cuentas para las pantallas que piden una cuenta (Asientos, Cuentas Asignadas, Compras, Ventas y Retenciones): todas se comportan igual (regla de UI/UX).
///
/// Guarda en memoria el Plan del ejercicio + sucursal (una sola consulta al backend por combinación) y ofrece las funciones que esperan los campos asistidos y la grilla de
/// detalles:
///  - [buscarCuentas]: búsqueda asistida de la Cuenta N° con TODO el Plan en árbol; las cuentas no asentables se ven en gris y no se eligen (ver ClasePlanCuentas).
///  - [buscarSubcuentas]: búsqueda asistida de la Subc. con las subcuentas de la cuenta escrita en la fila.
///  - [resolverCuenta] y [resolverSubcuenta]: resolución silenciosa al salir de la celda (completa la subcuenta y el nombre; avisa con una ventana si la cuenta o la subcuenta
///    escrita no es asentable).
///
/// El ejercicio y la sucursal se leen de la cabecera del formulario ([getEjercicioDe], [getSucursalDe]): el ejercicio admite el valor con separador de miles ('2.026') o el año
/// con 2 dígitos ('26'), y la sucursal puede ser su identificador o el texto 'Código y Nombre' (Compras, Ventas y Retenciones), que se busca en la lista de sucursales.
class ClasePlanCuentasAsistido {

  ClasePlanCuentasAsistido({
    required this.funcIdioma,
    required this.oContaService,
    this.bConCuentaId = true,
    this.funcAvisar,
  });

  /// true cuando las filas del formulario tienen la columna oculta cuentaId (Asientos): la resolución y la búsqueda la completan.
  final bool bConCuentaId;

  /// Ventana de aviso al usuario cuando la cuenta o la subcuenta escrita no es asentable: la pantalla la arma con su contexto. Null en las pantallas que no resuelven celdas.
  final Future<void> Function(String sMensaje)? funcAvisar;

  /// Idioma de la aplicación (lo lee de las preferencias la pantalla que usa este Plan).
  final String Function() funcIdioma;

  /// Servicio con el que se pide el Plan (listarCuentas) y, si hace falta, la lista de sucursales.
  final ContaService oContaService;

  /// Plan de cuentas asentable por 'ejercicio|sucursal' (caché en memoria de la pantalla).
  final Map<String, List<Map<String, dynamic>>> _mapPlanes = <String, List<Map<String, dynamic>>>{};

  /// Plan de cuentas completo (asentables y no asentables) por 'ejercicio|sucursal': es el que muestra la búsqueda asistida de la Cuenta N°. Se guarda con la misma consulta que
  /// [_mapPlanes].
  final Map<String, List<Map<String, dynamic>>> _mapPlanesCompletos = <String, List<Map<String, dynamic>>>{};

  /// Sucursales del backend ('identificador', 'codigo' y 'etiqueta'): solo se piden cuando la cabecera trae la sucursal como texto 'Código y Nombre' en vez del identificador.
  List<Map<String, dynamic>> _lstSucursales = <Map<String, dynamic>>[];
  bool _bSucursalesCargadas = false;

  // ── Plan del ejercicio + sucursal (caché) ─────────────────────────────────

  /// Devuelve el Plan asentable del ejercicio + sucursal (solo las cuentas con asentable = 'S'). La primera vez lo pide al backend y guarda en memoria el Plan completo y el
  /// asentable (una sola consulta).
  Future<List<Map<String, dynamic>>> cargarPlan(int iEjercicio, int iSucursal) async {
    if (iEjercicio <= 0 || iSucursal <= 0) return <Map<String, dynamic>>[];
    final String sClave = '$iEjercicio|$iSucursal';
    final List<Map<String, dynamic>>? listCache = _mapPlanes[sClave];
    if (listCache != null) return listCache;
    final List<Map<String, dynamic>> lst = await oContaService.listarCuentas(ejercicio: iEjercicio, sucursal: iSucursal);
    final List<Map<String, dynamic>> listAsentables = lst.where(ClasePlanCuentas.esAsentable).toList();
    _mapPlanesCompletos[sClave] = lst;
    _mapPlanes[sClave]          = listAsentables;
    return listAsentables;
  }

  /// Plan de cuentas completo (asentables y no asentables) del ejercicio + sucursal para la búsqueda asistida de la Cuenta N°: aprovecha la consulta de [cargarPlan].
  Future<List<Map<String, dynamic>>> cargarPlanCompleto(int iEjercicio, int iSucursal) async {
    if (iEjercicio <= 0 || iSucursal <= 0) return <Map<String, dynamic>>[];
    await cargarPlan(iEjercicio, iSucursal);
    return _mapPlanesCompletos['$iEjercicio|$iSucursal'] ?? <Map<String, dynamic>>[];
  }

  // ── Ejercicio y sucursal de la cabecera ───────────────────────────────────

  /// Año del Ejercicio de la cabecera: acepta el valor con el separador de miles ('2.026' → 2026) y el año con 2 dígitos ('26' → 2026). Devuelve 0 si no hay ejercicio.
  /// La regla vive en funcAnoEjercicio (lib/generales/utilitarios/formatos.dart).
  int getEjercicioDe(Map<String, String> mapValores) => funcAnoEjercicio(mapValores['ejercicio'] ?? '');

  /// Identificador de la sucursal de la cabecera: en Asientos y Cuentas Asignadas el campo guarda el identificador; en Compras, Ventas y Retenciones guarda el texto
  /// 'Código y Nombre', que se busca en la lista de sucursales (por su etiqueta o por su código). Devuelve 0 si no hay sucursal o no se la encuentra (sin Plan no hay búsqueda
  /// ni resolución de cuentas).
  Future<int> getSucursalDe(Map<String, String> mapValores) async {
    final String sValor = (mapValores['sucursal'] ?? '').trim();
    if (sValor.isEmpty) return 0;
    final int iId = int.tryParse(sValor) ?? 0;
    if (iId > 0) return iId;
    if (!_bSucursalesCargadas) {
      _lstSucursales       = await oContaService.listarSucursales();
      _bSucursalesCargadas = true;
    }
    final String sTexto = sValor.toLowerCase();
    for (final Map<String, dynamic> o in _lstSucursales) {
      final String sEtiqueta = (o['etiqueta'] ?? '').toString().trim().toLowerCase();
      final String sCodigo   = (o['codigo'] ?? '').toString().trim().toLowerCase();
      if (sEtiqueta == sTexto || (sCodigo.isNotEmpty && sCodigo == sTexto)) {
        return (o['identificador'] as num?)?.toInt() ?? 0;
      }
    }
    return 0;
  }

  // ── Búsqueda asistida (ENTER o tap con la celda vacía) ────────────────────

  /// Opciones de la búsqueda asistida de la Cuenta N°: TODO el Plan del ejercicio y la sucursal en orden de árbol, con las cuentas no asentables en gris y sin poder elegirse.
  /// El id de cada opción es el número de cuenta (lo que se ve en la celda) y las claves adicionales completan la subcuenta, el nombre y el ID. Sin Plan (sin ejercicio,
  /// sucursal no encontrada o backend sin datos) devuelve null. [funcCrearOpcion] reemplaza la opción por defecto (Cuentas Asignadas guarda el identificador como id) y
  /// [funcIncluir] descarta filas del Plan.
  Future<List<Map<String, String>>?> buscarCuentas(
    Map<String, String> mapValores, {
    Map<String, String> Function(Map<String, dynamic> oCuenta)? funcCrearOpcion,
    bool Function(Map<String, dynamic> oCuenta)? funcIncluir,
  }) async {
    final List<Map<String, dynamic>> lstPlan = await _cargarPlanDe(mapValores);
    if (lstPlan.isEmpty) return null;
    final List<Map<String, String>> lstOpciones = ClasePlanCuentas.getOpciones(
      lstPlan,
      funcCrearOpcion : funcCrearOpcion ?? _crearOpcionCuenta,
      funcIncluir     : funcIncluir,
    );
    return lstOpciones.isEmpty ? null : lstOpciones;
  }

  /// Opciones de la búsqueda asistida de la Subc.: solo las subcuentas de la cuenta escrita en la fila, ordenadas por número de subcuenta. Las cuentas asentables nunca tienen
  /// subcuentas: en ese caso devuelve la lista vacía (no hay nada que buscar: la celda vacía no abre ventana ni muestra aviso y ENTER avanza igual que TAB). Sin cuenta escrita
  /// o sin subcuentas devuelve null.
  Future<List<Map<String, String>>?> buscarSubcuentas(Map<String, String> mapValores) async {
    final String sCuenta = (mapValores['cuenta'] ?? '').trim();
    if (sCuenta.isEmpty) return null;
    final List<Map<String, dynamic>> lstPlan = await _cargarPlanDe(mapValores, bCompleto: false);
    if (ClasePlanCuentas.getCuentaAsentable(lstPlan, sCuenta)) return const <Map<String, String>>[];
    final List<Map<String, String>> lstOpciones =
        ClasePlanCuentas.getOpcionesSubcuentas(lstPlan, sCuenta, _crearOpcionCuenta);
    return lstOpciones.isEmpty ? null : lstOpciones;
  }

  /// Opción de búsqueda a partir de una fila del Plan. La presentación en árbol y el estado deshabilitado de las cuentas no asentables los agrega ClasePlanCuentas.getOpciones.
  Map<String, String> _crearOpcionCuenta(Map<String, dynamic> oCuenta) {
    final Map<String, String> mapFila = ClasePlanCuentas.mapFilaDesdePlan(oCuenta, bConCuentaId: bConCuentaId);
    return <String, String>{
      ...mapFila,
      'id'       : mapFila['cuenta'] ?? '',
      'etiqueta' : ClasePlanCuentas.getEtiquetaCuenta(oCuenta),
    };
  }

  /// Plan del ejercicio + sucursal de la cabecera: el completo (búsqueda de la Cuenta N°) o solo el asentable (Subc. y resolución). Lista vacía si la cabecera todavía no
  /// tiene ejercicio o sucursal válidos.
  Future<List<Map<String, dynamic>>> _cargarPlanDe(Map<String, String> mapValores, {bool bCompleto = true}) async {
    final int iEjercicio = getEjercicioDe(mapValores);
    final int iSucursal  = await getSucursalDe(mapValores);
    if (iEjercicio <= 0 || iSucursal <= 0) return <Map<String, dynamic>>[];
    return bCompleto ? cargarPlanCompleto(iEjercicio, iSucursal) : cargarPlan(iEjercicio, iSucursal);
  }

  // ── Resolución silenciosa de las celdas Cuenta N° y Subc. ─────────────────

  /// Error de la cuenta de una fila del detalle contra el Plan asentable del ejercicio y la sucursal (null si la cuenta es asentable). Lo usan la ventana de aviso al salir de la
  /// celda y la validación previa a la grabación.
  Future<String?> validarCuentaEnPlan(
      List<Map<String, dynamic>> lstPlan, Map<String, dynamic>? oCuenta, String sCuenta, String sSubcuenta, String sIdioma) {
    return ClaseCanValidar.validarCuentaEnPlan(
      oCuenta,
      sIdioma,
      bCuentaEnPlan    : ClasePlanCuentas.getCuentaEnPlan(lstPlan, sCuenta),
      sNumeroCuenta    : sCuenta,
      sNumeroSubcuenta : sSubcuenta,
    );
  }

  /// Ventana de aviso cuando la cuenta o la subcuenta escrita en una fila no es asentable en el Plan del ejercicio y la sucursal (regla: el aviso aparece al salir de la celda,
  /// sin esperar a grabar; al grabar, el mismo texto se informa como "Fila N: …").
  Future<void> _avisarCuentaNoAsentable(List<Map<String, dynamic>> lstPlan, String sCuenta, String sSubcuenta) async {
    if (funcAvisar == null) return;
    final Map<String, dynamic>? oCuenta = ClasePlanCuentas.buscarCuentaEnPlan(lstPlan, sCuenta, sSubcuenta);
    final String? sError = await validarCuentaEnPlan(lstPlan, oCuenta, sCuenta, sSubcuenta, funcIdioma());
    if (sError == null) return;
    await funcAvisar!(sError);
  }

  /// Resolución de la Cuenta N° escrita en una fila: completa el número de cuenta, la subcuenta, el nombre y (si la pantalla lo usa) el ID desde el Plan asentable. Si la cuenta
  /// no existe o no es asentable se muestra una ventana de aviso, se limpian la subcuenta cargada (era de la cuenta anterior), el nombre y el ID, y el resultado lleva
  /// bError = true para que la celda conserve el foco y el usuario corrija el número de cuenta allí mismo. Las cuentas asentables nunca tienen subcuenta: si la cuenta es
  /// asentable, la Subc. que hubiera escrita se borra en silencio. Si la cuenta existe pero tiene varias subcuentas (o la Subc. cargada no corresponde a la nueva cuenta) no se
  /// avisa nada: se limpian en silencio la subcuenta, el nombre y el ID y el foco sigue su avance normal hasta la celda Subc. para que el usuario escriba allí el número.
  Future<ClaseResolucionAsistida?> resolverCuenta(Map<String, String> mapValores, String sTexto) async {
    final int iEjercicio = getEjercicioDe(mapValores);
    final int iSucursal  = await getSucursalDe(mapValores);
    if (iEjercicio <= 0 || iSucursal <= 0) return null;
    final List<Map<String, dynamic>> lstPlan = await cargarPlan(iEjercicio, iSucursal);
    final String sSub = (mapValores['subcuenta'] ?? '').trim();
    Map<String, dynamic>? oCuenta = ClasePlanCuentas.buscarCuentaEnPlan(lstPlan, sTexto, sSub);
    if (oCuenta == null && sSub.isNotEmpty) {
      // La subcuenta cargada puede ser de la cuenta anterior: se busca solo por el número de cuenta y la resolución normaliza la subcuenta.
      oCuenta = ClasePlanCuentas.buscarCuentaEnPlan(lstPlan, sTexto, '');
    }
    if (oCuenta == null) {
      final Map<String, String> mapLimpieza = <String, String>{
        ...ClasePlanCuentas.getMapSinCuenta(bConCuentaId: bConCuentaId),
        'subcuenta': '',
      };
      if (ClasePlanCuentas.getCuentaEnPlan(lstPlan, sTexto)) {
        // La cuenta existe en el Plan: la Subc. la escribe el usuario en la celda siguiente (sin ventana de aviso ni foco de vuelta a esta celda).
        return ClaseResolucionAsistida(mapCambios: mapLimpieza);
      }
      await _avisarCuentaNoAsentable(lstPlan, sTexto, sSub);
      return ClaseResolucionAsistida(bError: true, mapCambios: mapLimpieza);
    }
    // Cuenta asentable: mapFilaDesdePlan trae la subcuenta vacía, así que la Subc. escrita se borra en silencio (no se valida).
    return ClaseResolucionAsistida(mapCambios: ClasePlanCuentas.mapFilaDesdePlan(oCuenta, bConCuentaId: bConCuentaId));
  }

  /// Resolución de la Subc. escrita en una fila: valida que existan el número de la cuenta y el de la subcuenta y completa el nombre y (si la pantalla lo usa) el ID de la
  /// cuenta. Si la cuenta es asentable (nunca tiene subcuenta) la Subc. escrita se borra en silencio, sin ventana de aviso: la cuenta asentable no se valida contra la
  /// subcuenta. Si la subcuenta no está en la cuenta del Plan se muestra una ventana de aviso y se limpian el nombre y el ID; el resultado lleva bError = true para que la celda
  /// conserve el foco y el usuario corrija la subcuenta allí mismo.
  Future<ClaseResolucionAsistida?> resolverSubcuenta(Map<String, String> mapValores, String sTexto) async {
    final int iEjercicio = getEjercicioDe(mapValores);
    final int iSucursal  = await getSucursalDe(mapValores);
    final String sCuenta = (mapValores['cuenta'] ?? '').trim();
    if (iEjercicio <= 0 || iSucursal <= 0 || sCuenta.isEmpty) {
      return ClaseResolucionAsistida(mapCambios: ClasePlanCuentas.getMapSinCuenta(bConCuentaId: bConCuentaId));
    }
    final List<Map<String, dynamic>> lstPlan = await cargarPlan(iEjercicio, iSucursal);
    // Con una cuenta asentable, buscarCuentaEnPlan devuelve la fila de la cuenta (subcuenta vacía): la Subc. escrita se borra y no se valida.
    final Map<String, dynamic>? oCuenta = ClasePlanCuentas.buscarCuentaEnPlan(lstPlan, sCuenta, sTexto);
    if (oCuenta == null) {
      await _avisarCuentaNoAsentable(lstPlan, sCuenta, sTexto);
      return ClaseResolucionAsistida(bError: true, mapCambios: ClasePlanCuentas.getMapSinCuenta(bConCuentaId: bConCuentaId));
    }
    return ClaseResolucionAsistida(mapCambios: ClasePlanCuentas.mapFilaDesdePlan(oCuenta, bConCuentaId: bConCuentaId));
  }

}
