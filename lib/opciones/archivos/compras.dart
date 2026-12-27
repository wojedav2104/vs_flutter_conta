import 'dart:async';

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
import '../../generales/varios/proveedores_comun.dart';
import '../../generales/varios/timbrados_comun.dart';
import '../../generales/widgets/formulario_cabecera_detalle.dart';
import '../../generales/widgets/ventana_formulario.dart';
import '../../generales/widgets/ventana_mensaje.dart';

import 'compras_campos.dart';
import 'compras_datos.dart';
import 'compras_logica.dart';

/// Pantalla de la tabla Libro Compras (cabecera + grilla editable de detalles), conectada al backend (/api/conta/compras).
///
/// Cabecera con tres grupos (Generales, Detalles y Resolución 90/2021): el grupo Generales tiene cinco filas de campos con la etiqueta arriba, los importes del Grupo 1 se escriben
/// en la pestaña Detalles, uno debajo del otro con la etiqueta a la izquierda (encima de la grilla editable), y las filas del asiento generado quedan en la clave 'detalles'.
///
/// La especificación de los campos vive en compras_campos.dart, la lógica y las validaciones en compras_logica.dart y la conversión de datos con el backend en compras_datos.dart.
/// La Sucursal y el Proveedor se eligen con búsqueda asistida (se ve el texto 'Código - Nombre'; el código viaja en un campo oculto) y al elegir el proveedor se copian su tipo de
/// identificación y su identificación, que se muestran deshabilitados porque salen de la tabla Proveedores (allí se cambian); el Timbrado N° es un campo asistido escribible: con el
/// campo vacío, ENTER lista los timbrados activos del proveedor elegido que están vigentes en la Fecha de la compra, y al escribir el número (o elegirlo de la lista) se copian la
/// vigencia desde y hasta del timbrado del proveedor.
///
/// Al backend (POST /api/conta/compras) los registros de tablas relacionadas viajan SIEMPRE por su IDENTIFICADOR, nunca por un código ni por un nombre: la sucursal, el
/// proveedor, el tipo de documento, el timbrado y la cuenta de cada fila del detalle. Los identificadores los resuelve _grabarCompra con las cachés de la pantalla
/// (_lstSucursales, _oProveedores, _lstTiposDocCompra y _lstTimbradosProveedor) y con la cuenta resuelta del Plan (oCuenta).
///
/// Las cuentas del detalle usan el Plan de Cuentas del ejercicio y la sucursal de la cabecera igual que Asientos (ClasePlanCuentasAsistido): búsqueda asistida en árbol, resolución
/// al salir de la celda y aviso si la cuenta no es asentable.
class ClaseCompras extends StatefulWidget {

  const ClaseCompras({
    super.key,
    required this.oPreferencias,
  });

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseCompras> createState() => ClaseEstadoCompras();
}

class ClaseEstadoCompras extends State<ClaseCompras> {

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

  /// Sucursales, timbrados de proveedores y tipos de documento de compras del servidor: alimentan las búsquedas asistidas y los datos que se copian a la cabecera (la etiqueta
  /// 'Código - Nombre' de la sucursal, la del proveedor, su tipo de identificación, su identificación y la vigencia del Timbrado N°). Los proveedores viven en _oProveedores.
  /// _lstTiposDocCompra es la tabla relacionada del campo Tipo de comprobante (DOC_COMPRAS): código del frente ('01'..'18') → identificador (DOC_IDENTI), que es lo que viaja al
  /// backend.
  List<Map<String, dynamic>> _lstSucursales         = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _lstTimbradosProveedor = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> _lstTiposDocCompra     = <Map<String, dynamic>>[];

  /// Cuentas Asignadas de todos los ejercicios y sucursales: con ellas se arma el asiento automático de la compra (ClaseComprasLogica.generarDetallesAsiento).
  List<Map<String, dynamic>> _lstCuentasAsignadas   = <Map<String, dynamic>>[];

  /// Registro único de la Empresa (clave 'ire'): define qué importes de la pestaña Resolución 90/2021 calcula la aplicación (ClaseComprasLogica.importesCalculadosResolucion).
  /// null si la consulta no devolvió nada.
  Map<String, dynamic>? _oEmpresa;

