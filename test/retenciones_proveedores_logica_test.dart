import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/idiomas/idiomas.dart';
import 'package:vs_conta/generales/modelos/documentos.dart';
import 'package:vs_conta/generales/utilitarios/formatos.dart';
import 'package:vs_conta/generales/varios/listas.dart';
import 'package:vs_conta/generales/widgets/formulario_cabecera_detalle.dart';
import 'package:vs_conta/opciones/archivos/retenciones_proveedores_logica.dart';


// Retenciones a Proveedores (ClaseRetencionesProveedoresLogica):
//   · Auto-cálculos del Grupo 2 (spec 02_04_02): Valor total de la transacción = valor sin I.V.A. + I.V.A. incluido; Importe retenido del I.V.A. = I.V.A. incluido ×
//     Retención I.V.A. % / 100 (sin porcentaje vale 0); Importe retenido de renta = valor sin I.V.A. × Retención Renta % / 100; Importe total de la retención = la suma de los
//     dos importes retenidos (redondeados primero, para que coincida con las filas del asiento automático). El Valor de la transacción sin I.V.A. y el I.V.A. incluido se copian
//     de la Factura N° enlazada (la compra) y sus campos están deshabilitados.
//   · Asiento automático del detalle: un Haber por cada importe retenido distinto de 0 (Retención I.V.A. Crédito Fiscal y Retención Renta al contado o a crédito de la
//     pestaña Retenciones a Proveedores de Cuentas Asignadas) y un solo Debe, al final, por la suma (al contado o a crédito según la factura enlazada).
//   · Validaciones cruzadas: lo retenido tiene que ser mayor que cero (CHECK de RETPROCAB) y la suma del Debe, la del Haber y el Importe total de la retención tienen que ser
//     el mismo número (la grilla ES el asiento de la retención).
//   · Timbrados propios elegibles: solo los ACTIVOS que AFECTAN A RETENCIONES (TIM_AFERET = 'T') y vigentes en la Fecha de la retención (ClaseTimbradosComun).
//   · Factura N°: la compra del proveedor en el ejercicio (la búsqueda asistida, la compra enlazada y «es de otro proveedor» / «no existe»).
//   · Concepto y Comentario por defecto: 'Retención de <Proveedor>' (getConceptoRetencion) y 'Retención realizada a %C en fecha %D según comprobante N° %N'.

/// Registro completo de una retención (cabecera + grilla del detalle) con la compra del proveedor identificada y el timbrado vigente.
Map<String, dynamic> funcRegistro({
  List<Map<String, String>>? listDetalles,
  String sIva   = '18000',
  String sRenta = '24000',
  String sTotal = '42000',
  String sVigenteDesde = '01/01/2026',
  String sVigenteHasta = '31/12/2099',
  String sFactura    = '001-002-0000003',
  String sProveedor  = 'PR001',
  String sEjercicio  = '2026',
}) => <String, dynamic>{
  'identificacion'           : '1234567',
  'tipoIdentificacion'       : ClaseTipoIdentificacion.cedula,
  'vigenteDesde'             : sVigenteDesde,
  'vigenteHasta'             : sVigenteHasta,
  'importeRetenidoIva'       : sIva,
  'importeRetenidoRenta'     : sRenta,
  'importeTotalRetencion'    : sTotal,
  'factura'                  : sFactura,
  'proveedor'                : sProveedor,
  'ejercicio'                : sEjercicio,
  ClaseFormularioCabeceraDetalle.sClaveDetalles: listDetalles ?? <Map<String, String>>[
    <String, String>{'cuenta': '1.1', 'debe': '42000', 'haber': ''},
    <String, String>{'cuenta': '2.1', 'debe': '', 'haber': '42000'},
  ],
};

/// Compra (factura) tal como la devuelve GET /api/conta/compras (lo que usan la Factura N° de la retención y su búsqueda asistida).
Map<String, dynamic> funcCompra({
  String sProveedor         = 'PR001',
  String sProveedorEtiqueta = 'PR001 - PROVEEDOR SA',
  String sEjercicio         = '2026',
  String sFecha             = '15/03/2026',
  String sNumero            = '001-002-0000003',
}) => <String, dynamic>{
  'proveedorCodigo'   : sProveedor,
  'proveedorEtiqueta' : sProveedorEtiqueta,
  'ejercicio'         : sEjercicio,
  'fecha'             : sFecha,
  'numero'            : sNumero,
};

