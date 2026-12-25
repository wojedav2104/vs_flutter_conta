import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/plan_cuentas_asistido.dart';
import '../../generales/modelos/proveedores_asistido.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';
import '../../generales/widgets/ventana_mensaje.dart';

import 'retenciones_proveedores_campos.dart';
import 'retenciones_proveedores_logica.dart';

/// Pantalla de Retenciones a Proveedores (cabecera + grilla editable de detalles).
///
/// Cabecera con dos grupos (Generales y Detalles): la grilla editable de
/// detalles se muestra en la pestaña Detalles, debajo de los importes, y las
/// filas del asiento generado quedan en la clave 'detalles'.
///
/// La especificación de los campos vive en retenciones_proveedores_campos.dart
/// y los auto-cálculos y las validaciones cruzadas en
/// retenciones_proveedores_logica.dart. La pantalla todavía no tiene endpoints
/// en ContaService: la lista arranca vacía hasta conectar con la Base de Datos.
///
/// Las cuentas del detalle usan el Plan de Cuentas del ejercicio y la sucursal
/// de la cabecera igual que Asientos (ClasePlanCuentasAsistido): búsqueda
/// asistida en árbol, resolución al salir de la celda y aviso si la cuenta no
/// es asentable.
class ClaseRetencionesProveedores extends StatefulWidget {

  const ClaseRetencionesProveedores({
    super.key,
    required this.oPreferencias,
  });

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseRetencionesProveedores> createState() => ClaseEstadoRetencionesProveedores();
}

class ClaseEstadoRetencionesProveedores extends State<ClaseRetencionesProveedores> {

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  /// Plan de cuentas del detalle: el mismo objeto de todas las pantallas que piden una cuenta. Las filas de Retenciones no traen la columna oculta cuentaId, por eso
  /// bConCuentaId va en false.
  late final ClasePlanCuentasAsistido _oPlanCuentas = ClasePlanCuentasAsistido(
    bConCuentaId  : false,
    funcAvisar    : _avisarCuentaNoAsentable,
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  /// Proveedores del servidor y alta rápida de un proveedor desde la búsqueda asistida del campo Proveedor (botón Agregar).
  late final ClaseProveedoresAsistido _oProveedores = ClaseProveedoresAsistido(
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  late final List<ClaseCampoAbm>        listCamposCabecera;
  late final List<ClaseCampoAbm>        listCamposDetalle;
  List<Map<String, dynamic>>           listRegistros = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _oProveedores.cargar();
    listCamposCabecera = ClaseRetencionesProveedoresCampos.crearCamposCabecera(
      getIdioma(),
      funcAgregarProveedor  : _agregarProveedor,
      funcBuscarProveedores : _buscarProveedores,
    );
    listCamposDetalle  = ClaseRetencionesProveedoresCampos.crearCamposDetalle(
      funcBuscarCuentas     : _oPlanCuentas.buscarCuentas,
      funcBuscarSubcuentas  : _oPlanCuentas.buscarSubcuentas,
      funcResolverCuenta    : _oPlanCuentas.resolverCuenta,
      funcResolverSubcuenta : _oPlanCuentas.resolverSubcuenta,
      sIdioma               : getIdioma(),
    );
  }

  @override
  Widget build(BuildContext oContexto) {
    return ClaseFormularioCabeceraDetalle(
      funcActualizarCampos : ClaseRetencionesProveedoresLogica.actualizarCampos,
      funcValidarRegistro  : (Map<String, dynamic> oRegistro) =>
          ClaseRetencionesProveedoresLogica.validarRegistro(oRegistro, getIdioma()),
      listCamposCabecera   : listCamposCabecera,
      listCamposDetalle    : listCamposDetalle,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sClaveCampoAlPie     : 'comentarios',
      sGrupoConDetalles    : 'retDetalles',
      sTitulo              : ClaseIdiomas.getTexto('menuRetencionesProveedores', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  /// Opciones del Proveedor: todos los proveedores de la caché; el código viaja en el campo 'proveedor' y lo que se ve es 'Código - Nombre' (PRO_CNPROV) en 'proveedorEtiqueta'. Sin
  /// proveedores devuelve la lista vacía (no null): la ventana abre igual para poder dar de alta uno con el botón Agregar (ver _agregarProveedor).
  Future<List<Map<String, String>>?> _buscarProveedores(Map<String, String> mapValores) =>
      _oProveedores.buscarProveedores(mapValores, sClaveId: 'codigo');

  /// Alta rápida de un Proveedor desde la búsqueda asistida del campo Proveedor (botón Agregar): la ventana genérica (funcMostrarAltaRapidaAsistida) con los mismos campos, reglas y
  /// validaciones que la pantalla Proveedores (ClaseProveedoresComun, vía ClaseProveedoresAsistido). Devuelve la opción {id: código, etiqueta: 'Código - Nombre'} del proveedor grabado,
  /// que el campo elige como si viniera de la lista.
  Future<Map<String, String>?> _agregarProveedor(Map<String, String> mapValores) =>
      _oProveedores.agregarProveedor(context, sClaveId: 'codigo');

  /// Ventana de aviso con el error de la cuenta o la subcuenta escrita en una fila (la arma ClasePlanCuentasAsistido al resolver la celda).
  Future<void> _avisarCuentaNoAsentable(String sMensaje) async {
    if (!mounted) return;
    final String sIdioma = getIdioma();
    await funcMostrarAdvertencia(context, sIdioma, ClaseIdiomas.getTexto('aplicacion', sIdioma), sMensaje);
  }

}
