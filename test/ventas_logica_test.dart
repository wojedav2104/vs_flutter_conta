import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/idiomas/idiomas.dart';
import 'package:vs_conta/generales/utilitarios/formatos.dart';
import 'package:vs_conta/generales/widgets/formulario_cabecera_detalle.dart';
import 'package:vs_conta/opciones/archivos/ventas_logica.dart';


// Asiento automático del Libro Ventas (ClaseVentasLogica.generarDetallesAsiento) y cuadre de los cuatro totales (validarRegistro):
//   · El asiento se arma solo con los cinco importes del Grupo 1 (Gravadas 10%, I.V.A. 10%, Gravadas 5%, I.V.A. 5% y Exentas) y las Cuentas Asignadas del ejercicio y la
//     sucursal: un Haber por cada importe distinto de 0 (Ventas Gravadas 10%, Ventas Gravadas 5%, Ventas Exentas, I.V.A. Débito Fiscal 10% e I.V.A. Débito Fiscal 5%) y un solo
//     Debe, en la fila 1, por la SUMA de esos Haber (Debe en Ventas a crédito en Factura Crédito y Debe en Ventas al contado en los demás tipos).
//   · El Concepto de cada fila queda en blanco y la cuenta viaja como número, subcuenta y nombre (nunca el identificador).
//   · Al grabar, el Total de la pestaña Detalles, el Total del comprobante, la suma del Debe y la suma del Haber tienen que ser el mismo número, con Enviar a Marangatú = Sí
//     o No.

/// Valores de la cabecera con los cinco importes del Grupo 1 ya desglosados: Gravadas 10% 500.000 + I.V.A. 10% 50.000, Gravadas 5% 200.000 + I.V.A. 5% 10.000 y Exentas
/// 100.000 → Total 860.000.
Map<String, String> funcValores(Map<String, String> mapExtra) => <String, String>{
  'tipoDocumento' : '01',
  'gravadas10'    : '500000',
  'iva10'         : '50000',
  'gravadas5'     : '200000',
  'iva5'          : '10000',
  'exentas'       : '100000',
  ...mapExtra,
};

/// Las siete Cuentas Asignadas del asiento de la venta: Gravadas 10% = 1, Gravadas 5% = 2, Exentas = 3, I.V.A. Débito 10% = 4, I.V.A. Débito 5% = 5, Debe al contado = 6 y
/// Debe a crédito = 7.
Map<String, dynamic> funcAsignadas() => <String, dynamic>{
  'ventasGravadas10' : 1,
  'ventasGravadas5'  : 2,
  'ventasExentas'    : 3,
  'ivaDebito10'      : 4,
  'ivaDebito5'       : 5,
  'debeVentaContado' : 6,
  'debeVentaCredito' : 7,
};

/// Plan con las siete cuentas de [funcAsignadas] (el identificador coincide con el número de la cuenta: 1..7).
List<Map<String, dynamic>> funcPlan() => <Map<String, dynamic>>[
  for (int i = 1; i <= 7; i++)
    <String, dynamic>{'identificador': i, 'nombre': 'Cuenta $i', 'numeroCuenta': '1.0.$i', 'numeroSubcuenta': '01'},
];

/// Sumas del Debe y del Haber de las filas que arma el asiento automático.
List<double> funcSumas(List<Map<String, String>> listFilas) {
  double dDebe  = 0;
  double dHaber = 0;
  for (final Map<String, String> mapFila in listFilas) {
    dDebe  += funcParsearNumero(mapFila['debe']  ?? '') ?? 0;
    dHaber += funcParsearNumero(mapFila['haber'] ?? '') ?? 0;
  }
  return <double>[dDebe, dHaber];
}

