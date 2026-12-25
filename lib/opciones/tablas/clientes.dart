import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/listas.dart';
import '../../generales/widgets/formulario_abm.dart';

/// Pantalla de la tabla Clientes (ABM de múltiples registros).
///
/// Reglas propias:
///   · El borrado del backend intenta DELETE físico; si Firebird lo rechaza por FK
///     (el cliente tiene movimientos), el backend hace baja lógica (CLI_ESTADO='I').
///   · Localidad se elige por búsqueda asistida (ENTER).
///   · Tipo de documento se elige por combobox (lista fija de 8-10 valores del backend).
///   · Departamento es derivado de Localidad (solo lectura).
class ClaseClientes extends StatefulWidget {

  const ClaseClientes({super.key, required this.oPreferencias});

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseClientes> createState() => ClaseEstadoClientes();
}

class ClaseEstadoClientes extends State<ClaseClientes> {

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

  /// Carga catálogos antes de construir el formulario: el combo de tipo de
  /// documento necesita las opciones al momento de crear los campos.
  Future<void> _initializeAsync() async {
    await Future.wait(<Future<void>>[_cargarTiposDocId(), _cargarLocalidades()]);
    if (!mounted) return;
    setState(() {
      listCampos = crearCampos();
      bCargado   = true;
    });
    await _cargarClientes();
  }

  Future<void> _cargarTiposDocId() async {
    _lstTiposDocIdCache = await _oContaService.listarTiposDocId();
  }

  Future<void> _cargarLocalidades() async {
    _lstLocalidadesCache = await _oContaService.listarLocalidades();
  }

