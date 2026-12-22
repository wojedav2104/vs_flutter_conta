import 'package:flutter/material.dart';
import 'package:vs_conta/generales/utilitarios/formatos.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/listas.dart';
import '../../generales/widgets/formulario_abm.dart';

/// Pantalla de la tabla Proveedores (ABM de múltiples registros).
///
/// Reglas propias:
///   · El borrado del backend intenta DELETE físico; si Firebird lo rechaza por
///     FK (el proveedor tiene movimientos), hace baja lógica (PRO_ESTADO='I').
///   · Localidad se elige por búsqueda asistida (ENTER).
///   · Tipo de documento se elige por combobox (lista de TIPOS_DOC_ID).
///   · Departamento es derivado de Localidad (solo lectura).
///   · Código autogenerado por trigger PROVEEDORES_BI (2 letras + secuencial).
class ClaseProveedores extends StatefulWidget {

  const ClaseProveedores({super.key, required this.oPreferencias});

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseProveedores> createState() => ClaseEstadoProveedores();
}

class ClaseEstadoProveedores extends State<ClaseProveedores> {

  List<ClaseCampoAbm>        listCampos    = <ClaseCampoAbm>[];
  List<Map<String, dynamic>> listRegistros = <Map<String, dynamic>>[];

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  List<Map<String, dynamic>> _lstLocalidadesCache = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _lstTiposDocIdCache  = <Map<String, dynamic>>[];

  bool bCargado = false;

  @override
  void initState() {
    super.initState();
    _initializeAsync();
  }

  Future<void> _initializeAsync() async {
    await Future.wait(<Future<void>>[_cargarTiposDocId(), _cargarLocalidades()]);
    if (!mounted) return;
    setState(() {
      listCampos = crearCampos();
      bCargado   = true;
    });
    await _cargarProveedores();
  }

  Future<void> _cargarTiposDocId() async {
    _lstTiposDocIdCache = await _oContaService.listarTiposDocId();
  }

  Future<void> _cargarLocalidades() async {
    _lstLocalidadesCache = await _oContaService.listarLocalidades();
  }

