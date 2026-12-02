import 'package:flutter/foundation.dart';

/// Configuración de entorno de la aplicación VS_CONTA.
///
/// La URL de la API se resuelve en este orden de prioridad:
///   1. --dart-define=API_BASE_URL=...   (override explícito, para staging o builds especiales).
///   2. Producción (kReleaseMode):       https://www.vanguardiasystems.net/api
///   3. Desarrollo:
///        - Web / Windows / Linux / macOS: http://127.0.0.1:8080
///        - Android (emulador):             http://10.0.2.2:8080
class AppConfig {

  static String get apiBaseUrl {

    const String sOverride = String.fromEnvironment('API_BASE_URL');

    if (sOverride.isNotEmpty) return sOverride;

    if (kReleaseMode) return 'https://www.vanguardiasystems.net/api';

    if (kIsWeb) return 'http://127.0.0.1:8080';

    if (defaultTargetPlatform == TargetPlatform.android) return 'http://10.0.2.2:8080';

    return 'http://127.0.0.1:8080';
    
  }

  /// Tiempo máximo de espera por operación HTTP. Ajustable en un futuro por entorno.
  static Duration get tiempoEsperaHttp => const Duration(seconds: 20);

}
