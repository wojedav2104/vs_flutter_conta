/// Textos del idioma: mensajes de error de los servicios (AuthService y ContaService).
/// Los servicios devuelven estas claves y las pantallas las traducen al mostrar con ClaseIdiomas.getTexto().
abstract final class ClaseIdiomasServicios {

  static const Map<String, String> mapEs = <String, String>{
    'srvCredencialesInvalidas' : 'Credenciales inválidas',
    'srvDatosIncompletos'      : 'Datos incompletos',
    'srvErrorComunicacion'     : 'Error de comunicación con el servidor',
    'srvErrorInesperado'       : 'Error inesperado al conectar con el servidor',
    'srvRespuestaVacia'        : 'Respuesta vacía del servidor',
    'srvSinConexion'           : 'No se pudo conectar con el servidor',
    'srvTiempoEsperaAgotado'   : 'Tiempo de espera agotado al conectar con el servidor',
  };

  static const Map<String, String> mapFr = <String, String>{
    'srvCredencialesInvalidas' : 'Identifiants invalides',
    'srvDatosIncompletos'      : 'Données incomplètes',
    'srvErrorComunicacion'     : 'Erreur de communication avec le serveur',
    'srvErrorInesperado'       : 'Erreur inattendue lors de la connexion au serveur',
    'srvRespuestaVacia'        : 'Réponse vide du serveur',
    'srvSinConexion'           : 'Impossible de se connecter au serveur',
    'srvTiempoEsperaAgotado'   : 'Délai d\'attente dépassé lors de la connexion au serveur',
  };

}