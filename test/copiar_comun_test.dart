import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/idiomas/idiomas.dart';
import 'package:vs_conta/generales/idiomas/idiomas_catalogos.dart';
import 'package:vs_conta/generales/idiomas/idiomas_interfaz.dart';
import 'package:vs_conta/generales/modelos/campo_abm.dart';
import 'package:vs_conta/generales/validaciones/cap_validar.dart';
import 'package:vs_conta/generales/varios/copiar_comun.dart';

// Diálogo «Copiar» (botón Copiar del Plan de Cuentas y de Cuentas Asignadas, ClaseCopiarComun):
//   · Los 4 campos: Sucursal origen, Sucursal destino, Ejercicio origen y Ejercicio destino (las dos sucursales asistidas, los dos ejercicios con la máscara 9.999).
//   · Validación cruzada: el destino no puede ser el mismo ejercicio y la misma sucursal que el origen (comparando el ejercicio ya normalizado: '26' = '2026').
//   · Textos nuevos del botón y del diálogo en español y en francés (paridad de claves).

/// Búsqueda de sucursales de mentira: el diálogo no la llama en estas pruebas, solo se declara para armar los campos.
Future<List<Map<String, String>>?> _funcBuscarSucursales(Map<String, String> mapValores) async => <Map<String, String>>[];

Map<String, dynamic> _funcRegistro({
  String sEjercicioOrigen  = '2026',
  String sEjercicioDestino = '2027',
  String sSucursalOrigen   = '1',
  String sSucursalDestino  = '1',
}) => <String, dynamic>{
  'ejercicioOrigen'  : sEjercicioOrigen,
  'ejercicioDestino' : sEjercicioDestino,
  'sucursalOrigen'   : sSucursalOrigen,
  'sucursalDestino'  : sSucursalDestino,
};

void main() {

  group('ClaseCopiarComun — campos del diálogo', () {

    test('los 4 campos están en el orden pedido, son obligatorios y los ejercicios se escriben con la máscara 9.999', () {
      final List<ClaseCampoAbm> listCampos = ClaseCopiarComun.crearCampos(funcBuscarSucursales: _funcBuscarSucursales, sIdioma: 'es');
      expect(listCampos.map((ClaseCampoAbm o) => o.sClave).toList(),
          <String>['sucursalOrigen', 'sucursalDestino', 'ejercicioOrigen', 'ejercicioDestino']);
      expect(listCampos.every((ClaseCampoAbm o) => o.bObligatorio), isTrue);
      // Las dos sucursales son búsquedas asistidas y los dos ejercicios son numéricos con la máscara del Ejercicio.
      expect(listCampos[0].funcBuscarAsistida, isNotNull);
      expect(listCampos[1].funcBuscarAsistida, isNotNull);
      expect(listCampos[2].oTipo, EnumTipoCampoAbm.numero);
      expect(listCampos[3].oTipo, EnumTipoCampoAbm.numero);
      expect(listCampos[2].sMascara, '9.999');
      expect(listCampos[3].sMascara, '9.999');
      // Los ejercicios usan la validación de ClaseCapValidar.validarEjercicio (el rango admitido por la aplicación).
      expect(listCampos[2].funcValidarCampo!('2026', 'es'), isNull);
      expect(listCampos[2].funcValidarCampo!('1999', 'es'),
          ClaseCapValidar.validarEjercicio('1999', ClaseIdiomas.getTexto('catCopiarEjercicioOrigen', 'es'), 'es'));
      // Las etiquetas son las claves nuevas (es y fr), nunca el nombre de la clave.
      expect(listCampos[0].sEtiqueta, 'Sucursal origen');
      expect(ClaseCopiarComun.crearCampos(funcBuscarSucursales: _funcBuscarSucursales, sIdioma: 'fr')[1].sEtiqueta, 'Succursale de destination');
    });

  });

  group('ClaseCopiarComun — validación cruzada', () {

    test('acepta un destino distinto (otro ejercicio o otra sucursal)', () {
      expect(ClaseCopiarComun.validarRegistro(_funcRegistro(), 'es'), isNull);
      expect(ClaseCopiarComun.validarRegistro(_funcRegistro(sEjercicioDestino: '2026', sSucursalDestino: '2'), 'es'), isNull);
      expect(ClaseCopiarComun.validarRegistro(_funcRegistro(sEjercicioDestino: '2028', sSucursalDestino: '1'), 'es'), isNull);
    });

    test('rechaza el mismo ejercicio y la misma sucursal, comparando el ejercicio ya normalizado', () {
      final String sEsperado = ClaseIdiomas.getTexto('catCopiarMismoOrigen', 'es');
      expect(ClaseCopiarComun.validarRegistro(_funcRegistro(sEjercicioDestino: '2026'), 'es'), sEsperado);
      expect(ClaseCopiarComun.validarRegistro(_funcRegistro(sEjercicioOrigen: '26', sEjercicioDestino: '2026'), 'es'), sEsperado);
      expect(ClaseCopiarComun.validarRegistro(_funcRegistro(sEjercicioOrigen: '2.026', sEjercicioDestino: '2026'), 'es'), sEsperado);
      expect(ClaseCopiarComun.validarRegistro(_funcRegistro(sEjercicioDestino: '2026'), 'fr'),
          "L'exercice et la succursale de destination doivent être différents de ceux d'origine");
    });

  });

  group('Textos del botón Copiar y del diálogo (es/fr)', () {

    test('el botón Copiar tiene su clave en español y en francés', () {
      expect(ClaseIdiomasInterfaz.mapEs['abmCopiar'], 'Copiar');
      expect(ClaseIdiomasInterfaz.mapFr['abmCopiar'], 'Copier');
    });

    test('las claves del diálogo están en los dos idiomas y sin paridad rota', () {
      const List<String> listClaves = <String>[
        'catCopiarEjercicioDestino', 'catCopiarEjercicioOrigen', 'catCopiarHintSucursal', 'catCopiarMismoOrigen',
        'catCopiarSucursalDestino', 'catCopiarSucursalOrigen', 'catCopiarTitulo',
      ];
      for (final String sClave in listClaves) {
        expect(ClaseIdiomasCatalogos.mapEs.containsKey(sClave), isTrue, reason: 'falta $sClave (es)');
        expect(ClaseIdiomasCatalogos.mapFr.containsKey(sClave), isTrue, reason: 'falta $sClave (fr)');
        expect(ClaseIdiomasCatalogos.mapEs[sClave]!.trim().isNotEmpty, isTrue, reason: '$sClave vacío (es)');
        expect(ClaseIdiomasCatalogos.mapFr[sClave]!.trim().isNotEmpty, isTrue, reason: '$sClave vacío (fr)');
      }
      final Set<String> setEs = ClaseIdiomasCatalogos.mapEs.keys.toSet();
      final Set<String> setFr = ClaseIdiomasCatalogos.mapFr.keys.toSet();
      expect(setEs.difference(setFr), isEmpty);
      expect(setFr.difference(setEs), isEmpty);
      expect(ClaseIdiomasCatalogos.mapEs.keys.toList(), ClaseIdiomasCatalogos.mapFr.keys.toList());
    });

  });

}
