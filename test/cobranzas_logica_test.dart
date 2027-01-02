import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/idiomas/idiomas.dart';
import 'package:vs_conta/generales/modelos/documentos.dart';
import 'package:vs_conta/generales/utilitarios/formatos.dart';
import 'package:vs_conta/generales/varios/facturas_comun.dart';
import 'package:vs_conta/generales/widgets/formulario_cabecera_detalle.dart';
import 'package:vs_conta/opciones/archivos/cobranzas_logica.dart';

// Cobranzas (ClaseCobranzasLogica):
//   · Asiento automático del detalle: un Debe por el Monto cobrado en la cuenta Debe en Cobranzas y un Haber por el mismo Monto en la cuenta Haber en Cobranzas (las dos de la
//     pestaña Cobranzas de Cuentas Asignadas), con el Concepto por defecto 'Cobranza de <Cliente>'.
//   · Comentario por defecto de la cobranza: 'Cobranza realizada por %C en fecha %D según recibo N° %N' (el texto escrito por el usuario nunca se pisa).
//   · Validaciones cruzadas: el Monto cobrado tiene que ser mayor que cero (CHECK de COBRANZASCAB), la grilla tiene que cuadrar con el Monto (suma del Debe = suma del Haber =
//     Monto cobrado), la Factura N° tiene que ser una venta del cliente (de CUALQUIER ejercicio: el Ejercicio de la cabecera es el de la cobranza, no el de la factura) y la
//     Fecha de la cobranza no puede ser anterior a la Fecha de la factura.
//   · Factura N°: la venta del cliente en cualquier ejercicio (la venta enlazada, «es de otro cliente» / «no existe» y la fecha), y ClaseFacturasComun con y sin la bandera
//     bCualquierEjercicio (Retenciones a Clientes no cambia).

/// Venta (factura) tal como la devuelve GET /api/conta/ventas (lo que usan la Factura N° de la cobranza y su búsqueda asistida).
Map<String, dynamic> funcVenta({
  String sIdentificador   = '12',
  String sCliente         = 'CL001',
  String sClienteEtiqueta = 'CL001 - JUAN PEREZ',
  String sEjercicio       = '2026',
  String sFecha           = '15/03/2026',
  String sNumero          = '001-002-0000003',
  String sTotal           = '1100000',
}) => <String, dynamic>{
  'identificador'   : sIdentificador,
  'clienteCodigo'   : sCliente,
  'clienteEtiqueta' : sClienteEtiqueta,
  'ejercicio'       : sEjercicio,
  'fecha'           : sFecha,
  'numero'          : sNumero,
  'total'           : sTotal,
};

/// Valores de la cabecera del formulario (los que usa el asiento automático y el comentario por defecto).
Map<String, String> funcValores({String sMonto = '1100000'}) => <String, String>{
  'ejercicio'          : '2026',
  'sucursalCodigo'     : '001',
  'sucursal'           : '001 - CASA CENTRAL',
  'fecha'              : '20/03/2026',
  'clienteCodigo'      : 'CL001',
  'cliente'            : 'CL001 - JUAN PEREZ',
  'tipoIdentificacion' : ClaseTipoIdentificacion.cedula,
  'identificacion'     : '1234567',
  'recibo'             : 'REC-0001',
  'factura'            : '001-002-0000003',
  'ventaId'            : '12',
  'fechaFactura'       : '15/03/2026',
  'total'              : '1100000',
  'monto'              : sMonto,
  'comentarios'        : '',
};

/// Registro completo de una cobranza (cabecera + grilla del detalle) con la factura del cliente identificada.
Map<String, dynamic> funcRegistro({
  List<Map<String, String>>? listDetalles,
  String sMonto     = '1100000',
  String sFactura   = '001-002-0000003',
  String sCliente   = 'CL001',
  String sEjercicio = '2026',
  String sFecha     = '20/03/2026',
}) => <String, dynamic>{
  'identificacion'     : '1234567',
  'tipoIdentificacion' : ClaseTipoIdentificacion.cedula,
  'factura'            : sFactura,
  'clienteCodigo'      : sCliente,
  'ejercicio'          : sEjercicio,
  'fecha'              : sFecha,
  'monto'              : sMonto,
  ClaseFormularioCabeceraDetalle.sClaveDetalles: listDetalles ?? <Map<String, String>>[
    <String, String>{'cuenta': '1.1', 'debe': sMonto, 'haber': ''},
    <String, String>{'cuenta': '2.1', 'debe': '', 'haber': sMonto},
  ],
};

