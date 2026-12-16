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
    if (iServidor <= 0 || iIdenti <= 0) return ClaseIdiomas.getTexto('timRegistroInvalido', getIdioma());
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

  /// Validación cruzada del registro completo.
  String? validarRegistro(Map<String, dynamic> oRegistro) {
    final String sIdioma = getIdioma();

    // 1. Al menos un flag de afectación en "Sí".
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

    // 2. Si MEDGEN=7 (electrónico), FechaFin debe estar vacía.
    if (sMedGen == ClaseMedioGeneracion.documentosElectronicos && sFechaFin.isNotEmpty) {
      return ClaseIdiomas.getTexto('timErrorFechaFinElectronico', sIdioma);
    }

    // 3. Si ambas fechas existen, FechaFin >= FechaInicio.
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
      // 11 campos, una sola página. Sin sHint: los campos son más angostos que el texto del hint y este se truncaría. Solo las sEtiqueta.
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarNumeroTimbrado(sValor, ClaseIdiomas.getTexto('timNumeroTimbrado', sIdioma), sIdioma),
        iAnchoCaracteres : 8,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'numero',
        sEtiqueta        : ClaseIdiomas.getTexto('timNumeroTimbrado', sIdioma),
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fechaInicio',
        sEtiqueta        : ClaseIdiomas.getTexto('timFechaInicio', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.fecha,
        sClave           : 'fechaFin',
        sEtiqueta        : ClaseIdiomas.getTexto('timFechaFin', sIdioma),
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
