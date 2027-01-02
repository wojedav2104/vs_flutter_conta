import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/validaciones/cap_validar.dart';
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

  Future<List<Map<String, String>>?> _buscarSucursales(Map<String, String> mapValores) async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarSucursales();
    if (lst.isEmpty) return null;
    return lst.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['identificador'] ?? '').toString(),
      'etiqueta' : (o['etiqueta']      ?? '').toString(),
    }).toList();
  }

  Future<String?> _grabarConfiguracion(Map<String, dynamic> mapValores) async {
    final Map<String, dynamic> oDatos = <String, dynamic>{
      'sucursal'                 : int.tryParse(mapValores['sucursal']                 ?? '') ?? 0,
      'horaBackup'               : mapValores['horaBackup']                            ?? '',
      'cantidadBackups'          : int.tryParse(mapValores['cantidadBackups']          ?? '') ?? 0,
      'retencionIvaPorcentaje'   : int.tryParse(mapValores['retencionIvaPorcentaje']   ?? '') ?? 0,
      'retencionRentaPorcentaje' : int.tryParse(mapValores['retencionRentaPorcentaje'] ?? '') ?? 0,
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
        iAnchoEtiqueta    : 33,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'sucursal',
        sClaveEtiqueta    : 'sucursalEtiqueta',
        sEtiqueta         : ClaseIdiomas.getTexto('cfgSucursal', sIdioma),
        sGrupo            : 'cfgGrupoEmpresa',
        sTituloBuscar     : ClaseIdiomas.getTexto('cfgSucursal', sIdioma),
        funcBuscarAsistida: _buscarSucursales,
      ),
      // Porcentajes de retención: son el valor por defecto de los campos «Retención I.V.A. %» y «Retención Renta %» de Retenciones a Clientes
      // y Retenciones a Proveedores (ClaseConfiguracionComun.getPorcentajesRetencion). El rango 0..100 es el del dominio D_PORCENTAJE_1.
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarRangoEntero(sValor, ClaseIdiomas.getTexto('cfgRetencionIva', sIdioma), 0, 100, sIdioma),
        iAnchoCaracteres : 3,
        iAnchoEtiqueta   : 33,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'retencionIvaPorcentaje',
        sEtiqueta        : ClaseIdiomas.getTexto('cfgRetencionIva', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('cfgGrillaRetencionIva', sIdioma),
        sGrupo           : 'cfgGrupoEmpresa',
        sMascara         : '999',
        sValorDefecto    : '30',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarRangoEntero(sValor, ClaseIdiomas.getTexto('cfgRetencionRenta', sIdioma), 0, 100, sIdioma),
        iAnchoCaracteres : 3,
        iAnchoEtiqueta   : 33,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'retencionRentaPorcentaje',
        sEtiqueta        : ClaseIdiomas.getTexto('cfgRetencionRenta', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('cfgGrillaRetencionRenta', sIdioma),
        sGrupo           : 'cfgGrupoEmpresa',
        sMascara         : '999',
        sValorDefecto    : '10',
      ),
      // ── Grupo 2: Backups ─────────────────────────────────────────────
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres :  5,
        iAnchoEtiqueta   : 40,
        oTipo            : EnumTipoCampoAbm.hora,
        sClave           : 'horaBackup',
        sEtiqueta        : ClaseIdiomas.getTexto('cfgCrearBackup', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('cfgGrillaHoraBackup', sIdioma),
        sGrupo           : 'cfgGrupoBackups',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres :  3,
        iAnchoEtiqueta   : 40,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'cantidadBackups',
        sEtiqueta        : ClaseIdiomas.getTexto('cfgCantidadBackups', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('cfgGrillaCantidadBackups', sIdioma),
        sGrupo           : 'cfgGrupoBackups',
        sMascara         : '999',
      ),
    ];
  }

}
