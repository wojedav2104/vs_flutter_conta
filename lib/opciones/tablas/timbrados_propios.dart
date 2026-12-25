import 'package:flutter/material.dart';
import 'package:vs_conta/generales/validaciones/cap_validar.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/varios/listas.dart';
import '../../generales/varios/timbrados_comun.dart';
import '../../generales/widgets/formulario_abm.dart';

/// Pantalla de la tabla Timbrados Propios (ABM multi-registro).
///
/// Reglas propias:
///   · FechaFin es nullable; si MEDGEN=7 (Documentos Electrónicos), debe quedar vacía.
///   · Al menos un flag de afectación debe estar en "Sí".
///   · Borrado físico con fallback a baja lógica (TIM_ESTADO='I') vía _borrarFisicoOLogico.
class ClaseTimbradosPropios extends StatefulWidget {

  const ClaseTimbradosPropios({super.key, required this.oPreferencias});

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseTimbradosPropios> createState() => ClaseEstadoTimbradosPropios();
}

class ClaseEstadoTimbradosPropios extends State<ClaseTimbradosPropios> {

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
    final List<Map<String, dynamic>> lst = await _oContaService.listarTimbradosPropios();
    if (!mounted) return;
    setState(() => listRegistros = lst);
  }

  Future<String?> _grabarTimbrado(Map<String, dynamic> mapValores) async {
    final Map<String, dynamic> oDatos = <String, dynamic>{
      'identificador'     : (mapValores['_pk_identificador'] as int?) ?? 0,
      'numero'            : mapValores['numero']            ?? '',
      'fechaInicio'       : mapValores['fechaInicio']       ?? '',
      'fechaFin'          : mapValores['fechaFin']          ?? '',
      'medioGeneracion'   : int.tryParse(mapValores['medioGeneracion'] ?? '') ?? 0,
      'ultimoDocumento'   : mapValores['ultimoDocumento']   ?? '',
      'afectaAutofactura' : mapValores['afectaAutofactura'] ?? 'N',
      'afectaFactura'     : mapValores['afectaFactura']     ?? 'N',
      'afectaNotaCredito' : mapValores['afectaNotaCredito'] ?? 'N',
      'afectaNotaDebito'  : mapValores['afectaNotaDebito']  ?? 'N',
      'afectaNotaRemision': mapValores['afectaNotaRemision']?? 'N',
      'afectaRetencion'   : mapValores['afectaRetencion']   ?? 'N',
    };
    final String? sError = await _oContaService.grabarTimbradoPropio(oDatos);
    if (sError == null) await _cargarTimbrados();
    return sError;
  }

  Future<String?> _borrarTimbrado(Map<String, dynamic> oRegistro) async {
    final int iServidor = (oRegistro['servidor']      as num?)?.toInt() ?? 0;
    final int iIdenti   = (oRegistro['identificador'] as num?)?.toInt() ?? 0;
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdenti, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarTimbradoPropio(iServidor, iIdenti);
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
      sTitulo              : ClaseIdiomas.getTexto('menuTimbradosPropios', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  /// Validación cruzada del registro completo (las reglas comunes viven en ClaseTimbradosComun y ClaseCapValidar).
  String? validarRegistro(Map<String, dynamic> oRegistro) {
    return ClaseTimbradosComun.validarRegistro(oRegistro, getIdioma());
  }

  List<ClaseCampoAbm> crearCampos() {

    final String sIdioma = getIdioma();

    return <ClaseCampoAbm>[
      // 11 campos, una sola página. Sin sHint: los campos son más angostos que el texto del hint y este se truncaría. Solo las sEtiqueta.
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarNumeroTimbrado(sValor, ClaseIdiomas.getTexto('timNumeroTimbrado', sIdioma), sIdioma),
        iAnchoCaracteres : 8,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'numero',
        sEtiqueta        : ClaseIdiomas.getTexto('timNumeroTimbrado', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaTimbrado', sIdioma),
      ),
      // Fecha de Inicio (obligatoria; no puede ser anterior al 01/01/2020).
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseTimbradosComun.validarFechaVigencia('timFechaInicio', sValor, sIdioma),
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fechaInicio',
        sEtiqueta        : ClaseIdiomas.getTexto('timFechaInicio', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaFechaInicio', sIdioma),
      ),
      // Fecha de Fin (opcional: vacía = NULL en la base, como en la Facturación Electrónica).
      ClaseCampoAbm(
        funcValidarCampo : (sValor, sIdioma) => ClaseTimbradosComun.validarFechaVigencia('timFechaFin', sValor, sIdioma),
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fechaFin',
        sEtiqueta        : ClaseIdiomas.getTexto('timFechaFin', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaFechaFin', sIdioma),
      ),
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
      ClaseCampoAbm(
        bMayusculas      : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarUltimoDocumento(sValor, ClaseIdiomas.getTexto('timUltimoDocumento', sIdioma), sIdioma),
        iAnchoCaracteres : 15,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'ultimoDocumento',
        sEtiqueta        : ClaseIdiomas.getTexto('timUltimoDocumento', sIdioma),
        sMascara         : '999-999-9999999',
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaAutofactura',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaAutoFactura', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaAutoFactura', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaFactura',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaFactura', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaFactura', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaNotaCredito',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaNotaCredito', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaNotaCredito', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaNotaDebito',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaNotaDebito', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaNotaDebito', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaNotaRemision',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaNotaRemision', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaNotaRemision', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'afectaRetencion',
        sEtiqueta        : ClaseIdiomas.getTexto('timAfectaRetencion', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('timGrillaAfectaRetencion', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
    ];
  }

}
