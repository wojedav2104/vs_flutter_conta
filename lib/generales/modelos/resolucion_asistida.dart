/// Resultado de la resolución silenciosa de una celda asistida escribible de la grilla editable de detalles (ver ClaseCampoAbm.funcResolverAsistida).
///
/// [mapCambios] son las claves de la fila a actualizar (ej: {cuenta: '1.01', subcuenta: '00001', nombreCuenta: 'Caja', cuentaId: '2'}); null si la resolución no tiene cambios que
/// aplicar. [bError] es true cuando la resolución detectó un error: la pantalla ya mostró la ventana con el mensaje y la celda recupera el foco para que el usuario corrija el error
/// allí mismo, sin avanzar a la celda siguiente (regla UI/UX: si se detecta un error se le muestra el mensaje al usuario y el foco permanece en el campo donde ocurrió el error).
class ClaseResolucionAsistida {

  const ClaseResolucionAsistida({
    this.bError = false,
    this.mapCambios,
  });

  /// true cuando la resolución detectó un error: la pantalla ya mostró la ventana con el mensaje y la celda recupera el foco (no se avanza a la celda siguiente).
  final bool                 bError;

  /// Claves de la fila a actualizar (ej: {cuenta: '1.01', subcuenta: '00001', nombreCuenta: 'Caja', cuentaId: '2'}); null si no hay cambios.
  final Map<String, String>? mapCambios;

}
