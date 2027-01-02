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
import '../../generales/varios/timbrados_comun.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';
import '../../generales/widgets/ventana_mensaje.dart';

import '../tablas/empresa.dart';

import 'ventas_campos.dart';
import 'ventas_datos.dart';
import 'ventas_logica.dart';

/// Pantalla de la tabla Libro Ventas (cabecera + grilla editable de detalles), conectada al backend (/api/conta/ventas).
///
/// Cabecera con tres grupos (Generales, Detalles y Resolución 90/2021): los importes del Grupo 1 se escriben en la pestaña Detalles, uno debajo del otro con la etiqueta a la
/// izquierda (encima de la grilla editable), y las filas del asiento generado quedan en la clave 'detalles'.
///
/// La especificación de los campos vive en ventas_campos.dart, la lógica y las validaciones en ventas_logica.dart y la conversión de datos con el backend en ventas_datos.dart.
/// La Sucursal y el Cliente se eligen con búsqueda asistida (se ve el texto 'Código - Nombre'; el código viaja en un campo oculto) y al elegir el cliente se copian su tipo de
/// identificación y su identificación, que se muestran deshabilitados porque salen de la tabla Clientes (allí se cambian); el Timbrado N° es un campo asistido escribible: con el
/// campo vacío, ENTER lista los timbrados propios activos que están vigentes en la Fecha de la venta, y al escribir el número (o elegirlo de la lista) se copian la vigencia
/// desde y hasta de ese timbrado.
///
/// Al backend (POST /api/conta/ventas) los registros de tablas relacionadas viajan SIEMPRE por su IDENTIFICADOR, nunca por un código ni por un nombre: la sucursal, el
/// cliente, el tipo de documento, el timbrado y la cuenta de cada fila del detalle. Los identificadores los resuelve _grabarVenta con las cachés de la pantalla
/// (_lstSucursales, _oClientes, _lstTiposDocVenta y _lstTimbradosPropios) y con la cuenta resuelta del Plan (oCuenta).
///
/// Las cuentas del detalle usan el Plan de Cuentas del ejercicio y la sucursal de la cabecera igual que Asientos (ClasePlanCuentasAsistido): búsqueda asistida en árbol, resolución
/// al salir de la celda y aviso si la cuenta no es asentable. La grilla se arma sola con los importes del Grupo 1 y las Cuentas Asignadas (ClaseVentasLogica.generarDetallesAsiento).
class ClaseVentas extends StatefulWidget {

  const ClaseVentas({
    super.key,
    required this.oPreferencias,
  });

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseVentas> createState() => ClaseEstadoVentas();
}

