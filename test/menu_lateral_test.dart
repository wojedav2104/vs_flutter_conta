import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/idiomas/idiomas.dart';
import 'package:vs_conta/rutas/rutas.dart';


// Claves del menú lateral (lib/generales/inicio/menu_lateral.dart): los títulos de las seis secciones y las opciones de cada una, incluidos Cobranzas (1.3) y Pagos (1.5) de la
// sección Archivos (especificación 00_02_Opciones drawer.txt). Si se agrega o se quita una opción del drawer, se actualiza esta lista: así el test avisa cuando falta la clave en
// español o en francés (ClaseIdiomas devuelve la propia clave cuando no la encuentra, y eso se vería en el menú).
const List<String> listClavesMenu = <String>[
  // Títulos de las secciones.
  'menuArchivos',
  'menuTablas',
  'menuProcesos',
  'menuInformes',
  'menuUtilitarios',
  'menuSistema',
  // Archivos (1.1 a 1.8).
  'menuPlanCuentas',
  'menuAsientos',
  'menuCobranzas',
  'menuCompras',
  'menuPagos',
  'menuRetencionesProveedores',
  'menuRetencionesClientes',
  'menuVentas',
  // Tablas.
  'menuEmpresa',
  'menuSucursales',
  'menuConfiguracion',
  'menuCuentasAsignadas',
  'menuClientes',
  'menuProveedores',
  'menuTimbradosPropios',
  'menuTimbradosProveedores',
  // Procesos.
  'menuCierreAnual',
  'menuImportarSqlConta',
  'menuMarangatu',
  'menuReaperturaCuentas',
  'menuReorganizarAsientos',
  // Informes.
  'menuVerificacionDatos',
  'menuLibroDiario',
  'menuLibroMayor',
  'menuBalanceSumasSaldos',
  'menuBalanceGeneral',
  'menuEstadoResultados',
  'menuLibroCompras',
  'menuLibroVentas',
  // Utilitarios.
  'menuUsuarios',
  // Sistema.
  'menuBasesDatos',
];

void main() {
  group('Claves del menú lateral en los idiomas', () {
    test('todas las claves del drawer existen en español y en francés', () {
      for (final String sClave in listClavesMenu) {
        expect(ClaseIdiomas.mapTextosEs.containsKey(sClave), isTrue, reason: 'falta $sClave en mapEs');
        expect(ClaseIdiomas.mapTextosFr.containsKey(sClave), isTrue, reason: 'falta $sClave en mapFr');
        expect(ClaseIdiomas.getTexto(sClave, 'es'), isNot(sClave), reason: '$sClave sin texto en español');
        expect(ClaseIdiomas.getTexto(sClave, 'fr'), isNot(sClave), reason: '$sClave sin texto en francés');
      }
    });

    test('Cobranzas y Pagos se ven en español y en francés', () {
      expect(ClaseIdiomas.getTexto('menuCobranzas', 'es'), 'Cobranzas');
      expect(ClaseIdiomas.getTexto('menuCobranzas', 'fr'), 'Encaissements');
      expect(ClaseIdiomas.getTexto('menuPagos', 'es'), 'Pagos');
      expect(ClaseIdiomas.getTexto('menuPagos', 'fr'), 'Paiements');
    });
  });

  group('Rutas de la sección Archivos', () {
    test('Cobranzas y Pagos tienen ruta propia y distinta de las demás', () {
      expect(ClaseRutas.rutaCobranzas, '/archivos/cobranzas');
      expect(ClaseRutas.rutaPagos, '/archivos/pagos');
      final List<String> listRutasArchivos = <String>[
        ClaseRutas.rutaCuentas,
        ClaseRutas.rutaAsientos,
        ClaseRutas.rutaCobranzas,
        ClaseRutas.rutaCompras,
        ClaseRutas.rutaPagos,
        ClaseRutas.rutaRetencionesProveedores,
        ClaseRutas.rutaRetencionesClientes,
        ClaseRutas.rutaVentas,
      ];
      expect(listRutasArchivos.toSet().length, listRutasArchivos.length, reason: 'rutas repetidas en Archivos');
    });
  });
}