/// Timbrado propio tal como lo devuelve GET /api/conta/timbrados-propios (TIM_AFERET = 'T' → 'afectaRetencion' = 'S').
Map<String, dynamic> funcTimbrado({
  String sAfectaRetencion = ClaseSiNo.si,
  String sEstado         = 'A',
  String sFechaFin       = '',
  String sFechaInicio    = '01/01/2026',
  String sNumero         = '00123456',
}) => <String, dynamic>{
  'afectaRetencion' : sAfectaRetencion,
  'estado'          : sEstado,
  'fechaFin'        : sFechaFin,
  'fechaInicio'     : sFechaInicio,
  'numero'          : sNumero,
};

/// Las cinco Cuentas Asignadas del asiento de la retención: Retención I.V.A. Crédito Fiscal = 1, Retención Renta al contado = 2, Retención Renta a crédito = 3, Debe al
/// contado = 4 y Debe a crédito = 5 (más una cuenta de otra pestaña, Compras, que el asiento de la retención no usa).
Map<String, dynamic> funcAsignadasRetencion({int iDebeContado = 4, int iDebeCredito = 5}) => <String, dynamic>{
  'retencionProveedorIvaCreditoFiscal' : 1,
  'retencionRentaProveedorContado'     : 2,
  'retencionRentaProveedorCredito'     : 3,
  'debeRetencionProveedorContado'      : iDebeContado,
  'debeRetencionProveedorCredito'      : iDebeCredito,
  'mercaderiasGravadas10'              : 6,
};

/// Plan con las cuentas de [funcAsignadasRetencion] (el identificador coincide con el número de la cuenta: 1..6).
List<Map<String, dynamic>> funcPlanRetencion() => <Map<String, dynamic>>[
  for (int i = 1; i <= 6; i++)
    <String, dynamic>{'identificador': i, 'nombre': 'Cuenta $i', 'numeroCuenta': '1.0.$i', 'numeroSubcuenta': '01'},
];

/// Sumas del Debe y del Haber de las filas que arma el asiento automático.
List<double> funcSumasRetencion(List<Map<String, String>> listFilas) {
  double dDebe  = 0;
  double dHaber = 0;
  for (final Map<String, String> mapFila in listFilas) {
    dDebe  += funcParsearNumero(mapFila['debe']  ?? '') ?? 0;
    dHaber += funcParsearNumero(mapFila['haber'] ?? '') ?? 0;
  }
  return <double>[dDebe, dHaber];
}