/// Cuentas Asignadas de la pestaña Cobranzas: Debe en Cobranzas (1) y Haber en Cobranzas (2).
Map<String, dynamic> funcAsignadas() => <String, dynamic>{
  'ejercicio'     : 2026,
  'sucursal'      : 1,
  'debeCobranza'  : 1,
  'haberCobranza' : 2,
};

/// Plan de cuentas mínimo: las dos cuentas asentables de las Cuentas Asignadas.
List<Map<String, dynamic>> funcPlan() => <Map<String, dynamic>>[
  <String, dynamic>{'identificador': 1, 'nombre': 'Caja', 'numeroCuenta': '1.1', 'numeroSubcuenta': '01'},
  <String, dynamic>{'identificador': 2, 'nombre': 'Cobranzas a cobrar', 'numeroCuenta': '1.2', 'numeroSubcuenta': '01'},
];

void main() {

  group('Asiento automático de la cobranza (generarDetallesAsiento)', () {

    test('un Debe en Debe en Cobranzas y un Haber en Haber en Cobranzas por el Monto cobrado', () {
      final List<Map<String, String>> listFilas = ClaseCobranzasLogica.generarDetallesAsiento(funcValores(), funcAsignadas(), funcPlan());
      expect(listFilas.length, 2);
      expect(listFilas[0]['cuenta'],       '1.1');
      expect(listFilas[0]['nombreCuenta'], 'Caja');
      expect(funcParsearNumero(listFilas[0]['debe'] ?? ''), 1100000);
      expect(listFilas[0]['haber'], '');
      expect(listFilas[1]['cuenta'],       '1.2');
      expect(listFilas[1]['nombreCuenta'], 'Cobranzas a cobrar');
      expect(listFilas[1]['debe'], '');
      expect(funcParsearNumero(listFilas[1]['haber'] ?? ''), 1100000);
    });

    test('el Concepto por defecto va en las dos filas cuando se pasa sConcepto', () {
      final List<Map<String, String>> listFilas = ClaseCobranzasLogica.generarDetallesAsiento(
        funcValores(), funcAsignadas(), funcPlan(), sConcepto: 'Cobranza de JUAN PEREZ',
      );
      expect(listFilas[0]['concepto'], 'Cobranza de JUAN PEREZ');
      expect(listFilas[1]['concepto'], 'Cobranza de JUAN PEREZ');
    });

    test('el Monto cobrado con decimales se redondea igual que la grilla (cuadra con el Monto del Grabar)', () {
      final List<Map<String, String>> listFilas = ClaseCobranzasLogica.generarDetallesAsiento(
        funcValores(sMonto: '1000.555'), funcAsignadas(), funcPlan(),
      );
      final double dDebe  = funcParsearNumero(listFilas[0]['debe']  ?? '') ?? 0;
      final double dHaber = funcParsearNumero(listFilas[1]['haber'] ?? '') ?? 0;
      expect(dDebe, funcParsearNumero(funcFormatearNumeroPlano(1000.555)));
      expect(dHaber, dDebe);
      expect(ClaseCobranzasLogica.validarRegistro(funcRegistro(sMonto: '1000.555', listDetalles: listFilas), 'es'), isNull);
    });

    test('sin Monto cobrado, sin Cuentas Asignadas, sin Plan o con una cuenta sin asignar no arma filas', () {
      expect(ClaseCobranzasLogica.generarDetallesAsiento(funcValores(sMonto: ''), funcAsignadas(), funcPlan()), isEmpty);
      expect(ClaseCobranzasLogica.generarDetallesAsiento(funcValores(sMonto: '0'),  funcAsignadas(), funcPlan()), isEmpty);
      expect(ClaseCobranzasLogica.generarDetallesAsiento(funcValores(), null, funcPlan()), isEmpty);
      expect(ClaseCobranzasLogica.generarDetallesAsiento(funcValores(), funcAsignadas(), <Map<String, dynamic>>[]), isEmpty);
      final Map<String, dynamic> mapSinHaber = <String, dynamic>{'ejercicio': 2026, 'sucursal': 1, 'debeCobranza': 1, 'haberCobranza': 0};
      expect(ClaseCobranzasLogica.generarDetallesAsiento(funcValores(), mapSinHaber, funcPlan()), isEmpty);
      final Map<String, dynamic> mapFueraDelPlan = <String, dynamic>{'ejercicio': 2026, 'sucursal': 1, 'debeCobranza': 1, 'haberCobranza': 99};
      expect(ClaseCobranzasLogica.generarDetallesAsiento(funcValores(), mapFueraDelPlan, funcPlan()), isEmpty);
    });
  });

  group('Comentario y Concepto por defecto de la cobranza', () {

    test('comentarioPorDefecto escribe la plantilla con el cliente, la fecha y el recibo', () {
      final Map<String, String>? mapCambios = ClaseCobranzasLogica.comentarioPorDefecto(funcValores(), 'JUAN PEREZ', 'es');
      expect(mapCambios, <String, String>{'comentarios': 'Cobranza realizada por JUAN PEREZ en fecha 20/03/2026 según recibo N° REC-0001'});
    });

    test('comentarioPorDefecto usa la plantilla francesa con el idioma francés y reconoce las dos plantillas', () {
      final Map<String, String>? mapFr = ClaseCobranzasLogica.comentarioPorDefecto(funcValores(), 'JUAN PEREZ', 'fr');
      expect(mapFr, <String, String>{'comentarios': 'Encaissement effectué par JUAN PEREZ en date du 20/03/2026 selon le reçu N° REC-0001'});
      // La plantilla francesa escrita con el idioma español también se reconoce y se recalcula.
      final Map<String, String> mapValores = <String, String>{...funcValores(), 'comentarios': mapFr!['comentarios']!, 'recibo': 'REC-0002'};
      expect(ClaseCobranzasLogica.comentarioPorDefecto(mapValores, 'JUAN PEREZ', 'es'), <String, String>{
        'comentarios': 'Cobranza realizada por JUAN PEREZ en fecha 20/03/2026 según recibo N° REC-0002',
      });
    });

    test('comentarioPorDefecto nunca pisa un comentario escrito por el usuario', () {
      final Map<String, String> mapValores = <String, String>{...funcValores(), 'comentarios': 'Cobrado en efectivo en caja'};
      expect(ClaseCobranzasLogica.comentarioPorDefecto(mapValores, 'JUAN PEREZ', 'es'), isNull);
    });

    test('comentarioPorDefecto borra el texto de la regla cuando falta un dato y null si no hay nada que cambiar', () {
      final String sTexto = 'Cobranza realizada por JUAN PEREZ en fecha 20/03/2026 según recibo N° REC-0001';
      final Map<String, String> mapSinFecha = <String, String>{...funcValores(), 'comentarios': sTexto, 'fecha': ''};
      expect(ClaseCobranzasLogica.comentarioPorDefecto(mapSinFecha, 'JUAN PEREZ', 'es'), <String, String>{'comentarios': ''});
      final Map<String, String> mapVacioSinDatos = <String, String>{...funcValores(), 'recibo': '', 'fecha': ''};
      expect(ClaseCobranzasLogica.comentarioPorDefecto(mapVacioSinDatos, 'JUAN PEREZ', 'es'), isNull);
      final Map<String, String> mapIgual = <String, String>{...funcValores(), 'comentarios': sTexto};
      expect(ClaseCobranzasLogica.comentarioPorDefecto(mapIgual, 'JUAN PEREZ', 'es'), isNull);
      // Sin nombre de cliente no hay comentario de la regla.
      expect(ClaseCobranzasLogica.comentarioPorDefecto(funcValores(), '', 'es'), isNull);
    });

    test('getConceptoCobranza arma el Concepto de las filas con el nombre del cliente (es/fr) y vacío sin cliente', () {
      expect(ClaseCobranzasLogica.getConceptoCobranza('JUAN PEREZ', 'es'), 'Cobranza de JUAN PEREZ');
      expect(ClaseCobranzasLogica.getConceptoCobranza('JUAN PEREZ', 'fr'), 'Encaissement de JUAN PEREZ');
      expect(ClaseCobranzasLogica.getConceptoCobranza('', 'es'), '');
      expect(ClaseCobranzasLogica.getConceptoCobranza('   ', 'fr'), '');
    });
  });

  group('Validación cruzada del registro (validarRegistro)', () {

    test('una cobranza completa y cuadrada es válida', () {
      expect(ClaseCobranzasLogica.validarRegistro(funcRegistro(), 'es'), isNull);
      expect(ClaseCobranzasLogica.validarRegistro(funcRegistro(), 'es', listVentas: <Map<String, dynamic>>[funcVenta()]), isNull);
    });

    test('avisa cuando el Monto cobrado no es mayor que cero', () {
      final Map<String, dynamic> oRegistro = funcRegistro(sMonto: '0', listDetalles: <Map<String, String>>[]);
      expect(ClaseCobranzasLogica.validarRegistro(oRegistro, 'es'), ClaseIdiomas.getTexto('cobErrMontoCero', 'es'));
    });

    test('avisa cuando la suma del Debe o la del Haber no es el Monto cobrado', () {
      final Map<String, dynamic> oDebe = funcRegistro(listDetalles: <Map<String, String>>[
        <String, String>{'cuenta': '1.1', 'debe': '1000000', 'haber': ''},
        <String, String>{'cuenta': '2.1', 'debe': '', 'haber': '1100000'},
      ]);
      expect(ClaseCobranzasLogica.validarRegistro(oDebe, 'es'), ClaseIdiomas.getTexto('cobErrCuadre', 'es'));
      final Map<String, dynamic> oCuadraEntreSi = funcRegistro(listDetalles: <Map<String, String>>[
        <String, String>{'cuenta': '1.1', 'debe': '900000', 'haber': ''},
        <String, String>{'cuenta': '2.1', 'debe': '', 'haber': '900000'},
      ]);
      expect(ClaseCobranzasLogica.validarRegistro(oCuadraEntreSi, 'es'), ClaseIdiomas.getTexto('cobErrCuadre', 'es'));
    });

    test('avisa cuando la Factura N° es de otro cliente o no existe para el cliente', () {
      final List<Map<String, dynamic>> listVentas = <Map<String, dynamic>>[
        funcVenta(),
        funcVenta(sIdentificador: '13', sCliente: 'CL002', sClienteEtiqueta: 'CL002 - OTRO CLIENTE', sNumero: '001-002-0000009'),
      ];
      expect(ClaseCobranzasLogica.validarRegistro(funcRegistro(sFactura: '001-002-0000009'), 'es', listVentas: listVentas),
          ClaseIdiomas.getTexto('cobErrFacturaOtroCliente', 'es'));
      expect(ClaseCobranzasLogica.validarRegistro(funcRegistro(sFactura: '001-002-0000007'), 'es', listVentas: listVentas),
          ClaseIdiomas.getTexto('cobErrFacturaNoExiste', 'es'));
    });

    test('acepta la factura de un ejercicio anterior (el Ejercicio de la cabecera es el de la cobranza)', () {
      final List<Map<String, dynamic>> listVentas = <Map<String, dynamic>>[
        funcVenta(sEjercicio: '2025', sFecha: '15/03/2025'),
      ];
      expect(ClaseCobranzasLogica.validarRegistro(funcRegistro(sEjercicio: '2026', sFecha: '20/03/2026'), 'es', listVentas: listVentas), isNull);
      expect(ClaseCobranzasLogica.validarRegistro(funcRegistro(sEjercicio: '2025', sFecha: '20/03/2025'), 'es', listVentas: listVentas), isNull);
    });

    test('avisa cuando la Fecha de la cobranza es anterior a la Fecha de la factura', () {
      final List<Map<String, dynamic>> listVentas = <Map<String, dynamic>>[funcVenta(sFecha: '15/03/2026')];
      final String sEsperado = ClaseIdiomas.getTexto('validFechaAnterior', 'es')
          .replaceAll('{0}', ClaseIdiomas.getTexto('cobFecha', 'es'))
          .replaceAll('{1}', '15/03/2026');
      expect(ClaseCobranzasLogica.validarRegistro(funcRegistro(sFecha: '10/03/2026'), 'es', listVentas: listVentas), sEsperado);
      // El mismo día de la factura ya es válido.
      expect(ClaseCobranzasLogica.validarRegistro(funcRegistro(sFecha: '15/03/2026'), 'es', listVentas: listVentas), isNull);
    });

    test('validarFechaFactura: no puede ser anterior a la fecha de la factura (es/fr) y con la fecha de la factura vacía no avisa', () {
      expect(ClaseCobranzasLogica.validarFechaFactura('15/03/2026', '15/03/2026', 'es'), isNull);
      expect(ClaseCobranzasLogica.validarFechaFactura('20/03/2027', '15/03/2026', 'es'), isNull);
      expect(ClaseCobranzasLogica.validarFechaFactura('', '15/03/2026', 'es'), isNull);
      expect(ClaseCobranzasLogica.validarFechaFactura('10/03/2026', '', 'es'), isNull);
      expect(ClaseCobranzasLogica.validarFechaFactura('10/03/2026', '15/03/2026', 'es'), 'El campo "Fecha de la cobranza" no puede ser anterior al 15/03/2026');
      expect(ClaseCobranzasLogica.validarFechaFactura('10/03/2026', '15/03/2026', 'fr'), 'Le champ "Date de l\'encaissement" ne peut pas être antérieur au 15/03/2026');
    });

    test('la Fecha de la cobranza tiene que caer dentro del Ejercicio (validarFechaEnEjercicio, es/fr)', () {
      expect(ClaseCobranzasLogica.validarFechaEnEjercicio('20/03/2026', '2026', 'es'), isNull);
      expect(ClaseCobranzasLogica.validarFechaEnEjercicio('31/12/2026', '2026', 'es'), isNull);
      expect(ClaseCobranzasLogica.validarFechaEnEjercicio('20/03/2026', '26', 'es'), isNull);      // el ejercicio de 2 dígitos se completa a 4
      expect(ClaseCobranzasLogica.validarFechaEnEjercicio('', '2026', 'es'), isNull);
      expect(ClaseCobranzasLogica.validarFechaEnEjercicio('20/03/2026', '', 'es'), isNull);
      final String sEsperado = ClaseIdiomas.getTexto('validFechaRango', 'es')
          .replaceAll('{0}', ClaseIdiomas.getTexto('cobFecha', 'es'))
          .replaceAll('{1}', '01/01/2026')
          .replaceAll('{2}', '31/12/2026');
      expect(ClaseCobranzasLogica.validarFechaEnEjercicio('01/01/2027', '2026', 'es'), sEsperado);
      expect(ClaseCobranzasLogica.validarFechaEnEjercicio('31/12/2025', '2026', 'es'), sEsperado);
      expect(ClaseCobranzasLogica.validarFechaEnEjercicio('01/01/2027', '2026', 'fr'), contains("Date de l'encaissement"));
      // El Grabar (validarRegistro) usa la misma regla: Ejercicio 2026 con Fecha de 2027 no se graba.
      expect(ClaseCobranzasLogica.validarRegistro(funcRegistro(sEjercicio: '2026', sFecha: '01/01/2027'), 'es'), sEsperado);
    });

    test('avisa cuando la identificación no corresponde al Tipo de identificación', () {
      final Map<String, dynamic> oRegistro = <String, dynamic>{...funcRegistro(), 'identificacion': 'ABC'};
      final String? sError = ClaseCobranzasLogica.validarRegistro(oRegistro, 'es');
      expect(sError, isNotNull);
      expect(sError, isNot(ClaseIdiomas.getTexto('cobErrCuadre', 'es')));
    });
  });

  group('ClaseFacturasComun — bandera bCualquierEjercicio (Cobranzas)', () {

    final List<Map<String, dynamic>> listVentas = <Map<String, dynamic>>[
      funcVenta(sEjercicio: '2025', sFecha: '15/03/2025'),
      funcVenta(sIdentificador: '13', sCliente: 'CL002', sClienteEtiqueta: 'CL002 - OTRO CLIENTE', sEjercicio: '2026', sNumero: '001-002-0000009'),
    ];

    test('sin la bandera todo sigue igual: solo la factura del cliente en el ejercicio de la cabecera', () {
      expect(ClaseFacturasComun.listFacturasCliente(listVentas, 'CL001', '2026'), isEmpty);
      expect(ClaseFacturasComun.listFacturasCliente(listVentas, 'CL001', '2025').length, 1);
      expect(ClaseFacturasComun.listFacturasCliente(listVentas, 'CL001', ''), isEmpty);
      expect(ClaseFacturasComun.getVentaDeFactura(listVentas, '001-002-0000003', 'CL001', '2026'), isNull);
      expect(ClaseFacturasComun.getVentaDeFactura(listVentas, '001-002-0000003', 'CL001', '2025')?['ejercicio'], '2025');
      expect(ClaseFacturasComun.getClaveErrorFactura(listVentas, '001-002-0000003', 'CL001', '2026',
          sClaveOtroCliente: 'otro', sClaveNoExiste: 'noExiste'), 'noExiste');
    });

    test('con la bandera la búsqueda y la validación ignoran el ejercicio (y el ejercicio vacío)', () {
      expect(ClaseFacturasComun.listFacturasCliente(listVentas, 'CL001', '2026', bCualquierEjercicio: true).length, 1);
      expect(ClaseFacturasComun.listFacturasCliente(listVentas, 'CL001', '', bCualquierEjercicio: true).first['numero'], '001-002-0000003');
      expect(ClaseFacturasComun.getVentaDeFactura(listVentas, '001-002-0000003', 'CL001', '2026', bCualquierEjercicio: true)?['ejercicio'], '2025');
      expect(ClaseFacturasComun.getVentaDeFactura(listVentas, '001-002-0000003', 'CL001', '', bCualquierEjercicio: true)?['ejercicio'], '2025');
      expect(ClaseFacturasComun.getClaveErrorFactura(listVentas, '001-002-0000003', 'CL001', '2026',
          sClaveOtroCliente: 'otro', sClaveNoExiste: 'noExiste', bCualquierEjercicio: true), isNull);
      expect(ClaseFacturasComun.getClaveErrorFactura(listVentas, '001-002-0000009', 'CL001', '2026',
          sClaveOtroCliente: 'otro', sClaveNoExiste: 'noExiste', bCualquierEjercicio: true), 'otro');
      expect(ClaseFacturasComun.getClaveErrorFactura(listVentas, '001-002-0000007', 'CL001', '2026',
          sClaveOtroCliente: 'otro', sClaveNoExiste: 'noExiste', bCualquierEjercicio: true), 'noExiste');
      // Sin Cliente sigue sin devolver nada (lo controla el obligatorio del campo).
      expect(ClaseFacturasComun.listFacturasCliente(listVentas, '', '2026', bCualquierEjercicio: true), isEmpty);
      expect(ClaseFacturasComun.getClaveErrorFactura(listVentas, '001-002-0000003', '', '2026',
          sClaveOtroCliente: 'otro', sClaveNoExiste: 'noExiste', bCualquierEjercicio: true), isNull);
    });
  });

}