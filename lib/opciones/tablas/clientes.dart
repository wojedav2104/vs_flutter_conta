import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/clientes_asistido.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/clientes_comun.dart';
import '../../generales/widgets/formulario_abm.dart';

/// Pantalla de la tabla Clientes (ABM de múltiples registros).
///
/// Reglas propias:
///   · El borrado del backend intenta DELETE físico; si Firebird lo rechaza por FK
///     (el cliente tiene movimientos), el backend hace baja lógica (CLI_ESTADO='I').
///   · Los campos, auto-cálculos, validaciones y datos de grabación viven en ClaseClientesComun: los comparten esta pantalla y el alta rápida desde la búsqueda asistida
///     del campo Cliente de Ventas (ver ClaseClientesAsistido).
///   · Localidad se elige por búsqueda asistida (ENTER) y el Departamento se deriva de ella (solo lectura).
///   · Tipo de documento se elige por combobox (lista fija de TIPOS_DOC_ID del backend; R.U.C. por defecto).
///   · Código autogenerado por trigger BI_CLIENTES (2 letras del nombre + secuencial): solo lectura.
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

  /// Clientes, localidades y tipos de documento de identidad del servidor: los mismos datos que usa el alta rápida desde la búsqueda asistida del campo Cliente.
  late final ClaseClientesAsistido _oClientes = ClaseClientesAsistido(
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  bool bCargado = false;

  @override
  void initState() {
    super.initState();
    _initializeAsync();
  }

  /// Carga catálogos antes de construir el formulario: el combo de tipo de documento necesita las opciones al momento de crear los campos.
  Future<void> _initializeAsync() async {
    await _oClientes.cargar();
    if (!mounted) return;
    setState(() {
      listCampos = crearCampos();
      bCargado   = true;
    });
    await _cargarClientes();
  }

  Future<void> _cargarClientes() async {
    await _oClientes.recargarClientes();
    if (!mounted) return;
    setState(() => listRegistros = _oClientes.lstClientes.map(ClaseClientesComun.desdeApi).toList());
  }

  Future<String?> _grabarCliente(Map<String, dynamic> mapValores) async {
    final String? sError = await _oClientes.grabarCliente(mapValores);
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

  @override
  Widget build(BuildContext oContexto) {
    if (!bCargado) {
      return Scaffold(
        appBar : AppBar(title: Text(ClaseIdiomas.getTexto('menuClientes', getIdioma()))),
        body   : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioAbm(
      funcActualizarCampos : _oClientes.actualizarCampos,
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

  /// Validación cruzada del registro completo (ClaseClientesComun): la Identificación N° según el tipo de documento elegido.
  String? validarRegistro(Map<String, dynamic> oRegistro) =>
      ClaseClientesComun.validarRegistro(oRegistro, getIdioma(), _oClientes.lstTiposDocId);

  /// Transformación al salir de un campo (funcAlPerderFoco del ABM): la Identificación N° del R.U.C. se completa con ceros a la izquierda.
  String? completarIdentificacion(String sClave, String sValor, Map<String, String> mapValores) =>
      _oClientes.completarIdentificacion(sClave, sValor, mapValores);

  // ── Campos ──────────────────────────────────────────────────────────────

  /// Campos del ABM Clientes: el mismo juego que el alta rápida desde la búsqueda asistida del campo Cliente (ver ClaseClientesComun).
  List<ClaseCampoAbm> crearCampos() => ClaseClientesComun.crearCampos(
    funcBuscarLocalidades : _oClientes.buscarLocalidades,
    lstTiposDocId         : _oClientes.lstTiposDocId,
    sIdioma               : getIdioma(),
  );

}
