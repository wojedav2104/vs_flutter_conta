/// Contrato de la sesión: Base de Datos conectada y país.
///
/// Los consumidores dependen de este contrato (DIP). La implementación concreta se puede reemplazar: hoy es predefinida, mañana podrá ser Firebird o una falsa para pruebas.
abstract class ClaseInterfazSesion {

  String getBaseDatos();
  void setBaseDatos(String sValor);
  String getPais();
  String getClavePais();

}

/// Implementación con valores predefinidos (sin conexión a BD).
///
/// Cada Base de Datos corresponde a un país. Los valores son predefinidos; la conexión real llegará más adelante.
class ClaseSesionPredefinida implements ClaseInterfazSesion {

  // ── Países (códigos de paises.json) ──────────────────────────────────
  static const String sPaisArgentina = 'ARG';
  static const String sPaisFrancia   = 'FRA';
  static const String sPaisParaguay  = 'PRY';
  static const String sPaisPeru      = 'PER';
  static const String sPaisUruguay   = 'URY';

  // ── País de cada Base de Datos (sin la extensión .fdb) ───────────────
  static const Map<String, String> mapPaisPorBase = <String, String>{
    'ASUNCION'      : sPaisParaguay,
    'LA_PLATA'      : sPaisArgentina,
    'LIMA'          : sPaisPeru,
    'POZO_COLORADO' : sPaisParaguay,
  };

  String _sBaseDatos = 'ASUNCION';

  @override
  String getBaseDatos() => _sBaseDatos;

  @override
  void setBaseDatos(String sValor) => _sBaseDatos = sValor;

  @override
  String getPais() => mapPaisPorBase[_sBaseDatos] ?? sPaisParaguay;

  @override
  String getClavePais() {
    switch (getPais()) {
      case sPaisArgentina : return 'paisArgentina';
      case sPaisFrancia   : return 'paisFrancia';
      case sPaisPeru      : return 'paisPeru';
      case sPaisUruguay   : return 'paisUruguay';
      default             : return 'paisParaguay';
    }
  }
}

/// Fachada estática: conserva la API pública de siempre.
///
/// La implementación concreta vive en oImplementacion y se puede reemplazar (por ejemplo al conectar Firebird, o por un doble de prueba). Los valores por defecto de la sesión son 
/// predefinidos.
abstract final class ClaseSesion {

  /// Implementación activa de la sesión.
  static ClaseInterfazSesion oImplementacion = ClaseSesionPredefinida();

  // ── Países ───────────────────────────────────────────────────────────
  static const String sPaisArgentina = ClaseSesionPredefinida.sPaisArgentina;
  static const String sPaisFrancia   = ClaseSesionPredefinida.sPaisFrancia;
  static const String sPaisParaguay  = ClaseSesionPredefinida.sPaisParaguay;
  static const String sPaisPeru      = ClaseSesionPredefinida.sPaisPeru;
  static const String sPaisUruguay   = ClaseSesionPredefinida.sPaisUruguay;

  // ── Valores por defecto ──────────────────────────────────────────────
  static const String sBaseDatosPorDefecto = 'ASUNCION';

  // ── País de cada Base de Datos (sin la extensión .fdb) ───────────────
  static const Map<String, String> mapPaisPorBase = ClaseSesionPredefinida.mapPaisPorBase;

  // ── Estado de la sesión (delegado a la implementación) ───────────────
  static String getBaseDatos()              => oImplementacion.getBaseDatos();
  static void   setBaseDatos(String sValor) => oImplementacion.setBaseDatos(sValor);

  // ── Métodos ──────────────────────────────────────────────────────────
  static String getPais()      => oImplementacion.getPais();
  static String getClavePais() => oImplementacion.getClavePais();

}

