import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/plan_cuentas_asistido.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';
import '../../generales/widgets/ventana_mensaje.dart';

import 'retenciones_clientes_campos.dart';
import 'retenciones_clientes_logica.dart';

/// Pantalla de Retenciones a Clientes (cabecera + grilla editable de detalles).
///
/// Cabecera con dos grupos (Generales y Detalles): la grilla editable de
/// detalles se muestra en la pestaña Detalles, debajo de los importes, y las
/// filas del asiento generado quedan en la clave 'detalles'.
///
/// La especificación de los campos vive en retenciones_clientes_campos.dart y
/// los auto-cálculos y las validaciones cruzadas en
/// retenciones_clientes_logica.dart. La pantalla todavía no tiene endpoints en
/// ContaService: la lista arranca vacía hasta conectar con la Base de Datos.
///
/// Las cuentas del detalle usan el Plan de Cuentas del ejercicio y la sucursal
/// de la cabecera igual que Asientos (ClasePlanCuentasAsistido): búsqueda
/// asistida en árbol, resolución al salir de la celda y aviso si la cuenta no
/// es asentable.
class ClaseRetencionesClientes extends StatefulWidget {

  const ClaseRetencionesClientes({
    super.key,
    required this.oPreferencias,
  });

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseRetencionesClientes> createState() => ClaseEstadoRetencionesClientes();
}

class ClaseEstadoRetencionesClientes extends State<ClaseRetencionesClientes> {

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

  late final List<ClaseCampoAbm>        listCamposCabecera;
  late final List<ClaseCampoAbm>        listCamposDetalle;
  List<Map<String, dynamic>>           listRegistros = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    listCamposCabecera = ClaseRetencionesClientesCampos.crearCamposCabecera(getIdioma());
    listCamposDetalle  = ClaseRetencionesClientesCampos.crearCamposDetalle(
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
      funcActualizarCampos : ClaseRetencionesClientesLogica.actualizarCampos,
      funcValidarRegistro  : (Map<String, dynamic> oRegistro) =>
          ClaseRetencionesClientesLogica.validarRegistro(oRegistro, getIdioma()),
      listCamposCabecera   : listCamposCabecera,
      listCamposDetalle    : listCamposDetalle,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sClaveCampoAlPie     : 'comentarios',
      sGrupoConDetalles    : 'retDetalles',
      sTitulo              : ClaseIdiomas.getTexto('menuRetencionesClientes', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  /// Ventana de aviso con el error de la cuenta o la subcuenta escrita en una fila (la arma ClasePlanCuentasAsistido al resolver la celda).
  Future<void> _avisarCuentaNoAsentable(String sMensaje) async {
    if (!mounted) return;
    final String sIdioma = getIdioma();
    await funcMostrarAdvertencia(context, sIdioma, ClaseIdiomas.getTexto('aplicacion', sIdioma), sMensaje);
  }

}