import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/modelos/plan_cuentas.dart';
import '../../generales/modelos/plan_cuentas_asistido.dart';
import '../../generales/modelos/proveedores_asistido.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/configuracion_comun.dart';
import '../../generales/varios/proveedores_comun.dart';
import '../../generales/varios/timbrados_comun.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';
import '../../generales/widgets/ventana_mensaje.dart';

import '../tablas/empresa.dart';

import 'retenciones_proveedores_campos.dart';
import 'retenciones_proveedores_datos.dart';
import 'retenciones_proveedores_logica.dart';

/// Pantalla de Retenciones a Proveedores (cabecera + grilla editable de detalles), conectada al backend (/api/conta/retenciones-proveedores).
///
/// Cabecera con dos grupos (Generales y Detalles): los ocho campos del Grupo 2 y, en la pestaña Detalles, la grilla editable de filas del asiento; las filas del asiento
/// quedan en la clave 'detalles'. La especificación de los campos vive en retenciones_proveedores_campos.dart, la lógica y las validaciones en
/// retenciones_proveedores_logica.dart y la conversión de datos con el backend en retenciones_proveedores_datos.dart.
///
/// La Sucursal y el Proveedor se eligen con búsqueda asistida (se ve el texto 'Código - Nombre'; el código viaja en un campo oculto) y al elegir el proveedor se copian su
/// tipo de identificación y su identificación, que se muestran deshabilitados porque salen de la tabla Proveedores (allí se cambian; el alta rápida de un proveedor se hace con
/// el botón Agregar de la búsqueda). El Timbrado N° es un campo asistido escribible que lista los timbrados PROPIOS activos que AFECTAN A RETENCIONES (TIM_AFERET = 'T') y
/// están vigentes en la Fecha de la retención (se ve 'número - vigencia'; su búsqueda no tiene botón Agregar: el timbrado propio se da de alta en Timbrados Propios) y de él
/// salen Vigente desde el día y Vigente hasta el día; al grabar se resuelve por su número entre los timbrados propios activos. La Factura N° es un campo asistido escribible:
/// con el campo vacío, ENTER lista las facturas (compras) del proveedor y del Ejercicio elegidos en la cabecera; al salir del campo se valida que la factura sea de ese
/// proveedor y de ese ejercicio (un número que es de otro proveedor se rechaza con retErrFacturaOtroProveedor, al salir del campo y al grabar) y, al encontrarla, copia los
/// cinco importes de la factura (y con ellos el Valor de la transacción sin I.V.A. = Exentas + Gravadas y el I.V.A. incluido en la transacción = el I.V.A. de la compra) y
/// guarda el identificador de la compra en el campo oculto 'compraId'; los dos porcentajes son editables (arrancan con el de la Configuración) y los importes retenidos y
/// los totales del Grupo 2 los calcula la aplicación (nunca se escriben a mano).
///
/// Al backend (POST /api/conta/retenciones-proveedores) los registros de tablas relacionadas viajan SIEMPRE por su IDENTIFICADOR, nunca por un código ni por un nombre: la
/// sucursal, el proveedor, el timbrado, la factura (compra) y la cuenta de cada fila del detalle. Los identificadores los resuelve _grabarRetencion con las cachés de la
/// pantalla (_lstSucursales, _oProveedores, _lstTimbradosPropios, _lstCompras) y con la cuenta resuelta del Plan (oCuenta).
///
/// Las cuentas del detalle usan el Plan de Cuentas del ejercicio y la sucursal de la cabecera igual que Asientos (ClasePlanCuentasAsistido). Las filas de la grilla son las
/// del asiento de la retención: la suma del Debe y la del Haber tienen que ser iguales al Importe total de la retención. La grilla se arma sola con los importes retenidos y
/// las Cuentas Asignadas de la pestaña Retenciones a Proveedores (ClaseRetencionesProveedoresLogica.generarDetallesAsiento, ver _actualizarDetalles) y se puede corregir a
/// mano.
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

  /// Plan de cuentas del detalle: el mismo objeto de todas las pantallas que piden una cuenta.
  late final ClasePlanCuentasAsistido _oPlanCuentas = ClasePlanCuentasAsistido(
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

  /// Sucursales, timbrados propios y compras del servidor: alimentan las búsquedas asistidas y los datos que se copian a la cabecera (la etiqueta 'Código - Nombre' de la
  /// sucursal, la del proveedor, su tipo de identificación, su identificación, la vigencia del Timbrado N° y los cinco importes de la Factura N° con el Valor de la transacción
  /// sin I.V.A. y el I.V.A. incluido). Los proveedores viven en _oProveedores.
  List<Map<String, dynamic>> _lstSucursales       = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _lstTimbradosPropios = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _lstCompras          = <Map<String, dynamic>>[];

  /// Cuentas Asignadas de todos los ejercicios y sucursales: con ellas se arma el asiento automático de la retención (ClaseRetencionesProveedoresLogica.generarDetallesAsiento).
  List<Map<String, dynamic>> _lstCuentasAsignadas = <Map<String, dynamic>>[];

  /// Registro de la Empresa (GET /api/conta/empresa): de él sale el Ejercicio por defecto de la cabecera (ClaseEmpresa.getEjercicioContable); null si no está cargado.
  Map<String, dynamic>? _oEmpresa;

  /// Firma de la cabecera con la que se generó el detalle automático del asiento (ejercicio, sucursal, tipo de documento de la factura enlazada, el nombre del proveedor y los
  /// importes retenidos): el detalle se vuelve a armar solo cuando la firma cambia, así las filas cargadas de una retención existente no se pisan si el usuario no toca ninguno
  /// de esos datos.
  String _sFirmaAsiento = '';

  bool _bCargado = false;

  @override
  void initState() {
    super.initState();
    _initializeAsync();
  }

  /// Carga las sucursales, los timbrados propios, las compras y las cuentas asignadas del servidor, los proveedores (búsqueda asistida y alta rápida) y los porcentajes de
  /// retención de la Configuración (CONFIGURACION.CON_RETIVA y CON_RETREN), que son el valor por defecto de los campos «Retención I.V.A. %» y «Retención Renta %»; recién con
  /// eso arma los campos de la cabecera y carga las retenciones.
  Future<void> _initializeAsync() async {
    final List<List<Map<String, dynamic>>> listRespuestas = await Future.wait(<Future<List<Map<String, dynamic>>>>[
      _oContaService.listarSucursales(),
      _oContaService.listarTimbradosPropios(),
      _oContaService.listarCompras(),
      _oContaService.listarConfiguracion(),
      _oContaService.listarCuentasAsignadas(),
      _oContaService.listarEmpresas(),
    ]);
    await _oProveedores.cargar();
    _lstSucursales       = listRespuestas[0];
    _lstTimbradosPropios = listRespuestas[1];
    _lstCompras          = listRespuestas[2];
    _lstCuentasAsignadas = listRespuestas[4];
    _oEmpresa            = listRespuestas[5].isEmpty ? null : listRespuestas[5].first;
    // Porcentajes de retención de la Configuración (CONFIGURACION.CON_RETIVA y CONFIGURACION.CON_RETREN): valor por defecto de «Retención I.V.A. %» y «Retención Renta %».
    final Map<String, String> mapPorcentajes = ClaseConfiguracionComun.getPorcentajesRetencion(listRespuestas[3]);
    final String sIdioma = getIdioma();
    listCamposCabecera = ClaseRetencionesProveedoresCampos.crearCamposCabecera(
      funcAgregarProveedor      : _agregarProveedor,
      funcBuscarFacturas        : _buscarFacturas,
      funcBuscarProveedores     : _buscarProveedores,
      funcBuscarSucursales      : _buscarSucursales,
      funcBuscarTimbrados       : _buscarTimbrados,
      funcComentario            : _comentarRetencion,
      funcCompletarFactura      : _completarFactura,
      funcMensajeSinFacturas    : _getMensajeSinFacturas,
      funcMensajeSinTimbrados   : _getMensajeSinTimbrados,
      funcValidarFactura        : _validarFacturaAlSalir,
      sEjercicio                : ClaseEmpresa.getEjercicioContable(_oEmpresa).toString(),
      sIdioma                   : sIdioma,
      sRetencionIvaPorcentaje   : mapPorcentajes['retencionIvaPorcentaje']!,
      sRetencionRentaPorcentaje : mapPorcentajes['retencionRentaPorcentaje']!,
      sSucursal                 : _getSucursalPorDefecto(),
    );
    listCamposDetalle = ClaseRetencionesProveedoresCampos.crearCamposDetalle(
      funcBuscarCuentas     : _oPlanCuentas.buscarCuentas,
      funcBuscarSubcuentas  : _oPlanCuentas.buscarSubcuentas,
      funcResolverCuenta    : _oPlanCuentas.resolverCuenta,
      funcResolverSubcuenta : _oPlanCuentas.resolverSubcuenta,
      sIdioma               : sIdioma,
    );
    await _cargarRetenciones();
    if (mounted) setState(() => _bCargado = true);
  }

  // ── Sucursal, proveedor, timbrado y compra del servidor (caché de la pantalla) ───────────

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

  /// Proveedor del servidor por su código (null si no existe): la caché y las reglas viven en ClaseProveedoresAsistido ('codigo' es el id de la búsqueda en la pantalla).
  Map<String, dynamic>? _getProveedorPorCodigo(String sCodigo) =>
      _oProveedores.getProveedor(sCodigo, sClaveId: 'codigo');

  /// Compra de la caché por su identificador (null si no está).
  Map<String, dynamic>? _getCompraPorId(String sCompraId) {
    final int iCompraId = int.tryParse(sCompraId.trim()) ?? 0;
    if (iCompraId <= 0) return null;
    for (final Map<String, dynamic> o in _lstCompras) {
      final dynamic oId = o['identificador'];
      final int iId = (oId is num) ? oId.toInt() : (int.tryParse('$oId') ?? 0);
      if (iId == iCompraId) return o;
    }
    return null;
  }

  @override
  Widget build(BuildContext oContexto) {
    if (!_bCargado) {
      return Scaffold(
        appBar : AppBar(title: Text(ClaseIdiomas.getTexto('menuRetencionesProveedores', getIdioma()))),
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
      sTitulo                : ClaseIdiomas.getTexto('menuRetencionesProveedores', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  Future<void> _cargarRetenciones() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarRetencionesProveedores();
    if (!mounted) return;
    setState(() => listRegistros = ClaseRetencionesProveedoresDatos.listRetencionesDesdeApi(lst));
  }

  String? _validarRegistro(Map<String, dynamic> oRegistro) =>
      ClaseRetencionesProveedoresLogica.validarRegistro(oRegistro, getIdioma(), listCompras: _lstCompras);

  /// Transformación de la cabecera al salir de un campo: el Ejercicio tecleado con 2 dígitos se completa al año de 4 dígitos ('26' → '2026'); los demás campos no cambian
  /// (los cinco importes de la Factura N° y el Valor de la transacción sin I.V.A. y el I.V.A. incluido los copia funcCompletarFactura, que es funcAlPerderFocoCampos del campo
  /// factura; el comentario por defecto lo aplica _comentarRetencion, que es funcAlPerderFocoCampos de los campos Fecha, Proveedor y Comprobante de Retención N°).
  String? _alPerderFocoCampo(String sClave, String sValor, Map<String, String> mapValores) =>
      (sClave == 'ejercicio') ? funcCompletarEjercicio(sValor) : null;

  /// Comentario por defecto de la retención (la misma regla del comentario por defecto de Compras, regla 32 de 00_03_01_ABMs): el campo Comentarios sale vacío o con el texto de
  /// la regla; en los dos casos se recalcula con el NOMBRE del proveedor (%C, no 'Código - Nombre'), la Fecha de la retención (%D) y el Comprobante de Retención N° (%N) de
  /// mapValores ('Retención realizada a %C en fecha %D según comprobante N° %N', regla en ClaseRetencionesProveedoresLogica.comentarioPorDefecto) y, si falta alguno de los tres
  /// datos, el texto de la regla se borra. El comentario escrito por el usuario nunca se pisa. La llaman los campos Fecha, Proveedor y Comprobante de Retención N° al salir del
  /// campo (funcAlPerderFocoCampos, solo si el usuario cambió el valor) y el clic en la ficha de la pestaña Detalles (_alTocarPestana).
  Map<String, String>? _comentarRetencion(Map<String, String> mapValores) =>
      ClaseRetencionesProveedoresLogica.comentarioPorDefecto(mapValores, _getNombreProveedor(mapValores), getIdioma());

  /// Nombre del proveedor de la cabecera (el de la caché, SIN el código: 'MARIA BENITEZ' y no 'MA0001 - MARIA BENITEZ'), '' si el campo está vacío o el proveedor no está en la
  /// caché. Es el texto que va en el Concepto por defecto de las filas del asiento automático y en el comentario por defecto de la retención.
  String _getNombreProveedor(Map<String, String> mapValores) {
    final Map<String, dynamic>? oProveedor = _getProveedorPorCodigo((mapValores['proveedor'] ?? '').trim());
    return (oProveedor == null) ? '' : (oProveedor['nombre'] ?? '').toString().trim();
  }

  /// Clic en la ficha de una pestaña (regla 32 de 00_03_01_ABMs): al abrir la pestaña Detalles se aplica la misma regla del comentario por defecto (_comentarRetencion), así el
  /// texto se escribe aunque el usuario vaya directo a Detalles. En modo consulta (campos deshabilitados) no se escribe nada.
  Map<String, String>? _alTocarPestana(String sGrupo, Map<String, String> mapValores, bool bModoEdicion) =>
      (!bModoEdicion || sGrupo != 'retDetalles') ? null : _comentarRetencion(mapValores);

  // ── Búsquedas asistidas de la cabecera (Sucursal, Proveedor y Timbrado N°) ───────────────

  /// Opciones de la Sucursal: el código viaja en el campo oculto 'sucursalCodigo' y lo que se ve es el texto 'Código - Nombre' (SUC_CNSUCU).
  Future<List<Map<String, String>>?> _buscarSucursales(Map<String, String> mapValores) async {
    if (_lstSucursales.isEmpty) return null;
    return _lstSucursales.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['codigo']   ?? '').toString().trim(),
      'etiqueta' : (o['etiqueta'] ?? '').toString(),
    }).toList();
  }

  /// Opciones del Proveedor: TODOS los proveedores de la caché; el código viaja en el campo 'proveedor' y lo que se ve es el texto 'Código - Nombre' (PRO_CNPROV) en
  /// 'proveedorEtiqueta'. Sin proveedores devuelve la lista vacía (no null): la búsqueda abre igual para poder dar de alta uno con el botón Agregar (ver _agregarProveedor).
  Future<List<Map<String, String>>?> _buscarProveedores(Map<String, String> mapValores) =>
      _oProveedores.buscarProveedores(mapValores, sClaveId: 'codigo');

  /// Ejercicio de la cabecera normalizado ('26' → '2026') y válido (ClaseCapValidar.validarEjercicio): vacío si falta o está a medio escribir. Lo usan la búsqueda de la Factura
  /// N° y su aviso cuando falta el Proveedor o el Ejercicio.
  String _getEjercicioValido(Map<String, String> mapValores) {
    final String sEjercicio = funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim());
    if (sEjercicio.isEmpty) return '';
    final String sIdioma = getIdioma();
    return (ClaseCapValidar.validarEjercicio(sEjercicio, ClaseIdiomas.getTexto('retEjercicio', sIdioma), sIdioma) == null) ? sEjercicio : '';
  }

  /// Opciones de la Factura N° (campo asistido escribible: con el campo vacío, ENTER abre la lista): las facturas (compras) del proveedor y del Ejercicio elegidos en la cabecera,
  /// por fecha descendente y luego por número (ClaseRetencionesProveedoresLogica.listFacturasProveedor). El número de la factura viaja como id y la etiqueta es el número, la
  /// fecha y el nombre del proveedor ('001-002-0000003 - 15/03/2026 - PROVEEDOR SA'; ClaseRetencionesProveedoresLogica.getEtiquetaFactura →
  /// ClaseComprobantesComun.getEtiquetaComprobante). Sin Proveedor o sin Ejercicio válido devuelve null: se muestra el aviso propio del campo
  /// ('retFaltaProveedorEjercicio', funcMensajeSinOpciones). Con Proveedor y Ejercicio pero sin facturas devuelve la lista vacía: el campo avisa que este proveedor no tiene
  /// ninguna Factura en este Ejercicio ('retSinFacturasProveedor').
  Future<List<Map<String, String>>?> _buscarFacturas(Map<String, String> mapValores) async {
    final String sProveedor = (mapValores['proveedor'] ?? '').trim();
    final String sEjercicio = _getEjercicioValido(mapValores);
    if (sProveedor.isEmpty || sEjercicio.isEmpty) return null;
    final List<Map<String, dynamic>> listFacturas = ClaseRetencionesProveedoresLogica.listFacturasProveedor(_lstCompras, sProveedor, sEjercicio);
    return listFacturas.map((Map<String, dynamic> o) => <String, String>{
      'id'       : ClaseRetencionesProveedoresLogica.getNumeroConMascaraFactura((o['numero'] ?? '').toString()),
      'etiqueta' : ClaseRetencionesProveedoresLogica.getEtiquetaFactura(o),
    }).toList();
  }

  /// Aviso del campo Factura N° cuando la búsqueda asistida no tiene nada que listar (funcMensajeSinOpciones): sin Proveedor o sin Ejercicio válido pide escribirlos primero
  /// ('retFaltaProveedorEjercicio'); con los dos datos avisa que este proveedor no tiene ninguna Factura en este Ejercicio ('retSinFacturasProveedor').
  String? _getMensajeSinFacturas(Map<String, String> mapValores) {
    final String sProveedor = (mapValores['proveedor'] ?? '').trim();
    final String sEjercicio = _getEjercicioValido(mapValores);
    final String sIdioma    = getIdioma();
    if (sProveedor.isEmpty || sEjercicio.isEmpty) return ClaseIdiomas.getTexto('retFaltaProveedorEjercicio', sIdioma);
    return ClaseIdiomas.getTexto('retSinFacturasProveedor', sIdioma);
  }

  /// Aviso del campo Timbrado N° cuando la búsqueda asistida no tiene nada que listar (ClaseCampoAbm.funcMensajeSinOpciones): 'retFaltaFecha' si falta la Fecha de la retención
  /// (la lista no se abre) y 'retSinTimbradosRetencion' si la Fecha es válida pero ningún timbrado propio activo que afecta a retenciones está vigente en esa Fecha. La
  /// decisión vive en ClaseRetencionesProveedoresLogica.getClaveMensajeSinTimbrados (único punto de cambio).
  String _getMensajeSinTimbrados(Map<String, String> mapValores) =>
      ClaseIdiomas.getTexto(ClaseRetencionesProveedoresLogica.getClaveMensajeSinTimbrados(mapValores), getIdioma());

  /// Validación de la Factura N° al salir del campo (funcValidarAlPerderFoco): la factura tiene que ser una compra del proveedor y del ejercicio elegidos en la cabecera. Con el
  /// Proveedor o el Ejercicio vacíos no avisa nada (los controla el obligatorio de cada campo); si el número existe en el ejercicio pero es de otro proveedor avisa
  /// 'retErrFacturaOtroProveedor' y, si ninguna compra del ejercicio tiene ese número, 'retErrFacturaProveedorNoExiste'. La regla vive en
  /// ClaseRetencionesProveedoresLogica.getClaveErrorFactura (la misma del Grabar).
  String? _validarFacturaAlSalir(String sValor, String sIdioma, Map<String, String> mapValores) {
    final String? sClave = ClaseRetencionesProveedoresLogica.getClaveErrorFactura(
      _lstCompras,
      sValor,
      (mapValores['proveedor'] ?? ''),
      (mapValores['ejercicio'] ?? ''),
    );
    return (sClave == null) ? null : ClaseIdiomas.getTexto(sClave, sIdioma);
  }

  /// Opciones del Timbrado N° (campo asistido escribible: ENTER con el campo vacío abre la lista): TODOS los timbrados PROPIOS ACTIVOS que AFECTAN A RETENCIONES
  /// (TIM_AFERET = 'T') y están vigentes en la Fecha de la retención ('fecha'). El filtro y el orden (fecha de inicio descendente y luego número) viven en
  /// ClaseRetencionesProveedoresLogica.listTimbradosRetencion: es la misma lista que usa el Grabar. El número de timbrado viaja como id y la etiqueta muestra el número con su
  /// vigencia traducida (ClaseTimbradosComun.getEtiquetaTimbrado). Sin Fecha de la retención válida devuelve null (la lista no se abre): el aviso propio del campo
  /// (funcMensajeSinOpciones → _getMensajeSinTimbrados, 'retFaltaFecha') sale de ahí, y con la Fecha pero sin timbrados elegibles la lista llega vacía y el aviso es
  /// 'retSinTimbradosRetencion'. La búsqueda NO tiene botón Agregar: el timbrado propio se da de alta en la pantalla Timbrados Propios.
  Future<List<Map<String, String>>?> _buscarTimbrados(Map<String, String> mapValores) async {
    final String sIdioma = getIdioma();
    final DateTime? fFecha = funcParsearFecha(mapValores['fecha'] ?? '');
    // Sin Fecha de la retención (vacía o a medio escribir) ningún timbrado es elegible: no se listan.
    if (fFecha == null) return null;
    final List<Map<String, dynamic>> listTimbrados = ClaseRetencionesProveedoresLogica.listTimbradosRetencion(_lstTimbradosPropios, fFecha);
    return listTimbrados.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['numero'] ?? '').toString().trim(),
      'etiqueta' : ClaseTimbradosComun.getEtiquetaTimbrado(o, sIdioma),
    }).toList();
  }

  /// Alta rápida de un Proveedor desde la búsqueda asistida del campo Proveedor (botón Agregar): la ventana genérica (funcMostrarAltaRapidaAsistida) con los mismos campos, reglas y
  /// validaciones que la pantalla Proveedores (ClaseProveedoresComun, vía ClaseProveedoresAsistido). Devuelve la opción {id: código, etiqueta: 'Código - Nombre'} del proveedor grabado,
  /// que el campo elige como si viniera de la lista.
  Future<Map<String, String>?> _agregarProveedor(Map<String, String> mapValores) =>
      _oProveedores.agregarProveedor(context, sClaveId: 'codigo');

  // ── Auto-cálculos de la cabecera ─────────────────────────────────────────────────────────

  /// Auto-cálculos de la cabecera: los del Grupo 2 (ClaseRetencionesProveedoresLogica.actualizarCampos) más los datos que se copian de la sucursal y del proveedor (etiqueta
  /// visible 'Código - Nombre', tipo de identificación e identificación), la vigencia del Timbrado N°, la depuración de la Factura N° cuando deja de corresponder al proveedor o
  /// al ejercicio elegidos y el vínculo de la Factura N° con su compra cuando todavía no lo tiene (al elegirla de la búsqueda asistida, ver _vincularFactura). El Grupo 2 se
  /// recalcula dos veces: la segunda, ya con el Valor de la transacción sin I.V.A. y el I.V.A. incluido de la factura, para que los importes retenidos y los dos totales salgan
  /// con ellos.
  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) {
    final Map<String, String> mapCambios = <String, String>{};
    final Map<String, String>? mapLogica = ClaseRetencionesProveedoresLogica.actualizarCampos(mapValores);
    if (mapLogica != null) mapCambios.addAll(mapLogica);
    final Map<String, String> mapFinal = <String, String>{...mapValores, ...mapCambios};
    final Map<String, String> mapSucursal = _completarSucursal(mapFinal);
    mapCambios.addAll(mapSucursal);
    mapFinal.addAll(mapSucursal);
    final Map<String, String> mapProveedor = _completarProveedor(mapFinal);
    mapCambios.addAll(mapProveedor);
    mapFinal.addAll(mapProveedor);
    mapCambios.addAll(_completarVigenciaTimbrado(mapFinal));
    final Map<String, String> mapDepuracion = _depurarFactura(mapFinal);
    mapCambios.addAll(mapDepuracion);
    if (mapDepuracion.isNotEmpty) mapFinal.addAll(mapDepuracion);
    final Map<String, String> mapVinculo = _vincularFactura(mapFinal);
    mapCambios.addAll(mapVinculo);
    mapFinal.addAll(mapVinculo);
    // Segunda pasada del Grupo 2: el Valor de la transacción sin I.V.A. y el I.V.A. incluido que acaban de copiar (o vaciar) _depurarFactura y _vincularFactura cambian los dos
    // importes retenidos y los dos totales; la primera pasada los calculó con los valores anteriores y, al elegir la Factura N° de la búsqueda asistida, quedaban en 0.
    final Map<String, String>? mapLogicaFinal = ClaseRetencionesProveedoresLogica.actualizarCampos(mapFinal);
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

  /// Proveedor: completa la etiqueta visible ('Código - Nombre'), el tipo de identificación y la identificación con los datos del proveedor elegido; los dos datos se muestran
  /// deshabilitados (si hay que cambiarlos se hace en la tabla Proveedores).
  Map<String, String> _completarProveedor(Map<String, String> mapValores) {
    final String sCodigo = (mapValores['proveedor'] ?? '').trim();
    final Map<String, dynamic>? oProveedor = _getProveedorPorCodigo(sCodigo);
    if (oProveedor == null) {
      if (sCodigo.isNotEmpty) return <String, String>{};
      return <String, String>{
        'proveedorEtiqueta'  : '',
        'tipoIdentificacion' : ClaseTipoIdentificacion.ruc,
        'identificacion'     : '',
      };
    }
    return <String, String>{
      'proveedorEtiqueta'  : ClaseProveedoresComun.getEtiqueta(oProveedor),
      'tipoIdentificacion' : _getTipoIdentificacionProveedor(oProveedor),
      'identificacion'     : (oProveedor['numeroDocumento'] ?? '').toString().trim(),
    };
  }

  /// Tipo de identificación del proveedor para el combo: el valor de la app que manda la API (RUC, CI, PAS, CEX, SD o DIP) o, si la API todavía no lo manda resuelto, se deriva
  /// del código de TIPOS_DOC_ID del proveedor (tipoDocumentoCodigo). El combo nunca queda vacío: sin ningún dato vale R.U.C.
  String _getTipoIdentificacionProveedor(Map<String, dynamic> oProveedor) {
    final String sTipo = (oProveedor['tipoIdentificacion'] ?? '').toString().trim();
    if (ClaseTipoIdentificacion.listValores.contains(sTipo)) return sTipo;
    return ClaseTipoIdentificacion.getValorDesdeCodigoTdi((oProveedor['tipoDocumentoCodigo'] ?? '').toString());
  }

  /// Timbrado N°: completa la vigencia desde y hasta con las fechas del timbrado propio activo que AFECTA A RETENCIONES y cuyo número coincide con el escrito. Si el número está
  /// repetido en más de un timbrado activo la vigencia queda vacía y el aviso sale al grabar (ClaseIdiomas 'retErrTimbradoAmbig'). La resolución por número vive en
  /// ClaseRetencionesProveedoresLogica.listTimbradosPorNumero (solo los que afectan a retenciones).
  Map<String, String> _completarVigenciaTimbrado(Map<String, String> mapValores) {
    final String sTimbrado = (mapValores['timbrado'] ?? '').trim();
    if (sTimbrado.isEmpty) return <String, String>{'vigenteDesde': '', 'vigenteHasta': ''};
    if (!RegExp(r'^\d{8}$').hasMatch(sTimbrado)) return <String, String>{};
    final List<Map<String, dynamic>> listTimbrados = ClaseRetencionesProveedoresLogica.listTimbradosPorNumero(_lstTimbradosPropios, sTimbrado);
    if (listTimbrados.length != 1) return <String, String>{'vigenteDesde': '', 'vigenteHasta': ''};
    return <String, String>{
      'vigenteDesde' : (listTimbrados.first['fechaInicio'] ?? '').toString().trim(),
      'vigenteHasta' : (listTimbrados.first['fechaFin']    ?? '').toString().trim(),
    };
  }

  /// Factura N°: si la compra enlazada (campo oculto 'compraId') ya no es del proveedor o del ejercicio elegidos, se limpian la Factura N° y los cinco importes de la factura.
  Map<String, String> _depurarFactura(Map<String, String> mapValores) {
    final String sCompraId = (mapValores['compraId'] ?? '').trim();
    if (sCompraId.isEmpty) return <String, String>{};
    final Map<String, dynamic>? oCompra = _getCompraPorId(sCompraId);
    if (oCompra == null) return <String, String>{};
    final String sProveedorCompra = (oCompra['proveedorCodigo'] ?? '').toString().trim();
    final String sProveedor       = (mapValores['proveedor'] ?? '').trim();
    final String sEjercicio       = funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim());
    final String sEjeCompra       = funcNormalizarEjercicio((oCompra['ejercicio'] ?? '').toString().trim());
    if (sProveedorCompra == sProveedor && sEjeCompra == sEjercicio) return <String, String>{};
    return <String, String>{
      'factura'                : '',
      'compraId'               : '',
      'fechaFactura'           : '',
      'exentas'                : '',
      'gravadas'               : '',
      'iva'                    : '',
      'total'                  : '',
      'valorTransaccionSinIva' : '',
      'ivaIncluido'            : '',
    };
  }

  /// Los seis datos que se copian de una compra: el identificador de la compra (campo oculto 'compraId', CMC_IDENTI) y los cinco importes de la factura: Fecha Factura,
  /// Exentas, Gravadas (Gravadas 10% + Gravadas 5%), I.V.A. (I.V.A. 10% + I.V.A. 5%) y Total. El Valor de la transacción sin I.V.A. es Exentas + Gravadas y el I.V.A.
  /// incluido en la transacción es el I.V.A. de la compra.
  Map<String, String> _getMapCompra(Map<String, dynamic> oCompra) {
    final double dExentas    = funcParsearNumero((oCompra['exentas']    ?? '').toString()) ?? 0;
    final double dGravadas10 = funcParsearNumero((oCompra['gravadas10'] ?? '').toString()) ?? 0;
    final double dGravadas5  = funcParsearNumero((oCompra['gravadas5']  ?? '').toString()) ?? 0;
    final double dIva10      = funcParsearNumero((oCompra['iva10']      ?? '').toString()) ?? 0;
    final double dIva5       = funcParsearNumero((oCompra['iva5']       ?? '').toString()) ?? 0;
    final double dGravadas   = dGravadas10 + dGravadas5;
    final double dIva        = dIva10 + dIva5;
    final dynamic oCompraId  = oCompra['identificador'];
    return <String, String>{
      'compraId'               : (oCompraId is num) ? oCompraId.toInt().toString() : (int.tryParse('$oCompraId') ?? 0).toString(),
      'fechaFactura'           : (oCompra['fecha'] ?? '').toString(),
      'exentas'                : funcImporteATexto(oCompra['exentas']),
      'gravadas'               : funcImporteATexto(dGravadas),
      'iva'                    : funcImporteATexto(dIva),
      'total'                  : funcImporteATexto(oCompra['total']),
      'valorTransaccionSinIva' : funcImporteATexto(dExentas + dGravadas),
      'ivaIncluido'            : funcImporteATexto(dIva),
    };
  }

  /// Factura N° sin compra enlazada: si la retención todavía no tiene 'compraId' y el número escrito es el de una compra del proveedor y del ejercicio, copia los seis datos de
  /// la factura (_getMapCompra). Es el vínculo de la Factura N° cuando se elige de la búsqueda asistida (el campo toma el número y el foco avanza sin pasar por
  /// funcAlPerderFocoCampos): nunca pisa una compra ya enlazada ni borra nada si la compra no está. Lo llama _actualizarCampos después de _depurarFactura.
  Map<String, String> _vincularFactura(Map<String, String> mapValores) {
    if ((mapValores['compraId'] ?? '').trim().isNotEmpty) return <String, String>{};
    final String sFactura = ClaseRetencionesProveedoresLogica.getNumeroFactura((mapValores['factura'] ?? '').toString());
    if (sFactura.isEmpty) return <String, String>{};
    final Map<String, dynamic>? oCompra = ClaseRetencionesProveedoresLogica.getCompraDeFactura(
      _lstCompras,
      sFactura,
      (mapValores['proveedor'] ?? '').trim(),
      funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim()),
    );
    if (oCompra == null) return <String, String>{};
    return _getMapCompra(oCompra);
  }

  /// Factura N° al salir del campo (funcAlPerderFocoCampos): busca la compra del proveedor en el ejercicio (mismo número, proveedor y ejercicio, por los dígitos del número) y
  /// copia su identificador (campo oculto 'compraId') y los cinco importes de la factura (ver _getMapCompra), con el Valor de la transacción sin I.V.A. y el I.V.A. incluido en
  /// la transacción que salen de esos mismos importes. Si la compra no está, los importes y el identificador quedan vacíos (el aviso sale al salir del campo y al grabar:
  /// ClaseIdiomas 'retErrFacturaProveedorNoExiste' o 'retErrFacturaOtroProveedor'). El número se completa con la máscara antes de buscar ('001-002-3' →
  /// '001-002-0000003'). La búsqueda vive en ClaseRetencionesProveedoresLogica.getCompraDeFactura.
  Map<String, String> _completarFactura(String sValor, Map<String, String> mapValores) {
    final String sFactura = ClaseRetencionesProveedoresLogica.getNumeroFactura(sValor);
    final Map<String, String> mapVacio = <String, String>{
      'compraId'               : '',
      'fechaFactura'           : '',
      'exentas'                : '',
      'gravadas'               : '',
      'iva'                    : '',
      'total'                  : '',
      'valorTransaccionSinIva' : '',
      'ivaIncluido'            : '',
    };
    if (sFactura.isEmpty) return mapVacio;
    final String sProveedor = (mapValores['proveedor'] ?? '').trim();
    final String sEjercicio = funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim());
    final Map<String, dynamic>? oCompra = ClaseRetencionesProveedoresLogica.getCompraDeFactura(_lstCompras, sFactura, sProveedor, sEjercicio);
    if (oCompra == null) return mapVacio;
    return _getMapCompra(oCompra);
  }

  // ── Detalle automático del asiento (Cuentas Asignadas) ───────────────────────────────────

  /// Compra enlazada a la Factura N° (campo oculto 'compraId'): su tipo de documento decide las cuentas del asiento automático (al contado o a crédito). Null si la retención
  /// todavía no tiene factura enlazada o si la compra no está en la caché.
  Map<String, dynamic>? _getCompraEnlazada(Map<String, String> mapValores) => _getCompraPorId((mapValores['compraId'] ?? '').trim());

  /// Firma de la cabecera para el detalle automático: el ejercicio, la sucursal, el tipo de documento de la compra enlazada, el NOMBRE del proveedor (es el texto del Concepto
  /// por defecto de las filas, clave 'retConceptoRetencion') y los dos importes retenidos (los datos que deciden las filas del asiento). El comentario queda afuera a
  /// propósito: escribir el Concepto en la grilla no pisa las filas.
  String _getFirmaAsiento(Map<String, String> mapValores) {
    final List<String> listPartes = <String>[
      funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim()),
      (mapValores['sucursal'] ?? '').trim(),
      ((_getCompraEnlazada(mapValores)?['tipoDocumento']) ?? '').toString().trim(),
      _getNombreProveedor(mapValores),
      for (final String sClave in ClaseRetencionesProveedoresLogica.listClavesImportesRetencion) (mapValores[sClave] ?? '').trim(),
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

  /// Detalle automático del asiento de la retención (NOTA 31-dic-2026 de 02_04_01_Archivo_Retenciones_Proveedores): arma las filas de la grilla con los importes retenidos y
  /// las Cuentas Asignadas de la pestaña Retenciones a Proveedores del ejercicio y la sucursal (la regla vive en ClaseRetencionesProveedoresLogica.generarDetallesAsiento; el
  /// tipo de documento de la compra enlazada viaja en la clave 'tipoDocumento' y decide las cuentas al contado o a crédito). Devuelve null (la grilla no se toca) si la
  /// cabecera no cambió desde el último armado (firma igual: cargar un registro de la grilla lateral, grabar, cancelar...), si no hay ejercicio o sucursal reconocida, si no hay
  /// Cuentas Asignadas para esa combinación o si el Plan vino vacío (sin Plan no se puede resolver ninguna cuenta y las filas que haya se conservan; el armado se reintenta en
  /// el próximo cambio).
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
      'tipoDocumento': ((_getCompraEnlazada(mapValores)?['tipoDocumento']) ?? '').toString().trim(),
    };
    // Concepto por defecto de cada fila: 'Retención de <Proveedor>' (el nombre del proveedor, sin el código); después el usuario lo puede cambiar en la grilla.
    final String sConcepto = ClaseRetencionesProveedoresLogica.getConceptoRetencion(_getNombreProveedor(mapValores), getIdioma());
    return ClaseRetencionesProveedoresLogica.generarDetallesAsiento(mapAsiento, oAsignadas, lstPlan, sConcepto: sConcepto);
  }

  /// Ventana de aviso con el error de la cuenta o la subcuenta escrita en una fila (la arma ClasePlanCuentasAsistido al resolver la celda).
  Future<void> _avisarCuentaNoAsentable(String sMensaje) async {
    if (!mounted) return;
    final String sIdioma = getIdioma();
    await funcMostrarAdvertencia(context, sIdioma, ClaseIdiomas.getTexto('aplicacion', sIdioma), sMensaje);
  }

  // ── Grabación y borrado ─────────────────────────────────────────────────

  /// Graba la retención en el backend. Antes de enviar se validan la sucursal, el proveedor, el timbrado y la factura contra los datos cargados (el timbrado tiene que existir
  /// activo, AFECTAR A RETENCIONES y estar vigente en la Fecha de la retención: si el número está repetido en más de un timbrado activo que afecte a retenciones no se puede
  /// identificar y no se graba; la factura es la compra del proveedor en el ejercicio) y cada fila del detalle contra el Plan asentable del ejercicio y la sucursal. Al servidor
  /// viajan los IDENTIFICADORES de los registros relacionados (sucursal, proveedor, timbrado, factura y cuenta de cada fila), nunca códigos ni nombres. Al grabar OK se recarga
  /// la lista.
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

    final String sProveedorCodigo = (oRegistro['proveedor'] ?? '').toString().trim();
    final Map<String, dynamic>? oProveedor = _getProveedorPorCodigo(sProveedorCodigo);
    if (oProveedor == null) return ClaseIdiomas.getTexto('retErrProveedorNoExiste', sIdioma);
    final int iProveedor = (oProveedor['identificador'] as num?)?.toInt() ?? 0;
    if (iProveedor <= 0) return ClaseIdiomas.getTexto('retErrProveedorNoExiste', sIdioma);

    // Timbrado N°: se resuelve por su número entre los timbrados PROPIOS activos que AFECTAN A RETENCIONES (TIM_AFERET = 'T'). Tiene que haber uno solo (si el número está
    // repetido en más de un timbrado activo que afecte a retenciones no se puede identificar) y estar VIGENTE en la Fecha de la retención (ClaseTimbradosComun.esVigenteEnFecha:
    // desde la Fecha de inicio inclusive y hasta la Fecha de fin inclusive; sin Fecha de fin vale hasta el 31/12/2099). Con la Fecha de la retención vacía ningún timbrado es
    // elegible. Un número que solo existe en timbrados que NO afectan a retenciones se rechaza con retErrTimbradoNoAfecta (si no existe ningún timbrado activo con ese número,
    // retErrTimbradoNoExiste). Al backend va su identificador (TIM_IDENTI).
    final String sTimbrado = (oRegistro['timbrado'] ?? '').toString().trim();
    if (sTimbrado.isEmpty) {
      return ClaseIdiomas.getTexto('validObligatorio', sIdioma).replaceAll('{0}', ClaseIdiomas.getTexto('retTimbrado', sIdioma));
    }
    final List<Map<String, dynamic>> listTimbrados = ClaseRetencionesProveedoresLogica.listTimbradosPorNumero(_lstTimbradosPropios, sTimbrado);
    if (listTimbrados.isEmpty) {
      final List<Map<String, dynamic>> listTodos = ClaseRetencionesProveedoresLogica.listTimbradosPorNumero(_lstTimbradosPropios, sTimbrado, bSoloDeRetencion: false);
      if (listTodos.isEmpty) return ClaseIdiomas.getTexto('retErrTimbradoNoExiste', sIdioma);
      return ClaseIdiomas.getTexto('retErrTimbradoNoAfecta', sIdioma);
    }
    if (listTimbrados.length > 1) return ClaseIdiomas.getTexto('retErrTimbradoPropioAmbig', sIdioma);
    final Map<String, dynamic> oTimbrado = listTimbrados.first;
    final DateTime? fFechaRetencion = funcParsearFecha((oRegistro['fecha'] ?? '').toString());
    if (!ClaseTimbradosComun.esVigenteEnFecha(oTimbrado, fFechaRetencion)) return ClaseIdiomas.getTexto('retErrTimbradoNoVigente', sIdioma);
    final int iTimbradoId = (oTimbrado['identificador'] as num?)?.toInt() ?? 0;
    if (iTimbradoId <= 0) return ClaseIdiomas.getTexto('retErrTimbradoNoExiste', sIdioma);

    // Factura N°: la compra enlazada (campo oculto 'compraId') tiene que estar en la caché del servidor y ser del proveedor y del ejercicio de la retención. Si es de OTRO
    // proveedor el aviso es 'retErrFacturaOtroProveedor' (la Factura N° que existe es de otro proveedor), y si no existe en el ejercicio 'retErrFacturaProveedorNoExiste'. Al
    // backend va su identificador (CMC_IDENTI), nunca el número.
    final String sCompraId = (oRegistro['compraId'] ?? '').toString().trim();
    final Map<String, dynamic>? oCompra = _getCompraPorId(sCompraId);
    if (oCompra == null) return ClaseIdiomas.getTexto('retErrFacturaProveedorNoExiste', sIdioma);
    if ((oCompra['proveedorCodigo'] ?? '').toString().trim() != sProveedorCodigo) return ClaseIdiomas.getTexto('retErrFacturaOtroProveedor', sIdioma);
    if (funcNormalizarEjercicio((oCompra['ejercicio'] ?? '').toString().trim()) != sEjercicio) return ClaseIdiomas.getTexto('retErrFacturaProveedorNoExiste', sIdioma);
    final int iFacturaId = (oCompra['identificador'] as num?)?.toInt() ?? 0;
    if (iFacturaId <= 0) return ClaseIdiomas.getTexto('retErrFacturaProveedorNoExiste', sIdioma);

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
        listDetalles.add(ClaseRetencionesProveedoresDatos.detalleGrabar(mapFila, oCuenta!));
      }
    }

    final String? sError = await _oContaService.grabarRetencionProveedor(
        ClaseRetencionesProveedoresDatos.cuerpoGrabar(oRegistro, iEjercicio, iSucursal, iProveedor, iTimbradoId, iFacturaId, listDetalles));
    if (sError == null) await _cargarRetenciones();
    return sError;
  }

  Future<String?> _borrarRetencion(Map<String, dynamic> oRegistro) async {
    final int iServidor      = ClaseRetencionesProveedoresDatos.getServidor(oRegistro);
    final int iIdentificador = ClaseRetencionesProveedoresDatos.getIdentificador(oRegistro);
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdentificador, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarRetencionProveedor(iServidor, iIdentificador);
    if (sError == null) await _cargarRetenciones();
    return sError;
  }

}
