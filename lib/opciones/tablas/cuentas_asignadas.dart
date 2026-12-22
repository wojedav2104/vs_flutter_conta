import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/validaciones/can_validar.dart';
import '../../generales/varios/listas.dart';
import '../../generales/widgets/formulario_abm.dart';

/// Pantalla de la tabla Cuentas asignadas (ABM de múltiples registros).
///
/// Estas cuentas se utilizan cuando la aplicación necesita realizar procesos sin intervención del usuario (asientos de compra/venta, cierre del ejercicio, etc.).
/// Cada registro corresponde a un ejercicio contable y a una sucursal (no puede haber dos registros con el mismo ejercicio y la misma sucursal).
///
/// La sucursal y las 16 cuentas se eligen por búsqueda asistida (ENTER): las cuentas salen del Plan de Cuentas del ejercicio y la sucursal del registro, y solo se ofrecen las
/// cuentas asentables. Se guarda el identificador de cada cuenta (0 = sin asignar). Al menos una de las 16 cuentas debe estar asignada para poder grabar.
class ClaseCuentasAsignadas extends StatefulWidget {

  const ClaseCuentasAsignadas({
    super.key,
    required this.oPreferencias,
  });

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseCuentasAsignadas> createState() => ClaseEstadoCuentasAsignadas();
}

class ClaseEstadoCuentasAsignadas extends State<ClaseCuentasAsignadas> {

  /// Claves de las 16 cuentas asignables, en el orden en que se muestran (una sola columna con scroll).
  /// Convención de idioma: etiqueta = 'cta' + clave capitalizada ; hint = 'ctaHint' + clave capitalizada.
  static const List<String> listClavesCuenta = <String>[
    'caja', 'ivaCredito10', 'ivaCredito5', 'ivaDebito10', 'ivaDebito5',
    'mercaderiasExentas', 'mercaderiasGravadas10', 'mercaderiasGravadas5',
    'ventasExentas', 'ventasGravadas10', 'ventasGravadas5',
    'debeVentaContado', 'debeVentaCredito', 'haberCompraContado', 'haberCompraCredito',
    'resultadosEjercicio',
  ];

  List<ClaseCampoAbm>        listCampos    = <ClaseCampoAbm>[];
  List<Map<String, dynamic>> listRegistros = <Map<String, dynamic>>[];

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  int  _iSucursal = 0;
  bool _bCargado  = false;