void main() {
  group('ClaseRetencionesProveedoresLogica.actualizarCampos', () {
    test('calcula los importes retenidos y el total de la retención', () {
      final Map<String, String> mapCambios = ClaseRetencionesProveedoresLogica.actualizarCampos(<String, String>{
        'valorTransaccionSinIva'   : '600000',
        'ivaIncluido'              : '60000',
        'retencionIvaPorcentaje'   : '30',
        'retencionRentaPorcentaje' : '4',
      })!;
      expect(mapCambios['valorTotalTransaccion'], '660000');
      expect(mapCambios['importeRetenidoIva'], '18000');
      expect(mapCambios['importeRetenidoRenta'], '24000');
      expect(mapCambios['importeTotalRetencion'], '42000');
    });

    test('sin Retención I.V.A. % no retiene I.V.A. (el valor por defecto lo pone la Configuración en el campo) y sin Retención Renta % no retiene renta', () {
      final Map<String, String> mapCambios = ClaseRetencionesProveedoresLogica.actualizarCampos(<String, String>{
        'ivaIncluido' : '60000',
      })!;
      expect(mapCambios['valorTotalTransaccion'], '60000');
      expect(mapCambios['importeRetenidoIva'], '0');
      expect(mapCambios['importeRetenidoRenta'], '0');
      expect(mapCambios['importeTotalRetencion'], '0');
    });

    test('el total es la suma de los dos importes ya redondeados (las filas del asiento suman exactamente el Total)', () {
      final Map<String, String> mapCambios = ClaseRetencionesProveedoresLogica.actualizarCampos(<String, String>{
        'valorTransaccionSinIva'   : '0.5',
        'ivaIncluido'              : '0.5',
        'retencionIvaPorcentaje'   : '1',
        'retencionRentaPorcentaje' : '1',
      })!;
      expect(mapCambios['importeRetenidoIva'], '0.01');
      expect(mapCambios['importeRetenidoRenta'], '0.01');
      expect(mapCambios['importeTotalRetencion'], '0.02');
    });
  });

  group('ClaseRetencionesProveedoresLogica.validarRegistro', () {
    test('cuadra cuando la suma del Debe y la del Haber son el Importe total de la retención', () {
      expect(ClaseRetencionesProveedoresLogica.validarRegistro(funcRegistro(), 'es'), isNull);
    });

    test('avisa cuando la suma del Debe no es el Importe total de la retención', () {
      final Map<String, dynamic> oRegistro = funcRegistro(listDetalles: <Map<String, String>>[
        <String, String>{'cuenta': '1.1', 'debe': '40000', 'haber': ''},
        <String, String>{'cuenta': '2.1', 'debe': '', 'haber': '40000'},
      ]);
      expect(ClaseRetencionesProveedoresLogica.validarRegistro(oRegistro, 'es'), ClaseIdiomas.getTexto('retErrCuadre', 'es'));
    });

    test('avisa cuando no hay importe retenido del I.V.A. ni de renta', () {
      final Map<String, dynamic> oRegistro = funcRegistro(sIva: '0', sRenta: '0', sTotal: '0', listDetalles: <Map<String, String>>[]);
      expect(ClaseRetencionesProveedoresLogica.validarRegistro(oRegistro, 'es'), ClaseIdiomas.getTexto('retErrSinRetencion', 'es'));
    });

    test('avisa cuando la vigencia del timbrado está invertida', () {
      final Map<String, dynamic> oRegistro = funcRegistro(sVigenteDesde: '31/12/2026', sVigenteHasta: '01/01/2026');
      expect(ClaseRetencionesProveedoresLogica.validarRegistro(oRegistro, 'es'), isNotNull);
    });

    test('devuelve el mensaje en francés cuando el idioma es fr', () {
      final Map<String, dynamic> oRegistro = funcRegistro(sIva: '0', sRenta: '0', sTotal: '0', listDetalles: <Map<String, String>>[]);
      expect(ClaseRetencionesProveedoresLogica.validarRegistro(oRegistro, 'fr'), ClaseIdiomas.getTexto('retErrSinRetencion', 'fr'));
    });

    test('la Factura N° del proveedor y del ejercicio pasa la validación del registro', () {
      final List<Map<String, dynamic>> listCompras = <Map<String, dynamic>>[funcCompra()];
      expect(ClaseRetencionesProveedoresLogica.validarRegistro(funcRegistro(), 'es', listCompras: listCompras), isNull);
    });

    test('la Factura N° de otro proveedor no pasa la validación del registro (español y francés)', () {
      final List<Map<String, dynamic>> listCompras = <Map<String, dynamic>>[
        funcCompra(),
        funcCompra(sProveedor: 'PR002', sNumero: '001-002-0000009'),
      ];
      final Map<String, dynamic> oRegistro = funcRegistro(sFactura: '001-002-0000009');
      expect(ClaseRetencionesProveedoresLogica.validarRegistro(oRegistro, 'es', listCompras: listCompras),
          ClaseIdiomas.getTexto('retErrFacturaOtroProveedor', 'es'));
      expect(ClaseRetencionesProveedoresLogica.validarRegistro(oRegistro, 'fr', listCompras: listCompras),
          ClaseIdiomas.getTexto('retErrFacturaOtroProveedor', 'fr'));
    });

    test('la Factura N° que no existe en el ejercicio no pasa la validación del registro', () {
      final List<Map<String, dynamic>> listCompras = <Map<String, dynamic>>[funcCompra()];
      final Map<String, dynamic> oRegistro = funcRegistro(sFactura: '001-002-0000007');
      expect(ClaseRetencionesProveedoresLogica.validarRegistro(oRegistro, 'es', listCompras: listCompras),
          ClaseIdiomas.getTexto('retErrFacturaProveedorNoExiste', 'es'));
    });

    test('sin listCompras la Factura N° no se controla en el registro completo', () {
      expect(ClaseRetencionesProveedoresLogica.validarRegistro(funcRegistro(sFactura: '001-002-0000009'), 'es'), isNull);
    });
  });

  group('ClaseRetencionesProveedoresLogica.listTimbradosRetencion', () {
    final List<Map<String, dynamic>> listTimbrados = <Map<String, dynamic>>[
      funcTimbrado(sFechaFin: '31/12/2026', sFechaInicio: '01/01/2025', sNumero: '00000001'),
      funcTimbrado(sFechaFin: '31/12/2026', sNumero: '00000002'),
      funcTimbrado(sAfectaRetencion: ClaseSiNo.no, sNumero: '00000003'),
      funcTimbrado(sEstado: 'I', sNumero: '00000004'),
      funcTimbrado(sFechaInicio: '01/01/2027', sNumero: '00000005'),
      funcTimbrado(sNumero: '00000000'),
    ];

    test('solo lista los timbrados propios activos que afectan a retenciones y están vigentes en la fecha, por inicio descendente y número', () {
      final List<Map<String, dynamic>> listFiltrados = ClaseRetencionesProveedoresLogica.listTimbradosRetencion(listTimbrados, DateTime(2026, 6, 30));
      expect(listFiltrados.map((Map<String, dynamic> o) => o['numero']).toList(), <String>['00000000', '00000002', '00000001']);
    });

    test('sin Fecha de la retención no devuelve ninguno', () {
      expect(ClaseRetencionesProveedoresLogica.listTimbradosRetencion(listTimbrados, null), isEmpty);
    });
  });

  group('ClaseRetencionesProveedoresLogica.listTimbradosPorNumero', () {
    final List<Map<String, dynamic>> listTimbrados = <Map<String, dynamic>>[
      funcTimbrado(sNumero: '00123456'),
      funcTimbrado(sAfectaRetencion: ClaseSiNo.no, sFechaInicio: '01/01/2025', sNumero: '00123456'),
      funcTimbrado(sEstado: 'I', sNumero: '00123456'),
      funcTimbrado(sAfectaRetencion: ClaseSiNo.no, sNumero: '00999999'),
    ];

    test('por defecto resuelve solo entre los que afectan a retenciones y están activos (el repetido que no afecta no da ambigüedad)', () {
      final List<Map<String, dynamic>> listEncontrados = ClaseRetencionesProveedoresLogica.listTimbradosPorNumero(listTimbrados, '00123456');
      expect(listEncontrados.length, 1);
      expect(listEncontrados.first['afectaRetencion'], ClaseSiNo.si);
      expect(ClaseRetencionesProveedoresLogica.listTimbradosPorNumero(listTimbrados, '00999999'), isEmpty);
    });

    test('con bSoloDeRetencion: false trae todos los activos con ese número (para distinguir «no existe» de «no afecta»)', () {
      expect(ClaseRetencionesProveedoresLogica.listTimbradosPorNumero(listTimbrados, '00123456', bSoloDeRetencion: false).length, 2);
      expect(ClaseRetencionesProveedoresLogica.listTimbradosPorNumero(listTimbrados, '00999999', bSoloDeRetencion: false).length, 1);
      expect(ClaseRetencionesProveedoresLogica.listTimbradosPorNumero(listTimbrados, '00000000', bSoloDeRetencion: false), isEmpty);
    });
  });

  group('ClaseRetencionesProveedoresLogica.getClaveMensajeSinTimbrados', () {

    test('sin Fecha de la retención (vacía o a medio escribir) avisa que falta la Fecha', () {
      expect(ClaseRetencionesProveedoresLogica.getClaveMensajeSinTimbrados(<String, String>{}), 'retFaltaFecha');
      expect(ClaseRetencionesProveedoresLogica.getClaveMensajeSinTimbrados(<String, String>{'fecha': ''}), 'retFaltaFecha');
      expect(ClaseRetencionesProveedoresLogica.getClaveMensajeSinTimbrados(<String, String>{'fecha': '15/03/'}), 'retFaltaFecha');
    });

    test('con la Fecha válida avisa que no hay ningún timbrado propio de retención vigente', () {
      expect(ClaseRetencionesProveedoresLogica.getClaveMensajeSinTimbrados(<String, String>{'fecha': '15/03/2026'}), 'retSinTimbradosRetencion');
    });
  });

  group('ClaseRetencionesProveedoresLogica — Factura N° en la búsqueda asistida', () {
    final List<Map<String, dynamic>> listCompras = <Map<String, dynamic>>[
      funcCompra(sFecha: '15/03/2026', sNumero: '001-002-0000003'),
      funcCompra(sFecha: '20/01/2026', sNumero: '001-002-0000005'),
      funcCompra(sFecha: '15/03/2026', sNumero: '001-002-0000001'),
      funcCompra(sProveedor: 'PR002', sFecha: '10/02/2026', sNumero: '001-002-0000002'),
      funcCompra(sEjercicio: '2025', sFecha: '01/12/2025', sNumero: '001-002-0000004'),
    ];

    test('getNumeroFactura completa el último grupo de la máscara y getDigitosFactura deja solo los dígitos', () {
      expect(ClaseRetencionesProveedoresLogica.getNumeroFactura('001-002-3'), '001-002-0000003');
      expect(ClaseRetencionesProveedoresLogica.getNumeroFactura('  '), '');
      expect(ClaseRetencionesProveedoresLogica.getDigitosFactura('001-002-0000003'), '0010020000003');
      expect(ClaseRetencionesProveedoresLogica.getDigitosFactura('0010020000003'), '0010020000003');
    });

    test('getEtiquetaFactura es el número, la fecha y el nombre del proveedor; las partes vacías se omiten', () {
      expect(ClaseRetencionesProveedoresLogica.getEtiquetaFactura(funcCompra()), '001-002-0000003 - 15/03/2026 - PROVEEDOR SA');
      expect(ClaseRetencionesProveedoresLogica.getEtiquetaFactura(funcCompra(sFecha: '')), '001-002-0000003 - PROVEEDOR SA');
      expect(ClaseRetencionesProveedoresLogica.getEtiquetaFactura(funcCompra(sProveedorEtiqueta: '')), '001-002-0000003 - 15/03/2026');
      expect(ClaseRetencionesProveedoresLogica.getEtiquetaFactura(funcCompra(sProveedorEtiqueta: 'PROVEEDOR SA')), '001-002-0000003 - 15/03/2026 - PROVEEDOR SA');
      expect(ClaseRetencionesProveedoresLogica.getEtiquetaFactura(funcCompra(sProveedorEtiqueta: 'PR001 - IMPORT - EXPORT SA')), '001-002-0000003 - 15/03/2026 - IMPORT - EXPORT SA');
    });

    test('listFacturasProveedor trae solo las compras del proveedor y del ejercicio, por fecha descendente y luego número', () {
      final List<Map<String, dynamic>> listFacturas = ClaseRetencionesProveedoresLogica.listFacturasProveedor(listCompras, 'PR001', '2026');
      expect(listFacturas.map((Map<String, dynamic> o) => o['numero']).toList(), <String>['001-002-0000001', '001-002-0000003', '001-002-0000005']);
    });

    test('listFacturasProveedor acepta el Ejercicio con dos dígitos; sin proveedor o sin ejercicio no devuelve ninguna', () {
      expect(ClaseRetencionesProveedoresLogica.listFacturasProveedor(listCompras, 'PR001', '26').length, 3);
      expect(ClaseRetencionesProveedoresLogica.listFacturasProveedor(listCompras, '', '2026'), isEmpty);
      expect(ClaseRetencionesProveedoresLogica.listFacturasProveedor(listCompras, 'PR001', ''), isEmpty);
    });
  });

  group('ClaseRetencionesProveedoresLogica — Factura N° de la retención', () {
    final List<Map<String, dynamic>> listCompras = <Map<String, dynamic>>[
      funcCompra(),
      funcCompra(sProveedor: 'PR002', sNumero: '001-002-0000009'),
      funcCompra(sEjercicio: '2025', sFecha: '01/12/2025', sNumero: '001-002-0000008'),
    ];

    test('la factura del proveedor en el ejercicio no da error y se encuentra', () {
      expect(ClaseRetencionesProveedoresLogica.getClaveErrorFactura(listCompras, '001-002-0000003', 'PR001', '2026'), isNull);
      expect(ClaseRetencionesProveedoresLogica.getCompraDeFactura(listCompras, '001-002-0000003', 'PR001', '2026'), isNotNull);
    });

    test('el número de otro proveedor se rechaza con retErrFacturaOtroProveedor', () {
      expect(ClaseRetencionesProveedoresLogica.getClaveErrorFactura(listCompras, '001-002-0000009', 'PR001', '2026'), 'retErrFacturaOtroProveedor');
      expect(ClaseRetencionesProveedoresLogica.getCompraDeFactura(listCompras, '001-002-0000009', 'PR001', '2026'), isNull);
      expect(ClaseRetencionesProveedoresLogica.getCompraDeFacturaDeOtroProveedor(listCompras, '001-002-0000009', 'PR001', '2026'), isNotNull);
    });

    test('el número que no existe en el ejercicio se rechaza con retErrFacturaProveedorNoExiste (también el de otro ejercicio)', () {
      expect(ClaseRetencionesProveedoresLogica.getClaveErrorFactura(listCompras, '001-002-0000007', 'PR001', '2026'), 'retErrFacturaProveedorNoExiste');
      expect(ClaseRetencionesProveedoresLogica.getClaveErrorFactura(listCompras, '001-002-0000008', 'PR001', '2026'), 'retErrFacturaProveedorNoExiste');
    });

    test('compara el número por sus dígitos (la API puede mandarlo sin la máscara)', () {
      final List<Map<String, dynamic>> listSinMascara = <Map<String, dynamic>>[funcCompra(sNumero: '0010020000003')];
      expect(ClaseRetencionesProveedoresLogica.getClaveErrorFactura(listSinMascara, '001-002-0000003', 'PR001', '2026'), isNull);
    });

    test('sin número, sin proveedor o sin ejercicio no da error (lo controlan esos campos)', () {
      expect(ClaseRetencionesProveedoresLogica.getClaveErrorFactura(listCompras, '', 'PR001', '2026'), isNull);
      expect(ClaseRetencionesProveedoresLogica.getClaveErrorFactura(listCompras, '001-002-0000003', '', '2026'), isNull);
      expect(ClaseRetencionesProveedoresLogica.getClaveErrorFactura(listCompras, '001-002-0000003', 'PR001', ''), isNull);
    });
  });

  group('Asiento automático de la retención (generarDetallesAsiento)', () {
    /// Cabecera con los importes retenidos tal como los deja actualizarCampos (Factura de 700.000 con el I.V.A. adentro, 30% de I.V.A. y 10% de renta: 18.000 + 64.000).
    Map<String, String> funcValores(String sTipoDocumento) {
      final Map<String, String> mapBase = <String, String>{
        'valorTransaccionSinIva'   : '640000',
        'ivaIncluido'              : '60000',
        'retencionIvaPorcentaje'   : '30',
        'retencionRentaPorcentaje' : '10',
        'tipoDocumento'            : sTipoDocumento,
      };
      mapBase.addAll(ClaseRetencionesProveedoresLogica.actualizarCampos(mapBase)!);
      return mapBase;
    }

    test('Factura Crédito: un solo Debe en la fila 1, a crédito, por la suma, y un Haber por cada importe retenido (la renta a crédito)', () {
      final Map<String, String> mapValores = funcValores('02');
      final List<Map<String, String>> listFilas = ClaseRetencionesProveedoresLogica.generarDetallesAsiento(mapValores, funcAsignadasRetencion(), funcPlanRetencion());
      expect(listFilas.length, 3);
      // Debe: en la fila 1 (regla 42 de 00_03_01_ABMs: todas las filas del Debe antes que las del Haber), por la suma (5 = a crédito).
      expect(listFilas[0]['cuenta'], '1.0.5');
      expect(listFilas[0]['debe'],   '82000');
      expect(listFilas[0]['haber'],  '');
      // Haber: Retención I.V.A. Crédito Fiscal (1) y Retención Renta a crédito (3).
      expect(listFilas[1]['cuenta'], '1.0.1');
      expect(listFilas[1]['debe'],   '');
      expect(listFilas[1]['haber'],  '18000');
      expect(listFilas[2]['cuenta'], '1.0.3');
      expect(listFilas[2]['debe'],   '');
      expect(listFilas[2]['haber'],  '64000');
      final List<double> listSumas = funcSumasRetencion(listFilas);
      expect(listSumas[0], 82000);
      expect(listSumas[1], 82000);
      expect(listSumas[0], funcParsearNumero(mapValores['importeTotalRetencion'] ?? ''));
    });

    test('Factura al contado (o sin tipo de documento): la renta y el Debe van a las cuentas al contado', () {
      for (final String sTipo in <String>['01', '']) {
        final List<Map<String, String>> listFilas = ClaseRetencionesProveedoresLogica.generarDetallesAsiento(funcValores(sTipo), funcAsignadasRetencion(), funcPlanRetencion());
        expect(listFilas.length, 3);
        expect(listFilas[0]['cuenta'], '1.0.4');
        expect(listFilas[0]['debe'],   '82000');
        expect(listFilas[2]['cuenta'], '1.0.2');
      }
    });

    test('solo un importe retenido distinto de 0: dos filas (el Debe y el Haber)', () {
      final Map<String, String> mapValores = <String, String>{...funcValores('01'), 'importeRetenidoRenta': '0'};
      final List<Map<String, String>> listFilas = ClaseRetencionesProveedoresLogica.generarDetallesAsiento(mapValores, funcAsignadasRetencion(), funcPlanRetencion());
      expect(listFilas.length, 2);
      expect(listFilas[0]['cuenta'], '1.0.4');
      expect(listFilas[0]['debe'],   '18000');
      expect(listFilas[1]['cuenta'], '1.0.1');
      expect(listFilas[1]['haber'],  '18000');
    });

    test('el Concepto queda en blanco sin sConcepto, lleva el texto recibido en todas las filas y la fila no lleva el identificador de la cuenta', () {
      final List<Map<String, String>> listFilas = ClaseRetencionesProveedoresLogica.generarDetallesAsiento(funcValores('02'), funcAsignadasRetencion(), funcPlanRetencion());
      for (final Map<String, String> mapFila in listFilas) {
        expect(mapFila['concepto'], '');
        expect(mapFila.containsKey('identificador'), isFalse);
        expect(mapFila['cuenta'], isNotEmpty);
        expect(mapFila['subcuenta'], '01');
        expect(mapFila['nombreCuenta'], isNotEmpty);
      }
      final List<Map<String, String>> listConConcepto =
          ClaseRetencionesProveedoresLogica.generarDetallesAsiento(funcValores('02'), funcAsignadasRetencion(), funcPlanRetencion(), sConcepto: 'Retención de PROVEEDOR S.A.');
      expect(listConConcepto.length, 3);
      for (final Map<String, String> mapFila in listConConcepto) {
        expect(mapFila['concepto'], 'Retención de PROVEEDOR S.A.');
      }
    });

    test('sin Cuentas Asignadas, sin Plan, sin importes o con una cuenta sin asignar o fuera del Plan: lista vacía', () {
      final Map<String, String> mapValores = funcValores('02');
      expect(ClaseRetencionesProveedoresLogica.generarDetallesAsiento(mapValores, null, funcPlanRetencion()), isEmpty);
      expect(ClaseRetencionesProveedoresLogica.generarDetallesAsiento(mapValores, funcAsignadasRetencion(), <Map<String, dynamic>>[]), isEmpty);
      expect(ClaseRetencionesProveedoresLogica.generarDetallesAsiento(<String, String>{...mapValores, 'importeRetenidoIva': '0', 'importeRetenidoRenta': '0'},
          funcAsignadasRetencion(), funcPlanRetencion()), isEmpty);
      // Cuenta de un Haber sin asignar (0).
      expect(ClaseRetencionesProveedoresLogica.generarDetallesAsiento(mapValores, <String, dynamic>{...funcAsignadasRetencion(), 'retencionRentaProveedorCredito': 0},
          funcPlanRetencion()), isEmpty);
      // Cuenta del Debe fuera del Plan (identificador 99).
      expect(ClaseRetencionesProveedoresLogica.generarDetallesAsiento(mapValores, funcAsignadasRetencion(iDebeCredito: 99), funcPlanRetencion()), isEmpty);
    });

    test('listClavesImportesRetencion son los dos campos de la firma de la cabecera', () {
      expect(ClaseRetencionesProveedoresLogica.listClavesImportesRetencion, <String>['importeRetenidoIva', 'importeRetenidoRenta']);
    });
  });

  group('Concepto por defecto de las filas (getConceptoRetencion)', () {
    test('es «Retención de <Proveedor>» con el nombre del proveedor y el idioma', () {
      expect(ClaseRetencionesProveedoresLogica.getConceptoRetencion('PROVEEDOR S.A.', 'es'), 'Retención de PROVEEDOR S.A.');
      expect(ClaseRetencionesProveedoresLogica.getConceptoRetencion('PROVEEDOR S.A.', 'fr'), 'Retenue de PROVEEDOR S.A.');
    });

    test('sin nombre del proveedor devuelve vacío', () {
      expect(ClaseRetencionesProveedoresLogica.getConceptoRetencion('', 'es'), '');
      expect(ClaseRetencionesProveedoresLogica.getConceptoRetencion('   ', 'es'), '');
    });
  });

  group('Comentario por defecto de la retención (comentarioPorDefecto)', () {
    Map<String, String> funcCabecera({String sFecha = '15/03/2026', String sComprobante = '001-002-0000003', String sComentarios = ''}) => <String, String>{
      'fecha'                : sFecha,
      'comprobanteRetencion' : sComprobante,
      'comentarios'          : sComentarios,
    };

    test('campo vacío con Fecha, Comprobante y proveedor: escribe el texto de la regla', () {
      final Map<String, String>? mapCambios = ClaseRetencionesProveedoresLogica.comentarioPorDefecto(funcCabecera(), 'PROVEEDOR S.A.', 'es');
      expect(mapCambios, <String, String>{'comentarios': 'Retención realizada a PROVEEDOR S.A. en fecha 15/03/2026 según comprobante N° 001-002-0000003'});
    });

    test('en francés usa la plantilla francesa', () {
      final Map<String, String>? mapCambios = ClaseRetencionesProveedoresLogica.comentarioPorDefecto(funcCabecera(), 'PROVEEDOR S.A.', 'fr');
      expect(mapCambios, <String, String>{
        'comentarios': 'Retenue effectuée à PROVEEDOR S.A. en date du 15/03/2026 selon le justificatif N° 001-002-0000003',
      });
    });

    test('campo vacío sin proveedor, sin Fecha, sin Comprobante o con la Fecha a medio escribir: no escribe nada', () {
      expect(ClaseRetencionesProveedoresLogica.comentarioPorDefecto(funcCabecera(), '', 'es'), isNull);
      expect(ClaseRetencionesProveedoresLogica.comentarioPorDefecto(funcCabecera(sFecha: ''), 'PROVEEDOR S.A.', 'es'), isNull);
      expect(ClaseRetencionesProveedoresLogica.comentarioPorDefecto(funcCabecera(sFecha: '15/03/'), 'PROVEEDOR S.A.', 'es'), isNull);
      expect(ClaseRetencionesProveedoresLogica.comentarioPorDefecto(funcCabecera(sComprobante: ''), 'PROVEEDOR S.A.', 'es'), isNull);
    });

    test('con la plantilla escrita se recalcula al cambiar el Comprobante, la Fecha o el proveedor', () {
      final Map<String, String> mapConTexto = funcCabecera(sComentarios: 'Retención realizada a PROVEEDOR S.A. en fecha 15/03/2026 según comprobante N° 001-002-0000003');
      expect(ClaseRetencionesProveedoresLogica.comentarioPorDefecto(<String, String>{...mapConTexto, 'comprobanteRetencion': '001-002-0000009'}, 'PROVEEDOR S.A.', 'es'),
          <String, String>{'comentarios': 'Retención realizada a PROVEEDOR S.A. en fecha 15/03/2026 según comprobante N° 001-002-0000009'});
      expect(ClaseRetencionesProveedoresLogica.comentarioPorDefecto(mapConTexto, 'OTRO PROVEEDOR', 'es'),
          <String, String>{'comentarios': 'Retención realizada a OTRO PROVEEDOR en fecha 15/03/2026 según comprobante N° 001-002-0000003'});
    });

    test('con la plantilla escrita, si se borra la Fecha o el Comprobante el texto de la regla se borra', () {
      final Map<String, String> mapConTexto = funcCabecera(sComentarios: 'Retención realizada a PROVEEDOR S.A. en fecha 15/03/2026 según comprobante N° 001-002-0000003');
      expect(ClaseRetencionesProveedoresLogica.comentarioPorDefecto(<String, String>{...mapConTexto, 'fecha': ''}, 'PROVEEDOR S.A.', 'es'), <String, String>{'comentarios': ''});
      expect(ClaseRetencionesProveedoresLogica.comentarioPorDefecto(<String, String>{...mapConTexto, 'comprobanteRetencion': ''}, 'PROVEEDOR S.A.', 'es'),
          <String, String>{'comentarios': ''});
    });

    test('el texto escrito por el usuario nunca se toca y con los mismos datos no devuelve nada', () {
      expect(ClaseRetencionesProveedoresLogica.comentarioPorDefecto(funcCabecera(sComentarios: 'Retención parcial acordada con el proveedor'), 'PROVEEDOR S.A.', 'es'), isNull);
      expect(ClaseRetencionesProveedoresLogica.comentarioPorDefecto(
          funcCabecera(sComentarios: 'Retención realizada a PROVEEDOR S.A. en fecha 15/03/2026 según comprobante N° 001-002-0000003'), 'PROVEEDOR S.A.', 'es'), isNull);
    });
  });

}
