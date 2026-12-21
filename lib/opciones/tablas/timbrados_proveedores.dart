import 'package:flutter/material.dart';
import 'package:vs_conta/generales/validaciones/cap_validar.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/varios/listas.dart';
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

  @override
  void initState() {
    super.initState();
    listCampos    = crearCampos();
    listRegistros = <Map<String, dynamic>>[];
    _cargarTimbrados();
  }

  Future<void> _cargarTimbrados() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarTimbradosProveedores();
    if (!mounted) return;
    setState(() => listRegistros = lst);
  }

  Future<List<Map<String, String>>?> _buscarProveedores(Map<String, String> mapValores) async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarProveedores();
    if (lst.isEmpty) return null;
    return lst.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['identificador'] ?? '').toString(),
      'etiqueta' : '${(o['codigo'] ?? '').toString().trim()} - ${(o['nombre'] ?? '').toString()}',
    }).toList();
  }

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
    if (iServidor <= 0 || iIdenti <= 0) return ClaseIdiomas.getTexto('timRegistroInvalido', getIdioma());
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

  /// Validación cruzada del registro completo.
  String? validarRegistro(Map<String, dynamic> oRegistro) {
    final String sIdioma = getIdioma();

    // 1. Proveedor obligatorio.
    if ((oRegistro['proveedor'] ?? '').toString().trim().isEmpty) {
      return ClaseIdiomas.getTexto('validObligatorio', sIdioma)
          .replaceAll('{0}', ClaseIdiomas.getTexto('timProveedor', sIdioma));
    }

    // 2. Al menos un flag de afectación en "Sí".
    final List<String> listAfe = <String>[
      (oRegistro['afectaAutofactura']  ?? 'N').toString(),
      (oRegistro['afectaFactura']      ?? 'N').toString(),
      (oRegistro['afectaNotaCredito']  ?? 'N').toString(),
      (oRegistro['afectaNotaDebito']   ?? 'N').toString(),
      (oRegistro['afectaNotaRemision'] ?? 'N').toString(),
      (oRegistro['afectaRetencion']    ?? 'N').toString(),
    ];
    if (listAfe.every((String s) => s != ClaseSiNo.si)) {
      return ClaseIdiomas.getTexto('timErrorSinAfectacion', sIdioma);
    }

    final String sFechaIni = (oRegistro['fechaInicio'] ?? '').toString();
    final String sFechaFin = (oRegistro['fechaFin']    ?? '').toString();
    final String sMedGen   = (oRegistro['medioGeneracion'] ?? '').toString();

    // 3. Si MEDGEN=7 (electrónico), FechaFin debe estar vacía.
    if (sMedGen == ClaseMedioGeneracion.documentosElectronicos && sFechaFin.isNotEmpty) {
      return ClaseIdiomas.getTexto('timErrorFechaFinElectronico', sIdioma);
    }

    // 4. Si ambas fechas existen, FechaFin >= FechaInicio.
    if (sFechaIni.isNotEmpty && sFechaFin.isNotEmpty) {
      final DateTime? fIni = funcParsearFecha(sFechaIni);
      final DateTime? fFin = funcParsearFecha(sFechaFin);
      if (fIni != null && fFin != null && fFin.isBefore(fIni)) {
        return ClaseIdiomas.getTexto('timErrorFechaFinAnterior', sIdioma);
      }
    }

    return null;
  }

  List<ClaseCampoAbm> crearCampos() {

    final String sIdioma = getIdioma();

    return <ClaseCampoAbm>[
      // 1. Proveedor (búsqueda asistida).
      ClaseCampoAbm(
        bObligatorio      : true,
        iAnchoCaracteres  : 40,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'proveedor',
        sClaveEtiqueta    : 'proveedorEtiqueta',
        sEtiqueta         : ClaseIdiomas.getTexto('timProveedor', sIdioma),
        sTituloBuscar     : ClaseIdiomas.getTexto('timProveedor', sIdioma),
        funcBuscarAsistida: _buscarProveedores,
      ),
      // 2. Número de Timbrado.
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarNumeroTimbrado(sValor, ClaseIdiomas.getTexto('timNumeroTimbrado', sIdioma), sIdioma),
        iAnchoCaracteres : 8,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'numero',
        sEtiqueta        : ClaseIdiomas.getTexto('timNumeroTimbrado', sIdioma),
      ),
      // 3. Fecha Inicio.
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fechaInicio',
        sEtiqueta        : ClaseIdiomas.getTexto('timFechaInicio', sIdioma),
      ),
      // 4. Fecha Fin (opcional).
      ClaseCampoAbm(
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fechaFin',
        sEtiqueta        : ClaseIdiomas.getTexto('timFechaFin', sIdioma),
      ),
      // 5. Medio de Generación.
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(ClaseMedioGeneracion.getListOpciones(sIdioma)),
        listOpciones     : ClaseMedioGeneracion.getListOpciones(sIdioma),
        listValores      : ClaseMedioGeneracion.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'medioGeneracion',
        sEtiqueta        : ClaseIdiomas.getTexto('timMedioGeneracion', sIdioma),
        sValorDefecto    : ClaseMedioGeneracion.autoImpresores,
      ),
      // 6-11. Afectaciones.
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaAutofactura',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaAutoFactura', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaFactura',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaFactura', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaNotaCredito',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaNotaCredito', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaNotaDebito',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaNotaDebito', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaNotaRemision',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaNotaRemision', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaRetencion',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaRetencion', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
    ];
  }

}