  Future<void> _cargarProveedores() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarProveedores();
    if (!mounted) return;
    setState(() => listRegistros = lst.map(_proveedorDesdeApi).toList());
  }

  Map<String, dynamic> _proveedorDesdeApi(Map<String, dynamic> o) => <String, dynamic>{
    ...o,
    'identificacion'     : o['numeroDocumento'],
    'tipoIdentificacion' : o['tipoDocumento'],
  };

  String _codigoTipoDocDesdeId(String sId) {
    final Map<String, dynamic> o = _lstTiposDocIdCache.firstWhere(
      (Map<String, dynamic> x) => (x['id'] ?? '').toString() == sId,
      orElse: () => <String, dynamic>{},
    );
    return (o['codigo'] ?? '').toString().trim();
  }

  String _idRucPorDefecto() {
    final Map<String, dynamic> o = _lstTiposDocIdCache.firstWhere(
      (Map<String, dynamic> x) => (x['codigo'] ?? '').toString().trim() == '8',
      orElse: () => <String, dynamic>{},
    );
    return (o['id'] ?? '').toString();
  }

  Future<List<Map<String, String>>?> _buscarLocalidades(Map<String, String> mapValores) async {
    _lstLocalidadesCache = await _oContaService.listarLocalidades();
    if (_lstLocalidadesCache.isEmpty) return null;
    return _lstLocalidadesCache.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['id']       ?? '').toString(),
      'etiqueta' : (o['etiqueta'] ?? '').toString(),
    }).toList();
  }

  Future<String?> _grabarProveedor(Map<String, dynamic> mapValores) async {
    final Map<String, dynamic> oDatos = <String, dynamic>{
      'identificador'     : (mapValores['_pk_identificador'] as int?) ?? 0,
      'codigo'            : mapValores['codigo']             ?? '',
      'nombre'            : mapValores['nombre']             ?? '',
      'direccion'         : mapValores['direccion']          ?? '',
      'telefono'          : mapValores['telefono']           ?? '',
      'celular'           : mapValores['celular']            ?? '',
      'localidad'         : int.tryParse(mapValores['localidad']          ?? '') ?? 0,
      'email'             : mapValores['email']              ?? '',
      'tipoDocumento'     : int.tryParse(mapValores['tipoIdentificacion'] ?? '') ?? 0,
      'numeroDocumento'   : mapValores['identificacion']     ?? '',
      'tipoProveedor'     : _normalizarTipoProveedor(mapValores['tipoProveedor']),
      'esServicioPublico' : mapValores['esServicioPublico']  ?? 'N',
    };
    final String? sError = await _oContaService.grabarProveedor(oDatos);
    if (sError == null) await _cargarProveedores();
    return sError;
  }

  Future<String?> _borrarProveedor(Map<String, dynamic> oRegistro) async {
    final int iServidor = (oRegistro['servidor']      as num?)?.toInt() ?? 0;
    final int iIdenti   = (oRegistro['identificador'] as num?)?.toInt() ?? 0;
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdenti, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarProveedor(iServidor, iIdenti);
    if (sError == null) await _cargarProveedores();
    return sError;
  }

  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) {
    final String sLocalidad = mapValores['localidad'] ?? '';
    if (sLocalidad.isEmpty) return <String, String>{'departamento': ''};
    final Map<String, dynamic> oLoc = _lstLocalidadesCache.firstWhere(
      (Map<String, dynamic> o) => (o['id'] ?? '').toString() == sLocalidad,
      orElse: () => <String, dynamic>{},
    );
    final String sDepa = (oLoc['departamento'] ?? '').toString();
    if (sDepa.isEmpty) return null;
    return <String, String>{'departamento': sDepa};
  }

  String _normalizarTipoProveedor(String? sValor) {
    final String s = (sValor ?? '').toString().trim();
    if (s.isEmpty) return 'L';
    return (s[0].toUpperCase() == 'E') ? 'E' : 'L';
  }

  @override
  Widget build(BuildContext oContexto) {
    if (!bCargado) {
      return Scaffold(
        appBar : AppBar(title: Text(ClaseIdiomas.getTexto('menuProveedores', getIdioma()))),
        body   : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioAbm(
      funcActualizarCampos : _actualizarCampos,
      funcAlPerderFoco     : completarIdentificacion,
      funcBorrar           : _borrarProveedor,
      funcGrabar           : _grabarProveedor,
      funcValidarRegistro  : validarRegistro,
      listCampos           : listCampos,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sTitulo              : ClaseIdiomas.getTexto('menuProveedores', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  String? validarRegistro(Map<String, dynamic> oRegistro) {
    final String sIdioma = getIdioma();
    return ClaseCapValidar.validarIdentificacion(
      (oRegistro['identificacion']     ?? '').toString(),
      _codigoTipoDocDesdeId((oRegistro['tipoIdentificacion'] ?? '').toString()),
      ClaseIdiomas.getTexto('prvIdentificacion', sIdioma),
      sIdioma,
    );
  }

  String? completarIdentificacion(String sClave, String sValor, Map<String, String> mapValores) {
    if (sClave != 'identificacion') return null;
    // Solo completa el RUC (TDI_CODIGO='8'); otros tipos se dejan como están.
    if (_codigoTipoDocDesdeId(mapValores['tipoIdentificacion'] ?? '') != '8') return null;
    return ClaseCapValidar.funcCompletarRuc(sValor);
  }

  List<ClaseCampoAbm> crearCampos() {

    final String sIdioma = getIdioma();

    final List<String> listTiposDocOpciones = _lstTiposDocIdCache
        .map((Map<String, dynamic> o) => (o['nombre'] ?? '').toString())
        .toList();
    final List<String> listTiposDocValores = _lstTiposDocIdCache
        .map((Map<String, dynamic> o) => (o['id'] ?? '').toString())
        .toList();

    return <ClaseCampoAbm>[
      // Código generado por trigger PROVEEDORES_BI (2 letras del nombre + secuencial). Read-only.
      ClaseCampoAbm(
        bSiempreDeshabilitado: true,
        iAnchoCaracteres : 6,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'codigo',
        sEtiqueta        : ClaseIdiomas.getTexto('prvCodigo', sIdioma),
      ),
      ClaseCampoAbm(
        bMayusculas      : true,
        bObligatorio     : true,
        iAnchoCaracteres : 40,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'nombre',
        sEtiqueta        : ClaseIdiomas.getTexto('prvNombre', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintNombre', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 60,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'direccion',
        sEtiqueta        : ClaseIdiomas.getTexto('prvDireccion', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintDireccion', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'telefono',
        sEtiqueta        : ClaseIdiomas.getTexto('prvTelefono', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintTelefono', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'celular',
        sEtiqueta        : ClaseIdiomas.getTexto('prvCelular', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintCelular', sIdioma),
      ),
      ClaseCampoAbm(
        bEnGrilla            : false,
        bSiempreDeshabilitado: true,
        iAnchoCaracteres     : 22,
        oTipo                : EnumTipoCampoAbm.texto,
        sClave               : 'departamento',
        sEtiqueta            : ClaseIdiomas.getTexto('empDepartamento', sIdioma),
        sHint                : ClaseIdiomas.getTexto('empHintDepartamento', sIdioma),
      ),
      ClaseCampoAbm(
        bObligatorio      : true,
        iAnchoCaracteres  : 40,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'localidad',
        sClaveEtiqueta    : 'localidadEtiqueta',
        sEtiqueta         : ClaseIdiomas.getTexto('prvLocalidad', sIdioma),
        sTituloBuscar     : ClaseIdiomas.getTexto('prvLocalidad', sIdioma),
        funcBuscarAsistida: _buscarLocalidades,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 40,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'email',
        sEtiqueta        : ClaseIdiomas.getTexto('prvEmail', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintEmail', sIdioma),
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(listTiposDocOpciones),
        listOpciones     : listTiposDocOpciones,
        listValores      : listTiposDocValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'tipoIdentificacion',
        sEtiqueta        : ClaseIdiomas.getTexto('prvTipoIdentificacion', sIdioma),
        sValorDefecto    : _idRucPorDefecto(),
      ),
      ClaseCampoAbm(
        bMayusculas      : true,
        bObligatorio     : true,
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'identificacion',
        sEtiqueta        : ClaseIdiomas.getTexto('prvIdentificacion', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintIdentificacion', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseLocalExterior.getListOpciones(sIdioma)),
        listOpciones     : ClaseLocalExterior.getListOpciones(sIdioma),
        listValores      : ClaseLocalExterior.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'tipoProveedor',
        sEtiqueta        : ClaseIdiomas.getTexto('prvTipoProveedor', sIdioma),
        sValorDefecto    : ClaseLocalExterior.local,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'esServicioPublico',
        sEtiqueta        : ClaseIdiomas.getTexto('prvEsServicioPublico', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
    ];
  }

}

