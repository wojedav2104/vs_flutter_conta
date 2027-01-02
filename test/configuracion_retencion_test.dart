import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/modelos/campo_abm.dart';
import 'package:vs_conta/generales/varios/configuracion_comun.dart';
import 'package:vs_conta/opciones/archivos/retenciones_clientes_campos.dart';
import 'package:vs_conta/opciones/archivos/retenciones_clientes_logica.dart';
import 'package:vs_conta/opciones/archivos/retenciones_proveedores_campos.dart';
import 'package:vs_conta/opciones/archivos/retenciones_proveedores_logica.dart';


// Configuración de la Empresa → porcentajes de retención (CONFIGURACION.CON_RETIVA y CONFIGURACION.CON_RETREN):
//   · ClaseConfiguracionComun.getPorcentajesRetencion los devuelve como texto y, sin registro de Configuración o con el dato vacío, usa el respaldo 30 / 10.
//   · Los campos «Retención I.V.A. %» y «Retención Renta %» de Retenciones a Clientes y Retenciones a Proveedores arrancan con ese valor (sValorDefecto),
//     admiten hasta 100 (máscara '999', rango 0..100) y se pueden editar.
//   · Las dos lógicas calculan con el porcentaje que llega; con el porcentaje vacío vale 0 (el 30 ya no está escrito en la lógica).

/// Campo de la lista por su clave.
ClaseCampoAbm funcCampo(List<ClaseCampoAbm> listCampos, String sClave) =>
    listCampos.firstWhere((ClaseCampoAbm o) => o.sClave == sClave);

/// Campos de la cabecera de Retenciones a Clientes con los porcentajes dados (el resto de las funciones no se usan aquí).
List<ClaseCampoAbm> funcCamposClientes(String sRetIva, String sRetRenta) => ClaseRetencionesClientesCampos.crearCamposCabecera(
  funcAgregarTimbrado       : (Map<String, String> mapValores) async => null,
  funcBuscarClientes        : (Map<String, String> mapValores) async => null,
  funcBuscarFacturas        : (Map<String, String> mapValores) async => null,
  funcBuscarSucursales      : (Map<String, String> mapValores) async => null,
  funcBuscarTimbrados       : (Map<String, String> mapValores) async => null,
  funcComentario            : (Map<String, String> mapValores) => null,
  funcCompletarFactura      : (String sValor, Map<String, String> mapValores) => null,
  funcMensajeSinFacturas    : (Map<String, String> mapValores) => null,
  funcValidarFactura        : (String sValor, String sIdioma, Map<String, String> mapValores) => null,
  sEjercicio                : '2026',
  sIdioma                   : 'es',
  sRetencionIvaPorcentaje   : sRetIva,
  sRetencionRentaPorcentaje : sRetRenta,
  sSucursal                 : '001 - ASUNCION',
);

/// Campos de la cabecera de Retenciones a Proveedores con los porcentajes dados (el resto de las funciones no se usan aquí).
List<ClaseCampoAbm> funcCamposProveedores(String sRetIva, String sRetRenta) => ClaseRetencionesProveedoresCampos.crearCamposCabecera(
  funcAgregarProveedor      : (Map<String, String> mapValores) async => null,
  funcBuscarFacturas        : (Map<String, String> mapValores) async => null,
  funcBuscarProveedores     : (Map<String, String> mapValores) async => null,
  funcBuscarSucursales      : (Map<String, String> mapValores) async => null,
  funcBuscarTimbrados       : (Map<String, String> mapValores) async => null,
  funcComentario            : (Map<String, String> mapValores) => null,
  funcCompletarFactura      : (String sValor, Map<String, String> mapValores) => null,
  funcMensajeSinFacturas    : (Map<String, String> mapValores) => null,
  funcMensajeSinTimbrados   : (Map<String, String> mapValores) => null,
  funcValidarFactura        : (String sValor, String sIdioma, Map<String, String> mapValores) => null,
  sEjercicio                : '2026',
  sIdioma                   : 'es',
  sRetencionIvaPorcentaje   : sRetIva,
  sRetencionRentaPorcentaje : sRetRenta,
  sSucursal                 : '001 - ASUNCION',
);

