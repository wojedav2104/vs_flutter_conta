import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/idiomas/idiomas.dart';
import 'package:vs_conta/generales/modelos/documentos.dart';
import 'package:vs_conta/generales/utilitarios/formatos.dart';
import 'package:vs_conta/generales/varios/listas.dart';
import 'package:vs_conta/generales/widgets/formulario_cabecera_detalle.dart';
import 'package:vs_conta/opciones/archivos/retenciones_clientes_logica.dart';


// Retenciones a Clientes (ClaseRetencionesClientesLogica):
//   · Auto-cálculos del Grupo 2 (spec 02_05_02): Valor total de la transacción = valor sin I.V.A. + I.V.A. incluido; Importe retenido del I.V.A. = I.V.A. incluido ×
//     Retención I.V.A. % / 100 (sin porcentaje vale 0: el valor por defecto lo pone la Configuración en el campo); Importe retenido de renta = valor sin I.V.A. × Retención Renta % / 100; Importe total de la retención = la suma
//     de los dos importes retenidos (redondeados primero, para que coincida con las filas del asiento automático). El Valor de la transacción sin I.V.A. (Exentas + Gravadas)
//     y el I.V.A. incluido (el I.V.A.) se copian de la Factura N° enlazada y sus campos están deshabilitados; los dos porcentajes son editables y lo retenido y los totales
//     nunca se escriben a mano.
//   · Asiento automático del detalle (generarDetallesAsiento): un Debe por cada importe retenido distinto de 0 (Retención I.V.A. Crédito Fiscal y Retención Renta de la
//     pestaña Retenciones a Clientes de Cuentas Asignadas) y un solo Haber por la suma, al contado o a crédito según el tipo de documento de la factura enlazada.
//   · Validaciones cruzadas del registro completo: lo retenido tiene que ser mayor que cero (CHECK de RETCLICAB) y la suma del Debe, la suma del Haber y el Importe total
//     de la retención tienen que ser el mismo número (la grilla ES el asiento de la retención).
//   · Timbrados de proveedores elegibles: solo los ACTIVOS que AFECTAN A RETENCIONES (TIM_AFERET = 'T', 'afectaRetencion' = 'S' en la API) y están vigentes en la Fecha de
//     la retención; la lista de la búsqueda asistida y la resolución por número (al grabar) usan el mismo filtro.
//   · Factura N°: la venta del cliente en el ejercicio (la lista de la búsqueda asistida, la venta enlazada y el error «es de otro cliente» / «no existe»).
//   · Concepto y Comentario por defecto de la retención: el Concepto de las filas del asiento automático es 'Retención de <Cliente>' (getConceptoRetencion) y el campo
//     Comentarios escribe 'Retención realizada por %C en fecha %D según comprobante N° %N' (comentarioPorDefecto, la misma regla del comentario por defecto de Compras).

