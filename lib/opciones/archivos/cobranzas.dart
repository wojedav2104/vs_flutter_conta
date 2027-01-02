import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/clientes_asistido.dart';
import '../../generales/modelos/documentos.dart';
import '../../generales/modelos/plan_cuentas.dart';
import '../../generales/modelos/plan_cuentas_asistido.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/clientes_comun.dart';
import '../../generales/varios/facturas_comun.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';
import '../../generales/widgets/ventana_mensaje.dart';

import '../tablas/empresa.dart';

import 'cobranzas_campos.dart';
import 'cobranzas_datos.dart';
import 'cobranzas_logica.dart';

/// Pantalla de Cobranzas (Archivos, 1.3 del menú lateral; cabecera + grilla editable de detalles), conectada al backend (/api/conta/cobranzas).
///
/// Una cobranza es el pago de una factura (una venta) de un cliente: la cabecera lleva el Ejercicio, la Sucursal, la Fecha, el Recibo N°, el Cliente (con su Tipo de
/// identificación e Identificación N°, deshabilitados porque salen de la tabla Clientes), la Factura N° (la venta del cliente, de CUALQUIER ejercicio, con su Fecha Factura y su
/// Total, deshabilitados) y los Comentarios; la pestaña Detalles lleva el Monto cobrado y la grilla de filas del asiento. Los campos viven en cobranzas_campos.dart, la lógica y
/// las validaciones en cobranzas_logica.dart y la conversión de datos con el backend en cobranzas_datos.dart.
///
/// El Ejercicio de la cabecera es el de la COBRANZA (el de su asiento y el que se usa para las Cuentas Asignadas y el Plan de Cuentas): la factura cobrada puede ser de ese
/// ejercicio o de cualquiera anterior, con la sola condición de que la Fecha de la cobranza no sea anterior a la Fecha de la factura.
///
/// Al backend (POST /api/conta/cobranzas) los registros de tablas relacionadas viajan SIEMPRE por su IDENTIFICADOR (sucursal, cliente, factura y cuenta de cada fila), nunca
/// por un código ni por un nombre. El Ejercicio y el Cliente NO son columnas de COBRANZASCAB: el Cliente sale de la factura cobrada (CBC_IDEFAC = VTC_IDENTI) y el Ejercicio es
/// el de la cobranza (el del asiento). Las filas del detalle son las del asiento: se arman solas con el Monto cobrado y las Cuentas Asignadas de la pestaña Cobranzas (ver
/// _actualizarDetalles) y la suma del Debe y la del Haber tienen que ser iguales al Monto cobrado.
class ClaseCobranzas extends StatefulWidget {

  const ClaseCobranzas({
    super.key,
    required this.oPreferencias,
  });

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseCobranzas> createState() => ClaseEstadoCobranzas();
}

