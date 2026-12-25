import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/proveedores_asistido.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/proveedores_comun.dart';
import '../../generales/widgets/formulario_abm.dart';

/// Pantalla de la tabla Proveedores (ABM de múltiples registros).
///
/// Reglas propias:
///   · El borrado del backend intenta DELETE físico; si Firebird lo rechaza por
///     FK (el proveedor tiene movimientos), hace baja lógica (PRO_ESTADO='I').
///   · Los campos, auto-cálculos, validaciones y datos de grabación viven en ClaseProveedoresComun: los comparten esta pantalla y el alta rápida desde la búsqueda
///     asistida del campo Proveedor de Compras, Timbrados de Proveedores y Retenciones a Proveedores (ver ClaseProveedoresAsistido).
///   · Localidad se elige por búsqueda asistida (ENTER) y el Departamento se deriva de ella (solo lectura).
///   · Tipo de documento se elige por combobox (lista de TIPOS_DOC_ID; R.U.C. por defecto).
///   · Código autogenerado por trigger PROVEEDORES_BI (2 letras + secuencial): solo lectura.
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

  /// Proveedores, localidades y tipos de documento de identidad del servidor: los mismos datos que usa el alta rápida desde la búsqueda asistida del campo Proveedor.
  late final ClaseProveedoresAsistido _oProveedores = ClaseProveedoresAsistido(
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  bool bCargado = false;

  @override
  void initState() {
    super.initState();
    _initializeAsync();
  }

  Future<void> _initializeAsync() async {
    await _oProveedores.cargar();
    if (!mounted) return;
    setState(() {
      listCampos = crearCampos();
      bCargado   = true;
    });
    await _cargarProveedores();
  }

  Future<void> _cargarProveedores() async {
    await _oProveedores.recargarProveedores();
    if (!mounted) return;
    setState(() => listRegistros = _oProveedores.lstProveedores.map(ClaseProveedoresComun.desdeApi).toList());
  }

  Future<String?> _grabarProveedor(Map<String, dynamic> mapValores) async {
    final String? sError = await _oProveedores.grabarProveedor(mapValores);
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

  @override
  Widget build(BuildContext oContexto) {
    if (!bCargado) {
      return Scaffold(
        appBar : AppBar(title: Text(ClaseIdiomas.getTexto('menuProveedores', getIdioma()))),
        body   : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioAbm(
      funcActualizarCampos : _oProveedores.actualizarCampos,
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

  /// Validación cruzada del registro completo (ClaseProveedoresComun): la Identificación N° según el tipo de documento elegido.
  String? validarRegistro(Map<String, dynamic> oRegistro) =>
      ClaseProveedoresComun.validarRegistro(oRegistro, getIdioma(), _oProveedores.lstTiposDocId);

  /// Transformación al salir de un campo (funcAlPerderFoco del ABM): la Identificación N° del R.U.C. se completa con ceros a la izquierda.
  String? completarIdentificacion(String sClave, String sValor, Map<String, String> mapValores) =>
      _oProveedores.completarIdentificacion(sClave, sValor, mapValores);

  /// Campos del ABM Proveedores: el mismo juego que el alta rápida desde la búsqueda asistida del campo Proveedor (ver ClaseProveedoresComun).
  List<ClaseCampoAbm> crearCampos() => ClaseProveedoresComun.crearCampos(
    funcBuscarLocalidades : _oProveedores.buscarLocalidades,
    lstTiposDocId         : _oProveedores.lstTiposDocId,
    sIdioma               : getIdioma(),
  );

}
