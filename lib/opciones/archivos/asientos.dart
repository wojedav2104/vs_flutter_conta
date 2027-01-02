import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/plan_cuentas.dart';
import '../../generales/modelos/plan_cuentas_asistido.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';
import '../../generales/widgets/ventana_mensaje.dart';

import '../tablas/empresa.dart';

import 'asientos_campos.dart';
import 'asientos_datos.dart';
import 'asientos_logica.dart';

/// Pantalla de la tabla Asientos (cabecera + grilla editable de detalles), conectada al backend (/api/conta/asientos).
///
/// La especificación de los campos vive en asientos_campos.dart, la lógica contable y las validaciones en asientos_logica.dart y la conversión de datos con el backend en
/// asientos_datos.dart.
///
/// El Plan de cuentas del ejercicio + sucursal de la cabecera lo maneja ClasePlanCuentasAsistido (lib/generales/modelos/plan_cuentas_asistido.dart), igual que las demás
/// pantallas que piden una cuenta: búsqueda asistida de la Cuenta N° con todo el Plan en árbol (las no asentables en gris y sin poder elegirse), búsqueda de la Subc.,
/// resolución al salir de la celda (completa la subcuenta y el nombre; avisa si la cuenta no es asentable) y validación al grabar.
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

  /// Ejercicio por defecto del campo Ejercicio (el de la Empresa, EMPRESA.EMP_EJECON: ver ClaseEmpresa.getEjercicioContable) y sucursal por defecto (la primera del
  /// servidor): se cargan en _initializeAsync. No se usa el año en curso: la Empresa puede estar en un ejercicio anterior.
  int _iEjercicio = 0;
  int _iSucursal  = 0;

  List<Map<String, dynamic>> _lstSucursalesCache = <Map<String, dynamic>>[];

  /// Plan de cuentas compartido por la búsqueda asistida, la resolución de las celdas y la validación al grabar: es el mismo objeto de todas las pantallas que piden una cuenta.
  late final ClasePlanCuentasAsistido _oPlanCuentas = ClasePlanCuentasAsistido(
    funcAvisar    : _avisarCuentaNoAsentable,
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  bool _bCargado = false;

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
    final Map<String, dynamic>? oEmpresa = listRespuestas[1].isEmpty ? null : listRespuestas[1].first;
    if (_lstSucursalesCache.isNotEmpty && _iSucursal == 0) {
      _iSucursal = funcEnteroApi(_lstSucursalesCache.first['identificador']);
    }
    if (_iEjercicio <= 0) _iEjercicio = ClaseEmpresa.getEjercicioContable(oEmpresa);
    final String sIdioma = getIdioma();
    listCamposCabecera = ClaseAsientosCampos.crearCamposCabecera(
      funcBuscarSucursales : _buscarSucursales,
      sEjercicio           : _iEjercicio.toString(),
      sIdioma              : sIdioma,
      sSucursal            : _iSucursal > 0 ? _iSucursal.toString() : '',
    );
    listCamposDetalle = ClaseAsientosCampos.crearCamposDetalle(
      funcBuscarCuentas     : _oPlanCuentas.buscarCuentas,
      funcBuscarSubcuentas  : _oPlanCuentas.buscarSubcuentas,
      funcResolverCuenta    : _oPlanCuentas.resolverCuenta,
      funcResolverSubcuenta : _oPlanCuentas.resolverSubcuenta,
      sIdioma               : sIdioma,
    );
    await _cargarAsientos();
    if (mounted) setState(() => _bCargado = true);
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  /// Ventana de aviso con el error de la cuenta o la subcuenta escrita en una fila (la arma ClasePlanCuentasAsistido al resolver la celda).
  Future<void> _avisarCuentaNoAsentable(String sMensaje) async {
    if (!mounted) return;
    final String sIdioma = getIdioma();
    await funcMostrarAdvertencia(context, sIdioma, ClaseIdiomas.getTexto('aplicacion', sIdioma), sMensaje);
  }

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
      funcActualizarCampos  : _actualizarCampos,
      funcAlPerderFoco      : _alPerderFocoCampo,
      funcBorrar            : _borrarAsiento,
      funcGrabar            : _grabarAsiento,
      funcRegistroBloqueado : _registroBloqueado,
      funcValidarRegistro   : _validarRegistro,
      listCamposCabecera    : listCamposCabecera,
      listCamposDetalle     : listCamposDetalle,
      listRegistros         : listRegistros,
      oPreferencias         : widget.oPreferencias,
      sClaveCampoAlPie      : 'comentarios',
      sTitulo               : ClaseIdiomas.getTexto('menuAsientos', getIdioma()),
    );
  }

  String? _validarRegistro(Map<String, dynamic> oRegistro) =>
      ClaseAsientosLogica.validarRegistro(oRegistro, getIdioma());

  /// true si el asiento es el de una compra (lo marca el backend con 'bloqueado'): en Asientos no se modifica ni se borra, se cambia o se borra la compra, que al grabar rehace su asiento.
  bool _registroBloqueado(Map<String, dynamic> oRegistro) => oRegistro['bloqueado'] == true;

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

    final List<Map<String, dynamic>> lstPlan = await _oPlanCuentas.cargarPlan(iEjercicio, iSucursal);
    final dynamic oDetalles = oRegistro[ClaseFormularioCabeceraDetalle.sClaveDetalles];
    final List<Map<String, dynamic>> listDetalles = <Map<String, dynamic>>[];
    int iFila = 0;
    if (oDetalles is List) {
      for (final dynamic oFila in oDetalles) {
        iFila++;
        final Map<String, String> mapFila = Map<String, String>.from(oFila as Map);
        final String sCuenta = (mapFila['cuenta'] ?? '').trim();
        // Una cuenta asentable nunca tiene subcuenta: la Subc. escrita se descarta (no se valida ni se graba) y la fila se graba con la cuenta asentable.
        final String sSub    = ClasePlanCuentas.getCuentaAsentable(lstPlan, sCuenta) ? '' : (mapFila['subcuenta'] ?? '').trim();
        final Map<String, dynamic>? oCuenta = ClasePlanCuentas.buscarCuentaEnPlan(lstPlan, sCuenta, sSub);
        final String? sErrorCuenta = await _oPlanCuentas.validarCuentaEnPlan(lstPlan, oCuenta, sCuenta, sSub, sIdioma);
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
