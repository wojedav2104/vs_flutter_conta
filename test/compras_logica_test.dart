import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/idiomas/idiomas.dart';
import 'package:vs_conta/generales/utilitarios/formatos.dart';
import 'package:vs_conta/generales/widgets/formulario_cabecera_detalle.dart';
import 'package:vs_conta/opciones/archivos/compras_logica.dart';


// Grupo 3 de la pestaña Resolución 90/2021 del Libro Compras (ClaseComprasLogica):
//   · Los seis campos son siempre editables. actualizarCampos recibe bRecalcularResolucion = true cuando el usuario cambia un importe del Grupo 1 (esImporteGrupo1): con true
//     se recalculan los seis y se pisan los importes escritos por el usuario; con false (cualquier otro cambio de la cabecera) se respeta lo escrito y solo se completan los
//     vacíos.
//   · Con la Empresa que no paga I.R.E. (ire = NPG) los SEIS importes los calcula la aplicación: Importe gravado 10%, Importe gravado 5% e Importe exento son el espejo de los
//     importes del Grupo 1 escritos en la pestaña Detalles (Total del comprobante = Total = suma del Debe = suma del Haber) e I.R.E. Simple, I.R.P. Simple y no imputable valen 0.
//   · Con I.R.E. simple (ire = SIM) también los calcula la aplicación: Importe gravado 10% = I.V.A. 10% e Importe gravado 5% = I.V.A. 5% de la pestaña Detalles, Importe
//     exento = 0, Importe I.R.E. Simple = Gravadas 10% + Gravadas 5% + Exentas, Importe I.R.P. Simple = 0 e Importe no imputable = 0 (la suma de los seis sigue siendo el Total
//     del Grupo 1). El I.R.P. de la Empresa no influye en ninguna de las dos reglas.
//   · Con los demás regímenes (I.R.E. general o resimple, o sin registro de Empresa) los importes son del usuario: los tres primeros se sugieren con el Grupo 1 solo si están
//     vacíos.

const Map<String, dynamic> mapEmpresaNoPaga      = <String, dynamic>{'ire': 'NPG', 'irp': 'N'};
const Map<String, dynamic> mapEmpresaNoPagaVieja = <String, dynamic>{'ire': 'npg', 'irp': 'NO'};
const Map<String, dynamic> mapEmpresaIre         = <String, dynamic>{'ire': 'GEN', 'irp': 'S'};
const Map<String, dynamic> mapEmpresaSimple      = <String, dynamic>{'ire': 'SIM', 'irp': 'N'};
const Map<String, dynamic> mapEmpresaSimpleIrp   = <String, dynamic>{'ire': 'SIM', 'irp': 'S'};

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

