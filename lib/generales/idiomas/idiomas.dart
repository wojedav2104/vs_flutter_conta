import 'idiomas_asientos.dart';
import 'idiomas_catalogos.dart';
import 'idiomas_clientes.dart';
import 'idiomas_cobranzas.dart';
import 'idiomas_compras.dart';
import 'idiomas_configuracion.dart';
import 'idiomas_cuentas.dart';
import 'idiomas_empresa.dart';
import 'idiomas_general.dart';
import 'idiomas_interfaz.dart';
import 'idiomas_proveedores.dart';
import 'idiomas_retenciones.dart';
import 'idiomas_servicios.dart';
import 'idiomas_sucursales.dart';
import 'idiomas_timbrados.dart';
import 'idiomas_validaciones.dart';
import 'idiomas_ventas.dart';


/// Textos de la interfaz en los idiomas de la aplicación.
///
/// Los textos están organizados en módulos por área (uno por archivo). Este archivo los reúne y ofrece getTexto().
abstract final class ClaseIdiomas {

  static final Map<String, String> mapTextosEs = <String, String>{
    ...ClaseIdiomasGeneral.mapEs,
    ...ClaseIdiomasInterfaz.mapEs,
    ...ClaseIdiomasValidaciones.mapEs,
    ...ClaseIdiomasServicios.mapEs,
    ...ClaseIdiomasCatalogos.mapEs,
    ...ClaseIdiomasAsientos.mapEs,
    ...ClaseIdiomasEmpresa.mapEs,
    ...ClaseIdiomasConfiguracion.mapEs,
    ...ClaseIdiomasSucursales.mapEs,
    ...ClaseIdiomasClientes.mapEs,
    ...ClaseIdiomasProveedores.mapEs,
    ...ClaseIdiomasTimbrados.mapEs,
    ...ClaseIdiomasCuentas.mapEs,
    ...ClaseIdiomasCompras.mapEs,
    ...ClaseIdiomasRetenciones.mapEs,
    ...ClaseIdiomasVentas.mapEs,
    ...ClaseIdiomasCobranzas.mapEs,
  };

  static final Map<String, String> mapTextosFr = <String, String>{
    ...ClaseIdiomasGeneral.mapFr,
    ...ClaseIdiomasInterfaz.mapFr,
    ...ClaseIdiomasValidaciones.mapFr,
    ...ClaseIdiomasServicios.mapFr,
    ...ClaseIdiomasCatalogos.mapFr,
    ...ClaseIdiomasAsientos.mapFr,
    ...ClaseIdiomasEmpresa.mapFr,
    ...ClaseIdiomasConfiguracion.mapFr,
    ...ClaseIdiomasSucursales.mapFr,
    ...ClaseIdiomasClientes.mapFr,
    ...ClaseIdiomasProveedores.mapFr,
    ...ClaseIdiomasTimbrados.mapFr,
    ...ClaseIdiomasCuentas.mapFr,
    ...ClaseIdiomasCompras.mapFr,
    ...ClaseIdiomasRetenciones.mapFr,
    ...ClaseIdiomasVentas.mapFr,
    ...ClaseIdiomasCobranzas.mapFr,
  };

  /// Devuelve el texto traducido de una clave. Si la clave no existe, devuelve la propia clave (facilita detectar textos faltantes durante el desarrollo).
  static String getTexto(String sClave, String sIdioma) {
    final Map<String, String> mapTextos = (sIdioma == 'fr') ? mapTextosFr : mapTextosEs;
    return mapTextos[sClave] ?? sClave;
  }

}