class ClaseEstadoCobranzas extends State<ClaseCobranzas> {

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  /// Plan de cuentas del detalle: el mismo objeto de todas las pantallas que piden una cuenta.
  late final ClasePlanCuentasAsistido _oPlanCuentas = ClasePlanCuentasAsistido(
    funcAvisar    : _avisarCuentaNoAsentable,
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  /// Clientes del servidor: caché y búsqueda asistida del campo Cliente (sin botón Agregar: el cliente que paga ya existe y se da de alta en la pantalla Clientes).
  late final ClaseClientesAsistido _oClientes = ClaseClientesAsistido(
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  late final List<ClaseCampoAbm>        listCamposCabecera;
  late final List<ClaseCampoAbm>        listCamposDetalle;
  List<Map<String, dynamic>>           listRegistros = <Map<String, dynamic>>[];

  /// Sucursales y ventas del servidor: alimentan las búsquedas asistidas y los datos que se copian a la cabecera (la etiqueta 'Código - Nombre' de la sucursal, la del
  /// cliente, su tipo de identificación, su identificación y la Fecha Factura y el Total de la Factura N°). Los clientes viven en _oClientes.
  List<Map<String, dynamic>> _lstSucursales = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _lstVentas     = <Map<String, dynamic>>[];

  /// Registro de la Empresa (GET /api/conta/empresa): de él sale el Ejercicio por defecto de la cabecera (ClaseEmpresa.getEjercicioContable); null si no está cargado.
  Map<String, dynamic>? _oEmpresa;

  /// Cuentas Asignadas de todos los ejercicios y sucursales: con ellas se arma el asiento automático de la cobranza (ClaseCobranzasLogica.generarDetallesAsiento).
  List<Map<String, dynamic>> _lstCuentasAsignadas = <Map<String, dynamic>>[];

  /// Firma de la cabecera con la que se generó el detalle automático del asiento (ejercicio, sucursal, el nombre del cliente —es el texto del Concepto por defecto de las
  /// filas— y el Monto cobrado): el detalle se vuelve a armar solo cuando la firma cambia, así las filas cargadas de una cobranza existente no se pisan si el usuario no toca
  /// ninguno de esos datos.
  String _sFirmaAsiento = '';

  /// Futuro del armado del detalle automático que está en curso y su firma: mientras el armado de la misma firma está en curso, los pedidos nuevos comparten su resultado
  /// (ver _actualizarDetalles).
  Future<List<Map<String, String>>?>? _oDetalleEnCurso;
  String _sFirmaEnCurso = '';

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
      _oContaService.listarVentas(),
      _oContaService.listarCuentasAsignadas(),
      _oContaService.listarEmpresas(),
    ]);
    _lstSucursales         = listRespuestas[0];
    _oClientes.lstClientes = listRespuestas[1];
    _lstVentas             = listRespuestas[2];
    _lstCuentasAsignadas   = listRespuestas[3];
    _oEmpresa              = listRespuestas[4].isEmpty ? null : listRespuestas[4].first;
    final String sIdioma = getIdioma();
    listCamposCabecera = ClaseCobranzasCampos.crearCamposCabecera(
      funcBuscarClientes     : _buscarClientes,
      funcBuscarFacturas     : _buscarFacturas,
      funcBuscarSucursales   : _buscarSucursales,
      funcComentario         : _comentarCobranza,
      funcCompletarFactura   : _completarFactura,
      funcMensajeSinFacturas : _getMensajeSinFacturas,
      funcValidarFactura     : _validarFacturaAlSalir,
      funcValidarFecha       : _validarFechaAlSalir,
      sEjercicio             : ClaseEmpresa.getEjercicioContable(_oEmpresa).toString(),
      sIdioma                : sIdioma,
      sSucursal              : _getSucursalPorDefecto(),
    );
    listCamposDetalle = ClaseCobranzasCampos.crearCamposDetalle(
      funcBuscarCuentas     : _oPlanCuentas.buscarCuentas,
      funcBuscarSubcuentas  : _oPlanCuentas.buscarSubcuentas,
      funcResolverCuenta    : _oPlanCuentas.resolverCuenta,
      funcResolverSubcuenta : _oPlanCuentas.resolverSubcuenta,
      sIdioma               : sIdioma,
    );
    await _cargarCobranzas();
    if (mounted) setState(() => _bCargado = true);
  }

  // ── Sucursal, cliente y venta del servidor (caché de la pantalla) ──────────────────────

  /// Código de la primera sucursal del servidor: valor por defecto del campo Sucursal al agregar una cobranza.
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
        appBar : AppBar(title: Text(ClaseIdiomas.getTexto('menuCobranzas', getIdioma()))),
        body   : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioCabeceraDetalle(
      funcActualizarCampos   : _actualizarCampos,
      funcActualizarDetalles : _actualizarDetalles,
      funcAlPerderFoco       : _alPerderFocoCampo,
      funcAlTocarPestana     : _alTocarPestana,
      funcBorrar             : _borrarCobranza,
      funcGrabar             : _grabarCobranza,
      funcValidarRegistro    : _validarRegistro,
      listCamposCabecera     : listCamposCabecera,
      listCamposDetalle      : listCamposDetalle,
      listRegistros          : listRegistros,
      oPreferencias          : widget.oPreferencias,
      sClaveCampoAlPie       : 'comentarios',
      sGrupoConDetalles      : 'cobDetalles',
      sTitulo                : ClaseIdiomas.getTexto('menuCobranzas', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  /// Ventana de aviso con el error de la cuenta o la subcuenta escrita en una fila (la arma ClasePlanCuentasAsistido al resolver la celda).
  Future<void> _avisarCuentaNoAsentable(String sMensaje) async {
    if (!mounted) return;
    final String sIdioma = getIdioma();
    await funcMostrarAdvertencia(context, sIdioma, ClaseIdiomas.getTexto('aplicacion', sIdioma), sMensaje);
  }

  Future<void> _cargarCobranzas() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarCobranzas();
    if (!mounted) return;
    setState(() => listRegistros = ClaseCobranzasDatos.listCobranzasDesdeApi(lst));
  }

  String? _validarRegistro(Map<String, dynamic> oRegistro) =>
      ClaseCobranzasLogica.validarRegistro(oRegistro, getIdioma(), listVentas: _lstVentas);

  /// Transformación de la cabecera al salir de un campo: el Ejercicio tecleado con 2 dígitos se completa al año de 4 dígitos ('26' → '2026'); los demás campos no cambian (la
  /// Fecha Factura y el Total los copia funcCompletarFactura, que es funcAlPerderFocoCampos del campo factura; el comentario por defecto lo aplica _comentarCobranza, que es
  /// funcAlPerderFocoCampos de los campos Fecha, Cliente y Recibo N°).
  String? _alPerderFocoCampo(String sClave, String sValor, Map<String, String> mapValores) =>
      (sClave == 'ejercicio') ? funcCompletarEjercicio(sValor) : null;

  /// Comentario por defecto de la cobranza (la misma regla del comentario por defecto de Compras, regla 32 de 00_03_01_ABMs): el campo Comentarios sale vacío o con el texto de
  /// la regla; en los dos casos se recalcula con el NOMBRE del cliente (%C, no 'Código - Nombre'), la Fecha de la cobranza (%D) y el Recibo N° (%N) de mapValores ('Cobranza
  /// realizada por %C en fecha %D según recibo N° %N', regla en ClaseCobranzasLogica.comentarioPorDefecto) y, si falta alguno de los tres datos, el texto de la regla se borra.
  /// El comentario escrito por el usuario nunca se pisa. La llaman los campos Fecha, Cliente y Recibo N° al salir del campo (funcAlPerderFocoCampos) y el clic en la ficha de la
  /// pestaña Detalles (_alTocarPestana).
  Map<String, String>? _comentarCobranza(Map<String, String> mapValores) =>
      ClaseCobranzasLogica.comentarioPorDefecto(mapValores, _getNombreCliente(mapValores), getIdioma());

  /// Nombre del cliente de la cabecera (el de la caché, SIN el código: 'MARIA BENITEZ' y no 'MA0001 - MARIA BENITEZ'), '' si el campo está vacío o el cliente no está en la
  /// caché. Es el texto que va en el Concepto por defecto de las filas del asiento automático y en el comentario por defecto de la cobranza.
  String _getNombreCliente(Map<String, String> mapValores) {
    final Map<String, dynamic>? oCliente = _getClientePorCodigo((mapValores['clienteCodigo'] ?? '').trim());
    return (oCliente == null) ? '' : (oCliente['nombre'] ?? '').toString().trim();
  }

  /// Clic en la ficha de una pestaña (regla 32 de 00_03_01_ABMs): al abrir la pestaña Detalles se aplica la misma regla del comentario por defecto (_comentarCobranza), así el
  /// texto se escribe aunque el usuario vaya directo a Detalles. En modo consulta (campos deshabilitados) no se escribe nada.
  Map<String, String>? _alTocarPestana(String sGrupo, Map<String, String> mapValores, bool bModoEdicion) =>
      (!bModoEdicion || sGrupo != 'cobDetalles') ? null : _comentarCobranza(mapValores);

  // ── Búsquedas asistidas de la cabecera (Sucursal, Cliente y Factura N°) ──────────────────

  /// Opciones de la Sucursal: el código viaja en el campo oculto 'sucursalCodigo' y lo que se ve es el texto 'Código - Nombre' (SUC_CNSUCU).
  Future<List<Map<String, String>>?> _buscarSucursales(Map<String, String> mapValores) async {
    if (_lstSucursales.isEmpty) return null;
    return _lstSucursales.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['codigo']   ?? '').toString().trim(),
      'etiqueta' : (o['etiqueta'] ?? '').toString(),
    }).toList();
  }

  /// Opciones del Cliente: TODOS los clientes de la caché; el código viaja en el campo oculto 'clienteCodigo' y lo que se ve es el texto 'Código - Nombre' (CLI_CNCLIE).
  /// Sin clientes devuelve la lista vacía: el campo avisa "No se encontró ningún registro" y la búsqueda no abre (el cliente se da de alta en la pantalla Clientes; aquí no hay
  /// botón Agregar).
  Future<List<Map<String, String>>?> _buscarClientes(Map<String, String> mapValores) =>
      _oClientes.buscarClientes(mapValores, sClaveId: 'codigo');

  /// Opciones de la Factura N° (campo asistido escribible: con el campo vacío, ENTER abre la lista): las facturas (ventas) del cliente elegido en la cabecera de CUALQUIER
  /// ejercicio (la factura puede ser de un ejercicio anterior; el Ejercicio de la cabecera es el de la cobranza), por fecha descendente y luego por número
  /// (ClaseFacturasComun.listFacturasCliente con bCualquierEjercicio). El número de la factura viaja como id y la etiqueta es el número, la fecha y el nombre del cliente
  /// ('001-002-0000003 - 15/03/2026 - JUAN PEREZ'; ClaseFacturasComun.getEtiquetaFactura → ClaseComprobantesComun.getEtiquetaComprobante). Sin Cliente devuelve null: se
  /// muestra el aviso propio del campo ('cobFaltaCliente', funcMensajeSinOpciones). Con Cliente pero sin facturas devuelve la lista vacía: el campo avisa que este cliente no tiene
  /// ninguna Factura ('cobSinFacturasCliente').
  Future<List<Map<String, String>>?> _buscarFacturas(Map<String, String> mapValores) async {
    final String sCliente = (mapValores['clienteCodigo'] ?? '').trim();
    if (sCliente.isEmpty) return null;
    final List<Map<String, dynamic>> listFacturas = ClaseFacturasComun.listFacturasCliente(
      _lstVentas, sCliente, (mapValores['ejercicio'] ?? ''), bCualquierEjercicio: true,
    );
    return listFacturas.map((Map<String, dynamic> o) => <String, String>{
      'id'       : ClaseFacturasComun.getNumeroConMascaraFactura((o['numero'] ?? '').toString()),
      'etiqueta' : ClaseFacturasComun.getEtiquetaFactura(o),
    }).toList();
  }

  /// Aviso del campo Factura N° cuando la búsqueda asistida no tiene nada que listar (funcMensajeSinOpciones): sin Cliente pide escribirlo primero ('cobFaltaCliente'); con
  /// Cliente avisa que este cliente no tiene ninguna Factura ('cobSinFacturasCliente').
  String? _getMensajeSinFacturas(Map<String, String> mapValores) {
    final String sCliente = (mapValores['clienteCodigo'] ?? '').trim();
    final String sIdioma  = getIdioma();
    if (sCliente.isEmpty) return ClaseIdiomas.getTexto('cobFaltaCliente', sIdioma);
    return ClaseIdiomas.getTexto('cobSinFacturasCliente', sIdioma);
  }

  /// Validación de la Factura N° al salir del campo (funcValidarAlPerderFoco): la factura tiene que ser una venta del cliente elegido en la cabecera, de cualquier ejercicio (el
  /// Ejercicio de la cabecera es el de la cobranza), y la Fecha de la cobranza no puede ser anterior a la Fecha de la factura. Con el Cliente vacío no avisa nada (lo controla el
  /// obligatorio del campo); si el número existe pero es de otro cliente avisa 'cobErrFacturaOtroCliente' y, si ninguna venta del cliente tiene ese número (en ningún ejercicio),
  /// 'cobErrFacturaNoExiste'. La regla vive en ClaseFacturasComun.getClaveErrorFactura (con bCualquierEjercicio) y en ClaseCobranzasLogica.validarFechaFactura.
  String? _validarFacturaAlSalir(String sValor, String sIdioma, Map<String, String> mapValores) {
    final String sFactura = ClaseFacturasComun.getNumeroFactura(sValor);
    final String sCliente = (mapValores['clienteCodigo'] ?? '');
    final String sEjercicio = (mapValores['ejercicio'] ?? '');
    final String? sClave = ClaseFacturasComun.getClaveErrorFactura(
      _lstVentas,
      sFactura,
      sCliente,
      sEjercicio,
      sClaveOtroCliente  : 'cobErrFacturaOtroCliente',
      sClaveNoExiste     : 'cobErrFacturaNoExiste',
      bCualquierEjercicio: true,
    );
    if (sClave != null) return ClaseIdiomas.getTexto(sClave, sIdioma);
    final Map<String, dynamic>? oVenta = ClaseFacturasComun.getVentaDeFactura(_lstVentas, sFactura, sCliente, sEjercicio, bCualquierEjercicio: true);
    if (oVenta == null) return null;
    return ClaseCobranzasLogica.validarFechaFactura((mapValores['fecha'] ?? ''), (oVenta['fecha'] ?? '').toString(), sIdioma);
  }

  /// Validación de la Fecha de la cobranza al salir del campo (funcValidarFecha): la Fecha tiene que caer dentro del Ejercicio de la cabecera (el de la cobranza) y no puede
  /// ser anterior a la Fecha Factura de la factura enlazada (campo oculto 'ventaId'), porque la factura puede ser de un ejercicio anterior. Las dos reglas viven en
  /// ClaseCobranzasLogica (validarFechaEnEjercicio y validarFechaFactura, las mismas que corre el Grabar y la API). Sin factura enlazada solo se controla el ejercicio.
  String? _validarFechaAlSalir(String sValor, String sIdioma, Map<String, String> mapValores) {
    final String? sErrorEjercicio = ClaseCobranzasLogica.validarFechaEnEjercicio(sValor, mapValores['ejercicio'] ?? '', sIdioma);
    if (sErrorEjercicio != null) return sErrorEjercicio;
    final Map<String, dynamic>? oVenta = _getVentaPorId((mapValores['ventaId'] ?? '').trim());
    if (oVenta == null) return null;
    return ClaseCobranzasLogica.validarFechaFactura(sValor, (oVenta['fecha'] ?? '').toString(), sIdioma);
  }

  // ── Auto-cálculos de la cabecera ─────────────────────────────────────────────────────────

  /// Auto-cálculos de la cabecera: los datos que se copian de la sucursal y del cliente (etiqueta visible 'Código - Nombre', tipo de identificación e identificación), la
  /// depuración de la Factura N° cuando deja de corresponder al cliente elegido y el vínculo de la Factura N° con su venta (su identificador en el campo oculto 'ventaId', la
  /// Fecha Factura, el Total y el Monto cobrado cuando la venta es nueva). El ejercicio no cuenta: la factura puede ser de cualquier ejercicio.
  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) {
    final Map<String, String> mapCambios = <String, String>{};
    final Map<String, String> mapSucursal = _completarSucursal(mapValores);
    mapCambios.addAll(mapSucursal);
    final Map<String, String> mapFinal = <String, String>{...mapValores, ...mapSucursal};
    final Map<String, String> mapCliente = _completarCliente(mapFinal);
    mapCambios.addAll(mapCliente);
    mapFinal.addAll(mapCliente);
    final Map<String, String> mapDepuracion = _depurarFactura(mapFinal);
    mapCambios.addAll(mapDepuracion);
    mapFinal.addAll(mapDepuracion);
    mapCambios.addAll(_vincularFactura(mapFinal));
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

  /// Factura N°: si la venta enlazada (campo oculto 'ventaId') ya no es del cliente elegido, se limpian la Factura N°, su identificador, la Fecha Factura y el Total de la
  /// factura (el Monto cobrado se deja: lo puede haber escrito el usuario). El ejercicio de la venta no cuenta (la factura puede ser de cualquier ejercicio).
  Map<String, String> _depurarFactura(Map<String, String> mapValores) {
    final String sVentaId = (mapValores['ventaId'] ?? '').trim();
    if (sVentaId.isEmpty) return <String, String>{};
    final Map<String, dynamic>? oVenta = _getVentaPorId(sVentaId);
    if (oVenta == null) return <String, String>{};
    final String sClienteVenta = (oVenta['clienteCodigo'] ?? '').toString().trim();
    final String sCliente      = (mapValores['clienteCodigo'] ?? '').trim();
    if (sClienteVenta == sCliente) return <String, String>{};
    return <String, String>{
      'factura'      : '',
      'ventaId'      : '',
      'fechaFactura' : '',
      'total'        : '',
    };
  }

  /// Los datos que se copian de una venta (la factura cobrada): el identificador de la venta (campo oculto 'ventaId', VTC_IDENTI), su Fecha ('fechaFactura') y su Total ('total').
  /// El Monto cobrado arranca con ese Total: se copia solo cuando la venta es NUEVA (sVentaIdAnterior distinto), así un cobro parcial escrito por el usuario no se pisa al
  /// recargar la cabecera ni al abrir una cobranza grabada.
  Map<String, String> _getMapVenta(Map<String, dynamic> oVenta, {String sVentaIdAnterior = ''}) {
    final dynamic oVentaId = oVenta['identificador'];
    final String sVentaId  = (oVentaId is num) ? oVentaId.toInt().toString() : (int.tryParse('$oVentaId') ?? 0).toString();
    final String sTotal    = funcImporteATexto(oVenta['total']);
    return <String, String>{
      'ventaId'      : sVentaId,
      'fechaFactura' : (oVenta['fecha'] ?? '').toString(),
      'total'        : sTotal,
      if (sVentaId != sVentaIdAnterior) 'monto': sTotal,
    };
  }

  /// Factura N° al salir del campo (funcAlPerderFocoCampos): completa el número con la máscara ('001-002-3' → '001-002-0000003') y busca la venta del cliente de cualquier
  /// ejercicio (mismo número y cliente, por los dígitos del número: ClaseFacturasComun.getVentaDeFactura con bCualquierEjercicio). Si la venta está, copia su identificador
  /// (campo oculto 'ventaId'), su Fecha Factura, su Total y —si es una venta nueva— el Monto cobrado con ese Total; si no está, los tres datos quedan vacíos (el aviso sale al
  /// salir del campo y al grabar: 'cobErrFacturaNoExiste' o 'cobErrFacturaOtroCliente').
  Map<String, String> _completarFactura(String sValor, Map<String, String> mapValores) {
    final String sFactura = ClaseFacturasComun.getNumeroFactura(sValor);
    final Map<String, String> mapVacio = <String, String>{'ventaId': '', 'fechaFactura': '', 'total': ''};
    if (sFactura.isEmpty) return mapVacio;
    final Map<String, dynamic>? oVenta = ClaseFacturasComun.getVentaDeFactura(
      _lstVentas,
      sFactura,
      (mapValores['clienteCodigo'] ?? '').trim(),
      (mapValores['ejercicio']     ?? '').trim(),
      bCualquierEjercicio: true,
    );
    if (oVenta == null) return mapVacio;
    return _getMapVenta(oVenta, sVentaIdAnterior: (mapValores['ventaId'] ?? '').trim());
  }

  /// Vínculo de la Factura N° con su venta (el campo 'ventaId' y los datos que se copian de ella: Fecha Factura y Total). Es el camino cuando la Factura N° se elige de la
  /// búsqueda asistida (el campo toma el número y el foco avanza sin pasar por funcAlPerderFocoCampos) y, al cargar una cobranza grabada, completa la Fecha Factura y el Total
  /// de la venta ya enlazada (no pisa el Monto cobrado). La factura puede ser de cualquier ejercicio (bCualquierEjercicio). Si el número no es el de una venta del cliente no
  /// toca nada. Lo llama _actualizarCampos después de _depurarFactura.
  Map<String, String> _vincularFactura(Map<String, String> mapValores) {
    final String sFactura = ClaseFacturasComun.getNumeroFactura((mapValores['factura'] ?? '').toString());
    if (sFactura.isEmpty) return <String, String>{};
    final Map<String, dynamic>? oVenta = ClaseFacturasComun.getVentaDeFactura(
      _lstVentas,
      sFactura,
      (mapValores['clienteCodigo'] ?? '').trim(),
      (mapValores['ejercicio']     ?? '').trim(),
      bCualquierEjercicio: true,
    );
    if (oVenta == null) return <String, String>{};
    return _getMapVenta(oVenta, sVentaIdAnterior: (mapValores['ventaId'] ?? '').trim());
  }

  // ── Detalle automático del asiento (Cuentas Asignadas) ───────────────────────────────────

  /// Firma de la cabecera para el detalle automático: el ejercicio, la sucursal, el NOMBRE del cliente (es el texto del Concepto por defecto de las filas, clave
  /// 'cobConceptoCobranza') y el Monto cobrado (los datos que deciden las filas del asiento). El comentario y el Recibo N° quedan afuera a propósito: escribir el Concepto en la
  /// grilla no pisa las filas.
  String _getFirmaAsiento(Map<String, String> mapValores) {
    final List<String> listPartes = <String>[
      funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim()),
      (mapValores['sucursal'] ?? '').trim(),
      _getNombreCliente(mapValores),
      (mapValores['monto'] ?? '').trim(),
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

  /// Detalle automático del asiento de la cobranza: arma las filas de la grilla con el Monto cobrado y las Cuentas Asignadas de la pestaña Cobranzas del ejercicio y la
  /// sucursal (la regla vive en ClaseCobranzasLogica.generarDetallesAsiento: un Debe en Debe en Cobranzas y un Haber en Haber en Cobranzas, los dos por el Monto cobrado).
  /// Devuelve null (la grilla no se toca) si la cabecera no cambió desde el último armado (firma igual: cargar un registro de la grilla lateral, grabar, cancelar...), si no hay
  /// ejercicio o sucursal reconocida, si no hay Cuentas Asignadas para esa combinación o si el Plan vino vacío (sin Plan no se puede resolver ninguna cuenta y las filas que haya
  /// se conservan; el armado se reintenta en el próximo cambio).
  ///
  /// Mientras el armado de ESTA firma está en curso, los pedidos nuevos comparten su futuro: un campo asistido avisa dos cambios seguidos con la misma firma y
  /// ClaseFormularioCabeceraDetalle se queda solo con el último pedido (_iPedidoDetalles): si el último devolviera null por «firma igual», el resultado del anterior se
  /// descartaría y la grilla quedaría como estaba (vacía). Con el futuro compartido, el último pedido aplica las filas y el anterior se descarta sin efecto.
  Future<List<Map<String, String>>?> _actualizarDetalles(Map<String, String> mapValores, List<Map<String, String>> listDetalles) {
    final String sFirma = _getFirmaAsiento(mapValores);
    final Future<List<Map<String, String>>?>? oEnCurso = _oDetalleEnCurso;
    if (oEnCurso != null && sFirma == _sFirmaEnCurso) return oEnCurso;
    if (sFirma == _sFirmaAsiento) return Future<List<Map<String, String>>?>.value(null);
    final Future<List<Map<String, String>>?> oNuevo = _armarDetalles(sFirma, mapValores);
    _oDetalleEnCurso = oNuevo;
    _sFirmaEnCurso   = sFirma;
    return oNuevo;
  }

  /// Armado del detalle automático de la firma sFirma (ver _actualizarDetalles): devuelve las filas del asiento o null si no hay ejercicio o sucursal reconocida, si no hay
  /// Cuentas Asignadas para esa combinación o si el Plan vino vacío. La firma se anota recién al terminar bien, así un armado que no pudo hacerse se reintenta en el próximo
  /// cambio de la cabecera.
  Future<List<Map<String, String>>?> _armarDetalles(String sFirma, Map<String, String> mapValores) async {
    final int iEjercicio = _oPlanCuentas.getEjercicioDe(mapValores);
    final int iSucursal  = await _oPlanCuentas.getSucursalDe(mapValores);
    if (iEjercicio <= 0 || iSucursal <= 0) return null;
    final Map<String, dynamic>? oAsignadas = _getCuentasAsignadas(iEjercicio, iSucursal);
    if (oAsignadas == null) return null;
    final List<Map<String, dynamic>> lstPlan = await _oPlanCuentas.cargarPlan(iEjercicio, iSucursal);
    if (lstPlan.isEmpty) return null;
    // Concepto por defecto de las dos filas: 'Cobranza de <Cliente>' (el nombre del cliente, sin el código); después el usuario lo puede cambiar en la grilla.
    final String sConcepto = ClaseCobranzasLogica.getConceptoCobranza(_getNombreCliente(mapValores), getIdioma());
    final List<Map<String, String>> listFilas = ClaseCobranzasLogica.generarDetallesAsiento(mapValores, oAsignadas, lstPlan, sConcepto: sConcepto);
    _sFirmaAsiento   = sFirma;
    _oDetalleEnCurso = null;
    _sFirmaEnCurso   = '';
    return listFilas;
  }

  // ── Grabación y borrado ──────────────────────────────────────────────────────────────────

  /// Graba la cobranza en el backend. Antes de enviar se validan la sucursal, el cliente, el Recibo N° y la factura contra los datos cargados (la factura es una venta del
  /// cliente, de cualquier ejercicio, y la Fecha de la cobranza no puede ser anterior a su Fecha) y cada fila del detalle contra el Plan asentable del ejercicio y la sucursal.
  /// Al servidor viajan los IDENTIFICADORES de los registros relacionados (sucursal, cliente, factura y cuenta de cada fila), nunca códigos ni nombres. Al grabar OK se recarga
  /// la lista.
  Future<String?> _grabarCobranza(Map<String, dynamic> oRegistro) async {
    final String sIdioma = getIdioma();
    // El Ejercicio se normaliza igual que en la pantalla ('26' → '2026'): el año que viaja al backend siempre tiene 4 dígitos.
    final String sEjercicio = funcNormalizarEjercicio((oRegistro['ejercicio'] ?? '').toString());
    final String? sErrorEjercicio = ClaseCapValidar.validarEjercicio(sEjercicio, ClaseIdiomas.getTexto('cobEjercicio', sIdioma), sIdioma);
    if (sErrorEjercicio != null) return sErrorEjercicio;
    final int iEjercicio = funcAnoEjercicio(sEjercicio);

    // La Fecha de la cobranza tiene que caer dentro del Ejercicio (el de la cobranza): la misma regla de la API, que responde 400 si no coincide.
    final String? sErrorFechaEjercicio = ClaseCobranzasLogica.validarFechaEnEjercicio((oRegistro['fecha'] ?? '').toString(), sEjercicio, sIdioma);
    if (sErrorFechaEjercicio != null) return sErrorFechaEjercicio;

    final String sSucursalCodigo = (oRegistro['sucursalCodigo'] ?? '').toString().trim();
    final Map<String, dynamic>? oSucursal = _getSucursalPorCodigo(sSucursalCodigo);
    if (oSucursal == null) return ClaseIdiomas.getTexto('cobErrSucursalNoExiste', sIdioma);
    final int iSucursal = (oSucursal['identificador'] as num?)?.toInt() ?? 0;
    if (iSucursal <= 0) return ClaseIdiomas.getTexto('cobErrSucursalNoExiste', sIdioma);

    final String sClienteCodigo = (oRegistro['clienteCodigo'] ?? '').toString().trim();
    final Map<String, dynamic>? oCliente = _getClientePorCodigo(sClienteCodigo);
    if (oCliente == null) return ClaseIdiomas.getTexto('cobErrClienteNoExiste', sIdioma);
    final int iCliente = (oCliente['identificador'] as num?)?.toInt() ?? 0;
    if (iCliente <= 0) return ClaseIdiomas.getTexto('cobErrClienteNoExiste', sIdioma);

    final String sRecibo = (oRegistro['recibo'] ?? '').toString().trim();
    if (sRecibo.isEmpty) {
      return ClaseIdiomas.getTexto('validObligatorio', sIdioma).replaceAll('{0}', ClaseIdiomas.getTexto('cobRecibo', sIdioma));
    }

    // Factura N°: la venta enlazada (campo oculto 'ventaId') tiene que estar en la caché del servidor y ser del cliente elegido. La factura puede ser de cualquier ejercicio (el
    // Ejercicio de la cabecera es el de la cobranza), pero la Fecha de la cobranza no puede ser anterior a su Fecha. Si es de OTRO cliente el aviso es 'cobErrFacturaOtroCliente';
    // si no está en la caché, 'cobErrFacturaNoExiste'. Al backend va su identificador (VTC_IDENTI), nunca el número.
    final String sVentaId = (oRegistro['ventaId'] ?? '').toString().trim();
    final Map<String, dynamic>? oVenta = _getVentaPorId(sVentaId);
    if (oVenta == null) return ClaseIdiomas.getTexto('cobErrFacturaNoExiste', sIdioma);
    if ((oVenta['clienteCodigo'] ?? '').toString().trim() != sClienteCodigo) return ClaseIdiomas.getTexto('cobErrFacturaOtroCliente', sIdioma);
    final String? sErrorFechaFactura = ClaseCobranzasLogica.validarFechaFactura(
      (oRegistro['fecha'] ?? '').toString(),
      (oVenta['fecha']    ?? '').toString(),
      sIdioma,
    );
    if (sErrorFechaFactura != null) return sErrorFechaFactura;
    final int iFacturaId = (oVenta['identificador'] as num?)?.toInt() ?? 0;
    if (iFacturaId <= 0) return ClaseIdiomas.getTexto('cobErrFacturaNoExiste', sIdioma);

    // El Monto cobrado tiene que ser mayor que cero (COBRANZASCAB exige CBC_MONTOX > 0).
    final double dMonto = funcParsearNumero((oRegistro['monto'] ?? '').toString()) ?? 0;
    if (dMonto <= 0) return ClaseIdiomas.getTexto('cobErrMontoCero', sIdioma);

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
        listDetalles.add(ClaseCobranzasDatos.detalleGrabar(mapFila, oCuenta!));
      }
    }

    final String? sError = await _oContaService.grabarCobranza(
        ClaseCobranzasDatos.cuerpoGrabar(oRegistro, iEjercicio, iSucursal, iCliente, iFacturaId, listDetalles));
    if (sError == null) await _cargarCobranzas();
    return sError;
  }

  Future<String?> _borrarCobranza(Map<String, dynamic> oRegistro) async {
    final int iServidor      = ClaseCobranzasDatos.getServidor(oRegistro);
    final int iIdentificador = ClaseCobranzasDatos.getIdentificador(oRegistro);
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdentificador, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarCobranza(iServidor, iIdentificador);
    if (sError == null) await _cargarCobranzas();
    return sError;
  }

}
