import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/app_config.dart';


/// Resultado del intento de inicio de sesión. Patrón "resultado" para no mezclar excepciones con flujo de UI (KISS + DRY).
class ResultadoLogin {

  const ResultadoLogin.exito({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.tenant,
    required this.username,
    required this.esAdmin,
    required this.sBdInicial,
    required this.sPaisInicial,
  })  : bExito        = true,
        sMensajeError = '';

  const ResultadoLogin.error(this.sMensajeError)
      : bExito        = false,
        accessToken   = '',
        refreshToken  = '',
        userId        = 0,
        tenant        = '',
        username      = '',
        esAdmin       = false,
        sBdInicial    = '',
        sPaisInicial  = '';

  final bool   bExito;

  /// Mensaje de error para mostrar: el texto que envía el backend o una clave de ClaseIdiomas (idiomas_servicios.dart), que la pantalla traduce al mostrar.
  final String sMensajeError;

  final String accessToken;
  final String refreshToken;
  final int    userId;
  final String tenant;
  final String username;
  final bool   esAdmin;

  /// Nombre de la BD contable inicial del usuario; '' si no tiene ninguna.
  final String sBdInicial;

  /// Código ISO del país de la BD inicial (de la tabla PAISES vía BASES_DATOS.BDD_IDEPAI). '' si el backend todavía no lo envía; en ese caso ClaseSesion conserva su país por defecto.
  final String sPaisInicial;

}


/// Servicio de autenticación contra el backend VS_CONTA. Toda la comunicación HTTP con /auth vive aquí; la UI no conoce Dio ni URLs.
class AuthService {

  AuthService({Dio? oDio, FlutterSecureStorage? oAlmacen})
      : _oDio     = oDio     ?? _crearDioPorDefecto(),
        _oAlmacen = oAlmacen ?? const FlutterSecureStorage() {
    // Refresh silencioso: si una petición protegida recibe 401, intenta
    // renovar el access token UNA vez y reintenta la original.
    _oDio.interceptors.add(_InterceptorRefresco(oAuth: this));
  }

  final Dio                  _oDio;
  final FlutterSecureStorage _oAlmacen;

  /// Dio compartido con otros servicios (ej: ContaService). Incluye el interceptor de refresh: si el access token expira, AuthService lo renueva y reintenta sin que el llamante lo 
  /// sepa.
  Dio get oDio => _oDio;

  /// Future compartido para que N 401 concurrentes disparen un solo /refresh.
  Future<bool>? _fRefrescoEnCurso;

  static const String _sClaveAccess  = 'vs_access_token';
  static const String _sClaveRefresh = 'vs_refresh_token';
  static const String _sClaveTenant  = 'vs_tenant';

  static Dio _crearDioPorDefecto() => Dio(
        BaseOptions(
          baseUrl        : AppConfig.apiBaseUrl,
          connectTimeout : AppConfig.tiempoEsperaHttp,
          receiveTimeout : AppConfig.tiempoEsperaHttp,
          headers        : <String, dynamic>{'Content-Type': 'application/json'},
        ),
      );

  Future<ResultadoLogin> iniciarSesion({
    required String sTenant,
    required String sUsername,
    required String sPassword,
  }) async {
    try {
      final Response<Map<String, dynamic>> oRespuesta = await _oDio.post<Map<String, dynamic>>(
        '/auth/login',
        data: <String, dynamic>{
          'tenant'   : sTenant,
          'username' : sUsername,
          'password' : sPassword,
        },
      );

      final Map<String, dynamic>? oDatos = oRespuesta.data;
      if (oDatos == null) {
        return const ResultadoLogin.error('srvRespuestaVacia');
      }

      final ResultadoLogin oResultado = ResultadoLogin.exito(
        accessToken  : (oDatos['accessToken']  as String?) ?? '',
        refreshToken : (oDatos['refreshToken'] as String?) ?? '',
        userId       : (oDatos['userId']       as int?)    ?? 0,
        tenant       : (oDatos['tenant']       as String?) ?? sTenant,
        username     : (oDatos['username']     as String?) ?? sUsername,
        esAdmin      : (oDatos['esAdmin']      as bool?)   ?? false,
        sBdInicial   : (oDatos['bdInicial']    as String?) ?? '',
        sPaisInicial : (oDatos['paisInicial']  as String?) ?? '',
      );

      await _oAlmacen.write(key: _sClaveAccess,  value: oResultado.accessToken);
      await _oAlmacen.write(key: _sClaveRefresh, value: oResultado.refreshToken);
      await _oAlmacen.write(key: _sClaveTenant,  value: oResultado.tenant);

      return oResultado;

    } on DioException catch (oError) {
      return ResultadoLogin.error(_mensajeDesdeError(oError));
    } catch (_) {
      return const ResultadoLogin.error('srvErrorInesperado');
    }
  }

  /// Cierra la sesión: revoca el refresh token en el backend (best-effort) y
  /// borra los tokens locales. Si el backend falla, igual borra local: el
  /// usuario debe poder salir aunque el servidor no responda.
  Future<void> cerrarSesion() async {
    final String? sRefresh = await _oAlmacen.read(key: _sClaveRefresh);
    final String? sTenant  = await _oAlmacen.read(key: _sClaveTenant);

    if (sRefresh != null && sRefresh.isNotEmpty &&
        sTenant  != null && sTenant.isNotEmpty) {
      try {
        await _oDio.post<Map<String, dynamic>>(
          '/auth/logout',
          data: <String, dynamic>{
            'tenant'       : sTenant,
            'refreshToken' : sRefresh,
          },
        );
      } catch (_) {
        // Best-effort: si falla, el refresh token caducará solo (7 días).
      }
    }

    await _oAlmacen.delete(key: _sClaveAccess);
    await _oAlmacen.delete(key: _sClaveRefresh);
    await _oAlmacen.delete(key: _sClaveTenant);
  }

