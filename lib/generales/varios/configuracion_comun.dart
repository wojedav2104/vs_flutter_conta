/// Configuración de la Empresa que comparten las pantallas que la necesitan (Retenciones a Clientes y Retenciones a Proveedores).
///
/// Los porcentajes de retención salen de CONFIGURACION (GET /api/conta/configuracion, claves 'retencionIvaPorcentaje' y
/// 'retencionRentaPorcentaje' de V_CONTA_ABM_CONFIGURACION) y son el valor por defecto de los campos «Retención I.V.A. %» y
/// «Retención Renta %» de las dos pantallas de retenciones. Sin registro de Configuración o con el dato vacío se usan los
/// valores de respaldo, que son los DEFAULT de las columnas CON_RETIVA y CON_RETREN (30 y 10).
abstract final class ClaseConfiguracionComun {

  /// Valores de respaldo de los porcentajes de retención (los DEFAULT de CONFIGURACION.CON_RETIVA y CONFIGURACION.CON_RETREN).
  static const String sRetencionIvaPorDefecto   = '30';
  static const String sRetencionRentaPorDefecto = '10';

  /// Porcentajes de retención de la Configuración: {'retencionIvaPorcentaje': '30', 'retencionRentaPorcentaje': '10'}.
  /// Toma el primer registro de la lista (la tabla tiene un solo registro); con la lista vacía (sin Configuración grabada) o con
  /// el dato ausente, nulo o vacío devuelve el valor de respaldo.
  static Map<String, String> getPorcentajesRetencion(List<Map<String, dynamic>> lstConfiguracion) {
    final Map<String, dynamic> oConfiguracion = lstConfiguracion.isEmpty ? <String, dynamic>{} : lstConfiguracion.first;
    return <String, String>{
      'retencionIvaPorcentaje'   : _getPorcentaje(oConfiguracion['retencionIvaPorcentaje'],   sRetencionIvaPorDefecto),
      'retencionRentaPorcentaje' : _getPorcentaje(oConfiguracion['retencionRentaPorcentaje'], sRetencionRentaPorDefecto),
    };
  }

  /// Porcentaje como texto ('30'); con el dato ausente, nulo o vacío devuelve el respaldo.
  static String _getPorcentaje(dynamic oValor, String sRespaldo) {
    final String sValor = (oValor ?? '').toString().trim();
    return sValor.isEmpty ? sRespaldo : sValor;
  }

}
