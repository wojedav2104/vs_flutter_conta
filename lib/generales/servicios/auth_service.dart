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
        sBdInicial    = '';

  final bool   bExito;
  final String sMensajeError;

  final String accessToken;
  final String refreshToken;
  final int    userId;
  final String tenant;
  final String username;
  final bool   esAdmin;

  /// Nombre de la BD contable inicial del usuario; '' si no tiene ninguna.
  final String sBdInicial;

}


/// Servicio de autenticación contra el backend VS_CONTA. Toda la comunicación HTTP con /auth vive aquí; la UI no conoce Dio ni URLs.
class AuthService {

  AuthService({Dio? oDio, FlutterSecureStorage? oAlmacen})
      : _oDio     = oDio     ?? _crearDioPorDefecto(),
        _oAlmacen = oAlmacen ?? const FlutterSecureStorage();

  final Dio                  _oDio;
  final FlutterSecureStorage _oAlmacen;

  static const String _sClaveAccess  = 'vs_access_token';
  static const String _sClaveRefresh = 'vs_refresh_token';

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
        return const ResultadoLogin.error('Respuesta vacía del servidor');
      }

      final ResultadoLogin oResultado = ResultadoLogin.exito(
        accessToken  : (oDatos['accessToken']  as String?) ?? '',
        refreshToken : (oDatos['refreshToken'] as String?) ?? '',
        userId       : (oDatos['userId']       as int?)    ?? 0,
        tenant       : (oDatos['tenant']       as String?) ?? sTenant,
        username     : (oDatos['username']     as String?) ?? sUsername,
        esAdmin      : (oDatos['esAdmin']      as bool?)   ?? false,
        sBdInicial   : (oDatos['bdInicial']    as String?) ?? '',
      );

      await _oAlmacen.write(key: _sClaveAccess,  value: oResultado.accessToken);
      await _oAlmacen.write(key: _sClaveRefresh, value: oResultado.refreshToken);

      return oResultado;

    } on DioException catch (oError) {
      return ResultadoLogin.error(_mensajeDesdeError(oError));
    } catch (_) {
      return const ResultadoLogin.error('Error inesperado al conectar con el servidor');
    }
  }

  Future<void> cerrarSesion() async {
    await _oAlmacen.delete(key: _sClaveAccess);
    await _oAlmacen.delete(key: _sClaveRefresh);
  }

  Future<String?> leerAccessToken()  => _oAlmacen.read(key: _sClaveAccess);
  Future<String?> leerRefreshToken() => _oAlmacen.read(key: _sClaveRefresh);

  String _mensajeDesdeError(DioException oError) {

    final int? iCodigo = oError.response?.statusCode;
    final Map<String, dynamic>? oDatos = oError.response?.data as Map<String, dynamic>?;
    final String? sErrorServidor = oDatos?['error'] as String?;

    if (iCodigo == 401) return sErrorServidor ?? 'Credenciales inválidas';

    if (iCodigo == 400) return sErrorServidor ?? 'Datos incompletos';

    if (oError.type == DioExceptionType.connectionTimeout ||
        oError.type == DioExceptionType.receiveTimeout) {
      return 'Tiempo de espera agotado al conectar con el servidor';
    }
    
    if (oError.type == DioExceptionType.connectionError) {
      return 'No se pudo conectar con el servidor';
    }

    return sErrorServidor ?? 'Error de comunicación con el servidor';

  }

}
