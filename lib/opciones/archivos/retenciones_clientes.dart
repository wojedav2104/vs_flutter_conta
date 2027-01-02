import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/clientes_asistido.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/modelos/plan_cuentas.dart';
import '../../generales/modelos/plan_cuentas_asistido.dart';
import '../../generales/modelos/proveedores_asistido.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/clientes_comun.dart';
import '../../generales/varios/configuracion_comun.dart';
import '../../generales/varios/listas.dart';
import '../../generales/varios/timbrados_comun.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';
import '../../generales/widgets/ventana_formulario.dart';
import '../../generales/widgets/ventana_mensaje.dart';

import '../tablas/empresa.dart';

import 'retenciones_clientes_campos.dart';
import 'retenciones_clientes_datos.dart';
import 'retenciones_clientes_logica.dart';

/// Pantalla de Retenciones a Clientes (cabecera + grilla editable de detalles), conectada al backend (/api/conta/retenciones-clientes).
///
/// Cabecera con dos grupos (Generales y Detalles): los ocho campos del Grupo 2 y, en la pestaña Detalles, la grilla editable de filas del asiento; las filas del asiento
/// quedan en la clave 'detalles'. La especificación de los campos vive en retenciones_clientes_campos.dart, la lógica y las validaciones en retenciones_clientes_logica.dart
/// y la conversión de datos con el backend en retenciones_clientes_datos.dart.
///
/// La Sucursal y el Cliente se eligen con búsqueda asistida (se ve el texto 'Código - Nombre'; el código viaja en un campo oculto) y al elegir el cliente se copian su
/// tipo de identificación y su identificación, que se muestran deshabilitados porque salen de la tabla Clientes (allí se cambian; el alta rápida de un cliente se hace con el
/// botón Agregar de la búsqueda). El Timbrado N° es un campo asistido escribible que lista los timbrados de proveedores activos que AFECTAN A RETENCIONES (TIM_AFERET = 'T') y
/// están vigentes en la Fecha de la retención (se ve 'número - proveedor - vigencia'; su búsqueda tiene el botón Agregar para dar de alta un timbrado con su proveedor sin salir
/// de la pantalla, con «Afecta a Retenciones» = Sí por defecto, ver _agregarTimbrado) y de él salen Vigente desde el día y Vigente hasta el día; al grabar se resuelve por su
/// número entre los timbrados activos que afectan a retenciones (uno que no afecta se rechaza con el aviso retErrTimbradoNoAfecta, igual que en el backend). La
/// Factura N° es un campo asistido escribible: con el campo vacío, ENTER lista las facturas (ventas) del cliente y del Ejercicio elegidos en la cabecera; al salir del campo se
/// valida que la factura sea del cliente y del ejercicio (un número que es de otro cliente se rechaza con retErrFacturaOtroCliente, al salir del campo y al grabar) y, al
/// encontrarla, copia los cinco importes de la factura (y con ellos el Valor de la transacción sin I.V.A. = Exentas + Gravadas y el I.V.A. incluido en la transacción = el
/// I.V.A. de la venta) y guarda el identificador de la venta en el campo oculto 'ventaId'; los dos porcentajes son editables (arrancan con el de la Configuración) y los
/// importes retenidos y los totales del Grupo 2 los calcula la aplicación (nunca se escriben a mano).
///
/// Al backend (POST /api/conta/retenciones-clientes) los registros de tablas relacionadas viajan SIEMPRE por su IDENTIFICADOR, nunca por un código ni por un nombre: la
/// sucursal, el cliente, el timbrado, la factura (venta) y la cuenta de cada fila del detalle. Los identificadores los resuelve _grabarRetencion con las cachés de la
/// pantalla (_lstSucursales, _oClientes, _lstTimbradosProveedores, _lstVentas) y con la cuenta resuelta del Plan (oCuenta).
///
/// Las cuentas del detalle usan el Plan de Cuentas del ejercicio y la sucursal de la cabecera igual que Asientos (ClasePlanCuentasAsistido). Las filas de la grilla son las
/// del asiento de la retención: la suma del Debe y la del Haber tienen que ser iguales al Importe total de la retención. La grilla se arma sola con los importes retenidos y las
/// Cuentas Asignadas de la pestaña Retenciones a Clientes (ClaseRetencionesClientesLogica.generarDetallesAsiento, ver _actualizarDetalles) y se puede corregir a mano.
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

  /// Plan de cuentas del detalle: el mismo objeto de todas las pantallas que piden una cuenta.
  late final ClasePlanCuentasAsistido _oPlanCuentas = ClasePlanCuentasAsistido(
    funcAvisar    : _avisarCuentaNoAsentable,
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  /// Clientes del servidor: caché y búsqueda asistida del campo Cliente (sin botón Agregar: el cliente ya existe y se da de alta en la pantalla Clientes).
  late final ClaseClientesAsistido _oClientes = ClaseClientesAsistido(
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  /// Proveedores del servidor: alimentan el campo Proveedor del alta rápida de un timbrado (ver _agregarTimbrado) y su botón Agregar. Se carga solo cuando se abre esa ventana
  /// (ClaseProveedoresAsistido.buscarProveedores / agregarProveedor cargan la caché la primera vez).
  late final ClaseProveedoresAsistido _oProveedores = ClaseProveedoresAsistido(
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  late final List<ClaseCampoAbm>        listCamposCabecera;
  late final List<ClaseCampoAbm>        listCamposDetalle;
  List<Map<String, dynamic>>           listRegistros = <Map<String, dynamic>>[];

  /// Sucursales, timbrados de proveedores y ventas del servidor: alimentan las búsquedas asistidas y los datos que se copian a la cabecera (la etiqueta 'Código - Nombre' de
  /// la sucursal, la del cliente, su tipo de identificación, su identificación, la vigencia del Timbrado N° y los cinco importes de la Factura N° con el Valor de la transacción sin
  /// I.V.A. y el I.V.A. incluido). Los clientes viven en
  /// _oClientes.
  List<Map<String, dynamic>> _lstSucursales           = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _lstTimbradosProveedores = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _lstVentas               = <Map<String, dynamic>>[];

  /// Cuentas Asignadas de todos los ejercicios y sucursales: con ellas se arma el asiento automático de la retención (ClaseRetencionesClientesLogica.generarDetallesAsiento).
  List<Map<String, dynamic>> _lstCuentasAsignadas = <Map<String, dynamic>>[];

  /// Registro de la Empresa (GET /api/conta/empresa): de él sale el Ejercicio por defecto de la cabecera (ClaseEmpresa.getEjercicioContable); null si no está cargado.
  Map<String, dynamic>? _oEmpresa;

  /// Firma de la cabecera con la que se generó el detalle automático del asiento (ejercicio, sucursal, tipo de documento de la factura enlazada y los importes retenidos): el
  /// detalle se vuelve a armar solo cuando la firma cambia, así las filas cargadas de una retención existente no se pisan si el usuario no toca ninguno de esos datos.
  String _sFirmaAsiento = '';

  bool _bCargado = false;

  @override
  void initState() {
    super.initState();
    _initializeAsync();
  }

  Future<void> _initializeAsync() async {
    final List<List<Map<String, dynamic>>> listRespuestas = await Future.wait(<Future<List<Map<String, dynamic>>>>[
      _oContaService.listarSucursales(),
      _oContaService.listarClientes(),
      _oContaService.listarTimbradosProveedores(),
      _oContaService.listarVentas(),
      _oContaService.listarConfiguracion(),
      _oContaService.listarCuentasAsignadas(),
      _oContaService.listarEmpresas(),
    ]);
    _lstSucursales           = listRespuestas[0];
    _oClientes.lstClientes   = listRespuestas[1];
    _lstTimbradosProveedores = listRespuestas[2];
    _lstVentas               = listRespuestas[3];
    _lstCuentasAsignadas     = listRespuestas[5];
    _oEmpresa                = listRespuestas[6].isEmpty ? null : listRespuestas[6].first;
    // Porcentajes de retención de la Configuración (CONFIGURACION.CON_RETIVA y CONFIGURACION.CON_RETREN): valor por defecto de «Retención I.V.A. %» y «Retención Renta %».
    final Map<String, String> mapPorcentajes = ClaseConfiguracionComun.getPorcentajesRetencion(listRespuestas[4]);
    final String sIdioma = getIdioma();
    listCamposCabecera = ClaseRetencionesClientesCampos.crearCamposCabecera(
      funcAgregarTimbrado       : _agregarTimbrado,
      funcBuscarClientes        : _buscarClientes,
      funcBuscarFacturas        : _buscarFacturas,
      funcBuscarSucursales      : _buscarSucursales,
      funcBuscarTimbrados       : _buscarTimbrados,
      funcComentario            : _comentarRetencion,
      funcCompletarFactura      : _completarFactura,
      funcMensajeSinFacturas    : _getMensajeSinFacturas,
      funcValidarFactura        : _validarFacturaAlSalir,
      sEjercicio                : ClaseEmpresa.getEjercicioContable(_oEmpresa).toString(),
      sIdioma                   : sIdioma,
      sRetencionIvaPorcentaje   : mapPorcentajes['retencionIvaPorcentaje']!,
      sRetencionRentaPorcentaje : mapPorcentajes['retencionRentaPorcentaje']!,
      sSucursal                 : _getSucursalPorDefecto(),
    );
    listCamposDetalle = ClaseRetencionesClientesCampos.crearCamposDetalle(
      funcBuscarCuentas     : _oPlanCuentas.buscarCuentas,
      funcBuscarSubcuentas  : _oPlanCuentas.buscarSubcuentas,
      funcResolverCuenta    : _oPlanCuentas.resolverCuenta,
      funcResolverSubcuenta : _oPlanCuentas.resolverSubcuenta,
      sIdioma               : sIdioma,
    );
    await _cargarRetenciones();
    if (mounted) setState(() => _bCargado = true);
  }

  // ── Sucursal, cliente, timbrado y venta del servidor (caché de la pantalla) ──────────────

  /// Código de la primera sucursal del servidor: valor por defecto del campo Sucursal al agregar una retención.
  String _getSucursalPorDefecto() {
    if (_lstSucursales.isEmpty) return '';
    return (_lstSucursales.first['codigo'] ?? '').toString().trim();
  }

  /// Sucursal del servidor por su código (null si no existe).
  Map<String, dynamic>? _getSucursalPorCodigo(String sCodigo) {
    final String sClave = sCodigo.trim();
    if (sClave.isEmpty) return null;
    for (final Map<String, dynamic> o in _lstSucursales) {
      if ((o['codigo'] ?? '').toString().trim() == sClave) return o;
    }
    return null;
  }

  /// Cliente del servidor por su código (null si no existe): la caché y las reglas viven en ClaseClientesAsistido ('codigo' es el id de la búsqueda en la pantalla).
  Map<String, dynamic>? _getClientePorCodigo(String sCodigo) =>
      _oClientes.getCliente(sCodigo, sClaveId: 'codigo');

  /// Timbrado activo del proveedor (por su identificador, TIM_IDEPRO) con ese número (null si no existe). Lo usa el alta rápida de un timbrado: después de recargar la lista,
  /// con él se arma la opción que devuelve la búsqueda ({id: número, etiqueta: número + proveedor + vigencia}).
  Map<String, dynamic>? _getTimbradoPorNumeroYProveedor(int iProveedor, String sNumeroTimbrado) {
    final String sNumero = sNumeroTimbrado.trim();
    if (iProveedor <= 0 || sNumero.isEmpty) return null;
    for (final Map<String, dynamic> o in _lstTimbradosProveedores) {
      if ((o['estado'] ?? 'A').toString() != 'A') continue;
      if (((o['proveedor'] as num?)?.toInt() ?? 0) == iProveedor && (o['numero'] ?? '').toString().trim() == sNumero) return o;
    }
    return null;
  }

  /// Venta de la caché por su identificador (null si no está).
  Map<String, dynamic>? _getVentaPorId(String sVentaId) {
    final int iVentaId = int.tryParse(sVentaId.trim()) ?? 0;
    if (iVentaId <= 0) return null;
    for (final Map<String, dynamic> o in _lstVentas) {
      final dynamic oId = o['identificador'];
      final int iId = (oId is num) ? oId.toInt() : (int.tryParse('$oId') ?? 0);
      if (iId == iVentaId) return o;
    }
    return null;
  }

  @override
  Widget build(BuildContext oContexto) {
    if (!_bCargado) {
      return Scaffold(
        appBar : AppBar(title: Text(ClaseIdiomas.getTexto('menuRetencionesClientes', getIdioma()))),
        body   : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioCabeceraDetalle(
      funcActualizarCampos   : _actualizarCampos,
      funcActualizarDetalles : _actualizarDetalles,
      funcAlPerderFoco       : _alPerderFocoCampo,
      funcAlTocarPestana     : _alTocarPestana,
      funcBorrar             : _borrarRetencion,
      funcGrabar             : _grabarRetencion,
      funcValidarRegistro    : _validarRegistro,
      listCamposCabecera     : listCamposCabecera,
      listCamposDetalle      : listCamposDetalle,
      listRegistros          : listRegistros,
      oPreferencias          : widget.oPreferencias,
      sClaveCampoAlPie       : 'comentarios',
      sGrupoConDetalles      : 'retDetalles',
      sTitulo                : ClaseIdiomas.getTexto('menuRetencionesClientes', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  /// Ventana de aviso con el error de la cuenta o la subcuenta escrita en una fila (la arma ClasePlanCuentasAsistido al resolver la celda).
  Future<void> _avisarCuentaNoAsentable(String sMensaje) async {
    if (!mounted) return;
    final String sIdioma = getIdioma();
    await funcMostrarAdvertencia(context, sIdioma, ClaseIdiomas.getTexto('aplicacion', sIdioma), sMensaje);
  }

  Future<void> _cargarRetenciones() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarRetencionesClientes();
    if (!mounted) return;
    setState(() => listRegistros = ClaseRetencionesClientesDatos.listRetencionesDesdeApi(lst));
  }

  String? _validarRegistro(Map<String, dynamic> oRegistro) =>
      ClaseRetencionesClientesLogica.validarRegistro(oRegistro, getIdioma(), listVentas: _lstVentas);

  /// Transformación de la cabecera al salir de un campo: el Ejercicio tecleado con 2 dígitos se completa al año de 4 dígitos ('26' → '2026'); los demás campos no cambian
  /// (los cinco importes de la Factura N° y el Valor de la transacción sin I.V.A. y el I.V.A. incluido los copia funcCompletarFactura, que es funcAlPerderFocoCampos del campo
  /// factura; el comentario por defecto lo aplica _comentarRetencion, que es funcAlPerderFocoCampos de los campos Fecha, Cliente y Comprobante de Retención N°).
  String? _alPerderFocoCampo(String sClave, String sValor, Map<String, String> mapValores) =>
      (sClave == 'ejercicio') ? funcCompletarEjercicio(sValor) : null;

  /// Comentario por defecto de la retención (la misma regla del comentario por defecto de Compras, regla 32 de 00_03_01_ABMs): el campo Comentarios sale vacío o con el texto de
  /// la regla; en los dos casos se recalcula con el NOMBRE del cliente (%C, no 'Código - Nombre'), la Fecha de la retención (%D) y el Comprobante de Retención N° (%N) de
  /// mapValores ('Retención realizada por %C en fecha %D según comprobante N° %N', regla en ClaseRetencionesClientesLogica.comentarioPorDefecto) y, si falta alguno de los tres
  /// datos, el texto de la regla se borra. El comentario escrito por el usuario nunca se pisa. La llaman los campos Fecha, Cliente y Comprobante de Retención N° al salir del
  /// campo (funcAlPerderFocoCampos, solo si el usuario cambió el valor: el comentario está al día en el instante en que cambia uno de los tres datos) y el clic en la ficha de
  /// la pestaña Detalles (_alTocarPestana).
  Map<String, String>? _comentarRetencion(Map<String, String> mapValores) =>
      ClaseRetencionesClientesLogica.comentarioPorDefecto(mapValores, _getNombreCliente(mapValores), getIdioma());

  /// Nombre del cliente de la cabecera (el de la caché, SIN el código: 'MARIA BENITEZ' y no 'MA0001 - MARIA BENITEZ'), '' si el campo está vacío o el cliente no está en la
  /// caché. Es el texto que va en el Concepto por defecto de las filas del asiento automático y en el comentario por defecto de la retención.
  String _getNombreCliente(Map<String, String> mapValores) {
    final Map<String, dynamic>? oCliente = _getClientePorCodigo((mapValores['clienteCodigo'] ?? '').trim());
    return (oCliente == null) ? '' : (oCliente['nombre'] ?? '').toString().trim();
  }

  /// Clic en la ficha de una pestaña (regla 32 de 00_03_01_ABMs): al abrir la pestaña Detalles se aplica la misma regla del comentario por defecto (_comentarRetencion), así el
  /// texto se escribe aunque el usuario vaya directo a Detalles. En modo consulta (campos deshabilitados) no se escribe nada.
  Map<String, String>? _alTocarPestana(String sGrupo, Map<String, String> mapValores, bool bModoEdicion) =>
      (!bModoEdicion || sGrupo != 'retDetalles') ? null : _comentarRetencion(mapValores);

  // ── Búsquedas asistidas de la cabecera (Sucursal, Cliente y Timbrado N°) ──────────────────

  /// Opciones de la Sucursal: el código viaja en el campo oculto 'sucursalCodigo' y lo que se ve es el texto 'Código - Nombre' (SUC_CNSUCU).
  Future<List<Map<String, String>>?> _buscarSucursales(Map<String, String> mapValores) async {
    if (_lstSucursales.isEmpty) return null;
    return _lstSucursales.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['codigo']   ?? '').toString().trim(),
      'etiqueta' : (o['etiqueta'] ?? '').toString(),
    }).toList();
  }

  /// Opciones del Cliente: TODOS los clientes de la caché; el código viaja en el campo oculto 'clienteCodigo' y lo que se ve es el texto 'Código - Nombre' (CLI_CNCLIE).
  /// Sin clientes devuelve la lista vacía: el campo avisa "No se encontró ningún registro" y la búsqueda no abre (el cliente se da de alta en la pantalla Clientes; aquí no hay botón Agregar).
  Future<List<Map<String, String>>?> _buscarClientes(Map<String, String> mapValores) =>
      _oClientes.buscarClientes(mapValores, sClaveId: 'codigo');

  /// Ejercicio de la cabecera normalizado ('26' → '2026') y válido (ClaseCapValidar.validarEjercicio): vacío si falta o está a medio escribir. Lo usan la búsqueda de la Factura N°
  /// y su aviso cuando falta el Cliente o el Ejercicio.
  String _getEjercicioValido(Map<String, String> mapValores) {
    final String sEjercicio = funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim());
    if (sEjercicio.isEmpty) return '';
    final String sIdioma = getIdioma();
    return (ClaseCapValidar.validarEjercicio(sEjercicio, ClaseIdiomas.getTexto('retEjercicio', sIdioma), sIdioma) == null) ? sEjercicio : '';
  }

  /// Opciones de la Factura N° (campo asistido escribible: con el campo vacío, ENTER abre la lista): las facturas (ventas) del cliente y del Ejercicio elegidos en la cabecera, por
  /// fecha descendente y luego por número (ClaseRetencionesClientesLogica.listFacturasCliente). El número de la factura viaja como id y la etiqueta es el número, la fecha y el
  /// nombre del cliente ('001-002-0000003 - 15/03/2026 - JUAN PEREZ'; ClaseRetencionesClientesLogica.getEtiquetaFactura →
  /// ClaseComprobantesComun.getEtiquetaComprobante). Sin Cliente o sin Ejercicio válido devuelve null: se muestra el aviso propio del campo ('retFaltaClienteEjercicio',
  /// funcMensajeSinOpciones). Con Cliente y Ejercicio pero sin facturas devuelve la lista vacía: el campo avisa que este cliente no tiene ninguna Factura en este Ejercicio
  /// ('retSinFacturasCliente').
  Future<List<Map<String, String>>?> _buscarFacturas(Map<String, String> mapValores) async {
    final String sCliente   = (mapValores['clienteCodigo'] ?? '').trim();
    final String sEjercicio = _getEjercicioValido(mapValores);
    if (sCliente.isEmpty || sEjercicio.isEmpty) return null;
    final List<Map<String, dynamic>> listFacturas = ClaseRetencionesClientesLogica.listFacturasCliente(_lstVentas, sCliente, sEjercicio);
    return listFacturas.map((Map<String, dynamic> o) => <String, String>{
      'id'       : ClaseRetencionesClientesLogica.getNumeroConMascaraFactura((o['numero'] ?? '').toString()),
      'etiqueta' : ClaseRetencionesClientesLogica.getEtiquetaFactura(o),
    }).toList();
  }

  /// Aviso del campo Factura N° cuando la búsqueda asistida no tiene nada que listar (funcMensajeSinOpciones): sin Cliente o sin Ejercicio válido pide escribirlos primero
  /// ('retFaltaClienteEjercicio'); con los dos datos avisa que este cliente no tiene ninguna Factura en este Ejercicio ('retSinFacturasCliente').
  String? _getMensajeSinFacturas(Map<String, String> mapValores) {
    final String sCliente   = (mapValores['clienteCodigo'] ?? '').trim();
    final String sEjercicio = _getEjercicioValido(mapValores);
    final String sIdioma    = getIdioma();
    if (sCliente.isEmpty || sEjercicio.isEmpty) return ClaseIdiomas.getTexto('retFaltaClienteEjercicio', sIdioma);
    return ClaseIdiomas.getTexto('retSinFacturasCliente', sIdioma);
  }

  /// Validación de la Factura N° al salir del campo (funcValidarAlPerderFoco): la factura tiene que ser una venta del cliente y del ejercicio elegidos en la cabecera. Con el Cliente
  /// o el Ejercicio vacíos no avisa nada (los controla el obligatorio de cada campo); si el número existe en el ejercicio pero es de otro cliente avisa 'retErrFacturaOtroCliente'
  /// y, si ninguna venta del ejercicio tiene ese número, 'retErrFacturaNoExiste'. La regla vive en ClaseRetencionesClientesLogica.getClaveErrorFactura (la misma del Grabar).
  String? _validarFacturaAlSalir(String sValor, String sIdioma, Map<String, String> mapValores) {
    final String? sClave = ClaseRetencionesClientesLogica.getClaveErrorFactura(
      _lstVentas,
      sValor,
      (mapValores['clienteCodigo'] ?? ''),
      (mapValores['ejercicio']     ?? ''),
    );
    return (sClave == null) ? null : ClaseIdiomas.getTexto(sClave, sIdioma);
  }

  /// Opciones del Timbrado N° (campo asistido escribible: ENTER con el campo vacío abre la lista): TODOS los timbrados de proveedores ACTIVOS que AFECTAN A RETENCIONES
  /// (TIM_AFERET = 'T') y están vigentes en la Fecha de la retención ('fecha'), de cualquier proveedor (aquí el timbrado no es de un proveedor elegido en la cabecera). El filtro
  /// y el orden (fecha de inicio descendente y luego número) viven en ClaseRetencionesClientesLogica.listTimbradosRetencion: es la misma lista que usa el Grabar. El número de
  /// timbrado viaja como id y la etiqueta muestra el número con el NOMBRE del proveedor y su vigencia traducida (ClaseTimbradosComun.getEtiquetaTimbrado con bConProveedor), así
  /// se distingue un timbrado de otro cuando los números se repiten. Sin Fecha de la retención válida devuelve null: se muestra el aviso propio del campo (sMensajeSinOpciones,
  /// 'retFaltaFecha') y no se lista nada (tampoco se puede dar de alta un timbrado en ese momento). Con Fecha pero sin timbrados de retención vigentes devuelve la lista vacía: la
  /// ventana abre igual, avisa "No se encontró ningún registro" en el lugar de la lista y deja a mano el botón Agregar (funcAgregarTimbrado).
  Future<List<Map<String, String>>?> _buscarTimbrados(Map<String, String> mapValores) async {
    final String sIdioma = getIdioma();
    final DateTime? fFecha = funcParsearFecha(mapValores['fecha'] ?? '');
    // Sin Fecha de la retención (vacía o a medio escribir) ningún timbrado es elegible: no se listan y tampoco se puede dar de alta uno (funcAgregarTimbrado).
    if (fFecha == null) return null;
    final List<Map<String, dynamic>> listTimbrados = ClaseRetencionesClientesLogica.listTimbradosRetencion(_lstTimbradosProveedores, fFecha);
    return listTimbrados.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['numero'] ?? '').toString().trim(),
      'etiqueta' : ClaseTimbradosComun.getEtiquetaTimbrado(o, sIdioma, bConProveedor: true),
    }).toList();
  }

  /// Opciones del Proveedor del alta rápida de un timbrado: TODOS los proveedores; el identificador (TIM_IDEPRO) viaja como id y lo que se ve es 'Código - Nombre' (PRO_CNPROV).
  /// Sin proveedores devuelve la lista vacía (no null): la ventana abre igual para poder dar de alta uno con el botón Agregar (ver _agregarProveedor).
  Future<List<Map<String, String>>?> _buscarProveedores(Map<String, String> mapValores) =>
      _oProveedores.buscarProveedores(mapValores, sClaveId: 'identificador');

  /// Alta rápida de un Proveedor desde la búsqueda asistida del campo Proveedor del alta de un timbrado (botón Agregar): la ventana genérica con los mismos campos, reglas y
  /// validaciones que la pantalla Proveedores (ClaseProveedoresComun, vía ClaseProveedoresAsistido). Devuelve la opción {id: identificador, etiqueta: 'Código - Nombre'}.
  Future<Map<String, String>?> _agregarProveedor(Map<String, String> mapValores) =>
      _oProveedores.agregarProveedor(context, sClaveId: 'identificador');

  /// Alta rápida de un Timbrado N° con su proveedor desde la búsqueda asistida del campo Timbrado N° (botón Agregar): llama al alta rápida genérica
  /// (funcMostrarAltaRapidaAsistida) con los mismos campos y reglas que la pantalla Timbrados de Proveedores (ClaseTimbradosComun.crearCamposProveedor) precedidos por el campo
  /// Proveedor (búsqueda asistida con su botón Agregar: el timbrado pertenece a un proveedor y aquí no hay uno elegido en la cabecera). Al grabar se recarga la lista de timbrados
  /// de la pantalla (funcRefrescar), así la búsqueda y la vigencia de la cabecera lo ven igual que a los que ya estaban, y funcOpcion devuelve la opción del timbrado grabado
  /// ({id: número, etiqueta: número + proveedor + vigencia}) para que el campo lo elija como si viniera de la lista. Devuelve null si se cancela la ventana.
  Future<Map<String, String>?> _agregarTimbrado(Map<String, String> mapValores) async {
    final String sIdioma = getIdioma();
    final List<ClaseCampoAbm> listCampos = <ClaseCampoAbm>[
      // Proveedor del timbrado: búsqueda asistida con alta rápida (el timbrado se graba a su nombre; TIM_IDEPRO).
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
      // El timbrado que se da de alta desde la retención tiene que AFECTAR A RETENCIONES: el campo viene en Sí por defecto (ClaseSiNo.si).
      ...ClaseTimbradosComun.crearCamposProveedor(sIdioma, sAfectaRetencionDefecto: ClaseSiNo.si),
    ];

    return funcMostrarAltaRapidaAsistida(
      oContexto           : context,
      funcGrabar          : _grabarTimbradoNuevo,
      // Opción que devuelve la búsqueda: el número del timbrado grabado con su proveedor y vigencia, ya con la lista recargada (funcRefrescar) para que se vea igual que los anteriores.
      funcOpcion          : (Map<String, String> mapEscrito) async {
        if (!mounted) return null;
        final int iProveedor = int.tryParse((mapEscrito['proveedor'] ?? '').trim()) ?? 0;
        final String sNumero = (mapEscrito['numero'] ?? '').trim();
        final Map<String, dynamic>? oTimbrado = _getTimbradoPorNumeroYProveedor(iProveedor, sNumero);
        return <String, String>{
          'id'       : sNumero,
          'etiqueta' : (oTimbrado == null) ? sNumero : ClaseTimbradosComun.getEtiquetaTimbrado(oTimbrado, sIdioma, bConProveedor: true),
        };
      },
      funcRefrescar       : () async { _lstTimbradosProveedores = await _oContaService.listarTimbradosProveedores(); },
      funcValidarRegistro : (Map<String, dynamic> oRegistro) async => ClaseTimbradosComun.validarRegistro(oRegistro, sIdioma),
      listCampos          : listCampos,
      sIdioma             : sIdioma,
      sTitulo             : ClaseIdiomas.getTexto('catAgregarTimbrado', sIdioma),
    );
  }

  /// Grabación del alta rápida de un Timbrado N° con su proveedor (ver _agregarTimbrado): arma el cuerpo que espera la API (/api/conta/timbrados-proveedores) con los mismos
  /// datos que manda la pantalla Timbrados de Proveedores y devuelve el mensaje de error o null si salió bien. El Proveedor viaja con su identificador (TIM_IDEPRO, el id de la
  /// opción elegida en el campo Proveedor) y el alta lleva identificador 0. El alta es siempre nueva: la ventana no modifica timbrados existentes. El timbrado que se da de alta
  /// desde la retención tiene que AFECTAR A RETENCIONES (TIM_AFERET = 'T'): el campo viene en Sí por defecto y si el usuario lo pasa a No no se graba (RETCLICAB.RCC_IDETIM
  /// solo puede apuntar a un timbrado que afecte a retenciones, igual que se valida al grabar la retención y en el backend).
  Future<String?> _grabarTimbradoNuevo(Map<String, dynamic> mapValores) async {
    final String sIdioma = getIdioma();
    final int iProveedor = int.tryParse((mapValores['proveedor'] ?? '').toString().trim()) ?? 0;
    if (iProveedor <= 0) {
      return ClaseIdiomas.getTexto('validObligatorio', sIdioma).replaceAll('{0}', ClaseIdiomas.getTexto('timProveedor', sIdioma));
    }
    final String sAfectaRetencion = mapValores['afectaRetencion'] ?? ClaseSiNo.si;
    if (sAfectaRetencion != ClaseSiNo.si) return ClaseIdiomas.getTexto('retErrTimbradoNoAfecta', sIdioma);
    final Map<String, dynamic> mapDatos = <String, dynamic>{
      'afectaAutofactura'   : mapValores['afectaAutofactura']   ?? 'N',
      'afectaFactura'       : mapValores['afectaFactura']       ?? 'N',
      'afectaNotaCredito'   : mapValores['afectaNotaCredito']   ?? 'N',
      'afectaNotaDebito'    : mapValores['afectaNotaDebito']    ?? 'N',
      'afectaNotaRemision'  : mapValores['afectaNotaRemision']  ?? 'N',
      'afectaRetencion'     : sAfectaRetencion,
      'fechaFin'            : mapValores['fechaFin']            ?? '',
      'fechaInicio'         : mapValores['fechaInicio']         ?? '',
      'identificador'       : 0,
      'medioGeneracion'     : int.tryParse((mapValores['medioGeneracion'] ?? '').toString()) ?? 0,
      'numero'              : mapValores['numero']              ?? '',
      'proveedor'           : iProveedor,
    };
    return _oContaService.grabarTimbradoProveedor(mapDatos);
  }

  // ── Auto-cálculos de la cabecera ─────────────────────────────────────────────────────────

  /// Auto-cálculos de la cabecera: los del Grupo 2 (ClaseRetencionesClientesLogica.actualizarCampos) más los datos que se copian de la sucursal y del cliente (etiqueta
  /// visible 'Código - Nombre', tipo de identificación e identificación), la vigencia del Timbrado N°, la depuración de la Factura N° cuando deja de corresponder al cliente o al
  /// ejercicio elegidos y el vínculo de la Factura N° con su venta cuando todavía no lo tiene (al elegirla de la búsqueda asistida, ver _vincularFactura). El Grupo 2 se recalcula
  /// dos veces: la segunda, ya con el Valor de la transacción sin I.V.A. y el I.V.A. incluido de la factura, para que los importes retenidos y los dos totales salgan con ellos.
  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) {
    final Map<String, String> mapCambios = <String, String>{};
    final Map<String, String>? mapLogica = ClaseRetencionesClientesLogica.actualizarCampos(mapValores);
    if (mapLogica != null) mapCambios.addAll(mapLogica);
    final Map<String, String> mapFinal = <String, String>{...mapValores, ...mapCambios};
    final Map<String, String> mapSucursal = _completarSucursal(mapFinal);
    mapCambios.addAll(mapSucursal);
    mapFinal.addAll(mapSucursal);
    final Map<String, String> mapCliente = _completarCliente(mapFinal);
    mapCambios.addAll(mapCliente);
    mapFinal.addAll(mapCliente);
    mapCambios.addAll(_completarVigenciaTimbrado(mapFinal));
    final Map<String, String> mapDepuracion = _depurarFactura(mapFinal);
    mapCambios.addAll(mapDepuracion);
    if (mapDepuracion.isNotEmpty) mapFinal.addAll(mapDepuracion);
    final Map<String, String> mapVinculo = _vincularFactura(mapFinal);
    mapCambios.addAll(mapVinculo);
    mapFinal.addAll(mapVinculo);
    // Segunda pasada del Grupo 2: el Valor de la transacción sin I.V.A. y el I.V.A. incluido que acaban de copiar (o vaciar) _depurarFactura y _vincularFactura cambian los dos
    // importes retenidos y los dos totales; la primera pasada los calculó con los valores anteriores y, al elegir la Factura N° de la búsqueda asistida, quedaban en 0.
    final Map<String, String>? mapLogicaFinal = ClaseRetencionesClientesLogica.actualizarCampos(mapFinal);
    if (mapLogicaFinal != null) mapCambios.addAll(mapLogicaFinal);
    final Map<String, String> mapSalida = <String, String>{
      for (final MapEntry<String, String> o in mapCambios.entries)
        if ((mapValores[o.key] ?? '') != o.value) o.key: o.value,
    };
    return mapSalida.isEmpty ? null : mapSalida;
  }

  /// Sucursal: completa la etiqueta visible ('Código - Nombre') desde el código del campo oculto 'sucursalCodigo'.
  Map<String, String> _completarSucursal(Map<String, String> mapValores) {
    final String sCodigo = (mapValores['sucursalCodigo'] ?? '').trim();
    final Map<String, dynamic>? oSucursal = _getSucursalPorCodigo(sCodigo);
    if (oSucursal == null) {
      return <String, String>{ if (sCodigo.isEmpty && (mapValores['sucursal'] ?? '').isNotEmpty) 'sucursal': '' };
    }
    return <String, String>{'sucursal': (oSucursal['etiqueta'] ?? '').toString()};
  }

  /// Cliente: completa la etiqueta visible ('Código - Nombre'), el tipo de identificación y la identificación con los datos del cliente elegido; los dos datos se muestran
  /// deshabilitados (si hay que cambiarlos se hace en la tabla Clientes).
  Map<String, String> _completarCliente(Map<String, String> mapValores) {
    final String sCodigo = (mapValores['clienteCodigo'] ?? '').trim();
    final Map<String, dynamic>? oCliente = _getClientePorCodigo(sCodigo);
    if (oCliente == null) {
      if (sCodigo.isNotEmpty) return <String, String>{};
      return <String, String>{
        'cliente'            : '',
        'tipoIdentificacion' : ClaseTipoIdentificacion.ruc,
        'identificacion'     : '',
      };
    }
    return <String, String>{
      'cliente'            : ClaseClientesComun.getEtiqueta(oCliente),
      'tipoIdentificacion' : _getTipoIdentificacionCliente(oCliente),
      'identificacion'     : (oCliente['numeroDocumento'] ?? '').toString().trim(),
    };
  }

  /// Tipo de identificación del cliente para el combo: el valor de la app que manda la API (RUC, CI, PAS, CEX, SD o DIP) o, si la API todavía no lo manda resuelto, se deriva
  /// del código de TIPOS_DOC_ID del cliente (tipoDocumentoCodigo). El combo nunca queda vacío: sin ningún dato vale R.U.C.
  String _getTipoIdentificacionCliente(Map<String, dynamic> oCliente) {
    final String sTipo = (oCliente['tipoIdentificacion'] ?? '').toString().trim();
    if (ClaseTipoIdentificacion.listValores.contains(sTipo)) return sTipo;
    return ClaseTipoIdentificacion.getValorDesdeCodigoTdi((oCliente['tipoDocumentoCodigo'] ?? '').toString());
  }

  /// Timbrado N°: completa la vigencia desde y hasta con las fechas del timbrado de proveedores activo que AFECTA A RETENCIONES y cuyo número coincide con el escrito. Si el número
  /// está repetido en más de un proveedor activo la vigencia queda vacía y el aviso sale al grabar (ClaseIdiomas 'retErrTimbradoAmbig'). La resolución por número vive en
  /// ClaseRetencionesClientesLogica.listTimbradosPorNumero (solo los que afectan a retenciones).
  Map<String, String> _completarVigenciaTimbrado(Map<String, String> mapValores) {
    final String sTimbrado = (mapValores['timbrado'] ?? '').trim();
    if (sTimbrado.isEmpty) return <String, String>{'vigenteDesde': '', 'vigenteHasta': ''};
    if (!RegExp(r'^\d{8}$').hasMatch(sTimbrado)) return <String, String>{};
    final List<Map<String, dynamic>> listTimbrados = ClaseRetencionesClientesLogica.listTimbradosPorNumero(_lstTimbradosProveedores, sTimbrado);
    if (listTimbrados.length != 1) return <String, String>{'vigenteDesde': '', 'vigenteHasta': ''};
    return <String, String>{
      'vigenteDesde' : (listTimbrados.first['fechaInicio'] ?? '').toString().trim(),
      'vigenteHasta' : (listTimbrados.first['fechaFin']    ?? '').toString().trim(),
    };
  }

  /// Factura N°: si la venta enlazada (campo oculto 'ventaId') ya no es del cliente o del ejercicio elegidos, se limpian la Factura N° y los cinco importes de la factura.
  Map<String, String> _depurarFactura(Map<String, String> mapValores) {
    final String sVentaId = (mapValores['ventaId'] ?? '').trim();
    if (sVentaId.isEmpty) return <String, String>{};
    final Map<String, dynamic>? oVenta = _getVentaPorId(sVentaId);
    if (oVenta == null) return <String, String>{};
    final String sClienteVenta = (oVenta['clienteCodigo'] ?? '').toString().trim();
    final String sCliente      = (mapValores['clienteCodigo'] ?? '').trim();
    final String sEjercicio    = funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim());
    final String sEjeVenta     = funcNormalizarEjercicio((oVenta['ejercicio'] ?? '').toString().trim());
    if (sClienteVenta == sCliente && sEjeVenta == sEjercicio) return <String, String>{};
    return <String, String>{
      'factura'                : '',
      'ventaId'                : '',
      'fechaFactura'           : '',
      'exentas'                : '',
      'gravadas'               : '',
      'iva'                    : '',
      'total'                  : '',
      'valorTransaccionSinIva' : '',
      'ivaIncluido'            : '',
    };
  }

  /// Los seis datos que se copian de una venta: el identificador de la venta (campo oculto 'ventaId', VTC_IDENTI) y los cinco importes de la factura: Fecha Factura, Exentas,
  /// Gravadas (Gravadas 10% + Gravadas 5%), I.V.A. (I.V.A. 10% + I.V.A. 5%) y Total. El Valor de la transacción sin I.V.A. es Exentas + Gravadas y el I.V.A. incluido en la
  /// transacción es el I.V.A. de la venta.
  Map<String, String> _getMapVenta(Map<String, dynamic> oVenta) {
    final double dExentas    = funcParsearNumero((oVenta['exentas']    ?? '').toString()) ?? 0;
    final double dGravadas10 = funcParsearNumero((oVenta['gravadas10'] ?? '').toString()) ?? 0;
    final double dGravadas5  = funcParsearNumero((oVenta['gravadas5']  ?? '').toString()) ?? 0;
    final double dIva10      = funcParsearNumero((oVenta['iva10']      ?? '').toString()) ?? 0;
    final double dIva5       = funcParsearNumero((oVenta['iva5']       ?? '').toString()) ?? 0;
    final double dGravadas   = dGravadas10 + dGravadas5;
    final double dIva        = dIva10 + dIva5;
    final dynamic oVentaId   = oVenta['identificador'];
    return <String, String>{
      'ventaId'                : (oVentaId is num) ? oVentaId.toInt().toString() : (int.tryParse('$oVentaId') ?? 0).toString(),
      'fechaFactura'           : (oVenta['fecha'] ?? '').toString(),
      'exentas'                : funcImporteATexto(oVenta['exentas']),
      'gravadas'               : funcImporteATexto(dGravadas),
      'iva'                    : funcImporteATexto(dIva),
      'total'                  : funcImporteATexto(oVenta['total']),
      'valorTransaccionSinIva' : funcImporteATexto(dExentas + dGravadas),
      'ivaIncluido'            : funcImporteATexto(dIva),
    };
  }

  /// Factura N° sin venta enlazada: si la retención todavía no tiene 'ventaId' y el número escrito es el de una venta del cliente y del ejercicio, copia los seis datos de la
  /// factura (_getMapVenta). Es el vínculo de la Factura N° cuando se elige de la búsqueda asistida (el campo toma el número y el foco avanza sin pasar por
  /// funcAlPerderFocoCampos): nunca pisa una venta ya enlazada ni borra nada si la venta no está. Lo llama _actualizarCampos después de _depurarFactura.
  Map<String, String> _vincularFactura(Map<String, String> mapValores) {
    if ((mapValores['ventaId'] ?? '').trim().isNotEmpty) return <String, String>{};
    final String sFactura = ClaseRetencionesClientesLogica.getNumeroFactura((mapValores['factura'] ?? '').toString());
    if (sFactura.isEmpty) return <String, String>{};
    final Map<String, dynamic>? oVenta = ClaseRetencionesClientesLogica.getVentaDeFactura(
      _lstVentas,
      sFactura,
      (mapValores['clienteCodigo'] ?? '').trim(),
      funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim()),
    );
    if (oVenta == null) return <String, String>{};
    return _getMapVenta(oVenta);
  }

  /// Factura N° al salir del campo (funcAlPerderFocoCampos): busca la venta del cliente en el ejercicio (mismo número, cliente y ejercicio, por los dígitos del número) y copia su
  /// identificador (campo oculto 'ventaId') y los cinco importes de la factura (ver _getMapVenta), con el Valor de la transacción sin I.V.A. y el I.V.A. incluido en la transacción que
  /// salen de esos mismos importes. Si la venta no está, los importes y el identificador quedan vacíos (el aviso sale al salir del campo y al grabar: ClaseIdiomas 'retErrFacturaNoExiste'
  /// o 'retErrFacturaOtroCliente'). El número se completa con la máscara antes de buscar ('001-002-3' → '001-002-0000003'). La búsqueda vive en
  /// ClaseRetencionesClientesLogica.getVentaDeFactura.
  Map<String, String> _completarFactura(String sValor, Map<String, String> mapValores) {
    final String sFactura = ClaseRetencionesClientesLogica.getNumeroFactura(sValor);
    final Map<String, String> mapVacio = <String, String>{
      'ventaId'                : '',
      'fechaFactura'           : '',
      'exentas'                : '',
      'gravadas'               : '',
      'iva'                    : '',
      'total'                  : '',
      'valorTransaccionSinIva' : '',
      'ivaIncluido'            : '',
    };
    if (sFactura.isEmpty) return mapVacio;
    final String sCliente   = (mapValores['clienteCodigo'] ?? '').trim();
    final String sEjercicio = funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim());
    final Map<String, dynamic>? oVenta = ClaseRetencionesClientesLogica.getVentaDeFactura(_lstVentas, sFactura, sCliente, sEjercicio);
    if (oVenta == null) return mapVacio;
    return _getMapVenta(oVenta);
  }

  // ── Detalle automático del asiento (Cuentas Asignadas) ───────────────────────────────────

  /// Venta enlazada a la Factura N° (campo oculto 'ventaId'): su tipo de documento decide el Haber del asiento automático (al contado o a crédito). Null si la retención todavía
  /// no tiene factura enlazada o si la venta no está en la caché.
  Map<String, dynamic>? _getVentaEnlazada(Map<String, String> mapValores) => _getVentaPorId((mapValores['ventaId'] ?? '').trim());

  /// Firma de la cabecera para el detalle automático: el ejercicio, la sucursal, el tipo de documento de la venta enlazada, el NOMBRE del cliente (es el texto del Concepto
  /// por defecto de las filas, clave 'retConceptoRetencion') y los dos importes retenidos (los datos que deciden las filas del asiento). El comentario queda afuera a
  /// propósito: escribir el Concepto en la grilla no pisa las filas.
  String _getFirmaAsiento(Map<String, String> mapValores) {
    final List<String> listPartes = <String>[
      funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim()),
      (mapValores['sucursal'] ?? '').trim(),
      ((_getVentaEnlazada(mapValores)?['tipoDocumento']) ?? '').toString().trim(),
      _getNombreCliente(mapValores),
      for (final List<String> listPar in ClaseRetencionesClientesLogica.listCuentasDebeRetencion) (mapValores[listPar[0]] ?? '').trim(),
    ];
    return listPartes.join('|');
  }

  /// Cuentas Asignadas del ejercicio y la sucursal (null si no hay registro para esa combinación): las cuentas viajan como identificador (0 = sin asignar).
  Map<String, dynamic>? _getCuentasAsignadas(int iEjercicio, int iSucursal) {
    for (final Map<String, dynamic> o in _lstCuentasAsignadas) {
      final dynamic oEje = o['ejercicio'];
      final dynamic oSuc = o['sucursal'];
      final int iEje = (oEje is num) ? oEje.toInt() : int.tryParse('${oEje ?? ''}') ?? 0;
      final int iSuc = (oSuc is num) ? oSuc.toInt() : int.tryParse('${oSuc ?? ''}') ?? 0;
      if (iEje == iEjercicio && iSuc == iSucursal) return o;
    }
    return null;
  }

  /// Detalle automático del asiento de la retención (NOTA 30-dic-2026 de 02_05_01_Archivo_Retenciones_Clientes): arma las filas de la grilla con los importes retenidos y las
  /// Cuentas Asignadas de la pestaña Retenciones a Clientes del ejercicio y la sucursal (la regla vive en ClaseRetencionesClientesLogica.generarDetallesAsiento; el tipo de
  /// documento de la venta enlazada viaja en la clave 'tipoDocumento' y decide el Haber: Factura Crédito o al contado). Devuelve null (la grilla no se toca) si la cabecera no
  /// cambió desde el último armado (firma igual: cargar un registro de la grilla lateral, grabar, cancelar...), si no hay ejercicio o sucursal reconocida, si no hay Cuentas
  /// Asignadas para esa combinación o si el Plan vino vacío (sin Plan no se puede resolver ninguna cuenta y las filas que haya se conservan; el armado se reintenta en el próximo
  /// cambio).
  Future<List<Map<String, String>>?> _actualizarDetalles(Map<String, String> mapValores, List<Map<String, String>> listDetalles) async {
    final String sFirma = _getFirmaAsiento(mapValores);
    if (sFirma == _sFirmaAsiento) return null;
    _sFirmaAsiento = sFirma;
    final int iEjercicio = _oPlanCuentas.getEjercicioDe(mapValores);
    final int iSucursal  = await _oPlanCuentas.getSucursalDe(mapValores);
    if (iEjercicio <= 0 || iSucursal <= 0) return null;
    final Map<String, dynamic>? oAsignadas = _getCuentasAsignadas(iEjercicio, iSucursal);
    if (oAsignadas == null) return null;
    final List<Map<String, dynamic>> lstPlan = await _oPlanCuentas.cargarPlan(iEjercicio, iSucursal);
    if (lstPlan.isEmpty) {
      _sFirmaAsiento = '';
      return null;
    }
    final Map<String, String> mapAsiento = <String, String>{
      ...mapValores,
      'tipoDocumento': ((_getVentaEnlazada(mapValores)?['tipoDocumento']) ?? '').toString().trim(),
    };
    // Concepto por defecto de cada fila: 'Retención de <Cliente>' (el nombre del cliente, sin el código); después el usuario lo puede cambiar en la grilla.
    final String sConcepto = ClaseRetencionesClientesLogica.getConceptoRetencion(_getNombreCliente(mapValores), getIdioma());
    return ClaseRetencionesClientesLogica.generarDetallesAsiento(mapAsiento, oAsignadas, lstPlan, sConcepto: sConcepto);
  }

  // ── Grabación y borrado ──────────────────────────────────────────────────────────────────

  /// Graba la retención en el backend. Antes de enviar se validan la sucursal, el cliente, el timbrado y la factura contra los datos cargados (el timbrado tiene que existir
  /// activo, AFECTAR A RETENCIONES y estar vigente en la Fecha de la retención: si el número está repetido en más de un proveedor activo que afecte a retenciones no se puede
  /// identificar y no se graba; la factura es la venta del cliente en el ejercicio) y cada fila del detalle contra el Plan asentable del ejercicio y la sucursal. Al servidor
  /// viajan los IDENTIFICADORES de los registros relacionados (sucursal, cliente, timbrado, factura y cuenta de cada fila), nunca códigos ni nombres. Al grabar OK se recarga la
  /// lista.
  Future<String?> _grabarRetencion(Map<String, dynamic> oRegistro) async {
    final String sIdioma = getIdioma();
    // El Ejercicio se normaliza igual que en la pantalla ('26' → '2026'): el año que viaja al backend siempre tiene 4 dígitos.
    final String sEjercicio = funcNormalizarEjercicio((oRegistro['ejercicio'] ?? '').toString());
    final String? sErrorEjercicio = ClaseCapValidar.validarEjercicio(sEjercicio, ClaseIdiomas.getTexto('retEjercicio', sIdioma), sIdioma);
    if (sErrorEjercicio != null) return sErrorEjercicio;
    final int iEjercicio = funcAnoEjercicio(sEjercicio);

    final String sSucursalCodigo = (oRegistro['sucursalCodigo'] ?? '').toString().trim();
    final Map<String, dynamic>? oSucursal = _getSucursalPorCodigo(sSucursalCodigo);
    if (oSucursal == null) return ClaseIdiomas.getTexto('retErrSucursalNoExiste', sIdioma);
    final int iSucursal = (oSucursal['identificador'] as num?)?.toInt() ?? 0;
    if (iSucursal <= 0) return ClaseIdiomas.getTexto('retErrSucursalNoExiste', sIdioma);

    final String sClienteCodigo = (oRegistro['clienteCodigo'] ?? '').toString().trim();
    final Map<String, dynamic>? oCliente = _getClientePorCodigo(sClienteCodigo);
    if (oCliente == null) return ClaseIdiomas.getTexto('retErrClienteNoExiste', sIdioma);
    final int iCliente = (oCliente['identificador'] as num?)?.toInt() ?? 0;
    if (iCliente <= 0) return ClaseIdiomas.getTexto('retErrClienteNoExiste', sIdioma);

    // Timbrado N°: se resuelve por su número entre los timbrados de proveedores activos que AFECTAN A RETENCIONES (TIM_AFERET = 'T'). Tiene que haber uno solo (si el número
    // está repetido en más de un proveedor activo que afecte a retenciones no se puede identificar) y estar VIGENTE en la Fecha de la retención (ClaseTimbradosComun.esVigenteEnFecha:
    // desde la Fecha de inicio inclusive y hasta la Fecha de fin inclusive; sin Fecha de fin vale hasta el 31/12/2099). Con la Fecha de la retención vacía ningún timbrado es
    // elegible. Un número que solo existe en timbrados que NO afectan a retenciones se rechaza con retErrTimbradoNoAfecta (si no existe ningún timbrado activo con ese
    // número, retErrTimbradoNoExiste). Al backend va su identificador (TIM_IDENTI).
    final String sTimbrado = (oRegistro['timbrado'] ?? '').toString().trim();
    if (sTimbrado.isEmpty) {
      return ClaseIdiomas.getTexto('validObligatorio', sIdioma).replaceAll('{0}', ClaseIdiomas.getTexto('retTimbrado', sIdioma));
    }
    final List<Map<String, dynamic>> listTimbrados = ClaseRetencionesClientesLogica.listTimbradosPorNumero(_lstTimbradosProveedores, sTimbrado);
    if (listTimbrados.isEmpty) {
      final List<Map<String, dynamic>> listTodos = ClaseRetencionesClientesLogica.listTimbradosPorNumero(_lstTimbradosProveedores, sTimbrado, bSoloDeRetencion: false);
      if (listTodos.isEmpty) return ClaseIdiomas.getTexto('retErrTimbradoNoExiste', sIdioma);
      return ClaseIdiomas.getTexto('retErrTimbradoNoAfecta', sIdioma);
    }
    if (listTimbrados.length > 1) return ClaseIdiomas.getTexto('retErrTimbradoAmbig', sIdioma);
    final Map<String, dynamic> oTimbrado = listTimbrados.first;
    final DateTime? fFechaRetencion = funcParsearFecha((oRegistro['fecha'] ?? '').toString());
    if (!ClaseTimbradosComun.esVigenteEnFecha(oTimbrado, fFechaRetencion)) return ClaseIdiomas.getTexto('retErrTimbradoNoVigente', sIdioma);
    final int iTimbradoId = (oTimbrado['identificador'] as num?)?.toInt() ?? 0;
    if (iTimbradoId <= 0) return ClaseIdiomas.getTexto('retErrTimbradoNoExiste', sIdioma);

    // Factura N°: la venta enlazada (campo oculto 'ventaId') tiene que estar en la caché del servidor y ser del cliente y del ejercicio de la retención. Si es de OTRO cliente el
    // aviso es 'retErrFacturaOtroCliente' (la Factura N° que existe es de otro cliente), y si no existe en el ejercicio 'retErrFacturaNoExiste'. Al backend va su identificador
    // (VTC_IDENTI), nunca el número.
    final String sVentaId = (oRegistro['ventaId'] ?? '').toString().trim();
    final Map<String, dynamic>? oVenta = _getVentaPorId(sVentaId);
    if (oVenta == null) return ClaseIdiomas.getTexto('retErrFacturaNoExiste', sIdioma);
    if ((oVenta['clienteCodigo'] ?? '').toString().trim() != sClienteCodigo) return ClaseIdiomas.getTexto('retErrFacturaOtroCliente', sIdioma);
    if (funcNormalizarEjercicio((oVenta['ejercicio'] ?? '').toString().trim()) != sEjercicio) return ClaseIdiomas.getTexto('retErrFacturaNoExiste', sIdioma);
    final int iFacturaId = (oVenta['identificador'] as num?)?.toInt() ?? 0;
    if (iFacturaId <= 0) return ClaseIdiomas.getTexto('retErrFacturaNoExiste', sIdioma);

    final List<Map<String, dynamic>> lstPlan = await _oPlanCuentas.cargarPlan(iEjercicio, iSucursal);
    final dynamic oDetalles = oRegistro[ClaseFormularioCabeceraDetalle.sClaveDetalles];
    final List<Map<String, dynamic>> listDetalles = <Map<String, dynamic>>[];
    int iFila = 0;
    if (oDetalles is List) {
      for (final dynamic oFila in oDetalles) {
        iFila++;
        final Map<String, String> mapFila = Map<String, String>.from(oFila as Map);
        final String sCuenta = (mapFila['cuenta'] ?? '').trim();
        // Una cuenta asentable nunca tiene subcuenta: la Subc. escrita se descarta (no se valida ni se graba) y la fila se graba con la cuenta asentable.
        final String sSub = ClasePlanCuentas.getCuentaAsentable(lstPlan, sCuenta) ? '' : (mapFila['subcuenta'] ?? '').trim();
        final Map<String, dynamic>? oCuenta = ClasePlanCuentas.buscarCuentaEnPlan(lstPlan, sCuenta, sSub);
        final String? sErrorCuenta = await _oPlanCuentas.validarCuentaEnPlan(lstPlan, oCuenta, sCuenta, sSub, sIdioma);
        if (sErrorCuenta != null) return ClaseCapValidar.funcMensajeFila(sIdioma, iFila, sErrorCuenta);
        // validarCuentaEnPlan devolvió null: la cuenta existe en el Plan (oCuenta no es null). La fila viaja con el identificador de la cuenta (cuenta), como en Asientos.
        listDetalles.add(ClaseRetencionesClientesDatos.detalleGrabar(mapFila, oCuenta!));
      }
    }

    final String? sError = await _oContaService.grabarRetencionCliente(
        ClaseRetencionesClientesDatos.cuerpoGrabar(oRegistro, iEjercicio, iSucursal, iCliente, iTimbradoId, iFacturaId, listDetalles));
    if (sError == null) await _cargarRetenciones();
    return sError;
  }

  Future<String?> _borrarRetencion(Map<String, dynamic> oRegistro) async {
    final int iServidor      = ClaseRetencionesClientesDatos.getServidor(oRegistro);
    final int iIdentificador = ClaseRetencionesClientesDatos.getIdentificador(oRegistro);
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdentificador, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarRetencionCliente(iServidor, iIdentificador);
    if (sError == null) await _cargarRetenciones();
    return sError;
  }

}
