import 'package:flutter/material.dart';
import 'package:vs_conta/generales/validaciones/cap_validar.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/proveedores_asistido.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/varios/timbrados_comun.dart';
import '../../generales/widgets/formulario_abm.dart';

/// Pantalla de la tabla Timbrados de Proveedores (ABM multi-registro).
///
/// Reglas propias:
///   · Cada timbrado pertenece a un proveedor (TIM_IDEPRO, búsqueda asistida).
///   · FechaFin es nullable; si MEDGEN=7 (Documentos Electrónicos), debe quedar vacía.
///   · Al menos un flag de afectación debe estar en "Sí".
///   · No tiene "Último Documento" (el correlativo lo mantiene el proveedor).
///   · Borrado físico con fallback a baja lógica (TIM_ESTADO='I').
class ClaseTimbradosProveedores extends StatefulWidget {

  const ClaseTimbradosProveedores({super.key, required this.oPreferencias});

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseTimbradosProveedores> createState() => ClaseEstadoTimbradosProveedores();
}

class ClaseEstadoTimbradosProveedores extends State<ClaseTimbradosProveedores> {

  late final List<ClaseCampoAbm>        listCampos;
  late       List<Map<String, dynamic>> listRegistros;

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  /// Proveedores del servidor y alta rápida de un proveedor desde la búsqueda asistida del campo Proveedor (botón Agregar).
  late final ClaseProveedoresAsistido _oProveedores = ClaseProveedoresAsistido(
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  @override
  void initState() {
    super.initState();
    listCampos    = crearCampos();
    listRegistros = <Map<String, dynamic>>[];
    _oProveedores.cargar();
    _cargarTimbrados();
  }

  Future<void> _cargarTimbrados() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarTimbradosProveedores();
    if (!mounted) return;
    setState(() => listRegistros = lst);
  }

  /// Opciones del Proveedor: todos los proveedores de la caché; el identificador (TIM_IDEPRO) viaja como id y lo que se ve es 'Código - Nombre' (PRO_CNPROV). Sin proveedores
  /// devuelve la lista vacía (no null): la ventana abre igual para poder dar de alta uno con el botón Agregar (ver _agregarProveedor).
  Future<List<Map<String, String>>?> _buscarProveedores(Map<String, String> mapValores) =>
      _oProveedores.buscarProveedores(mapValores, sClaveId: 'identificador');

  /// Alta rápida de un Proveedor desde la búsqueda asistida del campo Proveedor (botón Agregar): la ventana genérica (funcMostrarAltaRapidaAsistida) con los mismos campos, reglas y
  /// validaciones que la pantalla Proveedores (ClaseProveedoresComun, vía ClaseProveedoresAsistido). Devuelve la opción {id: identificador, etiqueta: 'Código - Nombre'} del proveedor
  /// grabado, que el campo elige como si viniera de la lista.
  Future<Map<String, String>?> _agregarProveedor(Map<String, String> mapValores) =>
      _oProveedores.agregarProveedor(context, sClaveId: 'identificador');

  Future<String?> _grabarTimbrado(Map<String, dynamic> mapValores) async {
    final Map<String, dynamic> oDatos = <String, dynamic>{
      'identificador'     : (mapValores['_pk_identificador'] as int?) ?? 0,
      'proveedor'         : int.tryParse(mapValores['proveedor']       ?? '') ?? 0,
      'numero'            : mapValores['numero']            ?? '',
      'fechaInicio'       : mapValores['fechaInicio']       ?? '',
      'fechaFin'          : mapValores['fechaFin']          ?? '',
      'medioGeneracion'   : int.tryParse(mapValores['medioGeneracion'] ?? '') ?? 0,
      'afectaAutofactura' : mapValores['afectaAutofactura'] ?? 'N',
      'afectaFactura'     : mapValores['afectaFactura']     ?? 'N',
      'afectaNotaCredito' : mapValores['afectaNotaCredito'] ?? 'N',
      'afectaNotaDebito'  : mapValores['afectaNotaDebito']  ?? 'N',
      'afectaNotaRemision': mapValores['afectaNotaRemision']?? 'N',
      'afectaRetencion'   : mapValores['afectaRetencion']   ?? 'N',
    };
    final String? sError = await _oContaService.grabarTimbradoProveedor(oDatos);
    if (sError == null) await _cargarTimbrados();
    return sError;
  }

  Future<String?> _borrarTimbrado(Map<String, dynamic> oRegistro) async {
    final int iServidor = (oRegistro['servidor']      as num?)?.toInt() ?? 0;
    final int iIdenti   = (oRegistro['identificador'] as num?)?.toInt() ?? 0;
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdenti, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarTimbradoProveedor(iServidor, iIdenti);
    if (sError == null) await _cargarTimbrados();
    return sError;
  }

  @override
  Widget build(BuildContext oContexto) {
    return ClaseFormularioAbm(
      funcBorrar           : _borrarTimbrado,
      funcGrabar           : _grabarTimbrado,
      funcValidarRegistro  : validarRegistro,
      listCampos           : listCampos,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sTitulo              : ClaseIdiomas.getTexto('menuTimbradosProveedores', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  /// Validación cruzada del registro completo (las reglas comunes viven en ClaseTimbradosComun y ClaseCapValidar).
  String? validarRegistro(Map<String, dynamic> oRegistro) {
    final String sIdioma = getIdioma();

    // 1. Proveedor obligatorio.
    final String? sErrorProveedor = ClaseCapValidar.validarObligatorio(
      (oRegistro['proveedor'] ?? '').toString(),
      ClaseIdiomas.getTexto('timProveedor', sIdioma),
      sIdioma,
    );
    if (sErrorProveedor != null) return sErrorProveedor;

    // 2. Reglas comunes: afectación, Fecha de Fin electrónica y vigencia.
    return ClaseTimbradosComun.validarRegistro(oRegistro, sIdioma);
  }

  List<ClaseCampoAbm> crearCampos() {

    final String sIdioma = getIdioma();

    return <ClaseCampoAbm>[
      // 1. Proveedor (búsqueda asistida; con el botón Agregar se da de alta un proveedor sin salir de esta pantalla).
      ClaseCampoAbm(
        bObligatorio       : true,
        funcAgregarAsistida: _agregarProveedor,
        funcBuscarAsistida : _buscarProveedores,
        iAnchoCaracteres   : 40,
        oTipo              : EnumTipoCampoAbm.texto,
        sClave             : 'proveedor',
        sClaveEtiqueta     : 'proveedorEtiqueta',
        sEtiqueta          : ClaseIdiomas.getTexto('timProveedor', sIdioma),
        sEtiquetaAgregar   : ClaseIdiomas.getTexto('catAgregarProveedor', sIdioma),
        sTituloBuscar      : ClaseIdiomas.getTexto('timProveedor', sIdioma),
      ),
      // 2-11. Número, fechas, medio de generación y afectaciones: el mismo juego que comparten esta pantalla y el alta rápida desde Archivo Compras.
      ...ClaseTimbradosComun.crearCamposProveedor(sIdioma),
    ];
  }

}