void main() {

  test('Sin I.R.E. ni I.R.P. y cambiado un importe del Grupo 1: los seis importes se recalculan', () {
    final Map<String, String> mapValores = funcValores(<String, String>{
      // Valores que el usuario había escrito antes: al cambiar un importe del Grupo 1 se pisan con el espejo del Grupo 1 (y con 0 los tres últimos).
      'importeGravado10'   : '1',
      'importeGravado5'    : '2',
      'importeExento'      : '3',
      'importeIreSimple'   : '999',
      'importeIrpSimple'   : '999',
      'importeNoImputable' : '999',
    });
    final Map<String, String>? map = ClaseComprasLogica.actualizarCampos(mapValores, bRecalcularResolucion: true, oEmpresa: mapEmpresaNoPaga);
    expect(map, isNotNull);
    expect(map!['total'],              '860000');
    expect(map['importeGravado10'],    '550000');
    expect(map['importeGravado5'],     '210000');
    expect(map['importeExento'],       '100000');
    expect(map['importeIreSimple'],    '0');
    expect(map['importeIrpSimple'],    '0');
    expect(map['importeNoImputable'],  '0');
    expect(map['totalComprobante'],    '860000');
  });

  test('Sin I.R.E. ni I.R.P.: el I.R.P. viejo "NO" da la misma regla', () {
    final Map<String, String>? map = ClaseComprasLogica.actualizarCampos(funcValores(<String, String>{}), oEmpresa: mapEmpresaNoPagaVieja);
    expect(map, isNotNull);
    expect(map!['importeGravado10'],   '550000');
    expect(map['importeGravado5'],     '210000');
    expect(map['importeExento'],       '100000');
    expect(map['totalComprobante'],    '860000');
  });

  test('Sin I.R.E. ni I.R.P., Grupo 1 vacío y cambiado un importe del Grupo 1: todo en 0', () {
    final Map<String, String>? map = ClaseComprasLogica.actualizarCampos(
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
      // Valores que el usuario había escrito antes: al cambiar un importe del Grupo 1 se pisan (y los tres últimos quedan en 0).
      'importeGravado10'   : '1',
      'importeGravado5'    : '2',
      'importeExento'      : '3',
      'importeIreSimple'   : '999',
      'importeIrpSimple'   : '999',
      'importeNoImputable' : '999',
    });
    final Map<String, String>? map = ClaseComprasLogica.actualizarCampos(mapValores, bRecalcularResolucion: true, oEmpresa: mapEmpresaSimple);
    expect(map, isNotNull);
    expect(map!['total'],              '860000');           // Gravadas 10% 500.000 + I.V.A. 10% 50.000 + Gravadas 5% 200.000 + I.V.A. 5% 10.000 + Exentas 100.000
    expect(map['importeGravado10'],    '50000');            // = I.V.A. 10%
    expect(map['importeGravado5'],     '10000');            // = I.V.A. 5%
    expect(map['importeExento'],       '0');
    expect(map['importeIreSimple'],    '800000');           // Gravadas 10% + Gravadas 5% + Exentas (500.000 + 200.000 + 100.000)
    expect(map['importeIrpSimple'],    '0');
    expect(map['importeNoImputable'],  '0');
    expect(map['totalComprobante'],    '860000');           // suma de los seis = Total de la pestaña Detalles
    expect(map['totalComprobante'],    map['total']);
  });

  test('I.R.E. simple, Grupo 1 vacío y cambiado un importe del Grupo 1: solo queda el Importe gravado 10%', () {
    final Map<String, String>? map = ClaseComprasLogica.actualizarCampos(
      <String, String>{'tipoDocumento': '01', 'iva10': '55000', 'importeGravado10': '5', 'importeIreSimple': '7'},
      bRecalcularResolucion: true,
      oEmpresa: mapEmpresaSimple,
    );
    expect(map, isNotNull);
    expect(map!['total'],              '55000');
    expect(map['importeGravado10'],    '55000');            // = I.V.A. 10%
    expect(map['importeGravado5'],     '0');                // I.V.A. 5% vacío
    expect(map['importeExento'],       '0');
    expect(map['importeIreSimple'],    '0');                // Gravadas y Exentas vacías
    expect(map['importeIrpSimple'],    '0');
    expect(map['importeNoImputable'],  '0');
    expect(map['totalComprobante'],    '55000');
  });

  test('I.R.E. simple con I.R.P. = Sí: rige la misma regla del I.R.E. simple', () {
    final Map<String, String>? map = ClaseComprasLogica.actualizarCampos(
      funcValores(<String, String>{'importeIreSimple': '1500'}),
      oEmpresa: mapEmpresaSimpleIrp,
    );
    expect(map, isNotNull);
    expect(map!['importeGravado10'],   '50000');            // vacío: = I.V.A. 10% (el I.R.P. no influye en la regla)
    expect(map['importeGravado5'],     '10000');            // vacío: = I.V.A. 5%
    expect(map['importeExento'],       '0');
    expect(map['importeIreSimple'],    isNull);             // escrito por el usuario: se respeta
    expect(map['importeIrpSimple'],    '0');
    expect(map['importeNoImputable'],  '0');
    expect(map['totalComprobante'],    '61500');            // 50.000 + 10.000 + 0 + 1.500 + 0 + 0
  });

  test('I.R.E. simple: el asiento automático cuadra con el Total', () {
    final Map<String, String> mapValores = funcValores(<String, String>{});
    final Map<String, String>? map = ClaseComprasLogica.actualizarCampos(mapValores, bRecalcularResolucion: true, oEmpresa: mapEmpresaSimple);
    expect(map, isNotNull);
    mapValores.addAll(map!);
    final Map<String, dynamic> oAsignadas = <String, dynamic>{
      'mercaderiasGravadas10' : 1,
      'ivaCredito10'          : 2,
      'mercaderiasGravadas5'  : 3,
      'ivaCredito5'           : 4,
      'mercaderiasExentas'    : 5,
      'haberCompraContado'    : 6,
    };
    final List<Map<String, dynamic>> lstPlan = <Map<String, dynamic>>[
      for (int i = 1; i <= 6; i++)
        <String, dynamic>{'identificador': i, 'nombre': 'Cuenta $i', 'numeroCuenta': '1.0.$i', 'numeroSubcuenta': '01'},
    ];
    final List<Map<String, String>> listFilas = ClaseComprasLogica.generarDetallesAsiento(mapValores, oAsignadas, lstPlan);
    expect(listFilas.length, 6);
    double dDebe  = 0;
    double dHaber = 0;
    for (final Map<String, String> mapFila in listFilas) {
      dDebe  += funcParsearNumero(mapFila['debe']  ?? '') ?? 0;
      dHaber += funcParsearNumero(mapFila['haber'] ?? '') ?? 0;
    }
    expect(dDebe,  860000);
    expect(dHaber, 860000);
    expect(dDebe,  funcParsearNumero(mapValores['total'] ?? ''));            // = Total de la pestaña Detalles
    expect(dDebe,  funcParsearNumero(mapValores['totalComprobante'] ?? ''));
  });

  test('Con I.R.E. e I.R.P.: los importes son del usuario', () {
    final Map<String, String>? map = ClaseComprasLogica.actualizarCampos(
      funcValores(<String, String>{'importeGravado10': '777', 'importeIreSimple': '1500'}),
      oEmpresa: mapEmpresaIre,
    );
    expect(map, isNotNull);
    expect(map!['importeGravado10'],   isNull);            // escrito por el usuario: se respeta (no viaja en las actualizaciones)
    expect(map['importeGravado5'],     '210000');          // vacío: se sugiere con Gravadas 5% + I.V.A. 5%
    expect(map['importeExento'],       '100000');          // vacío: se sugiere con Exentas
    expect(map['importeIreSimple'],    isNull);            // escrito por el usuario: se respeta
    expect(map['importeIrpSimple'],    isNull);
    expect(map['importeNoImputable'],  isNull);
    expect(map['total'],               '860000');
    expect(map['totalComprobante'],    '312277');          // 777 + 210.000 + 100.000 + 1.500 (los escritos y los sugeridos)
  });

  test('Sin registro de Empresa: igual que con I.R.E. e I.R.P.', () {
    final Map<String, String>? map = ClaseComprasLogica.actualizarCampos(funcValores(<String, String>{}));
    expect(map, isNotNull);
    expect(map!['importeGravado10'],   '550000');
    expect(map['importeGravado5'],     '210000');
    expect(map['importeExento'],       '100000');
    expect(map['importeIreSimple'],    isNull);
    expect(map['totalComprobante'],    '860000');
  });

  test('Cambiado un campo que no es del Grupo 1: lo escrito por el usuario se respeta', () {
    final Map<String, String>? map = ClaseComprasLogica.actualizarCampos(
      funcValores(<String, String>{'importeGravado10': '1', 'importeIreSimple': '999'}),
      oEmpresa: mapEmpresaNoPaga,
    );
    expect(map, isNotNull);
    expect(map!['importeGravado10'],   isNull);      // escrito por el usuario: se respeta
    expect(map['importeIreSimple'],    isNull);      // escrito por el usuario: se respeta
    expect(map['importeGravado5'],     '210000');    // vacío: se sugiere con Gravadas 5% + I.V.A. 5%
    expect(map['importeExento'],       '100000');    // vacío: se sugiere con Exentas
    expect(map['importeIrpSimple'],    '0');         // vacío: 0 por el régimen
    expect(map['totalComprobante'],    '311000');    // 1 + 210.000 + 100.000 + 999 + 0 + 0
  });

  test('esImporteGrupo1: los cinco importes de la pestaña Detalles', () {
    for (final String sClave in <String>['gravadas10', 'iva10', 'gravadas5', 'iva5', 'exentas']) {
      expect(ClaseComprasLogica.esImporteGrupo1(sClave), isTrue, reason: sClave);
    }
    for (final String sClave in <String>['total', 'tipoDocumento', 'comentarios', 'importeGravado10', 'importeGravado5', 'importeExento', 'importeIreSimple', 'importeIrpSimple',
        'importeNoImputable', '']) {
      expect(ClaseComprasLogica.esImporteGrupo1(sClave), isFalse, reason: sClave);
    }
  });

  test('El asiento automático cuadra con el Total del comprobante', () {
    final Map<String, String> mapValores = funcValores(<String, String>{});
    final Map<String, String>? map = ClaseComprasLogica.actualizarCampos(mapValores, bRecalcularResolucion: true, oEmpresa: mapEmpresaNoPaga);
    expect(map, isNotNull);
    mapValores.addAll(map!);
    final Map<String, dynamic> oAsignadas = <String, dynamic>{
      'mercaderiasGravadas10' : 1,
      'ivaCredito10'          : 2,
      'mercaderiasGravadas5'  : 3,
      'ivaCredito5'           : 4,
      'mercaderiasExentas'    : 5,
      'haberCompraContado'    : 6,
    };
    final List<Map<String, dynamic>> lstPlan = <Map<String, dynamic>>[
      for (int i = 1; i <= 6; i++)
        <String, dynamic>{'identificador': i, 'nombre': 'Cuenta $i', 'numeroCuenta': '1.0.$i', 'numeroSubcuenta': '01'},
    ];
    final List<Map<String, String>> listFilas = ClaseComprasLogica.generarDetallesAsiento(mapValores, oAsignadas, lstPlan);
    expect(listFilas.length, 6);
    double dDebe  = 0;
    double dHaber = 0;
    for (final Map<String, String> mapFila in listFilas) {
      dDebe  += funcParsearNumero(mapFila['debe']  ?? '') ?? 0;
      dHaber += funcParsearNumero(mapFila['haber'] ?? '') ?? 0;
    }
    expect(dDebe,  funcParsearNumero(mapValores['totalComprobante'] ?? ''));
    expect(dHaber, funcParsearNumero(mapValores['totalComprobante'] ?? ''));
    expect(dDebe,  860000);
    expect(dHaber, 860000);
  });

  // Carga de una compra grabada (ClaseComprasLogica.importesRegimenAlCargar): con la Empresa que no paga I.R.E. (NPG) o con I.R.E. simple (SIM) los seis importes del Grupo 3 y el
  // Total del comprobante se imponen a lo que haya traído el backend (una API anterior deriva los tres primeros de los importes del Grupo 1 y arma el Total del comprobante con el
  // Grupo 1 más los tres importes guardados); con los demás regímenes (o sin registro de Empresa) no se toca nada y lo cargado se respeta.

  test('Al cargar con I.R.E. simple: los seis importes y el Total del comprobante se imponen a lo que trajo el backend', () {
    final Map<String, String> map = ClaseComprasLogica.importesRegimenAlCargar(
      funcValores(<String, String>{
        // Lo que devuelve una API anterior para una compra grabada con I.R.E. simple: los espejos del Grupo 1 y el I.R.E. Simple guardado, que se suma al Grupo 1 en el Total.
        'importeGravado10'   : '550.000',
        'importeGravado5'    : '210.000',
        'importeExento'      : '100.000',
        'importeIreSimple'   : '800.000',
        'importeIrpSimple'   : '0',
        'importeNoImputable' : '0',
        'totalComprobante'   : '1.660.000',
      }),
      mapEmpresaSimple,
    );
    expect(map['importeGravado10'],    '50000');            // = I.V.A. 10%
    expect(map['importeGravado5'],     '10000');            // = I.V.A. 5%
    expect(map['importeExento'],       '0');
    expect(map['importeIreSimple'],    '800000');           // Gravadas 10% + Gravadas 5% + Exentas (500.000 + 200.000 + 100.000)
    expect(map['importeIrpSimple'],    '0');
    expect(map['importeNoImputable'],  '0');
    expect(map['totalComprobante'],    '860000');           // suma de los seis = Total de la pestaña Detalles
  });

  test('Al cargar con I.R.E. simple con I.R.P. = Sí: rige la misma regla', () {
    final Map<String, String> map = ClaseComprasLogica.importesRegimenAlCargar(
      funcValores(<String, String>{'importeIreSimple': '1500', 'importeGravado10': '777'}),
      mapEmpresaSimpleIrp,
    );
    expect(map['importeGravado10'],    '50000');
    expect(map['importeIreSimple'],    '800000');
    expect(map['totalComprobante'],    '860000');
  });

  test('Al cargar con I.R.E. no pago: los seis importes y el Total del comprobante se imponen', () {
    final Map<String, String> map = ClaseComprasLogica.importesRegimenAlCargar(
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
      expect(ClaseComprasLogica.importesRegimenAlCargar(funcValores(<String, String>{}), oEmpresa), isEmpty);
    }
  });

  // Cuadre de los cuatro totales (validarRegistro): el Total de la pestaña Detalles, el Total del comprobante, la suma del Debe y la suma del Haber tienen que ser el mismo
  // número, con Enviar a Marangatú = Sí o No.
  test('Los cuatro totales iguales: se graba aunque Enviar a Marangatú sea No', () {
    final Map<String, String> mapValores = funcValores(<String, String>{});
    mapValores.addAll(ClaseComprasLogica.actualizarCampos(mapValores, bRecalcularResolucion: true, oEmpresa: mapEmpresaNoPaga)!);
    final Map<String, dynamic> oAsignadas = <String, dynamic>{
      'mercaderiasGravadas10' : 1,
      'ivaCredito10'          : 2,
      'mercaderiasGravadas5'  : 3,
      'ivaCredito5'           : 4,
      'mercaderiasExentas'    : 5,
      'haberCompraContado'    : 6,
    };
    final List<Map<String, dynamic>> lstPlan = <Map<String, dynamic>>[
      for (int i = 1; i <= 6; i++)
        <String, dynamic>{'identificador': i, 'nombre': 'Cuenta $i', 'numeroCuenta': '1.0.$i', 'numeroSubcuenta': '01'},
    ];
    final List<Map<String, String>> listFilas = ClaseComprasLogica.generarDetallesAsiento(mapValores, oAsignadas, lstPlan);
    final Map<String, dynamic> oRegistro = <String, dynamic>{
      'fecha'              : '15/06/2025',
      'ejercicio'          : '2025',
      'tipoDocumento'      : '01',
      'cantidadCuotas'     : '0',
      'timbrado'           : '12345678',
      'numero'             : '001-002-0000003',
      'identificacion'     : '',
      'tipoIdentificacion' : '',
      'vigenteDesde'       : '',
      'vigenteHasta'       : '',
      'enviarMarangatu'    : 'N',
      'total'              : mapValores['total']            ?? '',
      'totalComprobante'   : mapValores['totalComprobante'] ?? '',
      ClaseFormularioCabeceraDetalle.sClaveDetalles : listFilas,
    };
    expect(ClaseComprasLogica.validarRegistro(oRegistro, 'es'), isNull);
    // Con Enviar a Marangatú = Sí rige la misma regla.
    oRegistro['enviarMarangatu'] = 'S';
    expect(ClaseComprasLogica.validarRegistro(oRegistro, 'es'), isNull);
    // Un Total del comprobante distinto del Total de la pestaña Detalles: no se graba (con Enviar a Marangatú = No también se avisa).
    oRegistro['enviarMarangatu'] = 'N';
    oRegistro['totalComprobante'] = '861500';
    expect(ClaseComprasLogica.validarRegistro(oRegistro, 'es'), ClaseIdiomas.getTexto('validTotalesIguales', 'es'));
  });

}
