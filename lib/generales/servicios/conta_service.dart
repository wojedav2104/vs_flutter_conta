import 'package:dio/dio.dart';

import '../modelos/sesion.dart';
import 'auth_service.dart';


/// Servicio de Contabilidad contra el backend VS_CONTA. Toda la comunicación HTTP con /api/conta/* vive aquí; la UI no conoce Dio ni URLs.
/// Usa el Dio compartido de AuthService para reutilizar el interceptor de refresh: si el access token expira, AuthService lo renueva y reintenta sin que ContaService lo sepa.
/// El header X-BaseDatos se toma de ClaseSesion.getBaseDatos() en cada request: si el usuario cambia de BD, el siguiente request va a la nueva BD.
/// Convención: los archivos .fdb en el VPS están en minúsculas (asuncion.fdb, pozocolorado.fdb). ClaseSesion guarda el nombre en MAYÚSCULAS sin extensión; aquí se normaliza a 
/// minúsculas + .fdb.
class ContaService {

  ContaService({required this.oAuth});

  final AuthService oAuth;

  Dio get _oDio => oAuth.oDio;

  /// Mensaje del error de la última lectura (los catálogos de _listar, listarEmpresas y listarCuentas): null si la última lectura salió bien. Las lecturas devuelven una
  /// lista vacía cuando la API falla, así que la pantalla consulta getUltimoError() para no confundir «no hay registros» con «la consulta falló» (modelo FoxPro: null=OK).
  String? _sUltimoError;

  /// Mensaje del error de la última lectura (null si la última lectura salió bien): el texto del servidor o la clave de ClaseIdiomas 'srvErrorComunicacion', que la
  /// pantalla traduce al mostrar con ClaseIdiomas.getTexto().
  String? getUltimoError() => _sUltimoError;

  // ── Catálogos de solo lectura ────────────────────────────────

  Future<List<Map<String, dynamic>>> listarPaises()        => _listar('/conta/paises');
  Future<List<Map<String, dynamic>>> listarDepartamentos() => _listar('/conta/departamentos');
  Future<List<Map<String, dynamic>>> listarDistritos()     => _listar('/conta/distritos');
  Future<List<Map<String, dynamic>>> listarLocalidades()   => _listar('/conta/localidades');
  Future<List<Map<String, dynamic>>> listarMonedas()       => _listar('/conta/monedas');