/// Registro completo de la venta para validarRegistro: sin timbrado, sin número, sin identificación ni vigencia (el Tipo de documento '04' no lleva máscara y no es Factura
/// Crédito), con los totales de mapValores y las filas del detalle indicadas.
Map<String, dynamic> funcRegistro(Map<String, String> mapValores, List<Map<String, String>> listFilas) => <String, dynamic>{
  'fecha'              : '15/06/2025',
  'ejercicio'          : '2025',
  'tipoDocumento'      : '04',
  'cantidadCuotas'     : '0',
  'timbrado'           : '',
  'numero'             : '',
  'identificacion'     : '',
  'tipoIdentificacion' : '',
  'vigenteDesde'       : '',
  'vigenteHasta'       : '',
  'enviarMarangatu'    : 'N',
  'total'              : mapValores['total']            ?? '',
  'totalComprobante'   : mapValores['totalComprobante'] ?? '',
  ClaseFormularioCabeceraDetalle.sClaveDetalles : listFilas,
};

void main() {

  group('Asiento automático de la venta', () {

    test('Factura al contado: un Haber por cada importe distinto de 0 y un Debe por la suma', () {
      final Map<String, String> mapValores = funcValores(<String, String>{});
      mapValores.addAll(ClaseVentasLogica.actualizarCampos(mapValores)!);
      final List<Map<String, String>> listFilas = ClaseVentasLogica.generarDetallesAsiento(mapValores, funcAsignadas(), funcPlan());
      expect(listFilas.length, 6);
      // Fila 1: el Debe en Ventas al contado (cuenta 6) por la suma del Haber.
      expect(listFilas[0]['cuenta'], '1.0.6');
      expect(listFilas[0]['debe'],         '860000');
      expect(listFilas[0]['haber'],        '');
      // Haber: Ventas Gravadas 10% (1), Ventas Gravadas 5% (2), Ventas Exentas (3), I.V.A. Débito 10% (4) e I.V.A. Débito 5% (5).
      expect(listFilas[1]['cuenta'], '1.0.1');
      expect(listFilas[1]['haber'],        '500000');
      expect(listFilas[2]['cuenta'], '1.0.2');
      expect(listFilas[2]['haber'],        '200000');
      expect(listFilas[3]['cuenta'], '1.0.3');
      expect(listFilas[3]['haber'],        '100000');
      expect(listFilas[4]['cuenta'], '1.0.4');
      expect(listFilas[4]['haber'],        '50000');
      expect(listFilas[5]['cuenta'], '1.0.5');
      expect(listFilas[5]['haber'],        '10000');
      final List<double> listSumas = funcSumas(listFilas);
      expect(listSumas[0], 860000);
      expect(listSumas[1], 860000);
      expect(listSumas[0], funcParsearNumero(mapValores['total'] ?? ''));
      expect(listSumas[1], funcParsearNumero(mapValores['totalComprobante'] ?? ''));
    });

    test('Factura Crédito (tipo 02): el Debe va a la cuenta de crédito', () {
      final Map<String, String> mapValores = funcValores(<String, String>{'tipoDocumento': '02'});
      final List<Map<String, String>> listFilas = ClaseVentasLogica.generarDetallesAsiento(mapValores, funcAsignadas(), funcPlan());
      expect(listFilas.length, 6);
      expect(listFilas[0]['cuenta'], '1.0.7');
      expect(listFilas[0]['debe'],         '860000');
      final List<double> listSumas = funcSumas(listFilas);
      expect(listSumas[0], 860000);
      expect(listSumas[1], 860000);
    });

    test('Solo Exentas: una fila en el Haber y el Debe por ese importe', () {
      final Map<String, String> mapValores = funcValores(<String, String>{
        'gravadas10' : '',
        'iva10'      : '',
        'gravadas5'  : '',
        'iva5'       : '',
        'exentas'    : '300000',
      });
      final List<Map<String, String>> listFilas = ClaseVentasLogica.generarDetallesAsiento(mapValores, funcAsignadas(), funcPlan());
      expect(listFilas.length, 2);
      expect(listFilas[0]['debe'],         '300000');
      expect(listFilas[1]['cuenta'], '1.0.3');
      expect(listFilas[1]['haber'],        '300000');
    });

    test('El Concepto queda en blanco y la fila no lleva el identificador de la cuenta', () {
      final Map<String, String> mapValores = funcValores(<String, String>{});
      final List<Map<String, String>> listFilas = ClaseVentasLogica.generarDetallesAsiento(mapValores, funcAsignadas(), funcPlan());
      for (final Map<String, String> mapFila in listFilas) {
        expect(mapFila['concepto'], '');
        expect(mapFila.containsKey('identificador'), isFalse);
        expect(mapFila['cuenta'], isNotEmpty);
        expect(mapFila['subcuenta'], '01');
        expect(mapFila['nombreCuenta'], isNotEmpty);
      }
    });

    test('Sin Cuentas Asignadas, sin Plan, sin importes o con una cuenta sin asignar o fuera del Plan: lista vacía', () {
      final Map<String, String> mapValores = funcValores(<String, String>{});
      // Sin registro de Cuentas Asignadas.
      expect(ClaseVentasLogica.generarDetallesAsiento(mapValores, null, funcPlan()), isEmpty);
      // Sin Plan.
      expect(ClaseVentasLogica.generarDetallesAsiento(mapValores, funcAsignadas(), <Map<String, dynamic>>[]), isEmpty);
      // Sin importes.
      expect(ClaseVentasLogica.generarDetallesAsiento(funcValores(<String, String>{'gravadas10': '', 'iva10': '', 'gravadas5': '', 'iva5': '', 'exentas': ''}),
          funcAsignadas(), funcPlan()), isEmpty);
      // Cuenta del Haber sin asignar (0).
      expect(ClaseVentasLogica.generarDetallesAsiento(mapValores, <String, dynamic>{...funcAsignadas(), 'ivaDebito5': 0}, funcPlan()), isEmpty);
      // Cuenta del Debe fuera del Plan (identificador 99).
      expect(ClaseVentasLogica.generarDetallesAsiento(mapValores, <String, dynamic>{...funcAsignadas(), 'debeVentaContado': 99}, funcPlan()), isEmpty);
    });

  });


  group('Cuadre de los cuatro totales (validarRegistro)', () {

    test('Los cuatro totales iguales: se graba aunque Enviar a Marangatú sea No', () {
      final Map<String, String> mapValores = funcValores(<String, String>{});
      mapValores.addAll(ClaseVentasLogica.actualizarCampos(mapValores)!);
      final List<Map<String, String>> listFilas = ClaseVentasLogica.generarDetallesAsiento(mapValores, funcAsignadas(), funcPlan());
      expect(ClaseVentasLogica.validarRegistro(funcRegistro(mapValores, listFilas), 'es'), isNull);
      // Con Enviar a Marangatú = Sí rige la misma regla.
      final Map<String, dynamic> oRegistro = funcRegistro(mapValores, listFilas);
      oRegistro['enviarMarangatu'] = 'S';
      expect(ClaseVentasLogica.validarRegistro(oRegistro, 'es'), isNull);
    });

    test('El Total del comprobante distinto del Total de la pestaña Detalles: no se graba', () {
      final Map<String, String> mapValores = funcValores(<String, String>{});
      mapValores.addAll(ClaseVentasLogica.actualizarCampos(mapValores)!);
      final List<Map<String, String>> listFilas = ClaseVentasLogica.generarDetallesAsiento(mapValores, funcAsignadas(), funcPlan());
      // Con un Importe I.R.E. Simple escrito por el usuario el Total del comprobante ya no es el Total del Grupo 1 (860.000 → 861.500).
      mapValores['importeIreSimple'] = '1500';
      mapValores.addAll(ClaseVentasLogica.actualizarCampos(mapValores)!);
      expect(mapValores['totalComprobante'], '861500');
      final Map<String, dynamic> oRegistro = funcRegistro(mapValores, listFilas);
      expect(ClaseVentasLogica.validarRegistro(oRegistro, 'es'), ClaseIdiomas.getTexto('validTotalesIguales', 'es'));
      // Con Enviar a Marangatú = No también se avisa.
      oRegistro['enviarMarangatu'] = 'N';
      expect(ClaseVentasLogica.validarRegistro(oRegistro, 'es'), ClaseIdiomas.getTexto('validTotalesIguales', 'es'));
    });

    test('La suma del Debe o del Haber distinta del Total: no se graba', () {
      final Map<String, String> mapValores = funcValores(<String, String>{});
      mapValores.addAll(ClaseVentasLogica.actualizarCampos(mapValores)!);
      final List<Map<String, String>> listFilas = ClaseVentasLogica.generarDetallesAsiento(mapValores, funcAsignadas(), funcPlan());
      // Debe con 10.000 de menos.
      final List<Map<String, String>> listDebe = <Map<String, String>>[
        <String, String>{...listFilas[0], 'debe': '850000'},
        ...listFilas.skip(1),
      ];
      expect(ClaseVentasLogica.validarRegistro(funcRegistro(mapValores, listDebe), 'es'), ClaseIdiomas.getTexto('validTotalesIguales', 'es'));
      // Haber con 10.000 de menos.
      final List<Map<String, String>> listHaber = <Map<String, String>>[
        listFilas[0],
        <String, String>{...listFilas[1], 'haber': '490000'},
        ...listFilas.skip(2),
      ];
      expect(ClaseVentasLogica.validarRegistro(funcRegistro(mapValores, listHaber), 'es'), ClaseIdiomas.getTexto('validTotalesIguales', 'es'));
      // Sin filas de detalle: las dos sumas valen 0 y no coinciden con el Total.
      expect(ClaseVentasLogica.validarRegistro(funcRegistro(mapValores, <Map<String, String>>[]), 'es'), ClaseIdiomas.getTexto('validTotalesIguales', 'es'));
    });

  });

  // Pestaña Resolución 90/2021 (Grupo 3) del Libro Ventas (ClaseVentasLogica): la MISMA regla del Libro Compras.
  //   · Los seis campos son siempre editables. actualizarCampos recibe bRecalcularResolucion = true cuando el usuario cambia un importe del Grupo 1 (esImporteGrupo1): con true
  //     se recalculan los seis y se pisan los importes escritos por el usuario; con false (cualquier otro cambio de la cabecera) se respeta lo escrito y solo se completan los
  //     vacíos.
  //   · Con la Empresa que no paga I.R.E. (ire = NPG) los SEIS importes los calcula la aplicación: Importe gravado 10%, Importe gravado 5% e Importe exento son el espejo de los
  //     importes del Grupo 1 (Total del comprobante = Total = suma del Debe = suma del Haber) e I.R.E. Simple, I.R.P. Simple y no imputable valen 0.
  //   · Con I.R.E. simple (ire = SIM) también los calcula la aplicación: Importe gravado 10% = I.V.A. 10% e Importe gravado 5% = I.V.A. 5%, Importe exento = 0, Importe I.R.E.
  //     Simple = Gravadas 10% + Gravadas 5% + Exentas, Importe I.R.P. Simple = 0 e Importe no imputable = 0. El I.R.P. de la Empresa no influye.
  //   · Con los demás regímenes (I.R.E. general o resimple, o sin registro de Empresa) los importes son del usuario: los tres primeros se sugieren con el Grupo 1 solo si están
  //     vacíos.

  group('Pestaña Resolución 90/2021 (Grupo 3) según el régimen de I.R.E. de la Empresa', () {

    const Map<String, dynamic> mapEmpresaNoPaga    = <String, dynamic>{'ire': 'NPG', 'irp': 'N'};
    const Map<String, dynamic> mapEmpresaIre       = <String, dynamic>{'ire': 'GEN', 'irp': 'S'};
    const Map<String, dynamic> mapEmpresaSimple    = <String, dynamic>{'ire': 'SIM', 'irp': 'N'};
    const Map<String, dynamic> mapEmpresaSimpleIrp = <String, dynamic>{'ire': 'SIM', 'irp': 'S'};

    test('Empresa que no paga I.R.E. (NPG) y cambiado un importe del Grupo 1: los seis importes se recalculan', () {
      final Map<String, String> mapValores = funcValores(<String, String>{
        // Valores que el usuario había escrito antes: al cambiar un importe del Grupo 1 se pisan con el espejo del Grupo 1 (y con 0 los tres últimos).
        'importeGravado10'   : '1',
        'importeGravado5'    : '2',
        'importeExento'      : '3',
        'importeIreSimple'   : '999',
        'importeIrpSimple'   : '999',
        'importeNoImputable' : '999',
      });
      final Map<String, String>? map = ClaseVentasLogica.actualizarCampos(mapValores, bRecalcularResolucion: true, oEmpresa: mapEmpresaNoPaga);
      expect(map, isNotNull);
      expect(map!['total'],              '860000');
      expect(map['importeGravado10'],    '550000');          // Gravadas 10% + I.V.A. 10%
      expect(map['importeGravado5'],     '210000');          // Gravadas 5% + I.V.A. 5%
      expect(map['importeExento'],       '100000');          // Exentas
      expect(map['importeIreSimple'],    '0');
      expect(map['importeIrpSimple'],    '0');
      expect(map['importeNoImputable'],  '0');
      expect(map['totalComprobante'],    '860000');          // suma de los seis = Total de la pestaña Detalles
      expect(map['totalComprobante'],    map['total']);
    });

    test('NPG, Grupo 1 vacío y cambiado un importe del Grupo 1: todo en 0', () {
      final Map<String, String>? map = ClaseVentasLogica.actualizarCampos(
        <String, String>{'tipoDocumento': '01', 'importeGravado10': '5', 'importeIreSimple': '7'},
        bRecalcularResolucion: true,
        oEmpresa: mapEmpresaNoPaga,
      );
      expect(map, isNotNull);
      expect(map!['total'],              '0');
      expect(map['importeGravado10'],    '0');
      expect(map['importeGravado5'],     '0');
      expect(map['importeExento'],       '0');
      expect(map['importeIreSimple'],    '0');
      expect(map['importeIrpSimple'],    '0');
      expect(map['importeNoImputable'],  '0');
      expect(map['totalComprobante'],    '0');
    });

    test('I.R.E. simple y cambiado un importe del Grupo 1: los seis importes se recalculan', () {
      final Map<String, String> mapValores = funcValores(<String, String>{
        'importeGravado10'   : '1',
        'importeGravado5'    : '2',
        'importeExento'      : '3',
        'importeIreSimple'   : '999',
        'importeIrpSimple'   : '999',
        'importeNoImputable' : '999',
      });
      final Map<String, String>? map = ClaseVentasLogica.actualizarCampos(mapValores, bRecalcularResolucion: true, oEmpresa: mapEmpresaSimple);
      expect(map, isNotNull);
      expect(map!['importeGravado10'],    '50000');           // = I.V.A. 10%
      expect(map['importeGravado5'],      '10000');           // = I.V.A. 5%
      expect(map['importeExento'],        '0');
      expect(map['importeIreSimple'],     '800000');          // Gravadas 10% + Gravadas 5% + Exentas (500.000 + 200.000 + 100.000)
      expect(map['importeIrpSimple'],     '0');
      expect(map['importeNoImputable'],   '0');
      expect(map['totalComprobante'],     '860000');          // 50.000 + 10.000 + 0 + 800.000 + 0 + 0 = Total de la pestaña Detalles
    });

    test('I.R.E. simple con I.R.P. = Sí: rige la misma regla del I.R.E. simple', () {
      // El I.R.P. de la Empresa no influye en la regla del régimen.
      final Map<String, String>? map = ClaseVentasLogica.actualizarCampos(funcValores(<String, String>{'importeIreSimple': '1500'}), oEmpresa: mapEmpresaSimpleIrp);
      expect(map, isNotNull);
      expect(map!['importeGravado10'],   '50000');            // vacío: = I.V.A. 10%
      expect(map['importeGravado5'],     '10000');            // vacío: = I.V.A. 5%
      expect(map['importeExento'],       '0');
      expect(map['importeIreSimple'],    isNull);             // escrito por el usuario: se respeta
      expect(map['importeIrpSimple'],    '0');
      expect(map['importeNoImputable'],  '0');
      expect(map['totalComprobante'],    '61500');            // 50.000 + 10.000 + 0 + 1.500 + 0 + 0
    });

    test('I.R.E. simple: el asiento automático cuadra con el Total del comprobante', () {
      final Map<String, String> mapValores = funcValores(<String, String>{});
      final Map<String, String>? map = ClaseVentasLogica.actualizarCampos(mapValores, bRecalcularResolucion: true, oEmpresa: mapEmpresaSimple);
      expect(map, isNotNull);
      mapValores.addAll(map!);
      final List<Map<String, String>> listFilas = ClaseVentasLogica.generarDetallesAsiento(mapValores, funcAsignadas(), funcPlan());
      expect(listFilas.length, 6);
      final List<double> listSumas = funcSumas(listFilas);
      expect(listSumas[0], 860000);
      expect(listSumas[1], 860000);
      expect(listSumas[0], funcParsearNumero(mapValores['total'] ?? ''));            // = Total de la pestaña Detalles
      expect(listSumas[0], funcParsearNumero(mapValores['totalComprobante'] ?? ''));
      expect(mapValores['totalComprobante'], mapValores['total']);
    });

    test('Con I.R.E. e I.R.P. (genérico): los importes son del usuario', () {
      final Map<String, String>? map = ClaseVentasLogica.actualizarCampos(
        funcValores(<String, String>{'importeGravado10': '777', 'importeIreSimple': '1500'}),
        oEmpresa: mapEmpresaIre,
      );
      expect(map, isNotNull);
      expect(map!['importeGravado10'],   isNull);            // escrito por el usuario: se respeta
      expect(map['importeGravado5'],     '210000');          // vacío: se sugiere con Gravadas 5% + I.V.A. 5%
      expect(map['importeExento'],       '100000');          // vacío: se sugiere con Exentas
      expect(map['importeIreSimple'],    isNull);            // escrito por el usuario: se respeta
      expect(map['total'],               '860000');
      expect(map['totalComprobante'],    '312277');          // 777 + 210.000 + 100.000 + 1.500
    });

    test('Sin registro de Empresa: igual que con los demás regímenes', () {
      final Map<String, String>? map = ClaseVentasLogica.actualizarCampos(funcValores(<String, String>{}));
      expect(map, isNotNull);
      expect(map!['importeGravado10'],   '550000');
      expect(map['importeGravado5'],     '210000');
      expect(map['importeExento'],       '100000');
      expect(map['importeIreSimple'],    isNull);
      expect(map['totalComprobante'],    '860000');
    });

    test('Cambiado un campo que no es del Grupo 1: lo escrito por el usuario se respeta', () {
      final Map<String, String>? map = ClaseVentasLogica.actualizarCampos(
        funcValores(<String, String>{'importeGravado10': '1', 'importeIreSimple': '999'}),
        oEmpresa: mapEmpresaNoPaga,
      );
      expect(map, isNotNull);
      expect(map!['importeGravado10'],   isNull);            // escrito por el usuario: se respeta
      expect(map['importeIreSimple'],    isNull);            // escrito por el usuario: se respeta
      expect(map['importeGravado5'],     '210000');          // vacío: se sugiere con Gravadas 5% + I.V.A. 5%
      expect(map['importeExento'],       '100000');          // vacío: se sugiere con Exentas
      expect(map['importeIrpSimple'],    '0');               // vacío: 0 por el régimen
      expect(map['totalComprobante'],    '311000');          // 1 + 210.000 + 100.000 + 999 + 0 + 0
    });

    test('esImporteGrupo1: los cinco importes de la pestaña Detalles', () {
      for (final String sClave in <String>['gravadas10', 'iva10', 'gravadas5', 'iva5', 'exentas']) {
        expect(ClaseVentasLogica.esImporteGrupo1(sClave), isTrue, reason: sClave);
      }
      for (final String sClave in <String>['total', 'tipoDocumento', 'comentarios', 'importeGravado10', 'importeGravado5', 'importeExento', 'importeIreSimple', 'importeIrpSimple',
          'importeNoImputable', '']) {
        expect(ClaseVentasLogica.esImporteGrupo1(sClave), isFalse, reason: sClave);
      }
    });

    test('El asiento automático cuadra con el Total del comprobante (NPG) y la venta se puede grabar', () {
      final Map<String, String> mapValores = funcValores(<String, String>{});
      final Map<String, String>? map = ClaseVentasLogica.actualizarCampos(mapValores, bRecalcularResolucion: true, oEmpresa: mapEmpresaNoPaga);
      expect(map, isNotNull);
      mapValores.addAll(map!);
      final List<Map<String, String>> listFilas = ClaseVentasLogica.generarDetallesAsiento(mapValores, funcAsignadas(), funcPlan());
      final List<double> listSumas = funcSumas(listFilas);
      expect(listSumas[0], funcParsearNumero(mapValores['totalComprobante'] ?? ''));
      expect(listSumas[1], funcParsearNumero(mapValores['totalComprobante'] ?? ''));
      expect(listSumas[0], 860000);
      expect(ClaseVentasLogica.validarRegistro(funcRegistro(mapValores, listFilas), 'es'), isNull);
    });

    test('Al cargar con I.R.E. simple: los seis importes y el Total del comprobante se imponen a lo que trajo el backend', () {
      final Map<String, String> map = ClaseVentasLogica.importesRegimenAlCargar(
        funcValores(<String, String>{
          // Lo que devuelve una API anterior para una venta grabada con I.R.E. simple: los espejos del Grupo 1 y el I.R.E. Simple guardado, que se suma al Grupo 1 en el Total.
          'importeGravado10'   : '550000',
          'importeGravado5'    : '210000',
          'importeExento'      : '100000',
          'importeIreSimple'   : '800000',
          'importeIrpSimple'   : '0',
          'importeNoImputable' : '0',
          'totalComprobante'   : '1660000',
        }),
        mapEmpresaSimple,
      );
      expect(map['importeGravado10'],    '50000');            // = I.V.A. 10%
      expect(map['importeGravado5'],     '10000');            // = I.V.A. 5%
      expect(map['importeExento'],       '0');
      expect(map['importeIreSimple'],    '800000');           // Gravadas 10% + Gravadas 5% + Exentas
      expect(map['importeIrpSimple'],    '0');
      expect(map['importeNoImputable'],  '0');
      expect(map['totalComprobante'],    '860000');           // suma de los seis = Total de la pestaña Detalles
    });

    test('Al cargar con I.R.E. no pago (NPG): los seis importes y el Total del comprobante se imponen', () {
      final Map<String, String> map = ClaseVentasLogica.importesRegimenAlCargar(
        funcValores(<String, String>{
          'importeGravado10'   : '1',
          'importeGravado5'    : '2',
          'importeExento'      : '3',
          'importeIreSimple'   : '999',
          'importeIrpSimple'   : '999',
          'importeNoImputable' : '999',
          'totalComprobante'   : '1004',
        }),
        mapEmpresaNoPaga,
      );
      expect(map['importeGravado10'],    '550000');
      expect(map['importeGravado5'],     '210000');
      expect(map['importeExento'],       '100000');
      expect(map['importeIreSimple'],    '0');
      expect(map['importeIrpSimple'],    '0');
      expect(map['importeNoImputable'],  '0');
      expect(map['totalComprobante'],    '860000');
    });

    test('Al cargar con los demás regímenes o sin Empresa: no se pisa nada', () {
      for (final Map<String, dynamic>? oEmpresa in <Map<String, dynamic>?>[mapEmpresaIre, <String, dynamic>{'ire': 'RES'}, null, <String, dynamic>{}]) {
        expect(ClaseVentasLogica.importesRegimenAlCargar(funcValores(<String, String>{}), oEmpresa), isEmpty);
      }
    });

  });

  // Comentario por defecto de la venta (regla 32 de 00_03_01_ABMs): el campo Comentarios sale vacío o con la plantilla de venComentarioVenta y se recalcula con el NOMBRE del
  // cliente (%P), el N° de documento (%N) y la Fecha de la venta (%D); si falta uno de los tres datos el texto de la regla se borra y el comentario del usuario nunca se pisa.

  group('Timbrado N°: aviso de la búsqueda asistida (getClaveMensajeSinTimbrados)', () {

    test('sin Fecha de la venta (vacía o a medio escribir) avisa que falta la Fecha', () {
      expect(ClaseVentasLogica.getClaveMensajeSinTimbrados(<String, String>{}), 'venFaltaFecha');
      expect(ClaseVentasLogica.getClaveMensajeSinTimbrados(<String, String>{'fecha': ''}), 'venFaltaFecha');
      expect(ClaseVentasLogica.getClaveMensajeSinTimbrados(<String, String>{'fecha': '15/03/'}), 'venFaltaFecha');
    });

    test('con la Fecha válida avisa que no hay ningún timbrado propio vigente', () {
      expect(ClaseVentasLogica.getClaveMensajeSinTimbrados(<String, String>{'fecha': '15/03/2026'}), 'venSinTimbradosVigentes');
    });
  });

  group('Comentario por defecto de la venta (comentarioPorDefecto)', () {

    const String sCliente = 'JUAN PEREZ';
    const String sTextoEs = 'Nuestra venta a JUAN PEREZ según comprobante N° 001-002-0000003 de fecha 27/12/2026';
    const String sTextoFr = 'Notre vente à JUAN PEREZ selon le justificatif N° 001-002-0000003 en date du 27/12/2026';

    Map<String, String> funcComentario(Map<String, String> mapExtra) => <String, String>{
      'numero' : '001-002-0000003',
      'fecha'  : '27/12/2026',
      ...mapExtra,
    };

    test('Campo vacío con cliente, número y fecha: escribe el texto de la regla', () {
      expect(ClaseVentasLogica.comentarioPorDefecto(funcComentario(<String, String>{}), sCliente, 'es'), <String, String>{'comentarios': sTextoEs});
      expect(ClaseVentasLogica.comentarioPorDefecto(funcComentario(<String, String>{}), sCliente, 'fr'), <String, String>{'comentarios': sTextoFr});
    });

    test('Campo vacío sin cliente, sin número o sin Fecha válida: no escribe nada', () {
      expect(ClaseVentasLogica.comentarioPorDefecto(funcComentario(<String, String>{}), '', 'es'), isNull);
      expect(ClaseVentasLogica.comentarioPorDefecto(funcComentario(<String, String>{'numero': ''}), sCliente, 'es'), isNull);
      expect(ClaseVentasLogica.comentarioPorDefecto(funcComentario(<String, String>{'fecha': '27/12/'}), sCliente, 'es'), isNull);
    });

    test('Con la plantilla puesta: se recalcula con los datos nuevos (es y fr)', () {
      expect(
        ClaseVentasLogica.comentarioPorDefecto(funcComentario(<String, String>{'comentarios': sTextoEs, 'numero': '001-002-0000004'}), sCliente, 'es'),
        <String, String>{'comentarios': 'Nuestra venta a JUAN PEREZ según comprobante N° 001-002-0000004 de fecha 27/12/2026'},
      );
      expect(
        ClaseVentasLogica.comentarioPorDefecto(funcComentario(<String, String>{'comentarios': sTextoFr}), sCliente, 'es'),
        <String, String>{'comentarios': sTextoEs},
      );
    });

    test('Con la plantilla puesta y falta un dato: borra el texto de la regla', () {
      expect(
        ClaseVentasLogica.comentarioPorDefecto(funcComentario(<String, String>{'comentarios': sTextoEs, 'fecha': ''}), sCliente, 'es'),
        <String, String>{'comentarios': ''},
      );
    });

    test('El comentario escrito por el usuario nunca se toca', () {
      expect(
        ClaseVentasLogica.comentarioPorDefecto(funcComentario(<String, String>{'comentarios': 'Venta de mercadería'}), sCliente, 'es'),
        isNull,
      );
      // Los mismos datos que ya tiene el texto de la regla: no hay nada que cambiar.
      expect(ClaseVentasLogica.comentarioPorDefecto(funcComentario(<String, String>{'comentarios': sTextoEs}), sCliente, 'es'), isNull);
    });

  });

}