  Future<void> _cargarClientes() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarClientes();
    if (!mounted) return;
    setState(() => listRegistros = lst.map(_clienteDesdeApi).toList());
  }

  /// Transforma el JSON del backend al shape que espera el formulario.
  /// tipoIdentificacion guarda el ID (TDI_IDENTI); el combo muestra el
  /// nombre de la BD (TDI_NOMBRE) emparejado por listValores/listOpciones.
  Map<String, dynamic> _clienteDesdeApi(Map<String, dynamic> o) => <String, dynamic>{
    ...o,
    'identificacion'     : o['numeroDocumento'],
    'tipoIdentificacion' : o['tipoDocumento'],
  };

  /// Devuelve el código DNIT (TDI_CODIGO: '8'=RUC, '1'=Cédula paraguaya, etc.)
  /// a partir del ID (TDI_IDENTI). '' si el ID no está en el cache.
  String _codigoTipoDocDesdeId(String sId) {
    final Map<String, dynamic> o = _lstTiposDocIdCache.firstWhere(
      (Map<String, dynamic> x) => (x['id'] ?? '').toString() == sId,
      orElse: () => <String, dynamic>{},
    );
    return (o['codigo'] ?? '').toString().trim();
  }

  /// ID del RUC (TDI_CODIGO='8') en el cache actual; '' si no se encontró.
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

  Future<String?> _grabarCliente(Map<String, dynamic> mapValores) async {
    final Map<String, dynamic> oDatos = <String, dynamic>{
      'identificador'   : (mapValores['_pk_identificador'] as int?) ?? 0,
      'codigo'          : mapValores['codigo']             ?? '',
      'nombre'          : mapValores['nombre']             ?? '',
      'direccion'       : mapValores['direccion']          ?? '',
      'telefono'        : mapValores['telefono']           ?? '',
      'celular'         : mapValores['celular']            ?? '',
      'localidad'       : int.tryParse(mapValores['localidad']          ?? '') ?? 0,
      'email'           : mapValores['email']              ?? '',
      'tipoDocumento'   : int.tryParse(mapValores['tipoIdentificacion'] ?? '') ?? 0,
      'numeroDocumento' : mapValores['identificacion']     ?? '',
      'tipoCliente'     : mapValores['tipoCliente']        ?? 'L',
      'esDiplomatico'   : mapValores['esDiplomatico']      ?? 'N',
    };
    final String? sError = await _oContaService.grabarCliente(oDatos);
    if (sError == null) await _cargarClientes();
    return sError;
  }

  Future<String?> _borrarCliente(Map<String, dynamic> oRegistro) async {
    final int iServidor = (oRegistro['servidor']      as num?)?.toInt() ?? 0;
    final int iIdenti   = (oRegistro['identificador'] as num?)?.toInt() ?? 0;
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdenti, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarCliente(iServidor, iIdenti);
    if (sError == null) await _cargarClientes();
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

  @override
  Widget build(BuildContext oContexto) {
    if (!bCargado) {
      return Scaffold(
        appBar : AppBar(title: Text(ClaseIdiomas.getTexto('menuClientes', getIdioma()))),
        body   : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioAbm(
      funcActualizarCampos : _actualizarCampos,
      funcAlPerderFoco     : completarIdentificacion,
      funcBorrar           : _borrarCliente,
      funcGrabar           : _grabarCliente,
      funcValidarRegistro  : validarRegistro,
      listCampos           : listCampos,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sTitulo              : ClaseIdiomas.getTexto('menuClientes', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  // ── Validación cruzada ──────────────────────────────────────────────────

  String? validarRegistro(Map<String, dynamic> oRegistro) {
    final String sIdioma = getIdioma();
    return ClaseCapValidar.validarIdentificacion(
      (oRegistro['identificacion']     ?? '').toString(),
      _codigoTipoDocDesdeId((oRegistro['tipoIdentificacion'] ?? '').toString()),
      ClaseIdiomas.getTexto('cliIdentificacion', sIdioma),
      sIdioma,
    );
  }

  String? completarIdentificacion(String sClave, String sValor, Map<String, String> mapValores) {
    if (sClave != 'identificacion') return null;
    // Solo completa el RUC (TDI_CODIGO='8'); otros tipos se dejan como están.
    if (_codigoTipoDocDesdeId(mapValores['tipoIdentificacion'] ?? '') != '8') return null;
    return ClaseCapValidar.funcCompletarRuc(sValor);
  }

  // ── Campos ──────────────────────────────────────────────────────────────

  List<ClaseCampoAbm> crearCampos() {

    final String sIdioma = getIdioma();

    // Opciones y valores del combo de tipo de documento, en el orden que vienen del backend.
    final List<String> listTiposDocOpciones = _lstTiposDocIdCache
        .map((Map<String, dynamic> o) => (o['nombre'] ?? '').toString())
        .toList();
    final List<String> listTiposDocValores = _lstTiposDocIdCache
        .map((Map<String, dynamic> o) => (o['id'] ?? '').toString())
        .toList();

    return <ClaseCampoAbm>[
      // Código generado por trigger BI_CLIENTES (2 letras del nombre + secuencial). Read-only: en INSERT el backend envía '' y el trigger lo genera; en UPDATE se mantiene el actual.
      ClaseCampoAbm(
        bSiempreDeshabilitado: true,
        iAnchoCaracteres : 6,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'codigo',
        sEtiqueta        : ClaseIdiomas.getTexto('cliCodigo', sIdioma),
      ),
      ClaseCampoAbm(
        bMayusculas      : true,
        bObligatorio     : true,
        iAnchoCaracteres : 40,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'nombre',
        sEtiqueta        : ClaseIdiomas.getTexto('cliNombre', sIdioma),
        sHint            : ClaseIdiomas.getTexto('cliHintNombre', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 60,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'direccion',
        sEtiqueta        : ClaseIdiomas.getTexto('cliDireccion', sIdioma),
        sHint            : ClaseIdiomas.getTexto('cliHintDireccion', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'telefono',
        sEtiqueta        : ClaseIdiomas.getTexto('cliTelefono', sIdioma),
        sHint            : ClaseIdiomas.getTexto('cliHintTelefono', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'celular',
        sEtiqueta        : ClaseIdiomas.getTexto('cliCelular', sIdioma),
        sHint            : ClaseIdiomas.getTexto('cliHintCelular', sIdioma),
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
        sEtiqueta         : ClaseIdiomas.getTexto('cliLocalidad', sIdioma),
        sTituloBuscar     : ClaseIdiomas.getTexto('cliLocalidad', sIdioma),
        funcBuscarAsistida: _buscarLocalidades,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 40,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'email',
        sEtiqueta        : ClaseIdiomas.getTexto('cliEmail', sIdioma),
        sHint            : ClaseIdiomas.getTexto('cliHintEmail', sIdioma),
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(listTiposDocOpciones),
        listOpciones     : listTiposDocOpciones,
        listValores      : listTiposDocValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'tipoIdentificacion',
        sEtiqueta        : ClaseIdiomas.getTexto('cliTipoIdentificacion', sIdioma),
        sValorDefecto    : _idRucPorDefecto(),
      ),
      ClaseCampoAbm(
        bMayusculas      : true,
        bObligatorio     : true,
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'identificacion',
        sEtiqueta        : ClaseIdiomas.getTexto('cliIdentificacion', sIdioma),
        sHint            : ClaseIdiomas.getTexto('cliHintIdentificacion', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseLocalExterior.getListOpciones(sIdioma)),
        listOpciones     : ClaseLocalExterior.getListOpciones(sIdioma),
        listValores      : ClaseLocalExterior.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'tipoCliente',
        sEtiqueta        : ClaseIdiomas.getTexto('cliTipoCliente', sIdioma),
        sValorDefecto    : ClaseLocalExterior.local,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'esDiplomatico',
        sEtiqueta        : ClaseIdiomas.getTexto('cliEsDiplomatico', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('cliGrillaDiplomatico', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
    ];
  }

}