  Future<List<Map<String, dynamic>>> _listar(String sPath) async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>(sPath, options: await _opcionesConAuth());
      _sUltimoError = null;
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException catch (oError) {
      _sUltimoError = _mensajeError(oError);
      return <Map<String, dynamic>>[];
    }
  }

  // ── Empresa (registro único por servidor) ────────────────────

  Future<List<Map<String, dynamic>>> listarEmpresas() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/empresa', options: await _opcionesConAuth());
      _sUltimoError = null;
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException catch (oError) {
      _sUltimoError = _mensajeError(oError);
      return <Map<String, dynamic>>[];
    }
  }

  /// Devuelve null si OK; si falló, el mensaje del servidor o una clave de ClaseIdiomas (idiomas_servicios.dart) para traducir al mostrar (modelo FoxPro: null=OK).
  Future<String?> grabarEmpresa(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/empresa', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) {
      return _mensajeError(oError);
    }
  }

  Future<String?> borrarEmpresa() async {
    try {
      await _oDio.delete<void>('/conta/empresa', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) {
      return _mensajeError(oError);
    }
  }

  // ── Sucursales (multi-registro, PK compuesta) ────────────────────────

  Future<List<Map<String, dynamic>>> listarSucursales() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/sucursales', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException {
      return <Map<String, dynamic>>[];
    }
  }

  Future<String?> grabarSucursal(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/sucursales', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) {
      return _mensajeError(oError);
    }
  }

  Future<String?> borrarSucursal(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/sucursales/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) {
      return _mensajeError(oError);
    }
  }

  // ── Configuración (registro único) ───────────────────────────────────

  Future<List<Map<String, dynamic>>> listarConfiguracion() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/configuracion', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException {
      return <Map<String, dynamic>>[];
    }
  }

  Future<String?> grabarConfiguracion(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/configuracion', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) {
      return _mensajeError(oError);
    }
  }

  Future<String?> borrarConfiguracion() async {
    try {
      await _oDio.delete<void>('/conta/configuracion', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) {
      return _mensajeError(oError);
    }
  }

  // ── Tipos de documento de identidad (solo lectura) ─────────────────────

  Future<List<Map<String, dynamic>>> listarTiposDocId() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/tipos-doc-id', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  // ── Clientes ───────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> listarClientes() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/clientes', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<String?> grabarCliente(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/clientes', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarCliente(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/clientes/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  // ── Proveedores ────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> listarProveedores() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/proveedores', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<String?> grabarProveedor(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/proveedores', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarProveedor(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/proveedores/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  // ── Timbrados Propios ──────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> listarTimbradosPropios() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/timbrados-propios', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<String?> grabarTimbradoPropio(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/timbrados-propios', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarTimbradoPropio(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/timbrados-propios/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  // ── Timbrados Proveedores ──────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> listarTimbradosProveedores() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/timbrados-proveedores', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<String?> grabarTimbradoProveedor(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/timbrados-proveedores', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarTimbradoProveedor(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/timbrados-proveedores/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

    // ── Plan de Cuentas ────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> listarCuentas({required int ejercicio, required int sucursal}) async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>(
        '/conta/cuentas?ejercicio=$ejercicio&sucursal=$sucursal',
        options: await _opcionesConAuth(),
      );
      _sUltimoError = null;
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException catch (oError) {
      _sUltimoError = _mensajeError(oError);
      return <Map<String, dynamic>>[];
    }
  }

  Future<String?> grabarCuenta(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/cuentas', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarCuenta(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/cuentas/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  /// Copia el Plan de Cuentas del ejercicio y la sucursal de origen al ejercicio y la sucursal de destino (el botón Copiar del Plan de Cuentas): POST /conta/cuentas/copiar.
  /// Las cuentas se copian con su árbol (principal y alternativo) y sus nombres; el destino tiene que estar vacío. Devuelve null si la copia se hizo o el mensaje de la API.
  Future<String?> copiarCuentas({
    required int iEjercicioDestino,
    required int iEjercicioOrigen,
    required int iSucursalDestino,
    required int iSucursalOrigen,
  }) async {
    try {
      await _oDio.post<void>('/conta/cuentas/copiar', data: <String, dynamic>{
        'ejercicioDestino' : iEjercicioDestino,
        'ejercicioOrigen'  : iEjercicioOrigen,
        'sucursalDestino'  : iSucursalDestino,
        'sucursalOrigen'   : iSucursalOrigen,
      }, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  // ── Cuentas Asignadas ──────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> listarCuentasAsignadas() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/cuentas-asignadas', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<String?> grabarCuentaAsignada(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/cuentas-asignadas', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarCuentaAsignada(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/cuentas-asignadas/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  /// Copia las Cuentas Asignadas del ejercicio y la sucursal de origen al ejercicio y la sucursal de destino (el botón Copiar de Cuentas Asignadas): POST
  /// /conta/cuentas-asignadas/copiar. Las 33 cuentas se traducen al Plan de Cuentas del destino (misma cuenta y subcuenta), así que el Plan del destino tiene que existir; el
  /// registro de destino no puede existir. Devuelve null si la copia se hizo o el mensaje de la API.
  Future<String?> copiarCuentasAsignadas({
    required int iEjercicioDestino,
    required int iEjercicioOrigen,
    required int iSucursalDestino,
    required int iSucursalOrigen,
  }) async {
    try {
      await _oDio.post<void>('/conta/cuentas-asignadas/copiar', data: <String, dynamic>{
        'ejercicioDestino' : iEjercicioDestino,
        'ejercicioOrigen'  : iEjercicioOrigen,
        'sucursalDestino'  : iSucursalDestino,
        'sucursalOrigen'   : iSucursalOrigen,
      }, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  // ── Asientos (Cabecera + Detalle) ──────────────────────────────────────

  Future<List<Map<String, dynamic>>> listarAsientos() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/asientos', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<String?> grabarAsiento(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/asientos', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarAsiento(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/asientos/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  // ── Compras (Cabecera + Detalle) ───────────────────────────────────────

  /// Tipos de documento de compras (DOC_COMPRAS): { identificador (DOC_IDENTI), codigo ('01'..'18'), nombre }. Al backend la compra viaja con el identificador del tipo de documento.
  Future<List<Map<String, dynamic>>> listarTiposDocCompra() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/tipos-doc-compra', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<List<Map<String, dynamic>>> listarCompras() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/compras', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<String?> grabarCompra(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/compras', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarCompra(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/compras/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  // ── Ventas (Cabecera + Detalle) ────────────────────────────────────────

  /// Tipos de documento de venta (DOC_VENTAS): { identificador (DOC_IDENTI), codigo ('01'..'14'), nombre }. Al backend la venta viaja con el identificador del tipo de documento.
  Future<List<Map<String, dynamic>>> listarTiposDocVenta() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/tipos-doc-venta', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<List<Map<String, dynamic>>> listarVentas() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/ventas', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<String?> grabarVenta(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/ventas', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarVenta(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/ventas/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  // ── Retenciones a Clientes (Cabecera + Detalle) ─────────────────────────

  Future<List<Map<String, dynamic>>> listarRetencionesClientes() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/retenciones-clientes', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<String?> grabarRetencionCliente(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/retenciones-clientes', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarRetencionCliente(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/retenciones-clientes/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  // ── Retenciones a Proveedores (Cabecera + Detalle) ──────────────────────

  Future<List<Map<String, dynamic>>> listarRetencionesProveedores() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/retenciones-proveedores', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<String?> grabarRetencionProveedor(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/retenciones-proveedores', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarRetencionProveedor(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/retenciones-proveedores/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  // ── Cobranzas (Cabecera + Detalle) ──────────────────────────────────────

  Future<List<Map<String, dynamic>>> listarCobranzas() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>('/conta/cobranzas', options: await _opcionesConAuth());
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException { return <Map<String, dynamic>>[]; }
  }

  Future<String?> grabarCobranza(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/cobranzas', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  Future<String?> borrarCobranza(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/cobranzas/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) { return _mensajeError(oError); }
  }

  // ── Helpers ──────────────────────────────────────────────────

  Future<Options> _opcionesConAuth() async {
    final String? sToken = await oAuth.leerAccessToken();
    return Options(headers: <String, dynamic>{
      'Authorization' : 'Bearer ${sToken ?? ''}',
      'X-BaseDatos'   : '${ClaseSesion.getBaseDatos().toLowerCase()}.fdb',
    });
  }

  /// Devuelve el mensaje de error del servidor o la clave de ClaseIdiomas 'srvErrorComunicacion' si no vino ninguno (idiomas_servicios.dart);
  /// la pantalla la traduce al mostrar con ClaseIdiomas.getTexto().
  String _mensajeError(DioException oError) {
    final Map<String, dynamic>? oDatos = oError.response?.data as Map<String, dynamic>?;
    return (oDatos?['error'] as String?) ?? 'srvErrorComunicacion';
  }

}