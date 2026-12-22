import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/widgets/formulario_abm.dart';


/// Pantalla de la tabla Sucursales (multi-registro).
///
/// Reglas propias:
///   · El campo 'departamento' es derivado de 'localidad' y es de solo lectura.
///   · La PK compuesta (servidor, identificador) viaja en el registro; formulario_abm la inyecta
///     como '_pk_servidor' y '_pk_identificador' al llamar a funcGrabar.
class ClaseSucursales extends StatefulWidget {

  const ClaseSucursales({super.key, required this.oPreferencias});

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseSucursales> createState() => ClaseEstadoSucursales();
}

class ClaseEstadoSucursales extends State<ClaseSucursales> {

  late final List<ClaseCampoAbm>        listCampos;
  late       List<Map<String, dynamic>> listRegistros;

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  List<Map<String, dynamic>> _lstLocalidadesCache = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    listCampos    = crearCampos();
    listRegistros = <Map<String, dynamic>>[];
    _cargarSucursales();
    _cargarLocalidades();
  }

  Future<void> _cargarSucursales() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarSucursales();
    if (!mounted) return;
    setState(() => listRegistros = List<Map<String, dynamic>>.from(lst));
  }

  Future<void> _cargarLocalidades() async {
    _lstLocalidadesCache = await _oContaService.listarLocalidades();
  }

  Future<String?> _grabarSucursal(Map<String, dynamic> mapValores) async {
    final Map<String, dynamic> oDatos = <String, dynamic>{
      'identificador' : (mapValores['_pk_identificador'] as int?) ?? 0,
      'codigo'        : mapValores['codigo']    ?? '',
      'nombre'        : mapValores['nombre']    ?? '',
      'direccion'     : mapValores['direccion'] ?? '',
      'telefono'      : mapValores['telefono']  ?? '',
      'localidad'     : int.tryParse(mapValores['localidad'] ?? '') ?? 0,
    };
    final String? sError = await _oContaService.grabarSucursal(oDatos);
    if (sError == null) await _cargarSucursales();
    return sError;
  }

  Future<String?> _borrarSucursal(Map<String, dynamic> oRegistro) async {
    final int iServidor      = (oRegistro['servidor']      as num?)?.toInt() ?? 0;
    final int iIdentificador = (oRegistro['identificador'] as num?)?.toInt() ?? 0;
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdentificador, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarSucursal(iServidor, iIdentificador);
    if (sError == null) await _cargarSucursales();
    return sError;
  }

  Future<List<Map<String, String>>?> _buscarLocalidades(Map<String, String> mapValores) async {
    _lstLocalidadesCache = await _oContaService.listarLocalidades();
    if (_lstLocalidadesCache.isEmpty) return null;
    return _lstLocalidadesCache.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['id']       ?? '').toString(),
      'etiqueta' : (o['etiqueta'] ?? '').toString(),
    }).toList();
  }

  /// Auto-actualiza 'departamento' a partir de 'localidad'. Devuelve null si no hay nada que cambiar.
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
    return ClaseFormularioAbm(
      funcActualizarCampos : _actualizarCampos,
      funcBorrar           : _borrarSucursal,
      funcGrabar           : _grabarSucursal,
      listCampos           : listCampos,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sTitulo              : ClaseIdiomas.getTexto('menuSucursales', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

    List<ClaseCampoAbm> crearCampos() {
    final String sIdioma = getIdioma();
    return <ClaseCampoAbm>[
      ClaseCampoAbm(
        bMayusculas      : true,
        bObligatorio     : true,
        iAnchoCaracteres : 4,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'codigo',
        sEtiqueta        : ClaseIdiomas.getTexto('sucCodigo', sIdioma),
        sHint            : ClaseIdiomas.getTexto('sucHintCodigo', sIdioma),
      ),
      ClaseCampoAbm(
        bMayusculas      : true,
        bObligatorio     : true,
        iAnchoCaracteres : 40,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'nombre',
        sEtiqueta        : ClaseIdiomas.getTexto('sucNombre', sIdioma),
        sHint            : ClaseIdiomas.getTexto('sucHintNombre', sIdioma),
      ),
      ClaseCampoAbm(
        bEnGrilla            : true,
        bSiempreDeshabilitado: true,
        iAnchoCaracteres     : 22,
        oTipo                : EnumTipoCampoAbm.texto,
        sClave               : 'departamento',
        sEtiqueta            : ClaseIdiomas.getTexto('sucDepartamento', sIdioma),
        sHint                : ClaseIdiomas.getTexto('catHintDepartamento', sIdioma),
      ),
      ClaseCampoAbm(
        bObligatorio      : true,
        iAnchoCaracteres  : 40,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'localidad',
        sClaveEtiqueta    : 'localidadEtiqueta',
        sEtiqueta         : ClaseIdiomas.getTexto('sucLocalidad', sIdioma),
        sTituloBuscar     : ClaseIdiomas.getTexto('sucLocalidad', sIdioma),
        funcBuscarAsistida: _buscarLocalidades,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 60,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'direccion',
        sEtiqueta        : ClaseIdiomas.getTexto('sucDireccion', sIdioma),
        sHint            : ClaseIdiomas.getTexto('sucHintDireccion', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'telefono',
        sEtiqueta        : ClaseIdiomas.getTexto('sucTelefono', sIdioma),
        sHint            : ClaseIdiomas.getTexto('sucHintTelefono', sIdioma),
      ),
    ];
  }
  
}