  List<Map<String, dynamic>> _lstSucursalesCache = <Map<String, dynamic>>[];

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
    listCampos = crearCampos();
    await _cargarCuentasAsignadas();
    if (mounted) setState(() => _bCargado = true);
  }

  Future<void> _cargarCuentasAsignadas() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarCuentasAsignadas();
    if (!mounted) return;
    setState(() => listRegistros = lst.map(_cuentaAsignadaDesdeApi).toList());
  }

  Map<String, dynamic> _cuentaAsignadaDesdeApi(Map<String, dynamic> o) {
    final Map<String, dynamic> oRegistro = <String, dynamic>{
      'servidor'        : o['servidor'],
      'identificador'   : o['identificador'],
      'ejercicio'       : (o['ejercicio']        ?? '').toString(),
      'sucursal'        : (o['sucursal']         ?? '').toString(),
      'sucursalEtiqueta': (o['sucursalEtiqueta'] ?? '').toString(),
    };
    for (final String sClave in listClavesCuenta) {
      final int    iId       = (o[sClave] as num?)?.toInt() ?? 0;
      final String sEtiqueta = (o['${sClave}Etiqueta'] ?? '').toString();
      oRegistro[sClave] = iId > 0 ? iId.toString() : '';
      // Defensivo: si el backend no envía la etiqueta, se muestra el ID para que el campo no parezca vacío.
      oRegistro['${sClave}Etiqueta'] = iId > 0 ? (sEtiqueta.isEmpty ? iId.toString() : sEtiqueta) : '';
    }
    return oRegistro;
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  // ── Búsquedas asistidas ──────────────────────────────────────────────────

  Future<List<Map<String, String>>?> _buscarSucursales(Map<String, String> mapValores) async {
    if (_lstSucursalesCache.isEmpty) return null;
    return _lstSucursalesCache.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['identificador'] ?? '').toString(),
      'etiqueta' : (o['etiqueta']      ?? '').toString(),
    }).toList();
  }

  /// Solo las cuentas asentables del Plan del ejercicio y la sucursal que están en el formulario (Nota 2 de la spec 01_08).
  Future<List<Map<String, String>>?> _buscarCuentas(Map<String, String> mapValores) async {
    final int iEjercicio = int.tryParse((mapValores['ejercicio'] ?? '').toString().trim()) ?? 0;
    final int iSucursal  = int.tryParse((mapValores['sucursal']  ?? '').toString().trim()) ?? 0;
    if (iEjercicio <= 0 || iSucursal <= 0) return null;
    final List<Map<String, dynamic>> lst = await _oContaService.listarCuentas(ejercicio: iEjercicio, sucursal: iSucursal);
    final List<Map<String, String>> lstOpciones = lst
        .where((Map<String, dynamic> o) => (o['asentable'] ?? ClaseSiNo.no).toString().trim() == ClaseSiNo.si)
        .map((Map<String, dynamic> o) => <String, String>{
          'id'       : ((o['identificador'] as num?)?.toInt() ?? 0).toString(),
          'etiqueta' : (o['etiquetaCuenta'] ?? '').toString(),
        })
        .where((Map<String, String> o) => o['id'] != '0' && (o['etiqueta'] ?? '').isNotEmpty)
        .toList();
    return lstOpciones.isEmpty ? null : lstOpciones;
  }

  // ── Auto-cálculos ────────────────────────────────────────────────────────

  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) {
    final Map<String, String> mapActualizaciones = <String, String>{};
    // Resolver la etiqueta de la sucursal cuando hay ID (ej. sValorDefecto al pulsar Agregar) pero no etiqueta.
    final String sSucId   = (mapValores['sucursal']         ?? '').trim();
    final String sSucEtiq = (mapValores['sucursalEtiqueta'] ?? '').trim();
    if (sSucId.isNotEmpty && sSucEtiq.isEmpty) {
      final Map<String, dynamic> oSuc = _lstSucursalesCache.firstWhere(
        (Map<String, dynamic> o) => (o['identificador'] ?? '').toString() == sSucId,
        orElse: () => <String, dynamic>{},
      );
      if (oSuc.isNotEmpty) mapActualizaciones['sucursalEtiqueta'] = (oSuc['etiqueta'] ?? '').toString();
    }
    return mapActualizaciones.isEmpty ? null : mapActualizaciones;
  }

  // ── Validación, grabación y borrado ──────────────────────────────────────

  /// Al menos una de las 16 cuentas debe estar asignada (decisión del usuario, 20-dic-2026); la regla está en ClaseCapValidar.
  String? _validarRegistro(Map<String, dynamic> oRegistro) {
    final List<String> listCuentas = <String>[
      for (final String sClave in listClavesCuenta) (oRegistro[sClave] ?? '').toString(),
    ];
    return ClaseCapValidar.validarAlMenosUnaCuentaAsignada(listCuentas, getIdioma());
  }

  Future<String?> _grabarCuentaAsignada(Map<String, dynamic> mapValores) async {
    final String sIdioma = getIdioma();

    final String? sErrorEjercicio = ClaseCapValidar.validarEnteroPositivo(
      (mapValores['ejercicio'] ?? '').toString(), ClaseIdiomas.getTexto('ctaEjercicio', sIdioma), sIdioma);
    if (sErrorEjercicio != null) return sErrorEjercicio;

    final String? sErrorSucursal = ClaseCapValidar.validarEnteroPositivo(
      (mapValores['sucursal'] ?? '').toString(), ClaseIdiomas.getTexto('ctaSucursal', sIdioma), sIdioma);
    if (sErrorSucursal != null) return sErrorSucursal;

    final int iEjercicio = int.tryParse((mapValores['ejercicio'] ?? '').toString().trim()) ?? 0;
    final int iSucursal  = int.tryParse((mapValores['sucursal']  ?? '').toString().trim()) ?? 0;

    final Map<String, dynamic> oDatos = <String, dynamic>{
      'identificador' : (mapValores['_pk_identificador'] as int?) ?? 0,
      'ejercicio'     : iEjercicio,
      'sucursal'      : iSucursal,
      for (final String sClave in listClavesCuenta) sClave: int.tryParse((mapValores[sClave] ?? '').toString().trim()) ?? 0,
    };

    // Las cuentas elegidas deben pertenecer al Plan del ejercicio y la sucursal del registro (validación con BD: ClaseCanValidar). Es el caso en que el usuario
    // cambió el ejercicio o la sucursal después de elegir las cuentas: se avisa antes de grabar (el backend también lo valida).
    final List<int> listIdsAsignadas = <int>[
      for (final String sClave in listClavesCuenta)
        if ((oDatos[sClave] as int) > 0) oDatos[sClave] as int,
    ];
    if (listIdsAsignadas.isNotEmpty) {
      final List<Map<String, dynamic>> lstPlan = await _oContaService.listarCuentas(ejercicio: iEjercicio, sucursal: iSucursal);
      final String? sErrorPlan = await ClaseCanValidar.validarCuentasAsignadasEnPlan(listIdsAsignadas, lstPlan, sIdioma);
      if (sErrorPlan != null) return sErrorPlan;
    }

    final String? sError = await _oContaService.grabarCuentaAsignada(oDatos);
    if (sError == null) await _cargarCuentasAsignadas();
    return sError;
  }

  Future<String?> _borrarCuentaAsignada(Map<String, dynamic> oRegistro) async {
    final int iServidor      = (oRegistro['servidor']      as num?)?.toInt() ?? 0;
    final int iIdentificador = (oRegistro['identificador'] as num?)?.toInt() ?? 0;
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdentificador, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarCuentaAsignada(iServidor, iIdentificador);
    if (sError == null) await _cargarCuentasAsignadas();
    return sError;
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext oContexto) {
    final String sTitulo = ClaseIdiomas.getTexto('menuCuentasAsignadas', getIdioma());
    if (!_bCargado) {
      return Scaffold(
        appBar: AppBar(title: Text(sTitulo)),
        body  : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioAbm(
      funcActualizarCampos : _actualizarCampos,
      funcBorrar           : _borrarCuentaAsignada,
      funcGrabar           : _grabarCuentaAsignada,
      funcValidarRegistro  : _validarRegistro,
      listCampos           : listCampos,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sTitulo              : sTitulo,
    );
  }

  // ── Campos ───────────────────────────────────────────────────────────────

  List<ClaseCampoAbm> crearCampos() {

    final String sIdioma = getIdioma();

    return <ClaseCampoAbm>[

      // ── Identificación del registro ──────────────────────────────────────
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarEjercicio(sValor, ClaseIdiomas.getTexto('ctaEjercicio', sIdioma), sIdioma),
        iAnchoCaracteres : 4,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ejercicio',
        sEtiqueta        : ClaseIdiomas.getTexto('ctaEjercicio', sIdioma),
        sMascara         : '9.999',
        sValorDefecto    : DateTime.now().year.toString(),
      ),

      ClaseCampoAbm(
        bObligatorio      : true,
        iAnchoCaracteres  : 47,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'sucursal',
        sClaveEtiqueta    : 'sucursalEtiqueta',
        sEtiqueta         : ClaseIdiomas.getTexto('ctaSucursal', sIdioma),
        sHint             : ClaseIdiomas.getTexto('ctaHintSucursal', sIdioma),
        sTituloBuscar     : ClaseIdiomas.getTexto('ctaSucursal', sIdioma),
        funcBuscarAsistida: _buscarSucursales,
        sValorDefecto     : _iSucursal > 0 ? _iSucursal.toString() : '',
      ),

      // ── Cuentas (búsqueda asistida en el Plan del ejercicio + sucursal) ──
      for (final String sClave in listClavesCuenta) crearCampoCuenta(sClave),
    ];
  }

  /// Campo de cuenta: guarda el ID y muestra la etiqueta del Plan. Claves de idioma derivadas por convención desde sClave.
  ClaseCampoAbm crearCampoCuenta(String sClave) {
    final String sIdioma   = getIdioma();
    final String sSufijo   = sClave[0].toUpperCase() + sClave.substring(1);
    final String sEtiqueta = ClaseIdiomas.getTexto('cta$sSufijo', sIdioma);
    return ClaseCampoAbm(
      bEnGrilla         : false,
      iAnchoCaracteres  : 58,
      oTipo             : EnumTipoCampoAbm.texto,
      sClave            : sClave,
      sClaveEtiqueta    : '${sClave}Etiqueta',
      sEtiqueta         : sEtiqueta,
      sHint             : ClaseIdiomas.getTexto('ctaHint$sSufijo', sIdioma),
      sTituloBuscar     : sEtiqueta,
      funcBuscarAsistida: _buscarCuentas,
    );
  }

}

