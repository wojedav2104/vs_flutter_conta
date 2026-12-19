import 'package:flutter/material.dart';
import 'package:vs_conta/generales/utilitarios/formatos.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/listas.dart';
import '../../generales/varios/paises.dart';
import '../../generales/widgets/formulario_abm.dart';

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

  int _iEjercicio = DateTime.now().year;
  int _iSucursal  = 0;
  List<Map<String, dynamic>> _lstSucursalesCache = <Map<String, dynamic>>[];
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
    listCampos = crearCampos();
    await _cargarCuentas();
    if (mounted) setState(() => _bCargado = true);
  }

  Future<void> _cargarCuentas() async {
    if (_iSucursal <= 0) {
      if (mounted) setState(() => listRegistros = <Map<String, dynamic>>[]);
      return;
    }
    final List<Map<String, dynamic>> lst = await _oContaService.listarCuentas(
      ejercicio: _iEjercicio,
      sucursal: _iSucursal,
    );
    if (!mounted) return;
    setState(() => listRegistros = lst.map(_cuentaDesdeApi).toList());
  }

  Map<String, dynamic> _cuentaDesdeApi(Map<String, dynamic> o) {
    final String sAltNum  = (o['numeroCuentaAlt']    ?? '').toString().trim();
    final String sAltSub  = (o['numeroSubcuentaAlt'] ?? '').toString().trim();
    final String sAltNom  = (o['nombreAlt']          ?? '').toString();
    final String sAltEtiq = sAltNum.isEmpty ? '' : '$sAltNum - $sAltSub  $sAltNom';
    return <String, dynamic>{
      'servidor'                  : o['servidor'],
      'identificador'             : o['identificador'],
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

  Future<List<Map<String, String>>?> _buscarSucursales() async {
    if (_lstSucursalesCache.isEmpty) return null;
    return _lstSucursalesCache.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['identificador'] ?? '').toString(),
      'etiqueta' : (o['etiqueta']      ?? '').toString(),
    }).toList();
  }

  // ── Auto-cálculo de campos dependientes ─────────────────────────────────

  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) {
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

  /// Foco al salir de Sucursal → primer campo de la pestaña Principal.
  /// El paso ejercicio → sucursal lo hace el TAB natural (los campos están seguidos en listCampos y las pestañas no son focusables). NO agregar el case 'ejercicio' acá: cuando ejercicio pierde foco por un rebuild, `_alPerderFocoCampo` lo dispara y enfoca sucursal (bug de foco inicial).
  String? _siguienteFoco(String sClave, Map<String, String> mapValores) {
    if (sClave == 'sucursal') return 'priNumeroCuenta';
    return null;
  }

  String? _validarRegistro(Map<String, dynamic> oRegistro) {

    final String sIdioma = getIdioma();

    // ── Alternativo: opcional, pero si hay algún dato los 3 son obligatorios ─
    final String sAltNum  = (oRegistro['altNumeroCuenta']    ?? '').toString().trim();
    final String sAltSub  = (oRegistro['altNumeroSubcuenta'] ?? '').toString().trim();
    final String sAltNom  = (oRegistro['altNombre']          ?? '').toString().trim();
    final String sAltAsen = (oRegistro['altAsentable']       ?? '').toString().trim();
    final bool bAltTieneAlgo = sAltNum.isNotEmpty
                            || sAltSub.isNotEmpty
                            || sAltNom.isNotEmpty
                            || sAltAsen == ClaseSiNo.si;
    if (bAltTieneAlgo) {
      if (sAltNum.isEmpty || sAltNom.isEmpty) {
        return ClaseIdiomas.getTexto('planErrAltIncompleto', sIdioma);
      }
    }

    // ── Cuenta superior: debe tener ID resuelto (la búsqueda por número se hace en memoria, en _calcularPadre; al backend viaja el ID) ─
    for (final String sPrefijo in <String>['pri', 'alt']) {
      final String sCuenta = (oRegistro['${sPrefijo}NumeroCuenta']    ?? '').toString().trim();
      final String sSub    = (oRegistro['${sPrefijo}NumeroSubcuenta'] ?? '').toString().trim();
      if (sCuenta.isEmpty && sSub.isEmpty) continue;
      final int iNivel = ClaseCapValidar.contarGruposCuenta(sCuenta) + (sSub.isNotEmpty ? 1 : 0);
      final String sPadreId = (oRegistro['${sPrefijo}CuentaSuperiorId'] ?? '').toString().trim();
      if ((sSub.isNotEmpty || iNivel > 1) && sPadreId.isEmpty) {
        return ClaseIdiomas.getTexto('planErrCuentaSuperiorNoExiste', sIdioma);
      }
    }

    return null;

  }

  // ── Grabación y borrado ─────────────────────────────────────────────────

  Future<String?> _grabarCuenta(Map<String, dynamic> mapValores) async {

    final int iEjercicio = int.tryParse((mapValores['ejercicio'] ?? '').toString()) ?? 0;
    final int iSucursal  = int.tryParse((mapValores['sucursal']  ?? '').toString()) ?? 0;

    if (iEjercicio <= 0) return 'Ejercicio inválido';
    if (iSucursal  <= 0) return 'Sucursal es obligatoria';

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

    // ignore: avoid_print
    print('DEBUG _grabarCuenta: mapValores.priCuentaSuperiorId="${mapValores['priCuentaSuperiorId']}" oDatos.cuentaSuperiorId=${oDatos['cuentaSuperiorId']} oDatos.numeroCuenta="${oDatos['numeroCuenta']}" sub="${oDatos['numeroSubcuenta']}"');
    // ignore: avoid_print
    print('DEBUG listRegistros: ${listRegistros.map((Map<String, dynamic> o) => '${o['identificador']}|${o['priNumeroCuenta']}|${o['priNumeroSubcuenta']}').toList()}');
        

    final String? sError = await _oContaService.grabarCuenta(oDatos);
    if (sError == null) {
      _iEjercicio = iEjercicio;
      _iSucursal  = iSucursal;
      await _cargarCuentas();
    }
    return sError;
  }

  Future<String?> _borrarCuenta(Map<String, dynamic> oRegistro) async {
    final int iServidor      = (oRegistro['servidor']      as num?)?.toInt() ?? 0;
    final int iIdentificador = (oRegistro['identificador'] as num?)?.toInt() ?? 0;
    if (iServidor <= 0 || iIdentificador <= 0) return 'Registro sin identificador';
    final String? sError = await _oContaService.borrarCuenta(iServidor, iIdentificador);
    if (sError == null) await _cargarCuentas();
    return sError;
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
      sFocoInicial         : 'ejercicio',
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
        funcValidarAlPerderFoco : (sValor, sIdioma) => ClaseCapValidar.validarFormatoCuenta(sValor, ClaseIdiomas.getTexto('planNumeroCuenta', sIdioma), sIdioma),
        funcValidarCampo        : (sValor, sIdioma) => ClaseCapValidar.validarFormatoCuenta(sValor, ClaseIdiomas.getTexto('planNumeroCuenta', sIdioma), sIdioma),
        iAnchoCaracteres        : 16,
        oTipo                   : EnumTipoCampoAbm.texto,
        sClave                  : '${sPrefijo}NumeroCuenta',
        sEtiqueta               : ClaseIdiomas.getTexto('planNumeroCuenta', sIdioma),
        sGrupo                  : sGrupo,
        sHint                   : ClaseIdiomas.getTexto('planHintCuenta', sIdioma),
      ),

      ClaseCampoAbm(
        bCompletarCeros  : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarNumeroSubcuenta(sValor, ClaseIdiomas.getTexto('planNumeroSubcuenta', sIdioma), sIdioma),
        iAnchoCaracteres : 5,
        oAlineacion      : EnumAlineacion.izquierda,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : '${sPrefijo}NumeroSubcuenta',
        sEtiqueta        : ClaseIdiomas.getTexto('planNumeroSubcuenta', sIdioma),
        sGrupo           : sGrupo,
      ),

      ClaseCampoAbm(
        bObligatorio     : bPri,
        funcValidarCampo : (sValor, sIdioma) {
          if (sValor.trim().isEmpty) return null;  // vacío OK en alternativo
          return ClaseCapValidar.validarLongitudMinima(sValor, ClaseIdiomas.getTexto('planNombre', sIdioma), 3, sIdioma);
        },
        iAnchoCaracteres : 40,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : '${sPrefijo}Nombre',
        sEtiqueta        : ClaseIdiomas.getTexto('planNombre', sIdioma),
        sGrupo           : sGrupo,
        sHint            : ClaseIdiomas.getTexto('planHintNombreCuenta', sIdioma),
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
      ClaseCampoAbm(
        bEnGrilla             : false,
        bOculto               : true,
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 1,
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
