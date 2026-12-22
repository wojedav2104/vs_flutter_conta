import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/resolucion_asistida.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/validaciones/can_validar.dart';
import '../../generales/varios/listas.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';
import '../../generales/widgets/ventana_mensaje.dart';

import 'asientos_campos.dart';
import 'asientos_datos.dart';
import 'asientos_logica.dart';

/// Pantalla de la tabla Asientos (cabecera + grilla editable de detalles), conectada al backend (/api/conta/asientos).
///
/// La especificación de los campos vive en asientos_campos.dart, la lógica contable y las validaciones en asientos_logica.dart y la conversión de datos con el backend en
/// asientos_datos.dart.
///
/// El Plan de cuentas asentable del ejercicio + sucursal de la cabecera se consulta una vez y se guarda en memoria: lo usan la búsqueda asistida de la Cuenta N° (ENTER o tap
/// con la celda vacía), la resolución al escribir el número (el nombre de la cuenta y la subcuenta se completan al salir de la celda, y si la cuenta o la subcuenta no es
/// asentable se muestra una ventana de aviso) y la validación al grabar.
class ClaseAsientos extends StatefulWidget {

  const ClaseAsientos({
    super.key,
    required this.oPreferencias,
  });

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseAsientos> createState() => ClaseEstadoAsientos();

}

class ClaseEstadoAsientos extends State<ClaseAsientos> {

  final AuthService _oAuthService = AuthService();

  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  List<ClaseCampoAbm>        listCamposCabecera = <ClaseCampoAbm>[];
  List<ClaseCampoAbm>        listCamposDetalle  = <ClaseCampoAbm>[];
  List<Map<String, dynamic>> listRegistros      = <Map<String, dynamic>>[];

  final int _iEjercicio = ClaseFechas.getAnoMaximo();
  int _iSucursal = 0;

  List<Map<String, dynamic>> _lstSucursalesCache = <Map<String, dynamic>>[];

  /// Plan de cuentas asentable por 'ejercicio|sucursal' (caché en memoria de la pantalla).
  final Map<String, List<Map<String, dynamic>>> _mapPlanes = <String, List<Map<String, dynamic>>>{};

  bool _bCargado = false;

  @override
  void initState() {
    super.initState();
    _initializeAsync();
  }