class ClaseEstadoVentas extends State<ClaseVentas> {

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  /// Plan de cuentas del detalle: el mismo objeto de todas las pantallas que piden una cuenta.
  late final ClasePlanCuentasAsistido _oPlanCuentas = ClasePlanCuentasAsistido(
    funcAvisar    : _avisarCuentaNoAsentable,
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  /// Clientes del servidor y alta rápida de un cliente desde la búsqueda asistida del campo Cliente (botón Agregar).
  late final ClaseClientesAsistido _oClientes = ClaseClientesAsistido(
    funcIdioma    : getIdioma,
    oContaService : _oContaService,
  );

  late final List<ClaseCampoAbm>        listCamposCabecera;
  late final List<ClaseCampoAbm>        listCamposDetalle;
  List<Map<String, dynamic>>           listRegistros = <Map<String, dynamic>>[];

  /// Sucursales, timbrados propios y tipos de documento de ventas del servidor: alimentan las búsquedas asistidas y los datos que se copian a la cabecera (la etiqueta
  /// 'Código - Nombre' de la sucursal, la del cliente, su tipo de identificación, su identificación y la vigencia del Timbrado N°). Los clientes viven en _oClientes.
  /// _lstTiposDocVenta es la tabla relacionada del campo Tipo de documento (DOC_VENTAS): código del frente ('01'..'14') → identificador (DOC_IDENTI), que es lo que viaja al
  /// backend.
  List<Map<String, dynamic>> _lstSucursales       = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _lstTimbradosPropios = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _lstTiposDocVenta    = <Map<String, dynamic>>[];

  /// Cuentas Asignadas de todos los ejercicios y sucursales: con ellas se arma el asiento automático de la venta (ClaseVentasLogica.generarDetallesAsiento).
  List<Map<String, dynamic>> _lstCuentasAsignadas = <Map<String, dynamic>>[];

  /// Registro de la Empresa (tabla de un solo registro por servidor): su clave 'ire' (GEN, SIM, RES o NPG) define qué importes de la pestaña Resolución 90/2021 calcula la
  /// aplicación (ClaseVentasLogica.importesCalculadosResolucion). null si el servidor no tiene registro de Empresa.
  Map<String, dynamic>? _oEmpresa;

  /// Firma de la cabecera con la que se generó el detalle automático del asiento (ejercicio, sucursal, tipo de documento e importes del Grupo 1): el detalle se vuelve a armar
  /// solo cuando la firma cambia, así las filas cargadas de una venta existente no se pisan si el usuario no toca ninguno de esos datos.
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
      _oContaService.listarTimbradosPropios(),
      _oContaService.listarTiposDocVenta(),
      _oContaService.listarCuentasAsignadas(),
      _oContaService.listarEmpresas(),
    ]);
    _lstSucursales         = listRespuestas[0];
    _oClientes.lstClientes = listRespuestas[1];
    _lstTimbradosPropios   = listRespuestas[2];
    _lstTiposDocVenta      = listRespuestas[3];
    _lstCuentasAsignadas   = listRespuestas[4];
    _oEmpresa              = listRespuestas[5].isEmpty ? null : listRespuestas[5].first;
    final String sIdioma = getIdioma();
    listCamposCabecera = ClaseVentasCampos.crearCamposCabecera(
      funcAgregarCliente      : _agregarCliente,
      funcBuscarClientes      : _buscarClientes,
      funcBuscarSucursales    : _buscarSucursales,
      funcBuscarTimbrados     : _buscarTimbrados,
      funcComentario          : _comentarVenta,
      funcMensajeSinTimbrados : _getMensajeSinTimbrados,
      sEjercicio              : ClaseEmpresa.getEjercicioContable(_oEmpresa).toString(),
      sIdioma                 : sIdioma,
      sSucursal               : _getSucursalPorDefecto(),
    );
    listCamposDetalle = ClaseVentasCampos.crearCamposDetalle(
      funcBuscarCuentas     : _oPlanCuentas.buscarCuentas,
      funcBuscarSubcuentas  : _oPlanCuentas.buscarSubcuentas,
      funcResolverCuenta    : _oPlanCuentas.resolverCuenta,
      funcResolverSubcuenta : _oPlanCuentas.resolverSubcuenta,
      sIdioma               : sIdioma,
    );
    await _cargarVentas();
    if (mounted) setState(() => _bCargado = true);
  }

  // ── Sucursal, cliente y timbrado del servidor (caché de la pantalla) ─────

  /// Código de la primera sucursal del servidor: valor por defecto del campo Sucursal al agregar una venta.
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

  /// Cliente del servidor por su código (null si no existe): la caché y las reglas viven en ClaseClientesAsistido ('codigo' es el id de la búsqueda en Ventas).
  Map<String, dynamic>? _getClientePorCodigo(String sCodigo) =>
      _oClientes.getCliente(sCodigo, sClaveId: 'codigo');

  /// Identificador (DOC_IDENTI) del tipo de documento de ventas con ese código del frente ('01'..'14'); 0 si no está en la lista del servidor. Al backend la venta viaja con
  /// este identificador, nunca con el código.
  int _getTipoDocumentoId(String sCodigo) {
    final String sClave = sCodigo.trim();
    if (sClave.isEmpty) return 0;
    for (final Map<String, dynamic> o in _lstTiposDocVenta) {
      if ((o['codigo'] ?? '').toString().trim() == sClave) return (o['identificador'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  /// Timbrado propio activo con ese número (null si no existe). Es el mismo criterio que usa el backend al grabar.
  Map<String, dynamic>? _getTimbrado(String sNumeroTimbrado) {
    final String sNumero = sNumeroTimbrado.trim();
    if (sNumero.isEmpty) return null;
    for (final Map<String, dynamic> o in _lstTimbradosPropios) {
      if ((o['estado'] ?? 'A').toString() != 'A') continue;
      if ((o['numero'] ?? '').toString().trim() == sNumero) return o;
    }
    return null;
  }

  /// Etiqueta visible de una opción del Timbrado N°: el número y su vigencia traducida ('12345678 - Vigente desde 01/01/2026 - Vigente hasta 31/12/2026'; sin Fecha de fin,
  /// solo 'Vigente desde').
  String _getEtiquetaTimbrado(Map<String, dynamic> oTimbrado, String sIdioma) {
    final String sNumero = (oTimbrado['numero']      ?? '').toString().trim();
    final String sInicio = (oTimbrado['fechaInicio'] ?? '').toString().trim();
    final String sFin    = (oTimbrado['fechaFin']    ?? '').toString().trim();
    final List<String> listPartes = <String>[
      sNumero,
      if (sInicio.isNotEmpty) '${ClaseIdiomas.getTexto('venGrillaVigenteDesde', sIdioma)} $sInicio',
      if (sFin.isNotEmpty)    '${ClaseIdiomas.getTexto('venGrillaVigenteHasta', sIdioma)} $sFin',
    ];
    return listPartes.join(' - ');
  }

  @override
  Widget build(BuildContext oContexto) {
    if (!_bCargado) {
      return Scaffold(
        appBar : AppBar(title: Text(ClaseIdiomas.getTexto('menuVentas', getIdioma()))),
        body   : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioCabeceraDetalle(
      funcActualizarCampos         : _actualizarCampos,
      funcActualizarCamposConClave : _actualizarCamposAlCambiar,
      funcActualizarDetalles       : _actualizarDetalles,
      funcAlPerderFoco             : _alPerderFocoCampo,
      funcAlTocarPestana           : _alTocarPestana,
      funcBorrar                   : _borrarVenta,
      funcGrabar                   : _grabarVenta,
      funcValidarRegistro          : _validarRegistro,
      listCamposCabecera           : listCamposCabecera,
      listCamposDetalle            : listCamposDetalle,
      listRegistros                : listRegistros,
      oPreferencias                : widget.oPreferencias,
      sClaveCampoAlPie             : 'comentarios',
      sGrupoConDetalles            : 'venDetalles',
      sTitulo                      : ClaseIdiomas.getTexto('menuVentas', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  /// Ventana de aviso con el error de la cuenta o la subcuenta escrita en una fila (la arma ClasePlanCuentasAsistido al resolver la celda).
  Future<void> _avisarCuentaNoAsentable(String sMensaje) async {
    if (!mounted) return;
    final String sIdioma = getIdioma();
    await funcMostrarAdvertencia(context, sIdioma, ClaseIdiomas.getTexto('aplicacion', sIdioma), sMensaje);
  }

  Future<void> _cargarVentas() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarVentas();
    if (!mounted) return;
    setState(() => listRegistros = ClaseVentasDatos.listVentasDesdeApi(lst).map(_ajustarResolucionAlCargar).toList());
  }

  /// Importes del Grupo 3 y Total del comprobante de una venta recién cargada: con la Empresa que no paga I.R.E. (NPG) o con I.R.E. simple (SIM) los seis importes son los de la
  /// regla (ClaseVentasLogica.importesRegimenAlCargar) y se imponen a lo que haya traído el backend; con los demás regímenes (o sin registro de Empresa) el registro queda como
  /// llegó. Rige para todos los caminos de carga y recarga de la pantalla (_cargarVentas).
  Map<String, dynamic> _ajustarResolucionAlCargar(Map<String, dynamic> oRegistro) {
    final Map<String, String> mapValores = <String, String>{
      for (final String sClave in ClaseVentasLogica.listClavesGrupo1) sClave: (oRegistro[sClave] ?? '').toString(),
    };
    final Map<String, String> mapResolucion = ClaseVentasLogica.importesRegimenAlCargar(mapValores, _oEmpresa);
    if (mapResolucion.isEmpty) return oRegistro;
    return <String, dynamic>{...oRegistro, ...mapResolucion};
  }

  String? _validarRegistro(Map<String, dynamic> oRegistro) =>
      ClaseVentasLogica.validarRegistro(oRegistro, getIdioma());

  /// Transformación de la cabecera al salir de un campo: el Ejercicio tecleado con 2 dígitos se completa al año de 4 dígitos ('26' → '2026'); los demás campos no cambian.
  String? _alPerderFocoCampo(String sClave, String sValor, Map<String, String> mapValores) =>
      (sClave == 'ejercicio') ? funcCompletarEjercicio(sValor) : null;

  /// Comentario por defecto de la venta (regla 32 de 00_03_01_ABMs): el campo Comentarios sale vacío o con el texto de la regla; en los dos casos se recalcula con el NOMBRE
  /// del cliente (%P, no 'Código - Nombre'), el N° de documento (%N) y la Fecha de la venta (%D) de mapValores ('Nuestra venta a %P según comprobante N° %N de fecha %D', regla
  /// en ClaseVentasLogica.comentarioPorDefecto) y, si falta alguno de los tres datos, el texto de la regla se borra. El comentario escrito por el usuario nunca se pisa. La
  /// llaman los campos Fecha, N° y Cliente al salir del campo (funcAlPerderFocoCampos, solo si el usuario cambió el valor) y el clic en la ficha de la pestaña Detalles
  /// (_alTocarPestana).
  Map<String, String>? _comentarVenta(Map<String, String> mapValores) {
    final Map<String, dynamic>? oCliente = _getClientePorCodigo((mapValores['clienteCodigo'] ?? '').trim());
    final String sCliente = (oCliente == null) ? '' : (oCliente['nombre'] ?? '').toString();
    return ClaseVentasLogica.comentarioPorDefecto(mapValores, sCliente, getIdioma());
  }

  /// Clic en la ficha de una pestaña (regla 32 de 00_03_01_ABMs): al abrir la pestaña Detalles se aplica la misma regla del comentario por defecto (_comentarVenta), así el
  /// texto se escribe aunque el usuario vaya directo a Detalles. En modo consulta (campos deshabilitados) no se escribe nada.
  Map<String, String>? _alTocarPestana(String sGrupo, Map<String, String> mapValores, bool bModoEdicion) =>
      (!bModoEdicion || sGrupo != 'venDetalles') ? null : _comentarVenta(mapValores);

  // ── Búsquedas asistidas de la cabecera (Sucursal, Cliente y Timbrado propio) ────────────────────

  /// Opciones de la Sucursal: el código viaja en el campo oculto 'sucursalCodigo' y lo que se ve es el texto 'Código - Nombre' (SUC_CNSUCU).
  Future<List<Map<String, String>>?> _buscarSucursales(Map<String, String> mapValores) async {
    if (_lstSucursales.isEmpty) return null;
    return _lstSucursales.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['codigo']   ?? '').toString().trim(),
      'etiqueta' : (o['etiqueta'] ?? '').toString(),
    }).toList();
  }

  /// Opciones del Cliente: TODOS los clientes de la caché; el código viaja en el campo oculto 'clienteCodigo' y lo que se ve es el texto 'Código - Nombre' (CLI_CNCLIE). Sin
  /// clientes devuelve la lista vacía (no null): la ventana abre igual para poder dar de alta uno con el botón Agregar (ver _agregarCliente).
  Future<List<Map<String, String>>?> _buscarClientes(Map<String, String> mapValores) =>
      _oClientes.buscarClientes(mapValores, sClaveId: 'codigo');

  /// Alta rápida de un Cliente desde la búsqueda asistida del campo Cliente (botón Agregar): la ventana genérica (funcMostrarAltaRapidaAsistida) con los mismos campos, reglas y
  /// validaciones que la pantalla Clientes (ClaseClientesComun, vía ClaseClientesAsistido). Devuelve la opción {id: código, etiqueta: 'Código - Nombre'} del cliente grabado;
  /// al elegirla, _completarCliente copia el tipo de identificación y la identificación (que se muestran deshabilitados y salen de la tabla Clientes).
  Future<Map<String, String>?> _agregarCliente(Map<String, String> mapValores) =>
      _oClientes.agregarCliente(context, sClaveId: 'codigo');

  /// Opciones del Timbrado N° (campo asistido escribible: ENTER con el campo vacío abre la lista): los timbrados propios activos que están vigentes en la Fecha de la venta
  /// ('fecha'). El número del timbrado viaja como id y la etiqueta muestra el número con su vigencia traducida ('venGrillaVigenteDesde' / 'venGrillaVigenteHasta'). Sin Fecha
  /// de la venta válida devuelve null (la lista no se abre): el aviso propio del campo (funcMensajeSinOpciones → _getMensajeSinTimbrados, 'venFaltaFecha') sale de ahí, y con
  /// la Fecha pero sin timbrados propios vigentes la lista llega vacía y el aviso es 'venSinTimbradosVigentes'. Se ordena por fecha de inicio descendente y luego por número.
  Future<List<Map<String, String>>?> _buscarTimbrados(Map<String, String> mapValores) async {
    final String sIdioma = getIdioma();
    final DateTime? fFecha = funcParsearFecha(mapValores['fecha'] ?? '');
    // Sin Fecha de la venta (vacía, NULL o a medio escribir) ningún timbrado es elegible: no se listan.
    if (fFecha == null) return null;
    final List<Map<String, dynamic>> listTimbrados = _lstTimbradosPropios
        .where((Map<String, dynamic> o) => (o['estado'] ?? 'A').toString() == 'A' && ClaseTimbradosComun.esVigenteEnFecha(o, fFecha))
        .toList();
    listTimbrados.sort((Map<String, dynamic> oA, Map<String, dynamic> oB) {
      final DateTime? fInicioA = funcParsearFecha((oA['fechaInicio'] ?? '').toString());
      final DateTime? fInicioB = funcParsearFecha((oB['fechaInicio'] ?? '').toString());
      if (fInicioA != null && fInicioB != null) {
        final int iOrden = fInicioB.compareTo(fInicioA);
        if (iOrden != 0) return iOrden;
      }
      return (oA['numero'] ?? '').toString().compareTo((oB['numero'] ?? '').toString());
    });
    return listTimbrados.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['numero'] ?? '').toString().trim(),
      'etiqueta' : _getEtiquetaTimbrado(o, sIdioma),
    }).toList();
  }

  /// Aviso del campo Timbrado N° cuando la búsqueda asistida no tiene nada que listar (ClaseCampoAbm.funcMensajeSinOpciones): 'venFaltaFecha' si falta la Fecha de la venta (la
  /// lista no se abre) y 'venSinTimbradosVigentes' si la Fecha es válida pero ningún timbrado propio activo está vigente en esa Fecha. La decisión vive en
  /// ClaseVentasLogica.getClaveMensajeSinTimbrados (único punto de cambio).
  String _getMensajeSinTimbrados(Map<String, String> mapValores) =>
      ClaseIdiomas.getTexto(ClaseVentasLogica.getClaveMensajeSinTimbrados(mapValores), getIdioma());

  // ── Auto-cálculos de la cabecera ─────────────────────────────────────────

  /// Auto-cálculos de la cabecera: los de ClaseVentasLogica (cuotas, Timbrado en blanco, Total del Grupo 1 y los seis importes de la pestaña Resolución 90/2021) más los datos
  /// que se copian de la sucursal y del cliente (la etiqueta visible 'Código - Nombre', el tipo de identificación y la identificación) y la vigencia del Timbrado N°.
  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) => _actualizarCamposAlCambiar('', mapValores);

  /// Igual que _actualizarCampos, con la clave del campo que el usuario acaba de cambiar: si es un importe del Grupo 1 (ClaseVentasLogica.esImporteGrupo1) se recalculan los
  /// seis importes de la pestaña Resolución 90/2021 y se pisan los que hubiera escrito el usuario (bRecalcularResolucion); si no, lo escrito se respeta y solo se completan los
  /// vacíos. Lo llama ClaseFormularioCabeceraDetalle al cambiar un campo (funcActualizarCamposConClave); los demás llamados usan _actualizarCampos (clave vacía).
  Map<String, String>? _actualizarCamposAlCambiar(String sClave, Map<String, String> mapValores) {
    final Map<String, String> mapCambios = <String, String>{};
    final Map<String, String>? mapLogica = ClaseVentasLogica.actualizarCampos(
      mapValores,
      bRecalcularResolucion : ClaseVentasLogica.esImporteGrupo1(sClave),
      oEmpresa              : _oEmpresa,
    );
    if (mapLogica != null) mapCambios.addAll(mapLogica);
    final Map<String, String> mapFinal = <String, String>{...mapValores, ...mapCambios};
    final Map<String, String> mapSucursal = _completarSucursal(mapFinal);
    mapCambios.addAll(mapSucursal);
    mapFinal.addAll(mapSucursal);
    final Map<String, String> mapCliente = _completarCliente(mapFinal);
    mapCambios.addAll(mapCliente);
    mapFinal.addAll(mapCliente);
    mapCambios.addAll(_completarVigenciaTimbrado(mapFinal));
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

  /// Timbrado propio: completa la vigencia desde y hasta con las fechas del timbrado activo cuyo número coincide con el Timbrado N° escrito.
  Map<String, String> _completarVigenciaTimbrado(Map<String, String> mapValores) {
    final String sTimbrado = (mapValores['timbrado'] ?? '').trim();
    if (sTimbrado.isEmpty) return <String, String>{'vigenteDesde': '', 'vigenteHasta': ''};
    if (!RegExp(r'^\d{8}$').hasMatch(sTimbrado)) return <String, String>{};
    final Map<String, dynamic>? oTimbrado = _getTimbrado(sTimbrado);
    if (oTimbrado == null) return <String, String>{'vigenteDesde': '', 'vigenteHasta': ''};
    return <String, String>{
      'vigenteDesde' : (oTimbrado['fechaInicio'] ?? '').toString().trim(),
      'vigenteHasta' : (oTimbrado['fechaFin']    ?? '').toString().trim(),
    };
  }

  // ── Detalle automático del asiento (Cuentas Asignadas) ───────────────────

  /// Firma de la cabecera para el detalle automático: el ejercicio, la sucursal, el tipo de documento y los cinco importes del Grupo 1 (los datos que deciden las filas del
  /// asiento). El comentario queda afuera a propósito: cambiar el Concepto no pisa las filas de la grilla.
  String _getFirmaAsiento(Map<String, String> mapValores) {
    final List<String> listPartes = <String>[
      funcNormalizarEjercicio((mapValores['ejercicio'] ?? '').trim()),
      (mapValores['sucursal']      ?? '').trim(),
      (mapValores['tipoDocumento'] ?? '').trim(),
      for (final List<String> listPar in ClaseVentasLogica.listCuentasHaberVenta) (mapValores[listPar[0]] ?? '').trim(),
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

  /// Detalle automático del asiento de la venta (NOTA 27-dic-2026 de 02_06_01_Archivo_Ventas): arma las filas de la grilla con los importes del Grupo 1 y las Cuentas Asignadas
  /// del ejercicio y la sucursal (la regla vive en ClaseVentasLogica.generarDetallesAsiento). Devuelve null (la grilla no se toca) si la cabecera no cambió desde el último
  /// armado (firma igual: cargar un registro de la grilla lateral, grabar, cancelar...), si no hay ejercicio o sucursal reconocida, si no hay Cuentas Asignadas para esa
  /// combinación o si el Plan vino vacío (sin Plan no se puede resolver ninguna cuenta y las filas que haya se conservan; el armado se reintenta en el próximo cambio).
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
    return ClaseVentasLogica.generarDetallesAsiento(mapValores, oAsignadas, lstPlan);
  }

  // ── Grabación y borrado ──────────────────────────────────────────────────

  /// Graba la venta en el backend. Antes de enviar se validan la sucursal, el tipo de documento, el cliente y el timbrado contra los datos cargados (el timbrado tiene que
  /// existir activo y estar vigente en la Fecha de la venta: con la fecha vacía ningún timbrado es elegible y la venta no se graba) y cada fila del detalle contra el Plan
  /// asentable del ejercicio y la sucursal (la cuenta que no existe o no es asentable se informa como "Fila N: …" y no se envía nada). Al servidor viajan los IDENTIFICADORES
  /// de los registros relacionados (sucursal, cliente, tipo de documento, timbrado y cuenta de cada fila), nunca códigos ni nombres. Al grabar OK se recarga la lista.
  Future<String?> _grabarVenta(Map<String, dynamic> oRegistro) async {
    final String sIdioma = getIdioma();
    // El Ejercicio se normaliza igual que en la pantalla ('26' → '2026'): el año que viaja al backend siempre tiene 4 dígitos.
    final String sEjercicio = funcNormalizarEjercicio((oRegistro['ejercicio'] ?? '').toString());
    final String? sErrorEjercicio = ClaseCapValidar.validarEjercicio(sEjercicio, ClaseIdiomas.getTexto('venEjercicio', sIdioma), sIdioma);
    if (sErrorEjercicio != null) return sErrorEjercicio;
    final int iEjercicio = funcAnoEjercicio(sEjercicio);

    final String sSucursalCodigo = (oRegistro['sucursalCodigo'] ?? '').toString().trim();
    final Map<String, dynamic>? oSucursal = _getSucursalPorCodigo(sSucursalCodigo);
    if (oSucursal == null) return ClaseIdiomas.getTexto('venErrSucursalNoExiste', sIdioma);
    final int iSucursal = (oSucursal['identificador'] as num?)?.toInt() ?? 0;
    if (iSucursal <= 0) return ClaseIdiomas.getTexto('venErrSucursalNoExiste', sIdioma);

    final String sClienteCodigo = (oRegistro['clienteCodigo'] ?? '').toString().trim();
    final Map<String, dynamic>? oCliente = _getClientePorCodigo(sClienteCodigo);
    if (oCliente == null) return ClaseIdiomas.getTexto('venErrClienteNoExiste', sIdioma);
    final int iCliente = (oCliente['identificador'] as num?)?.toInt() ?? 0;
    if (iCliente <= 0) return ClaseIdiomas.getTexto('venErrClienteNoExiste', sIdioma);

    // Tipo de documento: viaja el identificador de DOC_VENTAS (_lstTiposDocVenta trae código '01'..'14' → identificador), nunca el código. Si la lista del servidor vino
    // vacía (la lectura del catálogo falló al abrir la pantalla) se reintenta una vez: si sigue vacía el problema es el catálogo DOC_VENTAS de la base, no el tipo elegido.
    if (_lstTiposDocVenta.isEmpty) _lstTiposDocVenta = await _oContaService.listarTiposDocVenta();
    final int iTipoDocumentoId = _getTipoDocumentoId((oRegistro['tipoDocumento'] ?? '').toString());
    if (iTipoDocumentoId <= 0) {
      return ClaseIdiomas.getTexto(_lstTiposDocVenta.isEmpty ? 'venErrCatalogoTipoDoc' : 'venErrTipoDocNoExiste', sIdioma);
    }

    // Timbrado propio: si la venta lleva Timbrado N° (tipos de documento con máscara), el timbrado activo tiene que estar VIGENTE en la Fecha de la venta
    // (ClaseTimbradosComun.esVigenteEnFecha: desde la Fecha de inicio inclusive y hasta la Fecha de fin inclusive; sin Fecha de fin vale hasta el 31/12/2099). Con la Fecha de la
    // venta vacía ningún timbrado es elegible: la venta no se graba. El Timbrado N° en blanco (tipo de documento sin máscara) no se valida y viaja 0 (sin timbrado). Al backend
    // va el identificador del timbrado (TIM_IDENTI), nunca su número.
    final String sTimbrado = (oRegistro['timbrado'] ?? '').toString().trim();
    int iTimbradoId = 0;
    if (sTimbrado.isNotEmpty) {
      final Map<String, dynamic>? oTimbrado = _getTimbrado(sTimbrado);
      if (oTimbrado == null) return ClaseIdiomas.getTexto('venErrTimbradoNoExiste', sIdioma);
      final DateTime? fFechaVenta = funcParsearFecha((oRegistro['fecha'] ?? '').toString());
      if (!ClaseTimbradosComun.esVigenteEnFecha(oTimbrado, fFechaVenta)) {
        return ClaseIdiomas.getTexto('venErrTimbradoNoVigente', sIdioma);
      }
      iTimbradoId = (oTimbrado['identificador'] as num?)?.toInt() ?? 0;
      if (iTimbradoId <= 0) return ClaseIdiomas.getTexto('venErrTimbradoNoExiste', sIdioma);
    }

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
        listDetalles.add(ClaseVentasDatos.detalleGrabar(mapFila, oCuenta!));
      }
    }

    final String? sError = await _oContaService.grabarVenta(
        ClaseVentasDatos.cuerpoGrabar(oRegistro, iEjercicio, iSucursal, iCliente, iTipoDocumentoId, iTimbradoId, listDetalles));
    if (sError == null) await _cargarVentas();
    return sError;
  }

  Future<String?> _borrarVenta(Map<String, dynamic> oRegistro) async {
    final int iServidor      = ClaseVentasDatos.getServidor(oRegistro);
    final int iIdentificador = ClaseVentasDatos.getIdentificador(oRegistro);
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdentificador, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarVenta(iServidor, iIdentificador);
    if (sError == null) await _cargarVentas();
    return sError;
  }

}