  /// Renueva el access token usando el refresh token guardado.
  /// Devuelve true si el refresh fue exitoso y los tokens locales quedaron
  /// actualizados. Devuelve false si no hay refresh token o el backend lo
  /// rechazó (el llamante debe hacer logout local).
  Future<bool> refrescar() async {
    // Si ya hay un refresh en curso, esperar ese mismo (evita N /refresh
    // simultáneos cuando varias peticiones dan 401 a la vez).
    final Future<bool>? fExistente = _fRefrescoEnCurso;
    if (fExistente != null) return fExistente;

    final Future<bool> fNuevo = _refrescarInterno();
    _fRefrescoEnCurso = fNuevo;
    try {
      return await fNuevo;
    } finally {
      _fRefrescoEnCurso = null;
    }
  }

  Future<bool> _refrescarInterno() async {
    final String? sRefresh = await _oAlmacen.read(key: _sClaveRefresh);
    final String? sTenant  = await _oAlmacen.read(key: _sClaveTenant);
    if (sRefresh == null || sRefresh.isEmpty ||
        sTenant  == null || sTenant.isEmpty) {
      return false;
    }

    try {
      final Response<Map<String, dynamic>> oResp =
          await _oDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: <String, dynamic>{
          'tenant'       : sTenant,
          'refreshToken' : sRefresh,
        },
      );
      final Map<String, dynamic>? oDatos = oResp.data;
      if (oDatos == null) return false;

      final String sNuevoAccess  = (oDatos['accessToken']  as String?) ?? '';
      final String sNuevoRefresh = (oDatos['refreshToken'] as String?) ?? '';
      if (sNuevoAccess.isEmpty || sNuevoRefresh.isEmpty) return false;

      await _oAlmacen.write(key: _sClaveAccess,  value: sNuevoAccess);
      await _oAlmacen.write(key: _sClaveRefresh, value: sNuevoRefresh);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<String?> leerAccessToken()  => _oAlmacen.read(key: _sClaveAccess);
  Future<String?> leerRefreshToken() => _oAlmacen.read(key: _sClaveRefresh);

  /// Devuelve el mensaje de error del servidor o, si no vino, la clave de ClaseIdiomas correspondiente (idiomas_servicios.dart),
  /// que la pantalla traduce al mostrar con ClaseIdiomas.getTexto().
  String _mensajeDesdeError(DioException oError) {

    final int? iCodigo = oError.response?.statusCode;
    final Map<String, dynamic>? oDatos = oError.response?.data as Map<String, dynamic>?;
    final String? sErrorServidor = oDatos?['error'] as String?;

    if (iCodigo == 401) return sErrorServidor ?? 'srvCredencialesInvalidas';

    if (iCodigo == 400) return sErrorServidor ?? 'srvDatosIncompletos';

    if (oError.type == DioExceptionType.connectionTimeout ||
        oError.type == DioExceptionType.receiveTimeout) {
      return 'srvTiempoEsperaAgotado';
    }
    
    if (oError.type == DioExceptionType.connectionError) {
      return 'srvSinConexion';
    }

    return sErrorServidor ?? 'srvErrorComunicacion';

  }

}

/// Interceptor Dio: ante 401 en una petición protegida, intenta refrescar el
/// access token UNA vez y reintenta la original. Excluye /auth/login,
/// /auth/refresh y /auth/logout para evitar bucles. Si el refresh falla,
/// hace logout local y propaga el 401 original al llamante.
class _InterceptorRefresco extends Interceptor {

  _InterceptorRefresco({required this.oAuth});

  final AuthService oAuth;

  static const Set<String> _rutasExcluidas = <String>{
    '/auth/login',
    '/auth/refresh',
    '/auth/logout',
  };

  @override
  Future<void> onError(
    DioException oError,
    ErrorInterceptorHandler oHandler,
  ) async {
    final RequestOptions oPeticion = oError.requestOptions;
    final int? iCodigo             = oError.response?.statusCode;

    // Solo 401 en rutas no excluidas.
    if (iCodigo != 401 || _rutasExcluidas.contains(oPeticion.path)) {
      return oHandler.next(oError);
    }

    // Si esta petición ya fue reintentada, no reintentar otra vez (evita
    // bucles si el reintento también da 401).
    if (oPeticion.extra['_vsReintentado'] == true) {
      return oHandler.next(oError);
    }

    // Intentar refresh (compartido si hay varios 401 concurrentes).
    final bool bRefrescado = await oAuth.refrescar();
    if (!bRefrescado) {
      await oAuth.cerrarSesion();
      return oHandler.next(oError);
    }

    // Reintentar la petición original con el access nuevo.
    final String? sNuevoAccess = await oAuth.leerAccessToken();
    if (sNuevoAccess == null || sNuevoAccess.isEmpty) {
      return oHandler.next(oError);
    }

    try {
      final RequestOptions oNueva = oPeticion.copyWith(
        headers: <String, dynamic>{
          ...oPeticion.headers,
          'Authorization': 'Bearer $sNuevoAccess',
        },
        extra: <String, dynamic>{
          ...oPeticion.extra,
          '_vsReintentado': true,
        },
      );
      final Response<dynamic> oRespNueva =
          await oAuth._oDio.fetch<dynamic>(oNueva);
      return oHandler.resolve(oRespNueva);
    } on DioException catch (oError2) {
      return oHandler.next(oError2);
    }
    
  }

}