  /// Firma de la cabecera con la que se generó el detalle automático del asiento (ejercicio, sucursal, tipo de documento e importes del Grupo 1): el detalle se vuelve a armar
  /// solo cuando la firma cambia, así las filas cargadas de una compra existente no se pisan si el usuario no toca ninguno de esos datos.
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
      _oContaService.listarProveedores(),
      _oContaService.listarTimbradosProveedores(),
      _oContaService.listarTiposDocCompra(),
      _oContaService.listarCuentasAsignadas(),
      _oContaService.listarEmpresas(),
    ]);
    _lstSucursales                = listRespuestas[0];
    _oProveedores.lstProveedores  = listRespuestas[1];
    _lstTimbradosProveedor        = listRespuestas[2];
    _lstTiposDocCompra            = listRespuestas[3];
    _lstCuentasAsignadas          = listRespuestas[4];
    _oEmpresa                     = listRespuestas[5].isEmpty ? null : listRespuestas[5].first;
    final String sIdioma = getIdioma();
    listCamposCabecera = ClaseComprasCampos.crearCamposCabecera(
      funcAgregarProveedor  : _agregarProveedor,
      funcAgregarTimbrado   : _agregarTimbrado,
      funcBuscarProveedores : _buscarProveedores,
      funcBuscarSucursales  : _buscarSucursales,
      funcBuscarTimbrados   : _buscarTimbrados,
      funcComentario        : _comentarCompra,
      funcRecordarMarangatu : _recordarMarangatu,
      sEjercicio            : ClaseFechas.getAnoMaximo().toString(),
      sIdioma               : sIdioma,
      sSucursal             : _getSucursalPorDefecto(),
    );
    listCamposDetalle = ClaseComprasCampos.crearCamposDetalle(
      funcBuscarCuentas     : _oPlanCuentas.buscarCuentas,
      funcBuscarSubcuentas  : _oPlanCuentas.buscarSubcuentas,
      funcResolverCuenta    : _oPlanCuentas.resolverCuenta,
      funcResolverSubcuenta : _oPlanCuentas.resolverSubcuenta,
      sIdioma               : sIdioma,
    );
    await _cargarCompras();
    if (mounted) setState(() => _bCargado = true);
  }

  // ── Sucursal, proveedor y timbrado del servidor (caché de la pantalla) ───

  /// Código de la primera sucursal del servidor: valor por defecto del campo Sucursal al agregar una compra.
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

  /// Proveedor del servidor por su código (null si no existe): la caché y las reglas viven en ClaseProveedoresAsistido ('codigo' es el id de la búsqueda en Compras).
  Map<String, dynamic>? _getProveedorPorCodigo(String sCodigo) =>
      _oProveedores.getProveedor(sCodigo, sClaveId: 'codigo');

  /// Identificador (DOC_IDENTI) del tipo de documento de compras con ese código del frente ('01'..'18'); 0 si no está en la lista del servidor. Al backend la compra viaja con
  /// este identificador, nunca con el código.
  int _getTipoDocumentoId(String sCodigo) {
    final String sClave = sCodigo.trim();
    if (sClave.isEmpty) return 0;
    for (final Map<String, dynamic> o in _lstTiposDocCompra) {
      if ((o['codigo'] ?? '').toString().trim() == sClave) return (o['identificador'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  /// Timbrado activo del proveedor con ese número (null si no existe). Es el mismo criterio que usa el backend al grabar.
  Map<String, dynamic>? _getTimbrado(String sCodigoProveedor, String sNumeroTimbrado) {
    final String sProveedor = sCodigoProveedor.trim();
    final String sNumero    = sNumeroTimbrado.trim();
    if (sProveedor.isEmpty || sNumero.isEmpty) return null;
    for (final Map<String, dynamic> o in _lstTimbradosProveedor) {
      if ((o['estado'] ?? 'A').toString() != 'A') continue;
      if ((o['proveedorCodigo'] ?? '').toString().trim() == sProveedor && (o['numero'] ?? '').toString().trim() == sNumero) return o;
    }
    return null;
  }

  /// Etiqueta visible de una opción del Timbrado N°: el número y su vigencia traducida ('00123456 - Vigente desde 01/01/2026 - Vigente hasta 31/12/2026'; sin Fecha de fin, solo
  /// 'Vigente desde', como en los Documentos Electrónicos).
  String _getEtiquetaTimbrado(Map<String, dynamic> oTimbrado, String sIdioma) {
    final String sNumero = (oTimbrado['numero']      ?? '').toString().trim();
    final String sInicio = (oTimbrado['fechaInicio'] ?? '').toString().trim();
    final String sFin    = (oTimbrado['fechaFin']    ?? '').toString().trim();
    final List<String> listPartes = <String>[
      sNumero,
      if (sInicio.isNotEmpty) '${ClaseIdiomas.getTexto('comVigenteDesde', sIdioma)} $sInicio',
      if (sFin.isNotEmpty)    '${ClaseIdiomas.getTexto('comVigenteHasta', sIdioma)} $sFin',
    ];
    return listPartes.join(' - ');
  }

  @override
  Widget build(BuildContext oContexto) {
    if (!_bCargado) {
      return Scaffold(
        appBar : AppBar(title: Text(ClaseIdiomas.getTexto('menuCompras', getIdioma()))),
        body   : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioCabeceraDetalle(
      funcActualizarCampos         : _actualizarCampos,
      funcActualizarCamposConClave : _actualizarCamposAlCambiar,
      funcActualizarDetalles       : _actualizarDetalles,
      funcAlPerderFoco             : _alPerderFocoCampo,
      funcAlTocarPestana           : _alTocarPestana,
      funcBorrar                   : _borrarCompra,
      funcGrabar                   : _grabarCompra,
      funcValidarRegistro          : _validarRegistro,
      listCamposCabecera           : listCamposCabecera,
      listCamposDetalle            : listCamposDetalle,
      listRegistros                : listRegistros,
      oPreferencias                : widget.oPreferencias,
      sClaveCampoAlPie             : 'comentarios',
      sGrupoConDetalles            : 'comDetalles',
      sTitulo                      : ClaseIdiomas.getTexto('menuCompras', getIdioma()),
    );
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  /// Ventana de aviso con el error de la cuenta o la subcuenta escrita en una fila (la arma ClasePlanCuentasAsistido al resolver la celda).
  Future<void> _avisarCuentaNoAsentable(String sMensaje) async {
    if (!mounted) return;
    final String sIdioma = getIdioma();
    await funcMostrarAdvertencia(context, sIdioma, ClaseIdiomas.getTexto('aplicacion', sIdioma), sMensaje);
  }

  Future<void> _cargarCompras() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarCompras();
    if (!mounted) return;
    setState(() => listRegistros = ClaseComprasDatos.listComprasDesdeApi(lst).map(_ajustarResolucionAlCargar).toList());
  }

  /// Importes del Grupo 3 y Total del comprobante de una compra recién cargada: con la Empresa que no paga I.R.E. (NPG) o con I.R.E. simple (SIM) los seis importes son los de la
  /// regla (ClaseComprasLogica.importesRegimenAlCargar) y se imponen a lo que haya traído el backend; con los demás regímenes (o sin registro de Empresa) el registro queda como
  /// llegó. Rige para todos los caminos de carga y recarga de la pantalla (_cargarCompras).
  Map<String, dynamic> _ajustarResolucionAlCargar(Map<String, dynamic> oRegistro) {
    final Map<String, String> mapValores = <String, String>{
      for (final List<String> listPar in ClaseComprasLogica.listCuentasDebeCompra)
        listPar[0]: (oRegistro[listPar[0]] ?? '').toString(),
    };
    final Map<String, String> mapResolucion = ClaseComprasLogica.importesRegimenAlCargar(mapValores, _oEmpresa);
    if (mapResolucion.isEmpty) return oRegistro;
    return <String, dynamic>{...oRegistro, ...mapResolucion};
  }

  String? _validarRegistro(Map<String, dynamic> oRegistro) =>
      ClaseComprasLogica.validarRegistro(oRegistro, getIdioma());

  /// Transformación de la cabecera al salir de un campo: el Ejercicio tecleado con 2 dígitos se completa al año de 4 dígitos ('26' → '2026'); los demás campos no cambian.
  String? _alPerderFocoCampo(String sClave, String sValor, Map<String, String> mapValores) =>
      (sClave == 'ejercicio') ? funcCompletarEjercicio(sValor) : null;

  /// Comentario por defecto de la compra (regla 32 de 00_03_01_ABMs): el campo Comentarios sale vacío o con el texto de la regla; en los dos casos se recalcula con el NOMBRE
  /// del proveedor (%P, no 'Código - Nombre'), el N° de comprobante (%N) y la Fecha de la compra (%D) de mapValores ('Nuestra compra a %P según comprobante N° %N de fecha
  /// %D', regla en ClaseComprasLogica.comentarioPorDefecto) y, si falta alguno de los tres datos, el texto de la regla se borra. El comentario escrito por el usuario nunca se
  /// pisa. La llaman los campos Fecha, N° de comprobante y Proveedor al salir del campo (funcAlPerderFocoCampos, solo si el usuario cambió el valor: el comentario está al día
  /// en el instante en que cambia uno de los tres datos) y el clic en la ficha de la pestaña Detalles (_alTocarPestana).
  Map<String, String>? _comentarCompra(Map<String, String> mapValores) {
    final Map<String, dynamic>? oProveedor = _getProveedorPorCodigo((mapValores['proveedorCodigo'] ?? '').trim());
    final String sProveedor = (oProveedor == null) ? '' : (oProveedor['nombre'] ?? '').toString();
    return ClaseComprasLogica.comentarioPorDefecto(mapValores, sProveedor, getIdioma());
  }

  /// Clic en la ficha de una pestaña (regla 32 de 00_03_01_ABMs): al abrir la pestaña Detalles se aplica la misma regla del comentario por defecto (_comentarCompra), así el
  /// texto se escribe aunque el usuario vaya directo a Detalles. En modo consulta (campos deshabilitados) no se escribe nada.
  Map<String, String>? _alTocarPestana(String sGrupo, Map<String, String> mapValores, bool bModoEdicion) =>
      (!bModoEdicion || sGrupo != 'comDetalles') ? null : _comentarCompra(mapValores);

  /// Recordatorio al pasar Factura electrónica de Sí a No (regla 38 de 00_03_01_ABMs): la ventana informativa pide verificar el campo "Enviar a Marangatú" de la pestaña
  /// Resolución 90/2021, que recién ahí queda habilitado (con Factura electrónica = Sí estaba forzado a No y deshabilitado). La llaman los campos por funcAlElegirLista
  /// (solo la elección del usuario). La ventana se abre en el segundo frame después del cambio: así la lista desplegada del combo ya terminó de cerrarse y el foco pasó al
  /// campo siguiente (el avance de foco de ClaseCampoFormulario._elegirDeLista también espera dos frames) y no le quita el foco al botón Aceptar de la ventana.
  void _recordarMarangatu() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final String sIdioma = getIdioma();
        unawaited(funcMostrarInformacion(
          context,
          sIdioma,
          ClaseIdiomas.getTexto('aplicacion', sIdioma),
          ClaseIdiomas.getTexto('comRecordarMarangatu', sIdioma),
        ));
      });
    });
  }

  // ── Búsquedas asistidas de la cabecera (Sucursal, Proveedor y Timbrado del proveedor) ────────────────────

  /// Opciones de la Sucursal: el código viaja en el campo oculto 'sucursalCodigo' y lo que se ve es el texto 'Código - Nombre' (SUC_CNSUCU).
  Future<List<Map<String, String>>?> _buscarSucursales(Map<String, String> mapValores) async {
    if (_lstSucursales.isEmpty) return null;
    return _lstSucursales.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['codigo']   ?? '').toString().trim(),
      'etiqueta' : (o['etiqueta'] ?? '').toString(),
    }).toList();
  }

  /// Opciones del Proveedor: TODOS los proveedores de la caché; el código viaja en el campo oculto 'proveedorCodigo' y lo que se ve es el texto 'Código - Nombre' (PRO_CNPROV). Sin
  /// proveedores devuelve la lista vacía (no null): la ventana abre igual para poder dar de alta uno con el botón Agregar (ver _agregarProveedor).
  Future<List<Map<String, String>>?> _buscarProveedores(Map<String, String> mapValores) =>
      _oProveedores.buscarProveedores(mapValores, sClaveId: 'codigo');

  /// Alta rápida de un Proveedor desde la búsqueda asistida del campo Proveedor (botón Agregar): la ventana genérica (funcMostrarAltaRapidaAsistida) con los mismos campos, reglas y
  /// validaciones que la pantalla Proveedores (ClaseProveedoresComun, vía ClaseProveedoresAsistido). Devuelve la opción {id: código, etiqueta: 'Código - Nombre'} del proveedor grabado;
  /// al elegirla, _completarProveedor copia el tipo de identificación y la identificación (que se muestran deshabilitados y salen de la tabla Proveedores).
  Future<Map<String, String>?> _agregarProveedor(Map<String, String> mapValores) =>
      _oProveedores.agregarProveedor(context, sClaveId: 'codigo');

  /// Opciones del Timbrado N° (campo asistido escribible: ENTER con el campo vacío abre la lista): los timbrados activos del proveedor elegido en el campo oculto
  /// 'proveedorCodigo' que están vigentes en la Fecha de la compra ('fecha'). El número de timbrado viaja como id y la etiqueta muestra el número con su vigencia traducida
  /// ('comVigenteDesde' / 'comVigenteHasta'). Sin proveedor elegido o sin Fecha de la compra válida devuelve null: se muestra el aviso propio del campo (sMensajeSinOpciones,
  /// 'comFaltaProveedorFecha') y no se lista nada (tampoco se puede dar de alta un timbrado sin proveedor y sin Fecha). Con proveedor y Fecha pero sin timbrados que cumplan, devuelve
  /// la lista vacía: la ventana abre igual, avisa "No se encontró ningún registro" en el lugar de la lista y deja a mano el botón Agregar (funcAgregarTimbrado). La comparación de la
  /// vigencia vive en ClaseTimbradosComun.esVigenteEnFecha (sin fecha o sin Fecha de inicio no hay timbrado vigente). Se ordena por fecha de inicio descendente y luego por número.
  Future<List<Map<String, String>>?> _buscarTimbrados(Map<String, String> mapValores) async {
    final String sIdioma    = getIdioma();
    final String sProveedor = (mapValores['proveedorCodigo'] ?? '').trim();
    if (sProveedor.isEmpty) return null;
    final DateTime? fFecha = funcParsearFecha(mapValores['fecha'] ?? '');
    // Sin Fecha de la compra (vacía, NULL o a medio escribir) ningún timbrado es elegible: no se listan y tampoco se puede dar de alta uno (funcAgregarTimbrado).
    if (fFecha == null) return null;
    final List<Map<String, dynamic>> listTimbrados = _lstTimbradosProveedor.where((Map<String, dynamic> o) =>
        (o['estado'] ?? 'A').toString() == 'A' &&
        (o['proveedorCodigo'] ?? '').toString().trim() == sProveedor &&
        ClaseTimbradosComun.esVigenteEnFecha(o, fFecha)).toList();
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

  /// Alta rápida de un Timbrado N° del proveedor desde la búsqueda asistida del campo Timbrado N° (botón Agregar): llama al alta rápida genérica
  /// (funcMostrarAltaRapidaAsistida) con los mismos campos y reglas que la pantalla Timbrados de Proveedores (ClaseTimbradosComun.crearCamposProveedor) y con el Proveedor de la
  /// compra, deshabilitado (el timbrado se graba para él). Al grabar se recarga la lista de timbrados de la pantalla (funcRefrescar), así la búsqueda y la vigencia de la cabecera
  /// lo ven igual que a los que ya estaban, y funcOpcion devuelve la opción del timbrado grabado ({id: número, etiqueta: número + vigencia}) para que el campo lo elija como si
  /// viniera de la lista. Devuelve null si se cancela la ventana o si la compra todavía no tiene un proveedor válido elegido.
  Future<Map<String, String>?> _agregarTimbrado(Map<String, String> mapValores) async {
    final String sIdioma = getIdioma();
    final String sProveedorCodigo = (mapValores['proveedorCodigo'] ?? '').trim();
    final Map<String, dynamic>? oProveedor = _getProveedorPorCodigo(sProveedorCodigo);
    if (oProveedor == null) return null;
    final int iProveedor = (oProveedor['identificador'] as num?)?.toInt() ?? 0;
    if (iProveedor <= 0) return null;

    final List<ClaseCampoAbm> listCampos = <ClaseCampoAbm>[
      // Proveedor de la compra: se muestra deshabilitado; el timbrado que se grave queda a su nombre.
      ClaseCampoAbm(
        bSiempreDeshabilitado : true,
        iAnchoCaracteres      : 40,
        oTipo                 : EnumTipoCampoAbm.texto,
        sClave                : 'proveedor',
        sEtiqueta             : ClaseIdiomas.getTexto('timProveedor', sIdioma),
      ),
      ...ClaseTimbradosComun.crearCamposProveedor(sIdioma),
    ];

    return funcMostrarAltaRapidaAsistida(
      oContexto           : context,
      funcGrabar          : (Map<String, dynamic> oRegistro) => _grabarTimbradoNuevo(oRegistro, iProveedor),
      // Opción que devuelve la búsqueda: el número del timbrado grabado con su vigencia, ya con la lista recargada (funcRefrescar) para que se vea igual que los anteriores.
      funcOpcion          : (Map<String, String> mapEscrito) async {
        if (!mounted) return null;
        final String sNumero = (mapEscrito['numero'] ?? '').trim();
        final Map<String, dynamic>? oTimbrado = _getTimbrado(sProveedorCodigo, sNumero);
        return <String, String>{
          'id'       : sNumero,
          'etiqueta' : (oTimbrado == null) ? sNumero : _getEtiquetaTimbrado(oTimbrado, sIdioma),
        };
      },
      funcRefrescar       : () async { _lstTimbradosProveedor = await _oContaService.listarTimbradosProveedores(); },
      funcValidarRegistro : (Map<String, dynamic> oRegistro) async => ClaseTimbradosComun.validarRegistro(oRegistro, sIdioma),
      listCampos          : listCampos,
      mapValoresIniciales : <String, String>{'proveedor': ClaseProveedoresComun.getEtiqueta(oProveedor)},
      sFocoInicial        : 'numero',
      sIdioma             : sIdioma,
      sTitulo             : ClaseIdiomas.getTexto('comAgregarTimbrado', sIdioma),
    );
  }

  /// Grabación del alta rápida de un Timbrado N° del proveedor (ver _agregarTimbrado): arma el cuerpo que espera la API (/api/conta/timbrados-proveedores) con los mismos datos
  /// que manda la pantalla Timbrados de Proveedores y devuelve el mensaje de error o null si salió bien. El Proveedor viaja con su identificador (TIM_IDEPRO) y el alta lleva
  /// identificador 0. El alta es siempre nueva: la ventana no modifica timbrados existentes.
  Future<String?> _grabarTimbradoNuevo(Map<String, dynamic> mapValores, int iProveedor) {
    final Map<String, dynamic> mapDatos = <String, dynamic>{
      'afectaAutofactura'   : mapValores['afectaAutofactura']   ?? 'N',
      'afectaFactura'       : mapValores['afectaFactura']       ?? 'N',
      'afectaNotaCredito'   : mapValores['afectaNotaCredito']   ?? 'N',
      'afectaNotaDebito'    : mapValores['afectaNotaDebito']    ?? 'N',
      'afectaNotaRemision'  : mapValores['afectaNotaRemision']  ?? 'N',
      'afectaRetencion'     : mapValores['afectaRetencion']     ?? 'N',
      'fechaFin'            : mapValores['fechaFin']            ?? '',
      'fechaInicio'         : mapValores['fechaInicio']         ?? '',
      'identificador'       : 0,
      'medioGeneracion'     : int.tryParse((mapValores['medioGeneracion'] ?? '').toString()) ?? 0,
      'numero'              : mapValores['numero']              ?? '',
      'proveedor'           : iProveedor,
    };
    return _oContaService.grabarTimbradoProveedor(mapDatos);
  }

  // ── Auto-cálculos de la cabecera ─────────────────────────────────────────

  /// Auto-cálculos de la cabecera: los de ClaseComprasLogica (cuotas, Timbrado en blanco, Total del Grupo 1, los seis importes de la pestaña Resolución 90/2021 según el régimen
  /// de la Empresa y el Total del comprobante) más los datos que se copian de la sucursal y del proveedor (la etiqueta visible 'Código - Nombre', el tipo de identificación y la
  /// identificación) y la vigencia del Timbrado N° del proveedor. Devuelve solo las claves que cambian.
  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) => _actualizarCamposAlCambiar('', mapValores);

  /// Igual que _actualizarCampos, con la clave del campo que el usuario acaba de cambiar: si es un importe del Grupo 1 (ClaseComprasLogica.esImporteGrupo1) se recalculan los
  /// seis importes de la pestaña Resolución 90/2021 y se pisan los que hubiera escrito el usuario (bRecalcularResolucion); si no, lo escrito se respeta y solo se completan los
  /// vacíos. Lo llama ClaseFormularioCabeceraDetalle al cambiar un campo (funcActualizarCamposConClave); los demás llamados usan _actualizarCampos (clave vacía).
  Map<String, String>? _actualizarCamposAlCambiar(String sClave, Map<String, String> mapValores) {
    final Map<String, String> mapCambios = <String, String>{};
    final Map<String, String>? mapLogica = ClaseComprasLogica.actualizarCampos(
      mapValores,
      bRecalcularResolucion : ClaseComprasLogica.esImporteGrupo1(sClave),
      oEmpresa              : _oEmpresa,
    );
    if (mapLogica != null) mapCambios.addAll(mapLogica);
    final Map<String, String> mapFinal = <String, String>{...mapValores, ...mapCambios};
    final Map<String, String> mapSucursal = _completarSucursal(mapFinal);
    mapCambios.addAll(mapSucursal);
    mapFinal.addAll(mapSucursal);
    final Map<String, String> mapProveedor = _completarProveedor(mapFinal);
    mapCambios.addAll(mapProveedor);
    mapFinal.addAll(mapProveedor);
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

  /// Proveedor: completa la etiqueta visible ('Código - Nombre'), el tipo de identificación y la identificación con los datos del proveedor elegido; los dos datos se muestran
  /// deshabilitados (si hay que cambiarlos se hace en la tabla Proveedores).
  Map<String, String> _completarProveedor(Map<String, String> mapValores) {
    final String sCodigo = (mapValores['proveedorCodigo'] ?? '').trim();
    final Map<String, dynamic>? oProveedor = _getProveedorPorCodigo(sCodigo);
    if (oProveedor == null) {
      if (sCodigo.isNotEmpty) return <String, String>{};
      return <String, String>{
        'proveedor'          : '',
        'tipoIdentificacion' : ClaseTipoIdentificacion.ruc,
        'identificacion'     : '',
      };
    }
    return <String, String>{
      'proveedor'          : ClaseProveedoresComun.getEtiqueta(oProveedor),
      'tipoIdentificacion' : _getTipoIdentificacionProveedor(oProveedor),
      'identificacion'     : (oProveedor['numeroDocumento'] ?? '').toString().trim(),
    };
  }

  /// Tipo de identificación del proveedor para el combo: el valor de la app que manda la API (RUC, CI, PAS, CEX, SD o DIP) o, si la API todavía no lo manda resuelto, se deriva del
  /// código de TIPOS_DOC_ID del proveedor (tipoDocumentoCodigo). El combo nunca queda vacío: sin ningún dato vale R.U.C.
  String _getTipoIdentificacionProveedor(Map<String, dynamic> oProveedor) {
    final String sTipo = (oProveedor['tipoIdentificacion'] ?? '').toString().trim();
    if (ClaseTipoIdentificacion.listValores.contains(sTipo)) return sTipo;
    return ClaseTipoIdentificacion.getValorDesdeCodigoTdi((oProveedor['tipoDocumentoCodigo'] ?? '').toString());
  }

  /// Timbrado del proveedor: completa la vigencia desde y hasta con las fechas del timbrado activo del proveedor cuyo número coincide con el Timbrado N° escrito.
  Map<String, String> _completarVigenciaTimbrado(Map<String, String> mapValores) {
    final String sTimbrado  = (mapValores['timbrado']        ?? '').trim();
    final String sProveedor = (mapValores['proveedorCodigo'] ?? '').trim();
    if (sTimbrado.isEmpty) return <String, String>{'vigenteDesde': '', 'vigenteHasta': ''};
    if (!RegExp(r'^\d{8}$').hasMatch(sTimbrado)) return <String, String>{};
    final Map<String, dynamic>? oTimbrado = _getTimbrado(sProveedor, sTimbrado);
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
      (mapValores['sucursalCodigo'] ?? '').trim(),
      (mapValores['tipoDocumento']  ?? '').trim(),
      for (final List<String> listPar in ClaseComprasLogica.listCuentasDebeCompra) (mapValores[listPar[0]] ?? '').trim(),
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

  /// Detalle automático del asiento de la compra (NOTA 26-dic-2026 de 02_03_01_Archivo_Compras): arma las filas de la grilla con los importes del Grupo 1 y las Cuentas
  /// Asignadas del ejercicio y la sucursal (la regla vive en ClaseComprasLogica.generarDetallesAsiento). Devuelve null (la grilla no se toca) si la cabecera no cambió desde el
  /// último armado (firma igual: cargar un registro de la grilla lateral, grabar, cancelar...), si no hay ejercicio o sucursal reconocida, si no hay Cuentas Asignadas para esa
  /// combinación o si el Plan vino vacío (sin Plan no se puede resolver ninguna cuenta y las filas que haya se conservan; el armado se reintenta en el próximo cambio).
  Future<List<Map<String, String>>?> _actualizarDetalles(Map<String, String> mapValores, List<Map<String, String>> listDetalles) async {
    final String sFirma = _getFirmaAsiento(mapValores);
    if (sFirma == _sFirmaAsiento) return null;
    _sFirmaAsiento = sFirma;
    final int iEjercicio = funcAnoEjercicio((mapValores['ejercicio'] ?? '').trim());
    final Map<String, dynamic>? oSucursal = _getSucursalPorCodigo((mapValores['sucursalCodigo'] ?? '').trim());
    final int iSucursal = (oSucursal?['identificador'] as num?)?.toInt() ?? 0;
    if (iEjercicio <= 0 || iSucursal <= 0) return null;
    final Map<String, dynamic>? oAsignadas = _getCuentasAsignadas(iEjercicio, iSucursal);
    if (oAsignadas == null) return null;
    final List<Map<String, dynamic>> lstPlan = await _oPlanCuentas.cargarPlan(iEjercicio, iSucursal);
    if (lstPlan.isEmpty) {
      _sFirmaAsiento = '';
      return null;
    }
    return ClaseComprasLogica.generarDetallesAsiento(mapValores, oAsignadas, lstPlan);
  }

  // ── Grabación y borrado ──────────────────────────────────────────────────

  /// Graba la compra en el backend. Antes de enviar se validan la sucursal, el tipo de documento, el proveedor y el timbrado contra los datos cargados (el timbrado tiene que
  /// existir activo para el proveedor y estar vigente en la Fecha de la compra: con la fecha vacía o NULL ningún timbrado es elegible y la compra no se graba) y cada fila del detalle
  /// contra el Plan asentable del ejercicio y la sucursal (la cuenta que no existe o no es asentable se informa como "Fila N: …" y no se envía nada). Al servidor viajan los
  /// IDENTIFICADORES de los registros relacionados (sucursal, proveedor, tipo de documento, timbrado y cuenta de cada fila), nunca códigos ni nombres. Al grabar OK se recarga la
  /// lista desde el servidor.
  Future<String?> _grabarCompra(Map<String, dynamic> oRegistro) async {
    final String sIdioma = getIdioma();
    // El Ejercicio se normaliza igual que en la pantalla ('26' → '2026'): el año que viaja al backend siempre tiene 4 dígitos.
    final String sEjercicio = funcNormalizarEjercicio((oRegistro['ejercicio'] ?? '').toString());
    final String? sErrorEjercicio = ClaseCapValidar.validarEjercicio(sEjercicio, ClaseIdiomas.getTexto('comEjercicio', sIdioma), sIdioma);
    if (sErrorEjercicio != null) return sErrorEjercicio;
    final int iEjercicio = funcAnoEjercicio(sEjercicio);

    final String sSucursalCodigo = (oRegistro['sucursalCodigo'] ?? '').toString().trim();
    final Map<String, dynamic>? oSucursal = _getSucursalPorCodigo(sSucursalCodigo);
    if (oSucursal == null) return ClaseIdiomas.getTexto('comErrSucursalNoExiste', sIdioma);
    final int iSucursal = (oSucursal['identificador'] as num?)?.toInt() ?? 0;
    if (iSucursal <= 0) return ClaseIdiomas.getTexto('comErrSucursalNoExiste', sIdioma);

    final String sProveedorCodigo = (oRegistro['proveedorCodigo'] ?? '').toString().trim();
    final Map<String, dynamic>? oProveedor = _getProveedorPorCodigo(sProveedorCodigo);
    if (oProveedor == null) return ClaseIdiomas.getTexto('comErrProveedorNoExiste', sIdioma);
    final int iProveedor = (oProveedor['identificador'] as num?)?.toInt() ?? 0;
    if (iProveedor <= 0) return ClaseIdiomas.getTexto('comErrProveedorNoExiste', sIdioma);

    // Tipo de documento: viaja el identificador de DOC_COMPRAS (_lstTiposDocCompra trae código '01'..'18' → identificador), nunca el código. Si la lista del servidor vino
    // vacía (la lectura del catálogo falló al abrir la pantalla) se reintenta una vez: si sigue vacía el problema es el catálogo DOC_COMPRAS de la base, no el tipo elegido.
    if (_lstTiposDocCompra.isEmpty) _lstTiposDocCompra = await _oContaService.listarTiposDocCompra();
    final int iTipoDocumentoId = _getTipoDocumentoId((oRegistro['tipoDocumento'] ?? '').toString());
    if (iTipoDocumentoId <= 0) {
      return ClaseIdiomas.getTexto(_lstTiposDocCompra.isEmpty ? 'comErrCatalogoTipoDoc' : 'comErrTipoDocNoExiste', sIdioma);
    }

    // Timbrado del proveedor: si la compra lleva Timbrado N° (tipos de comprobante con máscara), el timbrado activo del proveedor tiene que estar VIGENTE en la Fecha de la compra
    // (ClaseTimbradosComun.esVigenteEnFecha: desde la Fecha de inicio inclusive y hasta la Fecha de fin inclusive; sin Fecha de fin vale hasta el 31/12/2099). Con la Fecha de la compra
    // vacía o NULL ningún timbrado es elegible: la compra no se graba. El Timbrado N° en blanco (tipo de comprobante sin máscara) no se valida y viaja 0 (sin timbrado). Al backend
    // va el identificador del timbrado (TIM_IDENTI), nunca su número.
    final String sTimbrado = (oRegistro['timbrado'] ?? '').toString().trim();
    int iTimbradoId = 0;
    if (sTimbrado.isNotEmpty) {
      final Map<String, dynamic>? oTimbrado = _getTimbrado(sProveedorCodigo, sTimbrado);
      if (oTimbrado == null) return ClaseIdiomas.getTexto('comErrTimbradoNoExiste', sIdioma);
      final DateTime? fFechaCompra = funcParsearFecha((oRegistro['fecha'] ?? '').toString());
      if (!ClaseTimbradosComun.esVigenteEnFecha(oTimbrado, fFechaCompra)) {
        return ClaseIdiomas.getTexto('comErrTimbradoNoVigente', sIdioma);
      }
      iTimbradoId = (oTimbrado['identificador'] as num?)?.toInt() ?? 0;
      if (iTimbradoId <= 0) return ClaseIdiomas.getTexto('comErrTimbradoNoExiste', sIdioma);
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
        final String sSub    = ClasePlanCuentas.getCuentaAsentable(lstPlan, sCuenta) ? '' : (mapFila['subcuenta'] ?? '').trim();
        final Map<String, dynamic>? oCuenta = ClasePlanCuentas.buscarCuentaEnPlan(lstPlan, sCuenta, sSub);
        final String? sErrorCuenta = await _oPlanCuentas.validarCuentaEnPlan(lstPlan, oCuenta, sCuenta, sSub, sIdioma);
        if (sErrorCuenta != null) return ClaseCapValidar.funcMensajeFila(sIdioma, iFila, sErrorCuenta);
        // validarCuentaEnPlan devolvió null: la cuenta existe en el Plan (oCuenta no es null). La fila viaja con el identificador de la cuenta (cuenta), como en Asientos.
        listDetalles.add(ClaseComprasDatos.detalleGrabar(mapFila, oCuenta!));
      }
    }

    final String? sError = await _oContaService.grabarCompra(
        ClaseComprasDatos.cuerpoGrabar(oRegistro, iEjercicio, iSucursal, iProveedor, iTipoDocumentoId, iTimbradoId, listDetalles));
    if (sError == null) await _cargarCompras();
    return sError;
  }

  Future<String?> _borrarCompra(Map<String, dynamic> oRegistro) async {
    final int iServidor      = ClaseComprasDatos.getServidor(oRegistro);
    final int iIdentificador = ClaseComprasDatos.getIdentificador(oRegistro);
    final String? sErrorRegistro = ClaseCapValidar.validarRegistroParaBorrar(iServidor, iIdentificador, getIdioma());
    if (sErrorRegistro != null) return sErrorRegistro;
    final String? sError = await _oContaService.borrarCompra(iServidor, iIdentificador);
    if (sError == null) await _cargarCompras();
    return sError;
  }

}

