import '../modelos/campo_abm.dart';

/// Etiqueta común de los comprobantes en las búsquedas asistidas (hoy: la Factura N° de Retenciones a Clientes y de Retenciones a Proveedores; las futuras la usan igual).
abstract final class ClaseComprobantesComun {

  /// Etiqueta de una opción de comprobante: el número, la fecha y el nombre del cliente o proveedor ('001-002-0000003 - 15/03/2026 - JUAN PEREZ'). Las partes vacías se omiten
  /// (sin fecha queda 'número - Nombre'; sin nombre queda 'número - fecha'; con el número solo, el número). Del texto del tercero se usa el NOMBRE sin el código, igual que la
  /// grilla lateral de los ABM (`ClaseCampoAbm.getNombreDeEtiqueta`: 'CL001 - JUAN PEREZ' → 'JUAN PEREZ'). Es la etiqueta que se ve en la lista y la que busca el filtro del
  /// diálogo asistido (coincidencia por texto), así el usuario encuentra el comprobante por su número, por su fecha o por el cliente o proveedor. Punto único: lo usan
  /// `ClaseRetencionesClientesLogica.getEtiquetaFactura` y `ClaseRetencionesProveedoresLogica.getEtiquetaFactura`.
  static String getEtiquetaComprobante({required String sNumero, String sFecha = '', String sTercero = ''}) {
    final String sNumeroLimpio  = sNumero.trim();
    final String sFechaLimpia   = sFecha.trim();
    final String sNombreTercero = ClaseCampoAbm.getNombreDeEtiqueta(sTercero.trim()).trim();
    final List<String> listPartes = <String>[
      if (sNumeroLimpio.isNotEmpty)  sNumeroLimpio,
      if (sFechaLimpia.isNotEmpty)   sFechaLimpia,
      if (sNombreTercero.isNotEmpty) sNombreTercero,
    ];
    return listPartes.join(' - ');
  }
}