  Future<void> _initializeAsync() async {
    _lstSucursalesCache = await _oContaService.listarSucursales();
    if (_lstSucursalesCache.isNotEmpty && _iSucursal == 0) {
      _iSucursal = (_lstSucursalesCache.first['identificador'] as int?) ?? 0;
    }
    final String sIdioma = getIdioma();
    listCamposCabecera = ClaseAsientosCampos.crearCamposCabecera(
      funcBuscarSucursales : _buscarSucursales,
      sEjercicio           : _iEjercicio.toString(),
      sIdioma              : sIdioma,
      sSucursal            : _iSucursal > 0 ? _iSucursal.toString() : '',
    );
    listCamposDetalle = ClaseAsientosCampos.crearCamposDetalle(
      funcBuscarCuentas     : _buscarCuentas,
      funcBuscarSubcuentas  : _buscarSubcuentas,
      funcResolverCuenta    : _resolverCuenta,
      funcResolverSubcuenta : _resolverSubcuenta,
      sIdioma               : sIdioma,
    );
    await _cargarAsientos();
    if (mounted) setState(() => _bCargado = true);
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  Future<void> _cargarAsientos() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarAsientos();
    if (!mounted) return;
    setState(() => listRegistros = ClaseAsientosDatos.listAsientosDesdeApi(lst));
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext oContexto) {
    if (!_bCargado) {
      return Scaffold(
        appBar : AppBar(title: Text(ClaseIdiomas.getTexto('menuAsientos', getIdioma()))),
        body   : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioCabeceraDetalle(
      funcActualizarCampos : _actualizarCampos,
      funcAlPerderFoco     : _alPerderFocoCampo,
      funcBorrar           : _borrarAsiento,
      funcGrabar           : _grabarAsiento,
      funcValidarRegistro  : _validarRegistro,
      listCamposCabecera   : listCamposCabecera,
      listCamposDetalle    : listCamposDetalle,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sClaveCampoAlPie     : 'comentarios',
      sTitulo              : ClaseIdiomas.getTexto('menuAsientos', getIdioma()),
    );
  }

  String? _validarRegistro(Map<String, dynamic> oRegistro) =>
      ClaseAsientosLogica.validarRegistro(oRegistro, getIdioma());

  /// Transformación de la cabecera al salir de un campo: el Ejercicio tecleado con 2 dígitos se completa al año de 4 dígitos ('26' → '2026'); los demás campos no cambian.
  String? _alPerderFocoCampo(String sClave, String sValor, Map<String, String> mapValores) =>
      (sClave == 'ejercicio') ? ClaseAsientosLogica.completarEjercicio(sValor) : null;

  // ── Sucursal por búsqueda asistida (ENTER) ───────────────────────────────

  Future<List<Map<String, String>>?> _buscarSucursales(Map<String, String> mapValores) async {
    if (_lstSucursalesCache.isEmpty) return null;
    return _lstSucursalesCache.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['identificador'] ?? '').toString(),
      'etiqueta' : (o['etiqueta']      ?? '').toString(),
    }).toList();
  }

  /// Auto-cálculo de la cabecera: completa la etiqueta de la sucursal cuando hay identificador pero no etiqueta (ej: la sucursal por defecto al agregar).
  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) {
    final String sSucId   = (mapValores['sucursal']         ?? '').trim();
    final String sSucEtiq = (mapValores['sucursalEtiqueta'] ?? '').trim();
    if (sSucId.isEmpty || sSucEtiq.isNotEmpty) return null;
    final Map<String, dynamic> oSuc = _lstSucursalesCache.firstWhere(
      (Map<String, dynamic> o) => (o['identificador'] ?? '').toString() == sSucId,
      orElse: () => <String, dynamic>{},
    );
    if (oSuc.isEmpty) return null;
    return <String, String>{'sucursalEtiqueta': (oSuc['etiqueta'] ?? '').toString()};
  }

  // ── Plan de cuentas asentable (caché por ejercicio + sucursal) ───────────

  /// Devuelve el Plan asentable del ejercicio + sucursal (solo las cuentas con asentable = 'S'). La primera vez lo pide al backend y lo guarda en memoria.
  Future<List<Map<String, dynamic>>> _cargarPlan(int iEjercicio, int iSucursal) async {
    if (iEjercicio <= 0 || iSucursal <= 0) return <Map<String, dynamic>>[];
    final String sClave = '$iEjercicio|$iSucursal';
    final List<Map<String, dynamic>>? listCache = _mapPlanes[sClave];
    if (listCache != null) return listCache;
    final List<Map<String, dynamic>> lst = await _oContaService.listarCuentas(ejercicio: iEjercicio, sucursal: iSucursal);
    final List<Map<String, dynamic>> listAsentables = lst
        .where((Map<String, dynamic> o) => (o['asentable'] ?? '').toString() == ClaseSiNo.si)
        .toList();
    _mapPlanes[sClave] = listAsentables;
    return listAsentables;
  }

  int _getEjercicioDe(Map<String, String> mapValores) =>
      int.tryParse((mapValores['ejercicio'] ?? '').trim()) ?? 0;

  int _getSucursalDe(Map<String, String> mapValores) =>
      int.tryParse((mapValores['sucursal'] ?? '').trim()) ?? 0;

  /// Opciones de la búsqueda asistida de cuentas: el id es el número de cuenta (lo que se ve en la celda) y las claves adicionales completan la subcuenta, el nombre y el ID.
  Future<List<Map<String, String>>?> _buscarCuentas(Map<String, String> mapValores) async {
    final List<Map<String, dynamic>> lstPlan =
        await _cargarPlan(_getEjercicioDe(mapValores), _getSucursalDe(mapValores));
    if (lstPlan.isEmpty) return null;
    return lstPlan.map(_getOpcionCuenta).toList();
  }

  /// Opciones de la búsqueda asistida de la Subc.: solo las subcuentas de la cuenta escrita en la fila.
  Future<List<Map<String, String>>?> _buscarSubcuentas(Map<String, String> mapValores) async {
    final String sCuenta = (mapValores['cuenta'] ?? '').trim();
    if (sCuenta.isEmpty) return null;
    final List<Map<String, dynamic>> lstPlan =
        await _cargarPlan(_getEjercicioDe(mapValores), _getSucursalDe(mapValores));
    final List<Map<String, String>> listOpciones = lstPlan
        .where((Map<String, dynamic> o) =>
            (o['numeroCuenta'] ?? '').toString().trim() == sCuenta &&
            (o['numeroSubcuenta'] ?? '').toString().trim().isNotEmpty)
        .map(_getOpcionCuenta)
        .toList();
    return listOpciones.isEmpty ? null : listOpciones;
  }

  Map<String, String> _getOpcionCuenta(Map<String, dynamic> o) {
    final Map<String, String> mapFila = ClaseAsientosLogica.mapFilaDesdePlan(o);
    final String sNumero   = mapFila['cuenta'] ?? '';
    final String sSub      = mapFila['subcuenta'] ?? '';
    final String sEtiqueta = (o['etiquetaCuenta'] ?? '').toString().trim();
    return <String, String>{
      ...mapFila,
      'id'       : sNumero,
      'etiqueta' : sEtiqueta.isNotEmpty ? sEtiqueta : (sSub.isEmpty ? sNumero : '$sNumero  $sSub  ${mapFila['nombreCuenta'] ?? ''}'),
    };
  }



  // ── Resolución silenciosa de las celdas Cuenta N° y Subc. ─────────────────

  /// Error de la cuenta de una fila del asiento contra el Plan asentable del ejercicio y la sucursal (null si la cuenta es asentable). Lo usan la ventana de aviso al salir de la
  /// celda y la validación previa a la grabación.
  Future<String?> _validarCuentaEnPlan(
      List<Map<String, dynamic>> lstPlan, Map<String, dynamic>? oCuenta, String sCuenta, String sSubcuenta, String sIdioma) {
    return ClaseCanValidar.validarCuentaEnPlan(
      oCuenta,
      sIdioma,
      bCuentaEnPlan    : ClaseAsientosLogica.getCuentaEnPlan(lstPlan, sCuenta),
      sNumeroCuenta    : sCuenta,
      sNumeroSubcuenta : sSubcuenta,
    );
  }

  /// Ventana de aviso cuando la cuenta o la subcuenta escrita en una fila no es asentable en el Plan del ejercicio y la sucursal (regla: el aviso aparece al salir de la celda,
  /// sin esperar a grabar; al grabar, el mismo texto se informa como "Fila N: …").
  Future<void> _avisarCuentaNoAsentable(List<Map<String, dynamic>> lstPlan, String sCuenta, String sSubcuenta) async {
    final String sIdioma = getIdioma();
    final Map<String, dynamic>? oCuenta = ClaseAsientosLogica.buscarCuentaEnPlan(lstPlan, sCuenta, sSubcuenta);
    final String? sError = await _validarCuentaEnPlan(lstPlan, oCuenta, sCuenta, sSubcuenta, sIdioma);
    if (sError == null || !mounted) return;
    await funcMostrarAdvertencia(context, sIdioma, ClaseIdiomas.getTexto('aplicacion', sIdioma), sError);
  }

  /// Resolución de la Cuenta N° escrita en una fila: completa el número de cuenta, la subcuenta, el nombre y el ID desde el Plan asentable. Si la cuenta no existe o no es asentable
  /// se muestra una ventana de aviso, se limpian la subcuenta cargada (era de la cuenta anterior), el nombre y el ID, y el resultado lleva bError = true para que la celda conserve el
  /// foco y el usuario corrija el número de cuenta allí mismo. Si la cuenta existe pero tiene varias subcuentas (o la Subc. cargada no corresponde a la nueva cuenta) no se avisa nada:
  /// se limpian en silencio la subcuenta, el nombre y el ID y el foco sigue su avance normal hasta la celda Subc. para que el usuario escriba allí el número de la subcuenta.
  Future<ClaseResolucionAsistida?> _resolverCuenta(Map<String, String> mapValores, String sTexto) async {
    final int iEjercicio = _getEjercicioDe(mapValores);
    final int iSucursal  = _getSucursalDe(mapValores);
    if (iEjercicio <= 0 || iSucursal <= 0) return null;
    final List<Map<String, dynamic>> lstPlan = await _cargarPlan(iEjercicio, iSucursal);
    final String sSub = (mapValores['subcuenta'] ?? '').trim();
    Map<String, dynamic>? oCuenta = ClaseAsientosLogica.buscarCuentaEnPlan(lstPlan, sTexto, sSub);
    if (oCuenta == null && sSub.isNotEmpty) {
      // La subcuenta cargada puede ser de la cuenta anterior: se busca solo por el número de cuenta y la resolución normaliza la subcuenta.
      oCuenta = ClaseAsientosLogica.buscarCuentaEnPlan(lstPlan, sTexto, '');
    }
    if (oCuenta == null) {
      final Map<String, String> mapLimpieza = <String, String>{...ClaseAsientosLogica.getMapSinCuenta(), 'subcuenta': ''};
      if (ClaseAsientosLogica.getCuentaEnPlan(lstPlan, sTexto)) {
        // La cuenta existe en el Plan: la Subc. la escribe el usuario en la celda siguiente (sin ventana de aviso ni foco de vuelta a esta celda).
        return ClaseResolucionAsistida(mapCambios: mapLimpieza);
      }
      await _avisarCuentaNoAsentable(lstPlan, sTexto, sSub);
      return ClaseResolucionAsistida(bError: true, mapCambios: mapLimpieza);
    }
    return ClaseResolucionAsistida(mapCambios: ClaseAsientosLogica.mapFilaDesdePlan(oCuenta));
  }

  /// Resolución de la Subc. escrita en una fila: valida que existan el número de la cuenta y el de la subcuenta y completa el nombre y el ID de la cuenta. Si la subcuenta no está
  /// en la cuenta del Plan se muestra una ventana de aviso y se limpian el nombre y el ID; el resultado lleva bError = true para que la celda conserve el foco y el usuario corrija
  /// la subcuenta allí mismo.
  Future<ClaseResolucionAsistida?> _resolverSubcuenta(Map<String, String> mapValores, String sTexto) async {
    final int iEjercicio = _getEjercicioDe(mapValores);
    final int iSucursal  = _getSucursalDe(mapValores);
    final String sCuenta = (mapValores['cuenta'] ?? '').trim();
    if (iEjercicio <= 0 || iSucursal <= 0 || sCuenta.isEmpty) return ClaseResolucionAsistida(mapCambios: ClaseAsientosLogica.getMapSinCuenta());
    final List<Map<String, dynamic>> lstPlan = await _cargarPlan(iEjercicio, iSucursal);
    final Map<String, dynamic>? oCuenta = ClaseAsientosLogica.buscarCuentaEnPlan(lstPlan, sCuenta, sTexto);
    if (oCuenta == null) {
      await _avisarCuentaNoAsentable(lstPlan, sCuenta, sTexto);
      return ClaseResolucionAsistida(bError: true, mapCambios: ClaseAsientosLogica.getMapSinCuenta());
    }
    return ClaseResolucionAsistida(mapCambios: ClaseAsientosLogica.mapFilaDesdePlan(oCuenta));
  }

  // ── Grabación y borrado ──────────────────────────────────────────────────

  /// Graba el asiento en el backend. Antes de enviar, cada fila del detalle se resuelve contra el Plan asentable del ejercicio + sucursal: la cuenta que no existe (o es
  /// ambigua) se informa como "Fila N: …" y no se envía nada. Al grabar OK se recarga la lista desde el servidor.
  Future<String?> _grabarAsiento(Map<String, dynamic> oRegistro) async {
    final String sIdioma = getIdioma();
    // El Ejercicio se normaliza igual que en la pantalla ('26' → '2026'): el año que viaja al backend siempre tiene 4 dígitos.
    final String sEjercicio = ClaseAsientosLogica.normalizarEjercicio((oRegistro['ejercicio'] ?? '').toString());

    final String? sErrorEjercicio = ClaseCapValidar.validarEnteroPositivo(
      sEjercicio, ClaseIdiomas.getTexto('asiEjercicio', sIdioma), sIdioma);
    if (sErrorEjercicio != null) return sErrorEjercicio;

    final String? sErrorSucursal = ClaseCapValidar.validarEnteroPositivo(
      (oRegistro['sucursal'] ?? '').toString(), ClaseIdiomas.getTexto('asiSucursal', sIdioma), sIdioma);
    if (sErrorSucursal != null) return sErrorSucursal;

    final int iEjercicio = int.tryParse(sEjercicio) ?? 0;
    final int iSucursal  = int.tryParse((oRegistro['sucursal'] ?? '').toString().trim()) ?? 0;

    final List<Map<String, dynamic>> lstPlan = await _cargarPlan(iEjercicio, iSucursal);
    final dynamic oDetalles = oRegistro[ClaseFormularioCabeceraDetalle.sClaveDetalles];
    final List<Map<String, dynamic>> listDetalles = <Map<String, dynamic>>[];
    int iFila = 0;
    if (oDetalles is List) {
      for (final dynamic oFila in oDetalles) {
        iFila++;
        final Map<String, String> mapFila = Map<String, String>.from(oFila as Map);
        final String sCuenta = (mapFila['cuenta'] ?? '').trim();
        final String sSub    = (mapFila['subcuenta'] ?? '').trim();
        final Map<String, dynamic>? oCuenta = ClaseAsientosLogica.buscarCuentaEnPlan(lstPlan, sCuenta, sSub);
        final String? sErrorCuenta = await _validarCuentaEnPlan(lstPlan, oCuenta, sCuenta, sSub, sIdioma);
        if (sErrorCuenta != null) {
          return ClaseCapValidar.funcMensajeFila(sIdioma, iFila, sErrorCuenta);
        }
        // validarCuentaEnPlan devolvió null: la cuenta existe en el Plan (oCuenta no es null).
        listDetalles.add(ClaseAsientosDatos.detalleGrabar(mapFila, oCuenta!));
      }
    }

    final String? sError = await _oContaService.grabarAsiento(
        ClaseAsientosDatos.cuerpoGrabar(oRegistro, iEjercicio, iSucursal, listDetalles));
    if (sError == null) await _cargarAsientos();
    return sError;
  }

  Future<String?> _borrarAsiento(Map<String, dynamic> oRegistro) async {
    final int iServidor      = ClaseAsientosDatos.getServidor(oRegistro);
    final int iIdentificador = ClaseAsientosDatos.getIdentificador(oRegistro);
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdentificador, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarAsiento(iServidor, iIdentificador);
    if (sError == null) await _cargarAsientos();
    return sError;
  }

}
