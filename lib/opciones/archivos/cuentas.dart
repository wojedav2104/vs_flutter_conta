import 'package:flutter/material.dart';
import 'package:vs_conta/generales/utilitarios/formatos.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/temas/espacios.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/listas.dart';
import '../../generales/varios/paises.dart';
import '../../generales/widgets/formulario_abm.dart';

import '../../opciones/tablas/empresa.dart';


/// Pantalla del Plan de Cuentas (ABM de múltiples registros con pestañas).
///
/// Filtros arriba (Ejercicio + Sucursal) fuera del formulario ABM. Dos grupos por pestaña: "Principal" y "Alternativo"; cada uno con su propio árbol (padre + nivel) independiente.
/// Campos por grupo: numeroCuenta, numeroSubcuenta, nombre (único), asentable (forzado 'S' si hay subcuenta), nivel (solo lectura, calculado), cuentaSuperior (solo lectura, calculado).
/// El backend recalcula nivel y cuentaSuperior al grabar; el frontend los muestra precalculados a partir de la lista actual.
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

  late final List<ClaseCampoAbm>        listCampos;
  late       List<Map<String, dynamic>> listRegistros;

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  int _iEjercicio = DateTime.now().year;
  int _iSucursal = 0;
  List<Map<String, dynamic>> _lstSucursalesCache = <Map<String, dynamic>>[];
  bool _bCargado = false;

  final TextEditingController _ctrlEjercicio = TextEditingController();

  @override
  void initState() {
    super.initState();
    listCampos = crearCampos();
    listRegistros = <Map<String, dynamic>>[];
    _ctrlEjercicio.text = _iEjercicio.toString();
    _initializeAsync();
  }

  @override
  void dispose() {
    _ctrlEjercicio.dispose();
    super.dispose();
  }

  Future<void> _initializeAsync() async {
    _lstSucursalesCache = await _oContaService.listarSucursales();
    if (_lstSucursalesCache.isNotEmpty && _iSucursal == 0) {
      _iSucursal = (_lstSucursalesCache.first['identificador'] as int?) ?? 0;
    }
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
    final String sAltNum = (o['numeroCuentaAlt'] ?? '').toString().trim();
    final String sAltSub = (o['numeroSubcuentaAlt'] ?? '').toString().trim();
    final String sAltNom = (o['nombreAlt'] ?? '').toString();
    final String sAltEtiq = sAltNum.isEmpty ? '' : '$sAltNum - $sAltSub  $sAltNom';
    return <String, dynamic>{
      'servidor'                       : o['servidor'],
      'identificador'                  : o['identificador'],
      'ejercicio'                      : (o['ejercicio'] ?? '').toString(),
      'sucursal'                       : (o['sucursal'] ?? '').toString(),
      'priNumeroCuenta'                : (o['numeroCuenta'] ?? '').toString(),
      'priNumeroSubcuenta'             : (o['numeroSubcuenta'] ?? '').toString(),
      'priNombre'                      : (o['nombre'] ?? '').toString(),
      'priAsentable'                   : (o['asentable'] ?? 'N').toString(),
      'priNivel'                       : (o['nivel'] ?? '').toString(),
      'priCuentaSuperior'              : (o['cuentaSuperior'] ?? '').toString(),
      'priCuentaSuperiorEtiqueta'      : (o['cuentaSuperiorEtiqueta'] ?? '').toString(),
      'priEtiquetaCuenta'              : (o['etiquetaCuenta'] ?? '').toString(),
      'altNumeroCuenta'                : sAltNum,
      'altNumeroSubcuenta'             : sAltSub,
      'altNombre'                      : sAltNom,
      'altAsentable'                   : (o['asentableAlt'] ?? '').toString(),
      'altNivel'                       : (o['nivelAlt'] ?? '').toString(),
      'altCuentaSuperior'              : (o['cuentaSuperiorAlt'] ?? '').toString(),
      'altCuentaSuperiorEtiqueta'      : (o['cuentaSuperiorAltEtiqueta'] ?? '').toString(),
      'altEtiquetaCuenta'              : sAltEtiq,
    };
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  // ── Filtros (ejercicio + sucursal) ──────────────────────────────────────

  Widget _construirFiltros(BuildContext oContexto) {
    final String sIdioma = getIdioma();
    return Container(
      padding : const EdgeInsets.symmetric(
        horizontal : ClaseGenEspacios.dEspacio16,
        vertical   : ClaseGenEspacios.dEspacio08,
      ),
      child : Row(
        children: <Widget>[
          SizedBox(
            width: 120,
            child: TextField(
              controller: _ctrlEjercicio,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                isDense: true,
                labelText: ClaseIdiomas.getTexto('planEjercicio', sIdioma),
                border: const OutlineInputBorder(),
              ),
              onChanged: (String s) {
                final int? iVal = int.tryParse(s.trim());
                if (iVal != null && iVal >= 2020 && iVal <= DateTime.now().year) _iEjercicio = iVal;
              },
              onSubmitted: (_) => _cargarCuentas(),
            ),
          ),
          const SizedBox(width: ClaseGenEspacios.dEspacio16),
          SizedBox(
            width: 300,
            child: DropdownButtonFormField<int>(
              key: ValueKey<int>(_iSucursal),
              initialValue: _lstSucursalesCache.any((Map<String, dynamic> o) => (o['identificador'] as int?) == _iSucursal) ? _iSucursal : null,
              isExpanded: true,
              isDense: true,
              decoration: InputDecoration(
                isDense: true,
                labelText: ClaseIdiomas.getTexto('planSucursal', sIdioma),
                border: const OutlineInputBorder(),
              ),
              items: <DropdownMenuItem<int>>[
                for (final Map<String, dynamic> o in _lstSucursalesCache)
                  DropdownMenuItem<int>(
                    value: o['identificador'] as int,
                    child: Text((o['etiqueta'] ?? '').toString()),
                  ),
              ],
              onChanged: (int? iVal) {
                if (iVal == null) return;
                setState(() => _iSucursal = iVal);
                _cargarCuentas();
              },
            ),
          ),
        ],
      ),
    );
  }

  // ── Auto-cálculo de nivel y cuentaSuperior ──────────────────────────────

  /// Para cada grupo (pri y alt), recalcula:
  ///   · nivel (grupos de numeroCuenta + 1 si hay subcuenta)
  ///   · asentable = 'S' si hay subcuenta (forzado)
  ///   · cuentaSuperiorEtiqueta (búsqueda en la lista actual, mismo algoritmo que el backend)
  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) {
    final Map<String, String> mapActualizaciones = <String, String>{};
    for (final String sPrefijo in <String>['pri', 'alt']) {
      final String sCuenta = (mapValores['${sPrefijo}NumeroCuenta'] ?? '').trim();
      final String sSub    = (mapValores['${sPrefijo}NumeroSubcuenta'] ?? '').trim();
      if (!ClaseCapValidar.esFormatoCuenta(sCuenta)) continue;
      final int iGrupos = ClaseCapValidar.contarGruposCuenta(sCuenta);
      final int iNivel  = iGrupos + (sSub.isNotEmpty ? 1 : 0);
      mapActualizaciones['${sPrefijo}Nivel'] = iNivel.toString();
      if (sSub.isNotEmpty) mapActualizaciones['${sPrefijo}Asentable'] = ClaseSiNo.si;
      mapActualizaciones['${sPrefijo}CuentaSuperiorEtiqueta'] = _calcularEtiquetaPadre(sCuenta, sSub, sPrefijo == 'pri');
    }
    return mapActualizaciones.isEmpty ? null : mapActualizaciones;
  }

  /// Calcula la etiqueta visible de la cuenta padre. Mismo algoritmo que el backend:
  ///   · Si es subcuenta: padre = fila con mismo numeroCuenta y numsSub=''.
  ///   · Si es cuenta de nivel > 1: padre = la primera no asentable con nivel menor y numero < nuevo (el máximo menor, o sea la más cercana hacia atrás).
  /// Devuelve '' si no hay padre (cuenta raíz o huérfana).
  String _calcularEtiquetaPadre(String sCuenta, String sSub, bool bPrincipal) {
    final String sPrefNum  = bPrincipal ? 'priNumeroCuenta'          : 'altNumeroCuenta';
    final String sPrefSub  = bPrincipal ? 'priNumeroSubcuenta'       : 'altNumeroSubcuenta';
    final String sPrefEtiq = bPrincipal ? 'priEtiquetaCuenta'        : 'altEtiquetaCuenta';
    final String sPrefAsen = bPrincipal ? 'priAsentable'             : 'altAsentable';
    final String sPrefNiv  = bPrincipal ? 'priNivel'                 : 'altNivel';

    if (sSub.isNotEmpty) {
      for (final Map<String, dynamic> o in listRegistros) {
        final String sN = (o[sPrefNum] ?? '').toString().trim();
        final String sS = (o[sPrefSub] ?? '').toString().trim();
        if (sN == sCuenta && sS.isEmpty) return (o[sPrefEtiq] ?? '').toString();
      }
      return '';
    }

    final int iGrupos = ClaseCapValidar.contarGruposCuenta(sCuenta);
    if (iGrupos <= 1) return '';

    String sPadre = '';
    for (final Map<String, dynamic> o in listRegistros) {
      final String sN = (o[sPrefNum] ?? '').toString().trim();
      final String sS = (o[sPrefSub] ?? '').toString().trim();
      final String sA = (o[sPrefAsen] ?? '').toString().trim();
      final int iNiv  = int.tryParse((o[sPrefNiv] ?? '').toString()) ?? 0;
      if (sS.isEmpty && sA == ClaseSiNo.no && iNiv < iGrupos && sN.compareTo(sCuenta) < 0) {
        if (sN.compareTo(sPadre) > 0) sPadre = sN;
      }
    }
    if (sPadre.isEmpty) return '';
    for (final Map<String, dynamic> o in listRegistros) {
      final String sN = (o[sPrefNum] ?? '').toString().trim();
      final String sS = (o[sPrefSub] ?? '').toString().trim();
      if (sN == sPadre && sS.isEmpty) return (o[sPrefEtiq] ?? '').toString();
    }
    return '';
  }

  // ── Validación de registro completo ─────────────────────────────────────

  String? _validarRegistro(Map<String, dynamic> oRegistro) {
    for (final String sPrefijo in <String>['pri', 'alt']) {
      final String sCuenta = (oRegistro['${sPrefijo}NumeroCuenta'] ?? '').toString().trim();
      final String sSub    = (oRegistro['${sPrefijo}NumeroSubcuenta'] ?? '').toString().trim();
      final String sEtiqPadre = (oRegistro['${sPrefijo}CuentaSuperiorEtiqueta'] ?? '').toString().trim();
      if (sCuenta.isEmpty) continue;  // grupo alternativo vacío es válido
      final int iNivel = ClaseCapValidar.contarGruposCuenta(sCuenta) + (sSub.isNotEmpty ? 1 : 0);
      if (sSub.isEmpty && iNivel > 1 && sEtiqPadre.isEmpty) {
        return 'No se encontró cuenta de nivel superior para $sCuenta';
      }
      if (sSub.isNotEmpty) {
        final bool bExisteCuentaPadre = listRegistros.any((Map<String, dynamic> o) {
          final String sN = (o['${sPrefijo}NumeroCuenta'] ?? '').toString().trim();
          final String sS = (o['${sPrefijo}NumeroSubcuenta'] ?? '').toString().trim();
          return sN == sCuenta && sS.isEmpty;
        });
        if (!bExisteCuentaPadre) return 'Primero cree la cuenta (subcuenta vacía) antes de agregar subcuentas';
      }
    }
    return null;
  }

  // ── Grabación y borrado ─────────────────────────────────────────────────

  Future<String?> _grabarCuenta(Map<String, dynamic> mapValores) async {
    final int iIdentificador = (mapValores['_pk_identificador'] as int?) ?? 0;
    final String sPriSub = (mapValores['priNumeroSubcuenta'] ?? '').toString().trim();
    final String sAltSub = (mapValores['altNumeroSubcuenta'] ?? '').toString().trim();
    final String sPriAsent = sPriSub.isNotEmpty ? ClaseSiNo.si : (mapValores['priAsentable'] ?? ClaseSiNo.no).toString();
    final String sAltAsent = (mapValores['altNumeroCuenta'] ?? '').toString().trim().isEmpty ? '' : (sAltSub.isNotEmpty ? ClaseSiNo.si : (mapValores['altAsentable'] ?? ClaseSiNo.no).toString());

    final Map<String, dynamic> oDatos = <String, dynamic>{
      'identificador'      : iIdentificador,
      'ejercicio'          : _iEjercicio,
      'sucursal'           : _iSucursal,
      'numeroCuenta'       : (mapValores['priNumeroCuenta'] ?? '').toString(),
      'numeroSubcuenta'    : sPriSub,
      'nombre'             : (mapValores['priNombre'] ?? '').toString(),
      'asentable'          : sPriAsent,
      'numeroCuentaAlt'    : (mapValores['altNumeroCuenta'] ?? '').toString(),
      'numeroSubcuentaAlt' : sAltSub,
      'nombreAlt'          : (mapValores['altNombre'] ?? '').toString(),
      'asentableAlt'       : sAltAsent,
    };
    final String? sError = await _oContaService.grabarCuenta(oDatos);
    if (sError == null) await _cargarCuentas();
    return sError;
  }

  Future<String?> _borrarCuenta(Map<String, dynamic> oRegistro) async {
    final int iServidor      = (oRegistro['servidor'] as int?) ?? 0;
    final int iIdentificador = (oRegistro['identificador'] as int?) ?? 0;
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
      funcValidarRegistro  : _validarRegistro,
      listCampos           : listCampos,
      listRegistros        : listRegistros,
      oHeader              : _construirFiltros(oContexto),
      oPreferencias        : widget.oPreferencias,
      sTitulo              : ClaseIdiomas.getTexto('menuPlanCuentas', getIdioma()),
    );
  }

  // ── Creación de campos ──────────────────────────────────────────────────

  List<ClaseCampoAbm> crearCamposGrupo(String sPrefijo, String sGrupo) {
    final String sIdioma = getIdioma();
    return <ClaseCampoAbm>[

      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarFormatoCuenta(sValor, ClaseIdiomas.getTexto('planNumeroCuenta', sIdioma), sIdioma),
        iAnchoCaracteres : 16,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : '${sPrefijo}NumeroCuenta',
        sEtiqueta        : ClaseIdiomas.getTexto('planNumeroCuenta', sIdioma),
        sGrupo           : sGrupo,
        sHint            : ClaseIdiomas.getTexto('planHintCuenta', sIdioma),
      ),

      ClaseCampoAbm(
        bCompletarCeros  : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarNumeroSubcuenta(sValor, ClaseIdiomas.getTexto('planNumeroSubcuenta', sIdioma), sIdioma),
        iAnchoCaracteres : 5,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : '${sPrefijo}NumeroSubcuenta',
        sEtiqueta        : ClaseIdiomas.getTexto('planNumeroSubcuenta', sIdioma),
        sGrupo           : sGrupo,
      ),

      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarLongitudMinima(sValor, ClaseIdiomas.getTexto('planNombre', sIdioma), 3, sIdioma),
        iAnchoCaracteres : 40,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : '${sPrefijo}Nombre',
        sEtiqueta        : ClaseIdiomas.getTexto('planNombre', sIdioma),
        sGrupo           : sGrupo,
        sHint            : ClaseIdiomas.getTexto('planHintNombreCuenta', sIdioma),
      ),

      ClaseCampoAbm(
        bObligatorio         : true,
        funcActualizarEstado : (mapValores) => ((mapValores['${sPrefijo}NumeroSubcuenta'] ?? '').trim().isEmpty),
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
    ];
  }

  List<ClaseCampoAbm> crearCampos() {
    return <ClaseCampoAbm>[
      ...crearCamposGrupo('pri', 'planPrincipal'),
      ...crearCamposGrupo('alt', 'planAlternativo'),
    ];
  }

}