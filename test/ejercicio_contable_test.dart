import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/utilitarios/formatos.dart';
import 'package:vs_conta/opciones/tablas/empresa.dart';

// Ejercicio contable por defecto (ClaseEmpresa.getEjercicioContable) y conversión tolerante de los números que llegan de la API (funcEnteroApi):
//   · El Ejercicio de la cabecera de Plan de Cuentas, Cuentas Asignadas, Asientos, Compras, Ventas, Retenciones y Cobranzas ya no es el año en curso: es EMPRESA.EMP_EJECON
//     (la clave 'ejercicio' de GET /api/conta/empresa), que puede llegar como número o como texto (columnas de Firebird).
//   · Si la Empresa no está cargada, o el ejercicio falta o está fuera del rango admitido (ClaseFechas), se usa el año actual (el mismo tope de las validaciones).

void main() {

  group('ClaseEmpresa.getEjercicioContable', () {

    test('toma el ejercicio de la Empresa (número o texto, con o sin el separador de miles)', () {
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{'ejercicio': 2026}), 2026);
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{'ejercicio': '2026'}), 2026);
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{'ejercicio': '2.026'}), 2026);
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{'ejercicio': 2026.0}), 2026);
    });

    test('sin Empresa o con el ejercicio vacío usa el año actual', () {
      final int iAnoActual = ClaseFechas.getAnoMaximo();
      expect(ClaseEmpresa.getEjercicioContable(null), iAnoActual);
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{}), iAnoActual);
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{'ejercicio': ''}), iAnoActual);
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{'ejercicio': null}), iAnoActual);
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{'ejercicio': 'abc'}), iAnoActual);
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{'ejercicio': 0}), iAnoActual);
    });

    test('un ejercicio fuera del rango admitido se lleva al límite (2020 .. año actual)', () {
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{'ejercicio': 1999}), ClaseFechas.iAnoMinimo);
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{'ejercicio': '2019'}), ClaseFechas.iAnoMinimo);
      expect(ClaseEmpresa.getEjercicioContable(<String, dynamic>{'ejercicio': 2099}), ClaseFechas.getAnoMaximo());
    });

  });

  group('funcEnteroApi', () {

    test('acepta números y textos y devuelve 0 cuando no hay número', () {
      expect(funcEnteroApi(1), 1);
      expect(funcEnteroApi('1'), 1);
      expect(funcEnteroApi(' 42 '), 42);
      expect(funcEnteroApi(2026.0), 2026);
      expect(funcEnteroApi(3.9), 3);
      expect(funcEnteroApi(''), 0);
      expect(funcEnteroApi(null), 0);
      expect(funcEnteroApi('abc'), 0);
    });

  });

}
