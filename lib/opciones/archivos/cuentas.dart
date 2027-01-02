import 'package:flutter/material.dart';
import 'package:vs_conta/generales/utilitarios/formatos.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/campo_subcuenta.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/copiar_comun.dart';
import '../../generales/varios/listas.dart';
import '../../generales/varios/paises.dart';
import '../../generales/widgets/formulario_abm.dart';
import '../../generales/widgets/ventana_mensaje.dart';

import '../../opciones/tablas/empresa.dart';


/// Pantalla del Plan de Cuentas (ABM multi-registro, dos pestañas: Principal y Alternativo).
///
/// Campos comunes arriba de las pestañas: Ejercicio + Sucursal.
/// La Sucursal se elige por búsqueda asistida (ENTER), patrón de configuracion.dart.
/// Cada pestaña tiene su propio árbol (padre + nivel) independiente. El backend recalcula nivel, cuentaSuperior y asentable forzado al grabar.
/// El frontend los muestra precalculados con el mismo algoritmo sobre la lista actual.
class ClaseCuentas extends StatefulWidget {

  const ClaseCuentas({
    super.key,
    required this.oPreferencias,
  });

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseCuentas> createState() => ClaseEstadoCuentas();
}

class ClaseEstadoCuentas extends State<ClaseCuentas> {

  List<ClaseCampoAbm>        listCampos = <ClaseCampoAbm>[];
  List<Map<String, dynamic>> listRegistros = <Map<String, dynamic>>[];

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  /// Ejercicio y sucursal que muestra la grilla. Se cargan en _initializeAsync: el ejercicio sale de la Empresa (EMPRESA.EMP_EJECON, ver
  /// ClaseEmpresa.getEjercicioContable) y la sucursal es la primera del servidor. Ya no se usa el año en curso: la Empresa puede estar en un ejercicio anterior.
  int _iEjercicio = 0;
  int _iSucursal  = 0;

  /// Registro de la Empresa (GET /api/conta/empresa): de él sale el Ejercicio contable por defecto; null si no está cargado.
  Map<String, dynamic>? _oEmpresa;

  List<Map<String, dynamic>> _lstSucursalesCache = <Map<String, dynamic>>[];
  bool _bCargado = false;

