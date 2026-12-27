import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/modelos/campo_abm.dart';


// Texto que muestra la grilla lateral de los ABM (regla 28 de Documentación/00_03_02_ABMs.txt):
//   · En los campos asistidos (sClaveEtiqueta) solo el NOMBRE de la etiqueta visible, sin el código ni el guion (las vistas *_CN* de Firebird arman la etiqueta como
//     "Código - Nombre": 'ASU - ASUNCION' → 'ASUNCION', 'MA0001 - MARIA BENITEZ' → 'MARIA BENITEZ').
//   · En los demás campos, el valor guardado pasado por getTextoValor (listas y casillas traducidas, el resto tal cual).

ClaseCampoAbm funcCampoAsistido() => ClaseCampoAbm(
  oTipo         : EnumTipoCampoAbm.texto,
  sClave        : 'sucursal',
  sClaveEtiqueta: 'sucursalEtiqueta',
  sEtiqueta     : 'Sucursal',
);

ClaseCampoAbm funcCampoLista() => ClaseCampoAbm(
  oTipo       : EnumTipoCampoAbm.lista,
  sClave      : 'afecta',
  sEtiqueta   : 'Afecta a Facturas',
  listOpciones: <String>['Sí', 'No'],
  listValores : <String>['S', 'N'],
);

void main() {
  group('ClaseCampoAbm.getNombreDeEtiqueta', () {
    test('quita el código y el guion de la etiqueta de las vistas *_CN*', () {
      expect(ClaseCampoAbm.getNombreDeEtiqueta('ASU - ASUNCION'), 'ASUNCION');
      expect(ClaseCampoAbm.getNombreDeEtiqueta('MA0001 - MARIA BENITEZ'), 'MARIA BENITEZ');
      expect(ClaseCampoAbm.getNombreDeEtiqueta('PRY - Paraguay'), 'Paraguay');
    });

    test('un nombre con guion se conserva completo', () {
      expect(ClaseCampoAbm.getNombreDeEtiqueta('PRO0001 - DISTRIBUIDORA - SUR'), 'DISTRIBUIDORA - SUR');
    });

    test('sin separador devuelve la etiqueta tal cual', () {
      expect(ClaseCampoAbm.getNombreDeEtiqueta('SIN CODIGO'), 'SIN CODIGO');
      expect(ClaseCampoAbm.getNombreDeEtiqueta(''), '');
    });

    test('si no queda nombre devuelve la etiqueta tal cual', () {
      expect(ClaseCampoAbm.getNombreDeEtiqueta('ASU - '), 'ASU - ');
    });
  });

  group('ClaseCampoAbm.getTextoGrilla', () {
    test('el campo asistido muestra solo el nombre del registro', () {
      final ClaseCampoAbm oCampo = funcCampoAsistido();
      expect(oCampo.getTextoGrilla(<String, dynamic>{'sucursal': 'ASU', 'sucursalEtiqueta': 'ASU - ASUNCION'}), 'ASUNCION');
    });

    test('el campo asistido sin etiqueta en el registro devuelve texto vacío', () {
      final ClaseCampoAbm oCampo = funcCampoAsistido();
      expect(oCampo.getTextoGrilla(<String, dynamic>{'sucursal': 'ASU'}), '');
    });

    test('la etiqueta completa no se toca cuando el campo no es asistido', () {
      final ClaseCampoAbm oCampo = ClaseCampoAbm(oTipo: EnumTipoCampoAbm.texto, sClave: 'nombre', sEtiqueta: 'Nombre');
      expect(oCampo.getTextoGrilla(<String, dynamic>{'nombre': 'ASU - ASUNCION'}), 'ASU - ASUNCION');
    });

    test('los campos de lista muestran la opción elegida y no el código guardado', () {
      final ClaseCampoAbm oCampo = funcCampoLista();
      expect(oCampo.getTextoGrilla(<String, dynamic>{'afecta': 'S'}), 'Sí');
      expect(oCampo.getTextoGrilla(<String, dynamic>{'afecta': 'N'}), 'No');
    });
  });
}
