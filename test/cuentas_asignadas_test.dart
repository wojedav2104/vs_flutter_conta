import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/idiomas/idiomas_cuentas.dart';
import 'package:vs_conta/opciones/tablas/cuentas_asignadas.dart';


// Cuentas Asignadas con las 33 cuentas (30-dic-2026): las 33 claves de cuenta están en las 7 pestañas, en el orden de los parámetros de SP_CONTA_GRABAR_CUENTAS_ASIG
// (el mismo de _listCuentasAsig de la API), y cada una tiene sus claves de idioma (etiqueta y hint) en español y en francés, igual que cada pestaña.
void main() {

  const List<String> listEsperadas = <String>[
    'ivaCredito10', 'ivaCredito5', 'mercaderiasExentas', 'mercaderiasGravadas10', 'mercaderiasGravadas5', 'haberCompraContado', 'haberCompraCredito',
    'ivaDebito10', 'ivaDebito5', 'ventasExentas', 'ventasGravadas10', 'ventasGravadas5', 'debeVentaContado', 'debeVentaCredito',
    'retencionIvaCreditoFiscal', 'retencionRenta', 'retencionLey3439', 'haberRetencionClienteContado', 'haberRetencionClienteCredito',
    'debeRetencionProveedorContado', 'debeRetencionProveedorCredito', 'retencionProveedorIvaCreditoFiscal', 'retencionProveedorImpuestos',
    'retencionRentaProveedorContado', 'retencionRentaProveedorCredito', 'haberRetencionRentaProveedor', 'haberArticulo10Ley125',
    'debeCobranza', 'haberCobranza',
    'debePago', 'haberPago',
    'caja', 'resultadosEjercicio',
  ];

  group('Cuentas Asignadas — 33 cuentas en 7 pestañas', () {

    test('las 7 pestañas tienen el orden aprobado y las 33 claves son únicas y están en el orden del SP', () {
      expect(ClaseEstadoCuentasAsignadas.mapCuentasPorGrupo.keys.toList(), <String>[
        'ctaGrupoCompras', 'ctaGrupoVentas', 'ctaGrupoRetencionesClientes', 'ctaGrupoRetencionesProveedores',
        'ctaGrupoCobranzas', 'ctaGrupoPagos', 'ctaGrupoGenerales',
      ]);
      expect(ClaseEstadoCuentasAsignadas.listClavesCuenta, listEsperadas);
      expect(ClaseEstadoCuentasAsignadas.listClavesCuenta.toSet().length, 33);
    });

    test('cada cuenta tiene su etiqueta (cta<Cuenta>) y su hint (ctaHint<Cuenta>) en español y en francés', () {
      for (final String sClave in ClaseEstadoCuentasAsignadas.listClavesCuenta) {
        final String sSufijo = sClave[0].toUpperCase() + sClave.substring(1);
        for (final String sIdioma in <String>['es', 'fr']) {
          final Map<String, String> map = (sIdioma == 'es') ? ClaseIdiomasCuentas.mapEs : ClaseIdiomasCuentas.mapFr;
          expect(map.containsKey('cta$sSufijo'), isTrue, reason: 'falta cta$sSufijo ($sIdioma)');
          expect(map.containsKey('ctaHint$sSufijo'), isTrue, reason: 'falta ctaHint$sSufijo ($sIdioma)');
          expect(map['cta$sSufijo']!.trim().isNotEmpty, isTrue, reason: 'cta$sSufijo vacío ($sIdioma)');
          expect(map['ctaHint$sSufijo']!.trim().isNotEmpty, isTrue, reason: 'ctaHint$sSufijo vacío ($sIdioma)');
        }
      }
    });

    test('cada pestaña tiene su clave de idioma en español y en francés', () {
      for (final String sGrupo in ClaseEstadoCuentasAsignadas.mapCuentasPorGrupo.keys) {
        expect(ClaseIdiomasCuentas.mapEs.containsKey(sGrupo), isTrue, reason: 'falta $sGrupo (es)');
        expect(ClaseIdiomasCuentas.mapFr.containsKey(sGrupo), isTrue, reason: 'falta $sGrupo (fr)');
      }
    });

    test('mapEs y mapFr tienen exactamente las mismas claves (paridad)', () {
      final Set<String> setEs = ClaseIdiomasCuentas.mapEs.keys.toSet();
      final Set<String> setFr = ClaseIdiomasCuentas.mapFr.keys.toSet();
      expect(setEs.difference(setFr), isEmpty);
      expect(setFr.difference(setEs), isEmpty);
      expect(ClaseIdiomasCuentas.mapEs.keys.toList(), ClaseIdiomasCuentas.mapFr.keys.toList());
    });

  });

}