/// Registro completo de una retención (cabecera + grilla del detalle) con la cuenta del cliente identificada y el timbrado vigente.
Map<String, dynamic> funcRegistro({
  List<Map<String, String>>? listDetalles,
  String sIva   = '18000',
  String sRenta = '24000',
  String sTotal = '42000',
  String sVigenteDesde = '01/01/2026',
  String sVigenteHasta = '31/12/2099',
  String sFactura    = '001-002-0000003',
  String sCliente    = 'CL001',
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
  'clienteCodigo'            : sCliente,
  'ejercicio'                : sEjercicio,
  ClaseFormularioCabeceraDetalle.sClaveDetalles: listDetalles ?? <Map<String, String>>[
    <String, String>{'cuenta': '1.1', 'debe': '42000', 'haber': ''},
    <String, String>{'cuenta': '2.1', 'debe': '', 'haber': '42000'},
  ],
};

/// Venta (factura) tal como la devuelve GET /api/conta/ventas (lo que usan la Factura N° de la retención y su búsqueda asistida).
Map<String, dynamic> funcVenta({
  String sCliente         = 'CL001',
  String sClienteEtiqueta = 'CL001 - JUAN PEREZ',
  String sEjercicio       = '2026',
  String sFecha           = '15/03/2026',
  String sNumero          = '001-002-0000003',
}) => <String, dynamic>{
  'clienteCodigo'   : sCliente,
  'clienteEtiqueta' : sClienteEtiqueta,
  'ejercicio'       : sEjercicio,
  'fecha'           : sFecha,
  'numero'          : sNumero,
};

/// Timbrado de proveedores tal como lo devuelve GET /api/conta/timbrados-proveedores (TIM_AFERET = 'T' → 'afectaRetencion' = 'S').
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

/// Las cuatro Cuentas Asignadas del asiento de la retención: Retención I.V.A. Crédito Fiscal = 1, Retención Renta = 2, Haber al contado = 3 y Haber a crédito = 4 (más una
/// cuenta de otra pestaña, Compras, que el asiento de la retención no usa).
Map<String, dynamic> funcAsignadasRetencion({int iHaberContado = 3, int iHaberCredito = 4}) => <String, dynamic>{
  'retencionIvaCreditoFiscal'      : 1,
  'retencionRenta'                 : 2,
  'haberRetencionClienteContado'   : iHaberContado,
  'haberRetencionClienteCredito'   : iHaberCredito,
  'mercaderiasGravadas10'          : 5,
};

/// Plan con las cuentas de [funcAsignadasRetencion] (el identificador coincide con el número de la cuenta: 1..5).
List<Map<String, dynamic>> funcPlanRetencion() => <Map<String, dynamic>>[
  for (int i = 1; i <= 5; i++)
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
  group('ClaseRetencionesClientesLogica.actualizarCampos', () {
    test('calcula los importes retenidos y el total de la retención', () {
      final Map<String, String> mapCambios = ClaseRetencionesClientesLogica.actualizarCampos(<String, String>{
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
      final Map<String, String> mapCambios = ClaseRetencionesClientesLogica.actualizarCampos(<String, String>{
        'ivaIncluido' : '60000',
      })!;
      expect(mapCambios['valorTotalTransaccion'], '60000');
      expect(mapCambios['importeRetenidoIva'], '0');
      expect(mapCambios['importeRetenidoRenta'], '0');
      expect(mapCambios['importeTotalRetencion'], '0');
    });

    test('con el Valor de la transacción sin I.V.A. y el I.V.A. incluido copiados de la factura calcula lo retenido y el Total de la retención', () {
      // Factura de 700.000 con el I.V.A. adentro: Exentas 0 + Gravadas 640.000 (sin I.V.A.) e I.V.A. 60.000 → el Valor total de la transacción es el Total de la factura.
      final Map<String, String> mapCambios = ClaseRetencionesClientesLogica.actualizarCampos(<String, String>{
        'valorTransaccionSinIva'   : '640000',
        'ivaIncluido'              : '60000',
        'retencionIvaPorcentaje'   : '30',
        'retencionRentaPorcentaje' : '10',
      })!;
      expect(mapCambios['valorTotalTransaccion'], '700000');
      expect(mapCambios['importeRetenidoIva'], '18000');
      expect(mapCambios['importeRetenidoRenta'], '64000');
      expect(mapCambios['importeTotalRetencion'], '82000');
    });

    test('el total es la suma de los dos importes ya redondeados (las filas del asiento suman exactamente el Total)', () {
      final Map<String, String> mapCambios = ClaseRetencionesClientesLogica.actualizarCampos(<String, String>{
        'valorTransaccionSinIva'   : '0.5',
        'ivaIncluido'              : '0.5',
        'retencionIvaPorcentaje'   : '1',
        'retencionRentaPorcentaje' : '1',
      })!;
      expect(mapCambios['importeRetenidoIva'], '0.01');
      expect(mapCambios['importeRetenidoRenta'], '0.01');
      expect(mapCambios['importeTotalRetencion'], '0.02');
    });

    test('dos pasadas: la primera con los importes de la factura vacíos y la segunda ya copiados de la venta (lo que hace la pantalla al elegir la Factura N° de la búsqueda asistida)', () {
      // Al agregar, la primera pasada corre con el Valor de la transacción sin I.V.A. y el I.V.A. incluido vacíos y deja lo retenido y los dos totales en 0.
      final Map<String, String> mapValores = <String, String>{
        'retencionIvaPorcentaje'   : '30',
        'retencionRentaPorcentaje' : '10',
      };
      mapValores.addAll(ClaseRetencionesClientesLogica.actualizarCampos(mapValores)!);
      expect(mapValores['valorTotalTransaccion'], '0');
      expect(mapValores['importeRetenidoIva'], '0');
      expect(mapValores['importeRetenidoRenta'], '0');
      expect(mapValores['importeTotalRetencion'], '0');
      // Al elegir la Factura N° se copian de la venta los dos importes y la segunda pasada recalcula el Grupo 2 con ellos.
      mapValores.addAll(<String, String>{
        'valorTransaccionSinIva' : '640000',
        'ivaIncluido'            : '60000',
      });
      final Map<String, String> mapCambios = ClaseRetencionesClientesLogica.actualizarCampos(mapValores)!;
      expect(mapCambios['valorTotalTransaccion'], '700000');
      expect(mapCambios['importeRetenidoIva'], '18000');
      expect(mapCambios['importeRetenidoRenta'], '64000');
      expect(mapCambios['importeTotalRetencion'], '82000');
    });
  });

  group('ClaseRetencionesClientesLogica.validarRegistro', () {
    test('cuadra cuando la suma del Debe y la del Haber son el Importe total de la retención', () {
      expect(ClaseRetencionesClientesLogica.validarRegistro(funcRegistro(), 'es'), isNull);
    });

    test('cuadra con lo retenido que sale de la factura (sin I.V.A. e I.V.A. incluido copiados de la venta) y la grilla igual al Total de la retención', () {
      final Map<String, String> mapCambios = ClaseRetencionesClientesLogica.actualizarCampos(<String, String>{
        'valorTransaccionSinIva'   : '640000',
        'ivaIncluido'              : '60000',
        'retencionIvaPorcentaje'   : '30',
        'retencionRentaPorcentaje' : '10',
      })!;
      final String sTotal = mapCambios['importeTotalRetencion']!;
      final Map<String, dynamic> oRegistro = funcRegistro(
        sIva   : mapCambios['importeRetenidoIva']!,
        sRenta : mapCambios['importeRetenidoRenta']!,
        sTotal : sTotal,
        listDetalles: <Map<String, String>>[
          <String, String>{'cuenta': '1.1', 'debe': sTotal, 'haber': ''},
          <String, String>{'cuenta': '2.1', 'debe': '', 'haber': sTotal},
        ],
      );
      expect(ClaseRetencionesClientesLogica.validarRegistro(oRegistro, 'es'), isNull);
    });

    test('avisa cuando la suma del Debe no es el Importe total de la retención', () {
      final Map<String, dynamic> oRegistro = funcRegistro(listDetalles: <Map<String, String>>[
        <String, String>{'cuenta': '1.1', 'debe': '40000', 'haber': ''},
        <String, String>{'cuenta': '2.1', 'debe': '', 'haber': '40000'},
      ]);
      expect(ClaseRetencionesClientesLogica.validarRegistro(oRegistro, 'es'), ClaseIdiomas.getTexto('retErrCuadre', 'es'));
    });

    test('avisa cuando el Debe y el Haber cuadran entre sí pero no con lo retenido', () {
      final Map<String, dynamic> oRegistro = funcRegistro(listDetalles: <Map<String, String>>[
        <String, String>{'cuenta': '1.1', 'debe': '50000', 'haber': ''},
        <String, String>{'cuenta': '2.1', 'debe': '', 'haber': '50000'},
      ]);
      expect(ClaseRetencionesClientesLogica.validarRegistro(oRegistro, 'es'), ClaseIdiomas.getTexto('retErrCuadre', 'es'));
    });

    test('avisa cuando no hay importe retenido del I.V.A. ni de renta', () {
      final Map<String, dynamic> oRegistro = funcRegistro(sIva: '0', sRenta: '0', sTotal: '0', listDetalles: <Map<String, String>>[]);
      expect(ClaseRetencionesClientesLogica.validarRegistro(oRegistro, 'es'), ClaseIdiomas.getTexto('retErrSinRetencion', 'es'));
    });

    test('avisa cuando la vigencia del timbrado está invertida', () {
      final Map<String, dynamic> oRegistro = funcRegistro(sVigenteDesde: '31/12/2026', sVigenteHasta: '01/01/2026');
      expect(ClaseRetencionesClientesLogica.validarRegistro(oRegistro, 'es'), isNotNull);
    });

    test('devuelve el mensaje en francés cuando el idioma es fr', () {
      final Map<String, dynamic> oRegistro = funcRegistro(sIva: '0', sRenta: '0', sTotal: '0', listDetalles: <Map<String, String>>[]);
      expect(ClaseRetencionesClientesLogica.validarRegistro(oRegistro, 'fr'), ClaseIdiomas.getTexto('retErrSinRetencion', 'fr'));
    });

    test('la Factura N° del cliente y del ejercicio pasa la validación del registro', () {
      final List<Map<String, dynamic>> listVentas = <Map<String, dynamic>>[funcVenta()];
      expect(ClaseRetencionesClientesLogica.validarRegistro(funcRegistro(), 'es', listVentas: listVentas), isNull);
    });

    test('la Factura N° de otro cliente no pasa la validación del registro (español y francés)', () {
      final List<Map<String, dynamic>> listVentas = <Map<String, dynamic>>[
        funcVenta(),
        funcVenta(sCliente: 'CL002', sNumero: '001-002-0000009'),
      ];
      final Map<String, dynamic> oRegistro = funcRegistro(sFactura: '001-002-0000009');
      expect(ClaseRetencionesClientesLogica.validarRegistro(oRegistro, 'es', listVentas: listVentas), ClaseIdiomas.getTexto('retErrFacturaOtroCliente', 'es'));
      expect(ClaseRetencionesClientesLogica.validarRegistro(oRegistro, 'fr', listVentas: listVentas), ClaseIdiomas.getTexto('retErrFacturaOtroCliente', 'fr'));
    });

    test('la Factura N° que no existe en el ejercicio no pasa la validación del registro', () {
      final List<Map<String, dynamic>> listVentas = <Map<String, dynamic>>[funcVenta()];
      final Map<String, dynamic> oRegistro = funcRegistro(sFactura: '001-002-0000007');
      expect(ClaseRetencionesClientesLogica.validarRegistro(oRegistro, 'es', listVentas: listVentas), ClaseIdiomas.getTexto('retErrFacturaNoExiste', 'es'));
    });

    test('sin listVentas la Factura N° no se controla en el registro completo', () {
      expect(ClaseRetencionesClientesLogica.validarRegistro(funcRegistro(sFactura: '001-002-0000009'), 'es'), isNull);
    });
  });

  group('ClaseRetencionesClientesLogica.listTimbradosRetencion', () {
    final List<Map<String, dynamic>> listTimbrados = <Map<String, dynamic>>[
      funcTimbrado(sFechaFin: '31/12/2026', sFechaInicio: '01/01/2025', sNumero: '00000001'),
      funcTimbrado(sFechaFin: '31/12/2026', sNumero: '00000002'),
      funcTimbrado(sAfectaRetencion: ClaseSiNo.no, sNumero: '00000003'),
      funcTimbrado(sEstado: 'I', sNumero: '00000004'),
      funcTimbrado(sFechaInicio: '01/01/2027', sNumero: '00000005'),
      funcTimbrado(sNumero: '00000000'),
    ];

    test('solo lista los activos que afectan a retenciones y están vigentes en la fecha, por inicio descendente y número', () {
      final List<Map<String, dynamic>> listFiltrados = ClaseRetencionesClientesLogica.listTimbradosRetencion(listTimbrados, DateTime(2026, 6, 30));
      expect(listFiltrados.map((Map<String, dynamic> o) => o['numero']).toList(), <String>['00000000', '00000002', '00000001']);
    });

    test('está vigente el último día de la Fecha de fin (inclusive) y el primero de la Fecha de inicio', () {
      final List<Map<String, dynamic>> listFiltrados = ClaseRetencionesClientesLogica.listTimbradosRetencion(listTimbrados, DateTime(2026, 12, 31));
      expect(listFiltrados.map((Map<String, dynamic> o) => o['numero']).toList(), <String>['00000000', '00000002', '00000001']);
    });

    test('sin Fecha de la retención no devuelve ninguno', () {
      expect(ClaseRetencionesClientesLogica.listTimbradosRetencion(listTimbrados, null), isEmpty);
    });
  });

  group('ClaseRetencionesClientesLogica.listTimbradosPorNumero', () {
    final List<Map<String, dynamic>> listTimbrados = <Map<String, dynamic>>[
      funcTimbrado(sNumero: '00123456'),
      funcTimbrado(sAfectaRetencion: ClaseSiNo.no, sFechaInicio: '01/01/2025', sNumero: '00123456'),
      funcTimbrado(sEstado: 'I', sNumero: '00123456'),
      funcTimbrado(sAfectaRetencion: ClaseSiNo.no, sNumero: '00999999'),
    ];

    test('por defecto resuelve solo entre los que afectan a retenciones y están activos (el repetido que no afecta no da ambigüedad)', () {
      final List<Map<String, dynamic>> listEncontrados = ClaseRetencionesClientesLogica.listTimbradosPorNumero(listTimbrados, '00123456');
      expect(listEncontrados.length, 1);
      expect(listEncontrados.first['afectaRetencion'], ClaseSiNo.si);
      expect(ClaseRetencionesClientesLogica.listTimbradosPorNumero(listTimbrados, '00999999'), isEmpty);
    });

    test('con bSoloDeRetencion: false trae todos los activos con ese número (para distinguir «no existe» de «no afecta»)', () {
      expect(ClaseRetencionesClientesLogica.listTimbradosPorNumero(listTimbrados, '00123456', bSoloDeRetencion: false).length, 2);
      expect(ClaseRetencionesClientesLogica.listTimbradosPorNumero(listTimbrados, '00999999', bSoloDeRetencion: false).length, 1);
      expect(ClaseRetencionesClientesLogica.listTimbradosPorNumero(listTimbrados, '00000000', bSoloDeRetencion: false), isEmpty);
    });

    test('sin número escrito no devuelve ninguno', () {
      expect(ClaseRetencionesClientesLogica.listTimbradosPorNumero(listTimbrados, '  '), isEmpty);
    });
  });

  group('ClaseRetencionesClientesLogica — Factura N° en la búsqueda asistida', () {
    final List<Map<String, dynamic>> listVentas = <Map<String, dynamic>>[
      funcVenta(sFecha: '15/03/2026', sNumero: '001-002-0000003'),
      funcVenta(sFecha: '20/01/2026', sNumero: '001-002-0000005'),
      funcVenta(sFecha: '15/03/2026', sNumero: '001-002-0000001'),
      funcVenta(sCliente: 'CL002', sFecha: '10/02/2026', sNumero: '001-002-0000002'),
      funcVenta(sEjercicio: '2025', sFecha: '01/12/2025', sNumero: '001-002-0000004'),
    ];

    test('getNumeroFactura completa el último grupo de la máscara y getDigitosFactura deja solo los dígitos', () {
      expect(ClaseRetencionesClientesLogica.getNumeroFactura('001-002-3'), '001-002-0000003');
      expect(ClaseRetencionesClientesLogica.getNumeroFactura('001-002-0000003'), '001-002-0000003');
      expect(ClaseRetencionesClientesLogica.getNumeroFactura('  '), '');
      expect(ClaseRetencionesClientesLogica.getDigitosFactura('001-002-0000003'), '0010020000003');
      expect(ClaseRetencionesClientesLogica.getDigitosFactura('0010020000003'), '0010020000003');
    });

    test('getEtiquetaFactura es el número, la fecha y el nombre del cliente; las partes vacías se omiten', () {
      expect(ClaseRetencionesClientesLogica.getEtiquetaFactura(funcVenta()), '001-002-0000003 - 15/03/2026 - JUAN PEREZ');
      expect(ClaseRetencionesClientesLogica.getEtiquetaFactura(funcVenta(sFecha: '')), '001-002-0000003 - JUAN PEREZ');
      expect(ClaseRetencionesClientesLogica.getEtiquetaFactura(funcVenta(sClienteEtiqueta: '')), '001-002-0000003 - 15/03/2026');
      expect(ClaseRetencionesClientesLogica.getEtiquetaFactura(funcVenta(sClienteEtiqueta: 'JUAN PEREZ')), '001-002-0000003 - 15/03/2026 - JUAN PEREZ');
      expect(ClaseRetencionesClientesLogica.getEtiquetaFactura(funcVenta(sClienteEtiqueta: 'CL001 - JUAN PEREZ - HIJOS')), '001-002-0000003 - 15/03/2026 - JUAN PEREZ - HIJOS');
    });

    test('getNumeroConMascaraFactura deja el número con la máscara venga como venga de la API', () {
      expect(ClaseRetencionesClientesLogica.getNumeroConMascaraFactura('0010020000003'), '001-002-0000003');
      expect(ClaseRetencionesClientesLogica.getNumeroConMascaraFactura('001-002-0000003'), '001-002-0000003');
      expect(ClaseRetencionesClientesLogica.getNumeroConMascaraFactura('123'), '123');
      expect(ClaseRetencionesClientesLogica.getEtiquetaFactura(funcVenta(sNumero: '0010020000003')), '001-002-0000003 - 15/03/2026 - JUAN PEREZ');
    });

    test('listFacturasCliente trae solo las ventas del cliente y del ejercicio, por fecha descendente y luego número', () {
      final List<Map<String, dynamic>> listFacturas = ClaseRetencionesClientesLogica.listFacturasCliente(listVentas, 'CL001', '2026');
      expect(listFacturas.map((Map<String, dynamic> o) => o['numero']).toList(), <String>['001-002-0000001', '001-002-0000003', '001-002-0000005']);
    });

    test('listFacturasCliente acepta el Ejercicio con dos dígitos; sin cliente o sin ejercicio no devuelve ninguna', () {
      expect(ClaseRetencionesClientesLogica.listFacturasCliente(listVentas, 'CL001', '26').length, 3);
      expect(ClaseRetencionesClientesLogica.listFacturasCliente(listVentas, '', '2026'), isEmpty);
      expect(ClaseRetencionesClientesLogica.listFacturasCliente(listVentas, 'CL001', ''), isEmpty);
    });
  });

  group('ClaseRetencionesClientesLogica — Factura N° de la retención', () {
    final List<Map<String, dynamic>> listVentas = <Map<String, dynamic>>[
      funcVenta(),
      funcVenta(sCliente: 'CL002', sNumero: '001-002-0000009'),
      funcVenta(sEjercicio: '2025', sFecha: '01/12/2025', sNumero: '001-002-0000008'),
    ];

    test('la factura del cliente en el ejercicio no da error y se encuentra', () {
      expect(ClaseRetencionesClientesLogica.getClaveErrorFactura(listVentas, '001-002-0000003', 'CL001', '2026'), isNull);
      expect(ClaseRetencionesClientesLogica.getVentaDeFactura(listVentas, '001-002-0000003', 'CL001', '2026'), isNotNull);
    });

    test('el número de otro cliente se rechaza con retErrFacturaOtroCliente', () {
      expect(ClaseRetencionesClientesLogica.getClaveErrorFactura(listVentas, '001-002-0000009', 'CL001', '2026'), 'retErrFacturaOtroCliente');
      expect(ClaseRetencionesClientesLogica.getVentaDeFactura(listVentas, '001-002-0000009', 'CL001', '2026'), isNull);
      expect(ClaseRetencionesClientesLogica.getVentaDeFacturaDeOtroCliente(listVentas, '001-002-0000009', 'CL001', '2026'), isNotNull);
    });

    test('el número que no existe en el ejercicio se rechaza con retErrFacturaNoExiste (también el de otro ejercicio)', () {
      expect(ClaseRetencionesClientesLogica.getClaveErrorFactura(listVentas, '001-002-0000007', 'CL001', '2026'), 'retErrFacturaNoExiste');
      expect(ClaseRetencionesClientesLogica.getClaveErrorFactura(listVentas, '001-002-0000008', 'CL001', '2026'), 'retErrFacturaNoExiste');
    });

    test('compara el número por sus dígitos (la API puede mandarlo sin la máscara)', () {
      final List<Map<String, dynamic>> listSinMascara = <Map<String, dynamic>>[funcVenta(sNumero: '0010020000003')];
      expect(ClaseRetencionesClientesLogica.getClaveErrorFactura(listSinMascara, '001-002-0000003', 'CL001', '2026'), isNull);
      expect(ClaseRetencionesClientesLogica.getVentaDeFactura(listSinMascara, '001-002-0000003', 'CL001', '2026'), isNotNull);
    });

    test('sin número, sin cliente o sin ejercicio no da error (lo controlan esos campos)', () {
      expect(ClaseRetencionesClientesLogica.getClaveErrorFactura(listVentas, '', 'CL001', '2026'), isNull);
      expect(ClaseRetencionesClientesLogica.getClaveErrorFactura(listVentas, '001-002-0000003', '', '2026'), isNull);
      expect(ClaseRetencionesClientesLogica.getClaveErrorFactura(listVentas, '001-002-0000003', 'CL001', ''), isNull);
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
      mapBase.addAll(ClaseRetencionesClientesLogica.actualizarCampos(mapBase)!);
      return mapBase;
    }

    test('Factura Crédito: un Debe por cada importe retenido y un solo Haber a crédito por la suma', () {
      final Map<String, String> mapValores = funcValores('02');
      final List<Map<String, String>> listFilas = ClaseRetencionesClientesLogica.generarDetallesAsiento(mapValores, funcAsignadasRetencion(), funcPlanRetencion());
      expect(listFilas.length, 3);
      // Debe: Retención I.V.A. Crédito Fiscal (1) y Retención Renta (2).
      expect(listFilas[0]['cuenta'], '1.0.1');
      expect(listFilas[0]['debe'],         '18000');
      expect(listFilas[0]['haber'],        '');
      expect(listFilas[1]['cuenta'], '1.0.2');
      expect(listFilas[1]['debe'],         '64000');
      // Haber: al final, por la suma (4 = a crédito).
      expect(listFilas[2]['cuenta'], '1.0.4');
      expect(listFilas[2]['debe'],         '');
      expect(listFilas[2]['haber'],        '82000');
      final List<double> listSumas = funcSumasRetencion(listFilas);
      expect(listSumas[0], 82000);
      expect(listSumas[1], 82000);
      expect(listSumas[0], funcParsearNumero(mapValores['importeTotalRetencion'] ?? ''));
    });

    test('Factura al contado (o sin tipo de documento): el Haber va a la cuenta al contado', () {
      for (final String sTipo in <String>['01', '']) {
        final List<Map<String, String>> listFilas = ClaseRetencionesClientesLogica.generarDetallesAsiento(funcValores(sTipo), funcAsignadasRetencion(), funcPlanRetencion());
        expect(listFilas.length, 3);
        expect(listFilas[2]['cuenta'], '1.0.3');
        expect(listFilas[2]['haber'],        '82000');
      }
    });

    test('solo un importe retenido distinto de 0: dos filas (el Debe y el Haber)', () {
      final Map<String, String> mapValores = <String, String>{...funcValores('01'), 'importeRetenidoRenta': '0'};
      final List<Map<String, String>> listFilas = ClaseRetencionesClientesLogica.generarDetallesAsiento(mapValores, funcAsignadasRetencion(), funcPlanRetencion());
      expect(listFilas.length, 2);
      expect(listFilas[0]['cuenta'], '1.0.1');
      expect(listFilas[0]['debe'],         '18000');
      expect(listFilas[1]['cuenta'], '1.0.3');
      expect(listFilas[1]['haber'],        '18000');
    });

    test('el Concepto queda en blanco sin sConcepto, lleva el texto recibido en todas las filas y la fila no lleva el identificador de la cuenta', () {
      final List<Map<String, String>> listFilas = ClaseRetencionesClientesLogica.generarDetallesAsiento(funcValores('02'), funcAsignadasRetencion(), funcPlanRetencion());
      for (final Map<String, String> mapFila in listFilas) {
        expect(mapFila['concepto'], '');
        expect(mapFila.containsKey('identificador'), isFalse);
        expect(mapFila['cuenta'], isNotEmpty);
        expect(mapFila['subcuenta'], '01');
        expect(mapFila['nombreCuenta'], isNotEmpty);
      }
      // Con sConcepto (lo que pasa la pantalla: 'Retención de <Cliente>') el Concepto va en TODAS las filas, el Debe y el Haber.
      final List<Map<String, String>> listConConcepto =
          ClaseRetencionesClientesLogica.generarDetallesAsiento(funcValores('02'), funcAsignadasRetencion(), funcPlanRetencion(), sConcepto: 'Retención de MARIA BENITEZ');
      expect(listConConcepto.length, 3);
      for (final Map<String, String> mapFila in listConConcepto) {
        expect(mapFila['concepto'], 'Retención de MARIA BENITEZ');
      }
    });

    test('sin Cuentas Asignadas, sin Plan, sin importes o con una cuenta sin asignar o fuera del Plan: lista vacía', () {
      final Map<String, String> mapValores = funcValores('02');
      // Sin registro de Cuentas Asignadas.
      expect(ClaseRetencionesClientesLogica.generarDetallesAsiento(mapValores, null, funcPlanRetencion()), isEmpty);
      // Sin Plan.
      expect(ClaseRetencionesClientesLogica.generarDetallesAsiento(mapValores, funcAsignadasRetencion(), <Map<String, dynamic>>[]), isEmpty);
      // Sin importes retenidos.
      expect(ClaseRetencionesClientesLogica.generarDetallesAsiento(<String, String>{...mapValores, 'importeRetenidoIva': '0', 'importeRetenidoRenta': '0'},
          funcAsignadasRetencion(), funcPlanRetencion()), isEmpty);
      // Cuenta de un Debe sin asignar (0).
      expect(ClaseRetencionesClientesLogica.generarDetallesAsiento(mapValores, <String, dynamic>{...funcAsignadasRetencion(), 'retencionRenta': 0}, funcPlanRetencion()),
          isEmpty);
      // Cuenta del Haber fuera del Plan (identificador 99).
      expect(ClaseRetencionesClientesLogica.generarDetallesAsiento(mapValores, funcAsignadasRetencion(iHaberCredito: 99), funcPlanRetencion()), isEmpty);
    });
  });

  // ── Concepto y Comentario por defecto de la retención ────────────────────

  group('Concepto por defecto de las filas (getConceptoRetencion)', () {

    test('es «Retención de <Cliente>» con el nombre del cliente y el idioma', () {
      expect(ClaseRetencionesClientesLogica.getConceptoRetencion('MARIA BENITEZ', 'es'), 'Retención de MARIA BENITEZ');
      expect(ClaseRetencionesClientesLogica.getConceptoRetencion('MARIA BENITEZ', 'fr'), 'Retenue de MARIA BENITEZ');
    });

    test('sin nombre del cliente devuelve vacío', () {
      expect(ClaseRetencionesClientesLogica.getConceptoRetencion('', 'es'), '');
      expect(ClaseRetencionesClientesLogica.getConceptoRetencion('   ', 'es'), '');
    });

  });

  group('Comentario por defecto de la retención (comentarioPorDefecto)', () {

    Map<String, String> funcCabecera({String sFecha = '15/03/2026', String sComprobante = '001-002-0000003', String sComentarios = ''}) => <String, String>{
      'fecha'                : sFecha,
      'comprobanteRetencion' : sComprobante,
      'comentarios'          : sComentarios,
    };

    test('campo vacío con Fecha, Comprobante y cliente: escribe el texto de la regla', () {
      final Map<String, String>? mapCambios = ClaseRetencionesClientesLogica.comentarioPorDefecto(funcCabecera(), 'MARIA BENITEZ', 'es');
      expect(mapCambios, <String, String>{'comentarios': 'Retención realizada por MARIA BENITEZ en fecha 15/03/2026 según comprobante N° 001-002-0000003'});
    });

    test('en francés usa la plantilla francesa', () {
      final Map<String, String>? mapCambios = ClaseRetencionesClientesLogica.comentarioPorDefecto(funcCabecera(), 'MARIA BENITEZ', 'fr');
      expect(mapCambios, <String, String>{
        'comentarios': 'Retenue effectuée par MARIA BENITEZ en date du 15/03/2026 selon le justificatif N° 001-002-0000003',
      });
    });

    test('campo vacío sin cliente, sin Fecha, sin Comprobante o con la Fecha a medio escribir: no escribe nada', () {
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(funcCabecera(), '', 'es'), isNull);
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(funcCabecera(sFecha: ''), 'MARIA BENITEZ', 'es'), isNull);
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(funcCabecera(sFecha: '15/03/'), 'MARIA BENITEZ', 'es'), isNull);
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(funcCabecera(sComprobante: ''), 'MARIA BENITEZ', 'es'), isNull);
    });

    test('con la plantilla escrita se recalcula al cambiar el Comprobante, la Fecha o el cliente', () {
      final Map<String, String> mapConTexto = funcCabecera(sComentarios: 'Retención realizada por MARIA BENITEZ en fecha 15/03/2026 según comprobante N° 001-002-0000003');
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(<String, String>{...mapConTexto, 'comprobanteRetencion': '001-002-0000009'}, 'MARIA BENITEZ', 'es'),
          <String, String>{'comentarios': 'Retención realizada por MARIA BENITEZ en fecha 15/03/2026 según comprobante N° 001-002-0000009'});
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(<String, String>{...mapConTexto, 'fecha': '16/03/2026'}, 'MARIA BENITEZ', 'es'),
          <String, String>{'comentarios': 'Retención realizada por MARIA BENITEZ en fecha 16/03/2026 según comprobante N° 001-002-0000003'});
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(mapConTexto, 'JUAN PEREZ', 'es'),
          <String, String>{'comentarios': 'Retención realizada por JUAN PEREZ en fecha 15/03/2026 según comprobante N° 001-002-0000003'});
    });

    test('la plantilla francesa también se reconoce con el idioma en español', () {
      final Map<String, String> mapFr = funcCabecera(sComentarios: 'Retenue effectuée par MARIA BENITEZ en date du 15/03/2026 selon le justificatif N° 001-002-0000003');
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(mapFr, 'MARIA BENITEZ', 'es'),
          <String, String>{'comentarios': 'Retención realizada por MARIA BENITEZ en fecha 15/03/2026 según comprobante N° 001-002-0000003'});
    });

    test('con la plantilla escrita, si se borra la Fecha o el Comprobante el texto de la regla se borra', () {
      final Map<String, String> mapConTexto = funcCabecera(sComentarios: 'Retención realizada por MARIA BENITEZ en fecha 15/03/2026 según comprobante N° 001-002-0000003');
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(<String, String>{...mapConTexto, 'fecha': ''}, 'MARIA BENITEZ', 'es'), <String, String>{'comentarios': ''});
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(<String, String>{...mapConTexto, 'comprobanteRetencion': ''}, 'MARIA BENITEZ', 'es'),
          <String, String>{'comentarios': ''});
    });

    test('el texto escrito por el usuario nunca se toca y con los mismos datos no devuelve nada', () {
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(funcCabecera(sComentarios: 'Retención parcial acordada con el cliente'), 'MARIA BENITEZ', 'es'), isNull);
      expect(ClaseRetencionesClientesLogica.comentarioPorDefecto(
          funcCabecera(sComentarios: 'Retención realizada por MARIA BENITEZ en fecha 15/03/2026 según comprobante N° 001-002-0000003'), 'MARIA BENITEZ', 'es'), isNull);
    });

  });
}
