import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/plan_cuentas_asistido.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/validaciones/can_validar.dart';
import '../../generales/varios/copiar_comun.dart';
import '../../generales/widgets/formulario_abm.dart';
import '../../generales/widgets/ventana_mensaje.dart';

import 'empresa.dart';

/// Pantalla de la tabla Cuentas asignadas (ABM de múltiples registros).
///
/// Estas cuentas se utilizan cuando la aplicación necesita realizar procesos sin intervención del usuario (asientos de compra/venta, retenciones, cobranzas, pagos, cierre del
/// ejercicio, etc.). Cada registro corresponde a un ejercicio contable y a una sucursal (no puede haber dos registros con el mismo ejercicio y la misma sucursal).
///
/// La sucursal y las 33 cuentas se eligen por búsqueda asistida (ENTER): las cuentas salen del Plan de Cuentas del ejercicio y la sucursal del registro, con el mismo
/// comportamiento que el resto de las pantallas que piden una cuenta (regla de UI/UX): todo el Plan en árbol y las cuentas no asentables en gris y sin poder elegirse. Se guarda
/// el identificador de cada cuenta (0 = sin asignar). Al menos una de las 33 cuentas debe estar asignada para poder grabar.
///
/// Las 33 cuentas se ven en 7 pestañas (una por grupo: Compras, Ventas, Retenciones de los Clientes, Retenciones a Proveedores, Cobranzas, Pagos y Generales); el ejercicio y la
/// sucursal van arriba, sin pestaña. Las 17 cuentas de retenciones, cobranzas y pagos están en la tabla y en la pantalla desde el 30-dic-2026 pero todavía ningún proceso las usa.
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

  /// Las 33 cuentas asignables por pestaña: la clave del mapa es el grupo (que es la clave de idioma de la ficha de la pestaña) y el valor, las claves de las cuentas que se
  /// muestran en esa pestaña, en el orden de sus campos. El orden de los grupos es el de las pestañas y el de las claves, el de los parámetros de SP_CONTA_GRABAR_CUENTAS_ASIG
  /// (el mismo que usa la API).
  /// Convención de idioma: etiqueta = 'cta' + clave capitalizada ; hint = 'ctaHint' + clave capitalizada.
  static const Map<String, List<String>> mapCuentasPorGrupo = <String, List<String>>{
    'ctaGrupoCompras': <String>[
      'ivaCredito10', 'ivaCredito5', 'mercaderiasExentas', 'mercaderiasGravadas10', 'mercaderiasGravadas5', 'haberCompraContado', 'haberCompraCredito',
    ],
    'ctaGrupoVentas': <String>[
      'ivaDebito10', 'ivaDebito5', 'ventasExentas', 'ventasGravadas10', 'ventasGravadas5', 'debeVentaContado', 'debeVentaCredito',
    ],
    'ctaGrupoRetencionesClientes': <String>[
      'retencionIvaCreditoFiscal', 'retencionRenta', 'retencionLey3439', 'haberRetencionClienteContado', 'haberRetencionClienteCredito',
    ],
    'ctaGrupoRetencionesProveedores': <String>[
      'debeRetencionProveedorContado', 'debeRetencionProveedorCredito', 'retencionProveedorIvaCreditoFiscal', 'retencionProveedorImpuestos',
      'retencionRentaProveedorContado', 'retencionRentaProveedorCredito', 'haberRetencionRentaProveedor', 'haberArticulo10Ley125',
    ],
    'ctaGrupoCobranzas': <String>['debeCobranza', 'haberCobranza'],
    'ctaGrupoPagos': <String>['debePago', 'haberPago'],
    'ctaGrupoGenerales': <String>['caja', 'resultadosEjercicio'],
  };

  /// Las 33 claves de las cuentas asignables, en el orden de las pestañas y de sus campos (la lectura y la grabación del registro recorren esta lista).
  static final List<String> listClavesCuenta = <String>[
    for (final List<String> listClaves in mapCuentasPorGrupo.values) ...listClaves,
  ];

  List<ClaseCampoAbm>        listCampos    = <ClaseCampoAbm>[];
  List<Map<String, dynamic>> listRegistros = <Map<String, dynamic>>[];

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  /// Plan de cuentas de la búsqueda asistida: el mismo objeto de todas las pantallas que piden una cuenta (no resuelve celdas, por eso no lleva ventana de aviso).
  late final ClasePlanCuentasAsistido _oPlanCuentas = ClasePlanCuentasAsistido(
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  /// Ejercicio contable por defecto del campo Ejercicio (el de la Empresa, EMPRESA.EMP_EJECON: ver ClaseEmpresa.getEjercicioContable) y sucursal por defecto (la primera
  /// del servidor): se cargan en _initializeAsync. No se usa el año en curso: la Empresa puede estar en un ejercicio anterior.
  int _iEjercicio = 0;
  int _iSucursal  = 0;
  bool _bCargado  = false;

  /// Registro de la Empresa (GET /api/conta/empresa): de él sale el ejercicio por defecto; null si no está cargado.
  Map<String, dynamic>? _oEmpresa;

  List<Map<String, dynamic>> _lstSucursalesCache = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _initializeAsync();
  }

  Future<void> _initializeAsync() async {
    final List<List<Map<String, dynamic>>> listRespuestas = await Future.wait(<Future<List<Map<String, dynamic>>>>[
      _oContaService.listarSucursales(),
      _oContaService.listarEmpresas(),
    ]);
    _lstSucursalesCache = listRespuestas[0];
    _oEmpresa           = listRespuestas[1].isEmpty ? null : listRespuestas[1].first;
    if (_lstSucursalesCache.isNotEmpty && _iSucursal == 0) {
      _iSucursal = funcEnteroApi(_lstSucursalesCache.first['identificador']);
    }
    if (_iEjercicio <= 0) _iEjercicio = ClaseEmpresa.getEjercicioContable(_oEmpresa);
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
      'servidor'        : funcEnteroApi(o['servidor']),
      'identificador'   : funcEnteroApi(o['identificador']),
      'ejercicio'       : (o['ejercicio']        ?? '').toString(),
      'sucursal'        : (o['sucursal']         ?? '').toString(),
      'sucursalEtiqueta': (o['sucursalEtiqueta'] ?? '').toString(),
    };
    for (final String sClave in listClavesCuenta) {
      final int    iId       = funcEnteroApi(o[sClave]);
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

  /// Búsqueda asistida de las 33 cuentas: TODO el Plan del ejercicio y la sucursal que están en el formulario, en árbol, con las cuentas no asentables en gris y sin poder
  /// elegirse (Nota 2 de la spec 01_08, con el mismo comportamiento que el resto de las pantallas que piden una cuenta). La opción guarda el identificador de la cuenta.
  Future<List<Map<String, String>>?> _buscarCuentas(Map<String, String> mapValores) =>
      _oPlanCuentas.buscarCuentas(
        mapValores,
        funcCrearOpcion : _crearOpcionCuenta,
        funcIncluir     : _esCuentaAsignable,
      );

  /// Opción de búsqueda de una cuenta asignable: el id es su identificador (lo que guarda el campo) y la etiqueta, la etiqueta del Plan.
  Map<String, String> _crearOpcionCuenta(Map<String, dynamic> oCuenta) => <String, String>{
    'id'       : _getIdCuenta(oCuenta).toString(),
    'etiqueta' : (oCuenta['etiquetaCuenta'] ?? '').toString(),
  };

  /// Solo las filas del Plan con identificador y etiqueta: sin identificador la cuenta no se puede guardar en el registro.
  bool _esCuentaAsignable(Map<String, dynamic> oCuenta) =>
      _getIdCuenta(oCuenta) > 0 && (oCuenta['etiquetaCuenta'] ?? '').toString().trim().isNotEmpty;

  int _getIdCuenta(Map<String, dynamic> oCuenta) => funcEnteroApi(oCuenta['identificador']);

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

  /// Al menos una de las 33 cuentas debe estar asignada (decisión del usuario, 20-dic-2026); la regla está en ClaseCapValidar.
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
    final int iServidor      = funcEnteroApi(oRegistro['servidor']);
    final int iIdentificador = funcEnteroApi(oRegistro['identificador']);
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdentificador, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarCuentaAsignada(iServidor, iIdentificador);
    if (sError == null) await _cargarCuentasAsignadas();
    return sError;
  }

  // ── Copiar las Cuentas Asignadas de un ejercicio y una sucursal a otro ───

  /// Botón Copiar: abre el diálogo (ClaseCopiarComun.funcMostrarCopiar) con el origen por defecto de _getOrigenCopia, copia las 33 cuentas con la API
  /// (POST /api/conta/cuentas-asignadas/copiar — que las traduce al Plan de Cuentas del destino) y, si la copia salió bien, avisa y la grilla ya muestra el registro nuevo.
  Future<void> _copiarCuentasAsignadas() async {
    final String sIdioma = getIdioma();
    final Map<String, String> mapOrigen = _getOrigenCopia();
    final bool bCopiado = await ClaseCopiarComun.funcMostrarCopiar(
      oContexto            : context,
      funcBuscarSucursales : _buscarSucursales,
      funcCopiar           : _grabarCopiaCuentasAsignadas,
      sEjercicio           : mapOrigen['ejercicio'] ?? '',
      sIdioma              : sIdioma,
      sSucursal            : mapOrigen['sucursal']  ?? '',
      sSucursalEtiqueta    : mapOrigen['etiqueta']  ?? '',
    );
    if (!bCopiado || !mounted) return;
    await funcMostrarInformacion(
      context,
      sIdioma,
      ClaseIdiomas.getTexto('aplicacion', sIdioma),
      ClaseIdiomas.getTexto('grabacionExitosa', sIdioma),
      iSegundosAutoCierre : 3,
    );
  }

  /// Grabación de la copia de las Cuentas Asignadas (funcCopiar del diálogo): llama a la API con el origen y el destino y, si salió bien, recarga la lista (el registro
  /// nuevo queda en la grilla).
  Future<String?> _grabarCopiaCuentasAsignadas(Map<String, String> mapOrigen, Map<String, String> mapDestino) async {
    final int iEjercicioOrigen  = funcAnoEjercicio(mapOrigen['ejercicio']  ?? '');
    final int iSucursalOrigen   = int.tryParse(mapOrigen['sucursal']  ?? '') ?? 0;
    final int iEjercicioDestino = funcAnoEjercicio(mapDestino['ejercicio'] ?? '');
    final int iSucursalDestino  = int.tryParse(mapDestino['sucursal'] ?? '') ?? 0;
    final String? sError = await _oContaService.copiarCuentasAsignadas(
      iEjercicioDestino : iEjercicioDestino,
      iEjercicioOrigen  : iEjercicioOrigen,
      iSucursalDestino  : iSucursalDestino,
      iSucursalOrigen   : iSucursalOrigen,
    );
    if (sError != null) return sError;
    if (!mounted) return null;
    await _cargarCuentasAsignadas();
    return null;
  }

  /// Origen por defecto del diálogo Copiar: el primer registro de la lista (la lista viene ordenada por ejercicio descendente, así que es el ejercicio con datos más
  /// reciente, el que se copia al ejercicio nuevo) o, si la lista está vacía, el año en curso y la sucursal por defecto de la pantalla.
  Map<String, String> _getOrigenCopia() {
    if (listRegistros.isNotEmpty) {
      final Map<String, dynamic> o = listRegistros.first;
      return <String, String>{
        'ejercicio' : (o['ejercicio']        ?? '').toString(),
        'sucursal'  : (o['sucursal']         ?? '').toString(),
        'etiqueta'  : (o['sucursalEtiqueta'] ?? '').toString(),
      };
    }
    return <String, String>{
      'ejercicio' : _iEjercicio.toString(),
      'sucursal'  : _iSucursal > 0 ? _iSucursal.toString() : '',
      'etiqueta'  : _getEtiquetaSucursal(_iSucursal),
    };
  }

  /// Etiqueta 'Código - Nombre' de una sucursal de la caché ('' si no está): es el texto visible del campo Sucursal origen del diálogo de la copia.
  String _getEtiquetaSucursal(int iSucursal) {
    for (final Map<String, dynamic> o in _lstSucursalesCache) {
      if (funcEnteroApi(o['identificador']) == iSucursal) return (o['etiqueta'] ?? '').toString();
    }
    return '';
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
      funcCopiar           : _copiarCuentasAsignadas,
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
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('ctaGrillaEjercicio', sIdioma),
        sMascara         : '9.999',
        sValorDefecto    : _iEjercicio.toString(),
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

      // ── Cuentas (búsqueda asistida en el Plan del ejercicio + sucursal): una pestaña por grupo ──
      for (final String sGrupo in mapCuentasPorGrupo.keys)
        for (final String sClave in mapCuentasPorGrupo[sGrupo]!)
          crearCampoCuenta(sClave, sGrupo: sGrupo, iAnchoEtiqueta: _getAnchoEtiquetaGrupo(sGrupo)),
    ];
  }

  /// Ancho de la etiqueta (en caracteres) de las cuentas de una pestaña: el de la etiqueta más larga del grupo en el idioma activo más 2 caracteres de reserva, así los controles
  /// de la pestaña arrancan en la misma columna (misma convención que los importes de Compras).
  int _getAnchoEtiquetaGrupo(String sGrupo) {
    final String sIdioma = getIdioma();
    int iLargo = 0;
    for (final String sClave in mapCuentasPorGrupo[sGrupo] ?? const <String>[]) {
      final int iLargoEtiqueta = ClaseIdiomas.getTexto('cta${_getSufijo(sClave)}', sIdioma).length;
      if (iLargoEtiqueta > iLargo) iLargo = iLargoEtiqueta;
    }
    return iLargo + 2;
  }

  /// Sufijo de las claves de idioma del campo: la clave de la cuenta con la primera letra en mayúscula ('ivaCredito10' → 'IvaCredito10').
  String _getSufijo(String sClave) => sClave[0].toUpperCase() + sClave.substring(1);

  /// Campo de cuenta: guarda el ID y muestra la etiqueta del Plan. Claves de idioma derivadas por convención desde sClave; sGrupo es la pestaña donde se muestra (clave de
  /// idioma de la ficha) e iAnchoEtiqueta el ancho común de las etiquetas de esa pestaña.
  ClaseCampoAbm crearCampoCuenta(String sClave, {String sGrupo = '', int iAnchoEtiqueta = 0}) {
    final String sIdioma   = getIdioma();
    final String sSufijo   = _getSufijo(sClave);
    final String sEtiqueta = ClaseIdiomas.getTexto('cta$sSufijo', sIdioma);
    return ClaseCampoAbm(
      bEnGrilla         : false,
      iAnchoCaracteres  : 58,
      iAnchoEtiqueta    : iAnchoEtiqueta,
      oTipo             : EnumTipoCampoAbm.texto,
      sClave            : sClave,
      sClaveEtiqueta    : '${sClave}Etiqueta',
      sEtiqueta         : sEtiqueta,
      sGrupo            : sGrupo.isEmpty ? null : sGrupo,
      sHint             : ClaseIdiomas.getTexto('ctaHint$sSufijo', sIdioma),
      sTituloBuscar     : sEtiqueta,
      funcBuscarAsistida: _buscarCuentas,
    );
  }

}