  /// Número del pedido de carga de la grilla que está en curso: si el usuario cambia el ejercicio o la sucursal varias veces seguidas, solo se aplica la respuesta del último
  /// pedido (las respuestas viejas se descartan).
  int _iPedidoCuentas = 0;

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
    if (_iSucursal == 0 && _lstSucursalesCache.isNotEmpty) {
      _iSucursal = funcEnteroApi(_lstSucursalesCache.first['identificador']);
    }
    if (_iEjercicio <= 0) _iEjercicio = ClaseEmpresa.getEjercicioContable(_oEmpresa);
    listCampos = crearCampos();
    await _cargarCuentas();
    if (mounted) setState(() => _bCargado = true);
  }

  /// Carga la grilla con las cuentas del (ejercicio, sucursal) que muestra la pantalla. La lista se reemplaza siempre por una nueva (aunque venga vacía), así el formulario
  /// detecta el cambio y vuelve a la primera fila (o a ninguna si la lista quedó vacía). Si la API falló, la lista quedó vacía por el error y no porque no haya cuentas: se
  /// avisa con el mensaje del servidor, así el usuario no ve una grilla vacía sin explicación.
  Future<void> _cargarCuentas() async {
    final int iPedido = ++_iPedidoCuentas;
    if (_iSucursal <= 0) {
      if (mounted) setState(() => listRegistros = <Map<String, dynamic>>[]);
      return;
    }
    final List<Map<String, dynamic>> lst = await _oContaService.listarCuentas(
      ejercicio: _iEjercicio,
      sucursal: _iSucursal,
    );
    if (!mounted || iPedido != _iPedidoCuentas) return;
    final String? sError = _oContaService.getUltimoError();
    setState(() => listRegistros = lst.map(_cuentaDesdeApi).toList());
    if (lst.isEmpty && sError != null) _avisarErrorCarga(sError);
  }

  /// Ventana de advertencia con el error de la carga de la grilla (el texto del servidor o la clave de idioma que devolvió ContaService): la grilla ya muestra el aviso de que
  /// no hay registros y esta ventana explica por qué.
  Future<void> _avisarErrorCarga(String sMensaje) async {
    if (!mounted) return;
    final String sIdioma = getIdioma();
    await funcMostrarAdvertencia(context, sIdioma, ClaseIdiomas.getTexto('aplicacion', sIdioma), ClaseIdiomas.getTexto(sMensaje, sIdioma));
  }

  /// Ejercicio y sucursal que muestra la grilla: cuando el usuario cambia el Ejercicio o la Sucursal de la cabecera, el Plan que se ve pasa a ser el del (ejercicio, sucursal)
  /// nuevo y la grilla se recarga sola. Un Ejercicio a medio escribir o fuera del rango admitido (el campo lo valida al salir) o una Sucursal vacía no recargan nada.
  void _revisarCambioEncabezado(Map<String, String> mapValores) {
    final int iEjercicio = funcAnoEjercicio(mapValores['ejercicio'] ?? '');
    final int iSucursal  = funcEnteroApi(mapValores['sucursal'] ?? '');
    if (iEjercicio == _iEjercicio && iSucursal == _iSucursal) return;
    if (iEjercicio < ClaseFechas.iAnoMinimo || iEjercicio > ClaseFechas.getAnoMaximo()) return;
    if (iSucursal <= 0) return;
    _iEjercicio = iEjercicio;
    _iSucursal  = iSucursal;
    _cargarCuentas();
  }

  Map<String, dynamic> _cuentaDesdeApi(Map<String, dynamic> o) {
    final String sAltNum  = (o['numeroCuentaAlt']    ?? '').toString().trim();
    final String sAltSub  = (o['numeroSubcuentaAlt'] ?? '').toString().trim();
    final String sAltNom  = (o['nombreAlt']          ?? '').toString();
    final String sAltEtiq = sAltNum.isEmpty ? '' : '$sAltNum - $sAltSub  $sAltNom';
    return <String, dynamic>{
      'servidor'                  : funcEnteroApi(o['servidor']),
      'identificador'             : funcEnteroApi(o['identificador']),
      'ejercicio'                 : (o['ejercicio']  ?? '').toString(),
      'sucursal'                  : (o['sucursal']   ?? '').toString(),
      'sucursalEtiqueta'          : (o['sucursalEtiqueta'] ?? '').toString(),
      'priNumeroCuenta'           : (o['numeroCuenta']    ?? '').toString().trim(),
      'priNumeroSubcuenta'        : (o['numeroSubcuenta'] ?? '').toString().trim(),
      'priNombre'                 : (o['nombre']          ?? '').toString(),
      'priAsentable'              : (o['asentable']       ?? 'N').toString(),
      'priNivel'                  : (o['nivel']           ?? '').toString(),
      'priCuentaSuperiorId'       : (o['cuentaSuperior']  ?? '').toString(),
      'priCuentaSuperiorEtiqueta' : (o['cuentaSuperiorEtiqueta'] ?? '').toString(),
      'priEtiquetaCuenta'         : (o['etiquetaCuenta']  ?? '').toString(),
      'altNumeroCuenta'           : sAltNum,
      'altNumeroSubcuenta'        : sAltSub,
      'altNombre'                 : sAltNom,
      'altAsentable'              : (o['asentableAlt']    ?? '').toString(),
      'altNivel'                  : (o['nivelAlt']        ?? '').toString(),
      'altCuentaSuperiorId'       : (o['cuentaSuperiorAlt'] ?? '').toString(),
      'altCuentaSuperiorEtiqueta' : (o['cuentaSuperiorAltEtiqueta'] ?? '').toString(),
      'altEtiquetaCuenta'         : sAltEtiq,
    };
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  // ── Sucursal por búsqueda asistida (ENTER) ──────────────────────────────

  Future<List<Map<String, String>>?> _buscarSucursales(Map<String, String> mapValores) async {
    if (_lstSucursalesCache.isEmpty) return null;
    return _lstSucursalesCache.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['identificador'] ?? '').toString(),
      'etiqueta' : (o['etiqueta']      ?? '').toString(),
    }).toList();
  }

  // ── Auto-cálculo de campos dependientes ─────────────────────────────────

  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) {
    // Si el usuario cambia el Ejercicio o la Sucursal de la cabecera, la grilla pasa a mostrar el Plan del (ejercicio, sucursal) nuevo.
    _revisarCambioEncabezado(mapValores);
    final Map<String, String> mapActualizaciones = <String, String>{};

    // Resolver etiqueta de sucursal si hay ID pero no etiqueta.
    final String sSucId   = (mapValores['sucursal']         ?? '').trim();
    final String sSucEtiq = (mapValores['sucursalEtiqueta'] ?? '').trim();
    if (sSucId.isNotEmpty && sSucEtiq.isEmpty) {
      final Map<String, dynamic> oSuc = _lstSucursalesCache.firstWhere(
        (Map<String, dynamic> o) => (o['identificador'] ?? '').toString() == sSucId,
        orElse: () => <String, dynamic>{},
      );
      if (oSuc.isNotEmpty) {
        mapActualizaciones['sucursalEtiqueta'] = (oSuc['etiqueta'] ?? '').toString();
      }
    }

    // Nivel, asentable forzado y etiqueta de cuenta superior para pri/alt.
    // OJO: NO se toca mapValores['priNumeroCuenta'] (respeta lo tecleado por el usuario). El backend normaliza al grabar ('1' → ' 1', '01' → ' 1', '10' → '10').
    for (final String sPrefijo in <String>['pri', 'alt']) {
      final String sCuentaRaw = (mapValores['${sPrefijo}NumeroCuenta']    ?? '').trim();
      final String sSub       = (mapValores['${sPrefijo}NumeroSubcuenta'] ?? '').trim();
      if (!ClaseCapValidar.esFormatoCuenta(sCuentaRaw)) continue;
      final int iGrupos = ClaseCapValidar.contarGruposCuenta(sCuentaRaw);
      final int iNivel  = iGrupos + (sSub.isNotEmpty ? 1 : 0);
      mapActualizaciones['${sPrefijo}Nivel'] = iNivel.toString();
      if (sSub.isNotEmpty) {
        mapActualizaciones['${sPrefijo}Asentable'] = ClaseSiNo.si;
      }
      final Map<String, String> oPadre = _calcularPadre(sCuentaRaw, sSub, sPrefijo == 'pri');
      mapActualizaciones['${sPrefijo}CuentaSuperiorId']       = oPadre['id']       ?? '';
      mapActualizaciones['${sPrefijo}CuentaSuperiorEtiqueta'] = oPadre['etiqueta'] ?? '';
    }

    return mapActualizaciones.isEmpty ? null : mapActualizaciones;

  }


  /// Etiqueta visible de la cuenta padre. Mismo algoritmo que el backend:
  ///   · Subcuenta: padre = fila con mismo numeroCuenta y numsSub=''.
  ///   · Cuenta nivel > 1: padre = no asentable, subcuenta vacía, nivel menor, número menor más cercano (mayor por orden).
  /// Busca la cuenta padre en la lista en memoria y devuelve { id, etiqueta }.
  /// El ID es lo que viaja al backend (regla: la existencia de un registro siempre se valida por identificador, jamás por nombre).
  /// Mismo algoritmo que antes: subcuenta → padre con mismo numero y sub vacía; cuenta nivel>1 → no asentable, sub vacía, nivel menor, número menor más cercano.
  Map<String, String> _calcularPadre(String sCuenta, String sSub, bool bPrincipal) {
    const Map<String, String> mapVacio = <String, String>{'id': '', 'etiqueta': ''};
    final String sCuentaT  = sCuenta.trim();
    final String sPrefNum  = bPrincipal ? 'priNumeroCuenta'    : 'altNumeroCuenta';
    final String sPrefSub  = bPrincipal ? 'priNumeroSubcuenta' : 'altNumeroSubcuenta';
    final String sPrefEtiq = bPrincipal ? 'priEtiquetaCuenta'  : 'altEtiquetaCuenta';
    final String sPrefAsen = bPrincipal ? 'priAsentable'       : 'altAsentable';
    final String sPrefNiv  = bPrincipal ? 'priNivel'           : 'altNivel';

    Map<String, String> oResultado(Map<String, dynamic> o) => <String, String>{
      'id'       : (o['identificador'] ?? '').toString(),
      'etiqueta' : (o[sPrefEtiq]      ?? '').toString(),
    };

    if (sSub.isNotEmpty) {
      for (final Map<String, dynamic> o in listRegistros) {
        final String sN = (o[sPrefNum] ?? '').toString().trim();
        final String sS = (o[sPrefSub] ?? '').toString().trim();
        if (sN == sCuentaT && sS.isEmpty) return oResultado(o);
      }
      return mapVacio;
    }

    final int iGrupos = ClaseCapValidar.contarGruposCuenta(sCuentaT);
    if (iGrupos <= 1) return mapVacio;

    String sPadreNum = '';
    for (final Map<String, dynamic> o in listRegistros) {
      final String sN = (o[sPrefNum] ?? '').toString().trim();
      final String sS = (o[sPrefSub] ?? '').toString().trim();
      final String sA = (o[sPrefAsen] ?? '').toString().trim();
      final int   iN  = int.tryParse((o[sPrefNiv] ?? '').toString()) ?? 0;
      if (sS.isEmpty && sA == ClaseSiNo.no && iN < iGrupos && sN.compareTo(sCuentaT) < 0) {
        if (sN.compareTo(sPadreNum) > 0) sPadreNum = sN;
      }
    }
    if (sPadreNum.isEmpty) return mapVacio;
    for (final Map<String, dynamic> o in listRegistros) {
      final String sN = (o[sPrefNum] ?? '').toString().trim();
      final String sS = (o[sPrefSub] ?? '').toString().trim();
      if (sN == sPadreNum && sS.isEmpty) return oResultado(o);
    }
    return mapVacio;
  }

  // ── Validación del registro completo ────────────────────────────────────

  /// Foco al salir de Sucursal → primer campo de la pestaña Principal (las pestañas no son focusables, así que el orden natural de tabulación no entra en ellas).
  /// El paso Ejercicio → Sucursal lo hace el ENTER/TAB natural (los campos están seguidos en listCampos).
  String? _siguienteFoco(String sClave, Map<String, String> mapValores) {
    if (sClave == 'sucursal') return 'priNumeroCuenta';
    return null;
  }

  String? _validarRegistro(Map<String, dynamic> oRegistro) {

    final String sIdioma = getIdioma();

    // ── Alternativo: opcional, pero si hay algún dato el Número de cuenta y el Nombre son obligatorios ─
    final String? sErrorAlt = ClaseCapValidar.validarAlternativoCompleto(
      (oRegistro['altNumeroCuenta']    ?? '').toString(),
      (oRegistro['altNumeroSubcuenta'] ?? '').toString(),
      (oRegistro['altNombre']          ?? '').toString(),
      (oRegistro['altAsentable']       ?? '').toString(),
      sIdioma,
    );
    if (sErrorAlt != null) return sErrorAlt;

    // ── Cuenta superior: debe existir en la lista actual (validación en memoria, en ClaseCapValidar) ─
    for (final String sPrefijo in <String>['pri', 'alt']) {
      final String? sErrorPadre = ClaseCapValidar.validarCuentaSuperiorEnLista(
        (oRegistro['${sPrefijo}NumeroCuenta']    ?? '').toString(),
        (oRegistro['${sPrefijo}NumeroSubcuenta'] ?? '').toString(),
        listRegistros,
        sPrefijo,
        sIdioma,
      );
      if (sErrorPadre != null) return sErrorPadre;
    }

    return null;

  }

  // ── Grabación y borrado ─────────────────────────────────────────────────

  Future<String?> _grabarCuenta(Map<String, dynamic> mapValores) async {

    final String sIdioma = getIdioma();
    final int iEjercicio = int.tryParse((mapValores['ejercicio'] ?? '').toString()) ?? 0;
    final int iSucursal  = int.tryParse((mapValores['sucursal']  ?? '').toString()) ?? 0;

    final String? sErrorEjercicio = ClaseCapValidar.validarEnteroPositivo(
      (mapValores['ejercicio'] ?? '').toString(), ClaseIdiomas.getTexto('planEjercicio', sIdioma), sIdioma);
    if (sErrorEjercicio != null) return sErrorEjercicio;

    final String? sErrorSucursal = ClaseCapValidar.validarEnteroPositivo(
      (mapValores['sucursal'] ?? '').toString(), ClaseIdiomas.getTexto('planSucursal', sIdioma), sIdioma);
    if (sErrorSucursal != null) return sErrorSucursal;

    final String sPriSub   = (mapValores['priNumeroSubcuenta'] ?? '').toString().trim();
    final String sAltNum   = (mapValores['altNumeroCuenta']    ?? '').toString().trim();
    final String sAltSub   = (mapValores['altNumeroSubcuenta'] ?? '').toString().trim();
    final String sPriAsent = sPriSub.isNotEmpty ? ClaseSiNo.si : ((mapValores['priAsentable'] ?? ClaseSiNo.no).toString());
    final String sAltAsent = sAltNum.isEmpty ? '' : (sAltSub.isNotEmpty ? ClaseSiNo.si : (mapValores['altAsentable'] ?? ClaseSiNo.no).toString());

    final Map<String, dynamic> oDatos = <String, dynamic>{
      'identificador'         : (mapValores['_pk_identificador'] as int?) ?? 0,
      'ejercicio'             : iEjercicio,
      'sucursal'              : iSucursal,
      'numeroCuenta'          : (mapValores['priNumeroCuenta'] ?? '').toString(),
      'numeroSubcuenta'       : sPriSub,
      'nombre'                : (mapValores['priNombre'] ?? '').toString(),
      'asentable'             : sPriAsent,
      'cuentaSuperiorId'      : int.tryParse((mapValores['priCuentaSuperiorId'] ?? '').toString()) ?? 0,
      'numeroCuentaAlt'       : sAltNum,
      'numeroSubcuentaAlt'    : sAltSub,
      'nombreAlt'             : (mapValores['altNombre'] ?? '').toString(),
      'asentableAlt'          : sAltAsent,
      'cuentaSuperiorAltId'   : int.tryParse((mapValores['altCuentaSuperiorId'] ?? '').toString()) ?? 0,
    };

    final String? sError = await _oContaService.grabarCuenta(oDatos);
    if (sError == null) {
      _iEjercicio = iEjercicio;
      _iSucursal  = iSucursal;
      await _cargarCuentas();
    }
    return sError;
  }

  Future<String?> _borrarCuenta(Map<String, dynamic> oRegistro) async {
    final int iServidor      = funcEnteroApi(oRegistro['servidor']);
    final int iIdentificador = funcEnteroApi(oRegistro['identificador']);
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdentificador, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarCuenta(iServidor, iIdentificador);
    if (sError == null) await _cargarCuentas();
    return sError;
  }

  // ── Copiar el Plan de un ejercicio y una sucursal a otro ────────────────

  /// Botón Copiar: abre el diálogo (ClaseCopiarComun.funcMostrarCopiar) con el ejercicio y la sucursal que está mostrando la pantalla como origen, copia el Plan de Cuentas
  /// con la API (POST /api/conta/cuentas/copiar) y, si la copia salió bien, avisa y la grilla ya muestra el Plan copiado (ver _grabarCopiaCuentas).
  Future<void> _copiarCuentas() async {
    final String sIdioma = getIdioma();
    final bool bCopiado = await ClaseCopiarComun.funcMostrarCopiar(
      oContexto            : context,
      funcBuscarSucursales : _buscarSucursales,
      funcCopiar           : _grabarCopiaCuentas,
      sEjercicio           : _iEjercicio.toString(),
      sIdioma              : sIdioma,
      sSucursal            : _iSucursal > 0 ? _iSucursal.toString() : '',
      sSucursalEtiqueta    : _getEtiquetaSucursal(_iSucursal),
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

  /// Grabación de la copia del Plan de Cuentas (funcCopiar del diálogo): llama a la API con el origen y el destino y, si salió bien, la pantalla queda en el destino (el
  /// Ejercicio y la Sucursal pasan a ser los valores por defecto de los campos y la grilla se recarga con las cuentas copiadas).
  Future<String?> _grabarCopiaCuentas(Map<String, String> mapOrigen, Map<String, String> mapDestino) async {
    final int iEjercicioOrigen  = funcAnoEjercicio(mapOrigen['ejercicio']  ?? '');
    final int iSucursalOrigen   = int.tryParse(mapOrigen['sucursal']  ?? '') ?? 0;
    final int iEjercicioDestino = funcAnoEjercicio(mapDestino['ejercicio'] ?? '');
    final int iSucursalDestino  = int.tryParse(mapDestino['sucursal'] ?? '') ?? 0;
    final String? sError = await _oContaService.copiarCuentas(
      iEjercicioDestino : iEjercicioDestino,
      iEjercicioOrigen  : iEjercicioOrigen,
      iSucursalDestino  : iSucursalDestino,
      iSucursalOrigen   : iSucursalOrigen,
    );
    if (sError != null) return sError;
    if (!mounted) return null;
    setState(() {
      _iEjercicio = iEjercicioDestino;
      _iSucursal  = iSucursalDestino;
      listCampos  = crearCampos();
    });
    await _cargarCuentas();
    return null;
  }

  /// Etiqueta 'Código - Nombre' de una sucursal de la caché ('' si no está): es el texto visible del campo Sucursal origen del diálogo de la copia.
  String _getEtiquetaSucursal(int iSucursal) {
    for (final Map<String, dynamic> o in _lstSucursalesCache) {
      if (funcEnteroApi(o['identificador']) == iSucursal) return (o['etiqueta'] ?? '').toString();
    }
    return '';
  }

  // ── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext oContexto) {
    if (!_bCargado) {
      return Scaffold(
        appBar: AppBar(title: Text(ClaseIdiomas.getTexto('menuPlanCuentas', getIdioma()))),
        body  : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioAbm(
      funcActualizarCampos : _actualizarCampos,
      funcBorrar           : _borrarCuenta,
      funcCopiar           : _copiarCuentas,
      funcEtiquetaGrupo    : (String sClave) => (sClave == 'planPrincipal')
          ? '${ClaseIdiomas.getTexto('planPrincipal', getIdioma())} '
            '(${ClasePaises.getNombre(ClaseEmpresa.getPaisElegido(), getIdioma())})'
          : ClaseIdiomas.getTexto(sClave, getIdioma()),
      funcGrabar           : _grabarCuenta,
      funcSiguienteFoco    : _siguienteFoco,
      funcValidarRegistro  : _validarRegistro,
      listCampos           : listCampos,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sTitulo              : ClaseIdiomas.getTexto('menuPlanCuentas', getIdioma()),
    );

  }

  // ── Creación de campos ──────────────────────────────────────────────────

  List<ClaseCampoAbm> crearCamposGrupo(String sPrefijo, String sGrupo) {
    final String sIdioma = getIdioma();
    final bool bPri = sPrefijo == 'pri';
    return <ClaseCampoAbm>[
      ClaseCampoAbm(
        bObligatorio            : bPri,
        funcValidarCampo        : (sValor, sIdioma) => ClaseCapValidar.validarFormatoCuenta(sValor, ClaseIdiomas.getTexto('planNumeroCuenta', sIdioma), sIdioma),
        iAnchoCaracteres        : 16,
        oTipo                   : EnumTipoCampoAbm.texto,
        sClave                  : '${sPrefijo}NumeroCuenta',
        sEtiqueta               : ClaseIdiomas.getTexto('planNumeroCuenta', sIdioma),
        sEtiquetaGrilla         : ClaseIdiomas.getTexto('planGrillaCuenta', sIdioma),
        sGrupo                  : sGrupo,
        sHint                   : ClaseIdiomas.getTexto('planHintCuenta', sIdioma),
      ),

      ClaseCampoSubcuenta.crear(
        sClave          : '${sPrefijo}NumeroSubcuenta',
        sEtiqueta       : ClaseIdiomas.getTexto('planNumeroSubcuenta', sIdioma),
        sEtiquetaGrilla : ClaseIdiomas.getTexto('planGrillaSubcuenta', sIdioma),
        sGrupo          : sGrupo,
      ),

      ClaseCampoAbm(
        bObligatorio     : bPri,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarLongitudMinimaOpcional(sValor, ClaseIdiomas.getTexto('planNombre', sIdioma), 3, sIdioma),
        // En la grilla lateral el nombre de la cuenta va sangrado según el nivel de la cuenta: (CUE_NIVELX - 1) * 2 espacios (nivel 1 sin sangría, nivel 5 con 8). La columna se
        // fija en 48 caracteres = 40 del nombre (el ancho del campo) + 8 de la sangría máxima, así el nombre nunca se corta por la sangría.
        funcSangriaGrilla   : (Map<String, dynamic> oRegistro) {
          final int iNivel = int.tryParse((oRegistro['${sPrefijo}Nivel'] ?? '').toString()) ?? 1;
          return (iNivel > 1) ? (iNivel - 1) * 2 : 0;
        },
        iAnchoCaracteres    : 40,
        iAnchoColumnaGrilla : 48,
        oTipo               : EnumTipoCampoAbm.texto,
        sClave              : '${sPrefijo}Nombre',
        sEtiqueta           : ClaseIdiomas.getTexto('planNombre', sIdioma),
        sGrupo              : sGrupo,
        sHint               : ClaseIdiomas.getTexto('planHintNombreCuenta', sIdioma),
      ),

      ClaseCampoAbm(
        bObligatorio         : bPri,
        funcActualizarEstado : (Map<String, String> mv) => ((mv['${sPrefijo}NumeroSubcuenta'] ?? '').trim().isEmpty),
        iAnchoCaracteres     : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones         : ClaseSiNo.getListOpciones(sIdioma),
        listValores          : ClaseSiNo.listValores,
        oTipo                : EnumTipoCampoAbm.lista,
        sClave               : '${sPrefijo}Asentable',
        sEtiqueta            : ClaseIdiomas.getTexto('planAsentable', sIdioma),
        sGrupo               : sGrupo,
        sValorDefecto        : ClaseSiNo.no,
      ),

      ClaseCampoAbm(
        bEnGrilla             : false,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 1,
        oAlineacion           : EnumAlineacion.centro,
        oTipo                 : EnumTipoCampoAbm.numero,
        sClave                : '${sPrefijo}Nivel',
        sEtiqueta             : ClaseIdiomas.getTexto('planNivel', sIdioma),
        sGrupo                : sGrupo,
      ),

      ClaseCampoAbm(
        bEnGrilla             : false,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 40,
        oTipo                 : EnumTipoCampoAbm.texto,
        sClave                : '${sPrefijo}CuentaSuperiorEtiqueta',
        sEtiqueta             : ClaseIdiomas.getTexto('planCuentaSuperior', sIdioma),
        sGrupo                : sGrupo,
        sHint                 : ClaseIdiomas.getTexto('planHintCuentaSuperior', sIdioma),
      ),

      // Campo oculto: transporta el IDENTIFICADOR de la cuenta de nivel superior al backend (regla: la existencia de un registro SIEMPRE se valida por identificador, jamás por nombre).
      // Es un campo técnico: no lo escribe el usuario y no se valida (ver ClaseCapValidar.validarCampoAbm); los 10 caracteres son solo la referencia de un IDENTI INTEGER.
      ClaseCampoAbm(
        bEnGrilla             : false,
        bOculto               : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 10,
        oTipo                 : EnumTipoCampoAbm.texto,
        sClave                : '${sPrefijo}CuentaSuperiorId',
        sEtiqueta             : 'ID padre',
        sGrupo                : sGrupo,
      ),
    ];
  }      

  List<ClaseCampoAbm> crearCampos() {
    final String sIdioma = getIdioma();
    return <ClaseCampoAbm>[

      // ── Campos comunes (arriba de las pestañas) ─────────────────────────
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarEjercicio(sValor, ClaseIdiomas.getTexto('planEjercicio', sIdioma), sIdioma),
        iAnchoCaracteres : 8,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ejercicio',
        sEtiqueta        : ClaseIdiomas.getTexto('planEjercicio', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('planGrillaEjercicio', sIdioma),
        sMascara         : '9.999',
        sValorDefecto    : _iEjercicio.toString(),
      ),

      ClaseCampoAbm(
        bObligatorio      : true,
        iAnchoCaracteres  : 44,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'sucursal',
        sClaveEtiqueta    : 'sucursalEtiqueta',
        sEtiqueta         : ClaseIdiomas.getTexto('planSucursal', sIdioma),
        sTituloBuscar     : ClaseIdiomas.getTexto('planSucursal', sIdioma),
        funcBuscarAsistida: _buscarSucursales,
        sValorDefecto     : _iSucursal > 0 ? _iSucursal.toString() : '',
      ),

      // ── Pestañas ────────────────────────────────────────────────────────
      ...crearCamposGrupo('pri', 'planPrincipal'),
      ...crearCamposGrupo('alt', 'planAlternativo'),
    ];
  }

}