void main() {

  group('ClaseConfiguracionComun.getPorcentajesRetencion', () {

    test('devuelve los porcentajes de la Configuración como texto', () {
      final Map<String, String> map = ClaseConfiguracionComun.getPorcentajesRetencion(<Map<String, dynamic>>[
        <String, dynamic>{'retencionIvaPorcentaje': 15, 'retencionRentaPorcentaje': '7'},
      ]);
      expect(map['retencionIvaPorcentaje'], '15');
      expect(map['retencionRentaPorcentaje'], '7');
    });

    test('sin registro de Configuración usa el respaldo 30 / 10', () {
      final Map<String, String> map = ClaseConfiguracionComun.getPorcentajesRetencion(<Map<String, dynamic>>[]);
      expect(map['retencionIvaPorcentaje'], '30');
      expect(map['retencionRentaPorcentaje'], '10');
    });

    test('con el dato ausente, nulo o vacío usa el respaldo, y el 0 escrito se respeta', () {
      final Map<String, String> mapVacios = ClaseConfiguracionComun.getPorcentajesRetencion(<Map<String, dynamic>>[
        <String, dynamic>{'retencionIvaPorcentaje': null, 'retencionRentaPorcentaje': '   '},
      ]);
      expect(mapVacios['retencionIvaPorcentaje'], '30');
      expect(mapVacios['retencionRentaPorcentaje'], '10');

      final Map<String, String> mapCeros = ClaseConfiguracionComun.getPorcentajesRetencion(<Map<String, dynamic>>[
        <String, dynamic>{'retencionIvaPorcentaje': 0, 'retencionRentaPorcentaje': 0},
      ]);
      expect(mapCeros['retencionIvaPorcentaje'], '0');
      expect(mapCeros['retencionRentaPorcentaje'], '0');
    });

  });

  group('Campos «Retención I.V.A. %» y «Retención Renta %»', () {

    test('Retenciones a Clientes arranca con los porcentajes de la Configuración', () {
      final List<ClaseCampoAbm> listCampos = funcCamposClientes('25', '7');
      final ClaseCampoAbm oIva   = funcCampo(listCampos, 'retencionIvaPorcentaje');
      final ClaseCampoAbm oRenta = funcCampo(listCampos, 'retencionRentaPorcentaje');
      expect(oIva.sValorDefecto, '25');
      expect(oRenta.sValorDefecto, '7');
      expect(oIva.iAnchoCaracteres, 3);
      expect(oRenta.iAnchoCaracteres, 3);
      expect(oIva.sMascara, '999');
      expect(oRenta.sMascara, '999');
    });

    test('Retenciones a Proveedores arranca con los porcentajes de la Configuración', () {
      final List<ClaseCampoAbm> listCampos = funcCamposProveedores('25', '7');
      final ClaseCampoAbm oIva   = funcCampo(listCampos, 'retencionIvaPorcentaje');
      final ClaseCampoAbm oRenta = funcCampo(listCampos, 'retencionRentaPorcentaje');
      expect(oIva.sValorDefecto, '25');
      expect(oRenta.sValorDefecto, '7');
      expect(oIva.sMascara, '999');
      expect(oRenta.sMascara, '999');
    });

    test('los dos porcentajes admiten de 0 a 100', () {
      for (final List<ClaseCampoAbm> listCampos in <List<ClaseCampoAbm>>[funcCamposClientes('30', '10'), funcCamposProveedores('30', '10')]) {
        for (final String sClave in <String>['retencionIvaPorcentaje', 'retencionRentaPorcentaje']) {
          final ClaseCampoAbm oCampo = funcCampo(listCampos, sClave);
          expect(oCampo.funcValidarCampo?.call('0', 'es'), isNull);
          expect(oCampo.funcValidarCampo?.call('100', 'es'), isNull);
          expect(oCampo.funcValidarCampo?.call('101', 'es'), isNotNull);
        }
      }
    });

  });

  group('Lógica con el porcentaje vacío', () {

    test('Retenciones a Clientes calcula con 0 y no con 30 cuando el porcentaje no llega', () {
      final Map<String, String>? mapClientes = ClaseRetencionesClientesLogica.actualizarCampos(<String, String>{
        'valorTransaccionSinIva' : '600000',
        'ivaIncluido'            : '60000',
      });
      expect(mapClientes!['importeRetenidoIva'], '0');
      expect(mapClientes['importeTotalRetencion'], '0');

      final Map<String, String>? mapClientesConPorcentaje = ClaseRetencionesClientesLogica.actualizarCampos(<String, String>{
        'valorTransaccionSinIva'   : '600000',
        'ivaIncluido'              : '60000',
        'retencionIvaPorcentaje'   : '30',
        'retencionRentaPorcentaje' : '10',
      });
      expect(mapClientesConPorcentaje!['importeRetenidoIva'], '18000');
      expect(mapClientesConPorcentaje['importeRetenidoRenta'], '60000');
    });

    test('Retenciones a Proveedores calcula con 0 y no con 30 cuando el porcentaje no llega', () {
      final Map<String, String>? mapProveedores = ClaseRetencionesProveedoresLogica.actualizarCampos(<String, String>{
        'valorTransaccionSinIva' : '600000',
        'ivaIncluido'            : '60000',
      });
      expect(mapProveedores!['importeRetenidoIva'], '0');
      expect(mapProveedores['importeTotalRetencion'], '0');
    });

  });

}
