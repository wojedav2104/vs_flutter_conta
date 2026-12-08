import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/widgets/formulario_abm.dart';


/// Pantalla de la tabla Configuración (registro único, CON_IDENTI forzado a 1 por BIU_CONFIGURACION_CON_IDENTI).
///
/// Reglas propias:
///   · Un solo registro: Agregar se deshabilita si ya hay uno.
///   · Encontrar siempre deshabilitado.
///   · La sucursal se elige por búsqueda asistida (listarSucursales).
class ClaseConfiguracion extends StatefulWidget {

  const ClaseConfiguracion({super.key, required this.oPreferencias});

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseConfiguracion> createState() => ClaseEstadoConfiguracion();

}

class ClaseEstadoConfiguracion extends State<ClaseConfiguracion> {

  late final List<ClaseCampoAbm>        listCampos;
  late       List<Map<String, dynamic>> listRegistros;

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  @override
  void initState() {
    super.initState();
    listCampos    = crearCampos();
    listRegistros = <Map<String, dynamic>>[];
    _cargarConfiguracion();
  }

  Future<void> _cargarConfiguracion() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarConfiguracion();
    if (!mounted) return;
    setState(() => listRegistros = List<Map<String, dynamic>>.from(lst));
  }

  Future<List<Map<String, String>>?> _buscarSucursales() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarSucursales();
    if (lst.isEmpty) return null;
    return lst.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['identificador'] ?? '').toString(),
      'etiqueta' : (o['etiqueta']      ?? '').toString(),
    }).toList();
  }

  Future<String?> _grabarConfiguracion(Map<String, dynamic> mapValores) async {
    final Map<String, dynamic> oDatos = <String, dynamic>{
      'sucursal'         : int.tryParse(mapValores['sucursal']         ?? '') ?? 0,
      'carpetaMarangatu' : mapValores['carpetaMarangatu'] ?? '',
      'horaBackup'       : mapValores['horaBackup']       ?? '',
      'cantidadBackups'  : int.tryParse(mapValores['cantidadBackups']  ?? '') ?? 0,
    };
    final String? sError = await _oContaService.grabarConfiguracion(oDatos);
    if (sError == null) await _cargarConfiguracion();
    return sError;
  }

  Future<String?> _borrarConfiguracion(Map<String, dynamic> _) async {
    final String? sError = await _oContaService.borrarConfiguracion();
    if (sError == null) await _cargarConfiguracion();
    return sError;
  }

  @override
  Widget build(BuildContext oContexto) {
    return ClaseFormularioAbm(
      bPermitirEncontrar   : false,
      bTablaUnSoloRegistro : true,
      funcBorrar           : _borrarConfiguracion,
      funcGrabar           : _grabarConfiguracion,
      listCampos           : listCampos,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sTitulo              : ClaseIdiomas.getTexto('menuConfiguracion', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  List<ClaseCampoAbm> crearCampos() {
    final String sIdioma = getIdioma();
    return <ClaseCampoAbm>[
      // ── Grupo 1: Empresa ─────────────────────────────────────────────
      ClaseCampoAbm(
        bObligatorio      : true,
        iAnchoCaracteres  : 47,
        iAnchoEtiqueta    : 25,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'sucursal',
        sClaveEtiqueta    : 'sucursalEtiqueta',
        sEtiqueta         : ClaseIdiomas.getTexto('cfgSucursal', sIdioma),
        sGrupo            : 'cfgGrupoEmpresa',
        sTituloBuscar     : ClaseIdiomas.getTexto('cfgSucursal', sIdioma),
        funcBuscarAsistida: _buscarSucursales,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 90,
        iAnchoEtiqueta   : 25,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'carpetaMarangatu',
        sEtiqueta        : ClaseIdiomas.getTexto('cfgCarpetaMarangatu', sIdioma),
        sGrupo           : 'cfgGrupoEmpresa',
        sHint            : ClaseIdiomas.getTexto('cfgHintCarpetaMarangatu', sIdioma),
      ),
      // ── Grupo 2: Backups ─────────────────────────────────────────────
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres :  5,
        iAnchoEtiqueta   : 40,
        oTipo            : EnumTipoCampoAbm.hora,
        sClave           : 'horaBackup',
        sEtiqueta        : ClaseIdiomas.getTexto('cfgCrearBackup', sIdioma),
        sGrupo           : 'cfgGrupoBackups',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres :  3,
        iAnchoEtiqueta   : 40,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'cantidadBackups',
        sEtiqueta        : ClaseIdiomas.getTexto('cfgCantidadBackups', sIdioma),
        sGrupo           : 'cfgGrupoBackups',
        sMascara         : '999',
      ),
    ];
  }

}
