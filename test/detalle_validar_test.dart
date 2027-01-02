import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:vs_conta/generales/modelos/campo_abm.dart';
import 'package:vs_conta/generales/temas/espacios.dart';
import 'package:vs_conta/generales/temas/estilos_textos.dart';
import 'package:vs_conta/generales/temas/layout.dart';
import 'package:vs_conta/generales/temas/temas.dart';
import 'package:vs_conta/generales/validaciones/detalle_validar.dart';
import 'package:vs_conta/generales/widgets/grilla_detalles.dart';


// Regla 41 de 00_03_01_ABMs: en TODAS las grillas de detalles (Asientos, Compras, Ventas, Retenciones a Clientes, Retenciones a Proveedores y las futuras), las filas cuyo importe está en
// el Haber muestran el texto de la columna Nombre de la cuenta 2 caracteres a la derecha; es solo visual (el valor guardado es el mismo nombre sin espacios).
//
// El punto único de la regla es ClaseGrillaDetalles (grilla_detalles.dart) con el auxiliar ClaseDetalleValidar.esFilaHaber (detalle_validar.dart), así que se prueba una sola vez
// para todas las pantallas.

const String sIdioma = 'es';


/// Columnas de la grilla de detalles con las de un asiento (Cuenta N°, Nombre de la cuenta, Debe y Haber).
List<ClaseCampoAbm> funcCrearCamposDetalleCuentas() {
  return <ClaseCampoAbm>[
    ClaseCampoAbm(
      iAnchoCaracteres : 16,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : ClaseGrillaDetalles.sClaveCuenta,
      sEtiqueta        : 'Cuenta N°',
    ),
    ClaseCampoAbm(
      bSiempreDeshabilitado : true,
      iAnchoCaracteres      : 40,
      oTipo                 : EnumTipoCampoAbm.texto,
      sClave                : ClaseGrillaDetalles.sClaveNombreCuenta,
      sEtiqueta             : 'Nombre de la cuenta',
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 15,
      oTipo            : EnumTipoCampoAbm.numero,
      sClave           : 'debe',
      sEtiqueta        : 'Debe',
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 15,
      oTipo            : EnumTipoCampoAbm.numero,
      sClave           : 'haber',
      sEtiqueta        : 'Haber',
    ),
  ];
}


/// Fila de detalle con los valores indicados (los importes van planos, como los guarda la grilla).
Map<String, String> funcFilaDetalle(String sCuenta, String sNombreCuenta, String sDebe, String sHaber) {
  return <String, String>{
    ClaseGrillaDetalles.sClaveCuenta       : sCuenta,
    ClaseGrillaDetalles.sClaveNombreCuenta : sNombreCuenta,
    'debe'                                 : sDebe,
    'haber'                                : sHaber,
  };
}


/// Un control por celda, con el valor de la fila (es lo que espera la grilla: listControles[iFila][sClave]).
List<Map<String, TextEditingController>> funcCrearControlesDetalle(
    List<ClaseCampoAbm> listCampos, List<Map<String, String>> listFilas) {
  return <Map<String, TextEditingController>>[
    for (final Map<String, String> mapFila in listFilas)
      <String, TextEditingController>{
        for (final ClaseCampoAbm oCampo in listCampos)
          oCampo.sClave: TextEditingController(text: mapFila[oCampo.sClave] ?? ''),
      },
  ];
}


/// Monta la grilla de detalles sola (sin cabecera) en una ventana grande, con el tema de la aplicación.
Future<void> funcMontarGrillaDetalles(WidgetTester tester, List<ClaseCampoAbm> listCampos, List<Map<String, String>> listFilas) async {
  final List<Map<String, TextEditingController>> listControles = funcCrearControlesDetalle(listCampos, listFilas);
  addTearDown(() {
    for (final Map<String, TextEditingController> mapControles in listControles) {
      for (final TextEditingController oControl in mapControles.values) {
        oControl.dispose();
      }
    }
  });
  tester.view.physicalSize     = const Size(2400, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    theme : ClaseGenTemas.getTemaClaro,
    home  : Scaffold(
      body: SizedBox(
        width  : 1600,
        height : 500,
        child  : ClaseGrillaDetalles(
          bModoEdicion      : false,
          bPuedeAgregarFila : false,
          funcAgregarFila   : () {},
          funcAlCambiarFila : (int iFila, String sClave, String sValor) {},
          funcBorrarFila    : (int iFila) {},
          funcBajarFila     : (int iFila) {},
          funcSubirFila     : (int iFila) {},
          listCamposDetalle : listCampos,
          listControles     : listControles,
          listDetalles      : listFilas,
          sClaveDebe        : 'debe',
          sClaveHaber       : 'haber',
          sFormatoNumeros   : 'latino',
          sIdioma           : sIdioma,
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}


/// Celdas de texto de la columna indicada, en el orden de las filas.
Finder funcCeldasTextoDeColumna(String sClave) {
  return find.byWidgetPredicate((Widget oWidget) => oWidget is ClaseCeldaTexto && oWidget.oCampo.sClave == sClave);
}


/// Ancho de la columna del encabezado con la etiqueta indicada (el SizedBox que la dibuja).
double funcAnchoColumnaDetalle(WidgetTester tester, String sEtiqueta) {
  final Finder oCaja = find.ancestor(of: find.text(sEtiqueta), matching: find.byType(SizedBox)).first;
  return tester.widget<SizedBox>(oCaja).width!;
}


/// Píxeles de la sangría del Nombre de la cuenta de las filas del Haber: 2 caracteres con la misma unidad que ClaseCampoAbm.getAnchoColumna.
double funcAnchoSangriaHaber() =>
    ClaseGrillaDetalles.iSangriaCuentaHaber * ClaseGenLayout.dAnchoCaracter * ClaseGenEstilosTexto.dFactorTexto * ClaseGenLayout.dEscala;


void main() {

  group('ClaseDetalleValidar.esFilaHaber', () {

    test('es del Haber solo cuando el Haber tiene importe y el Debe está en cero', () {
      expect(ClaseDetalleValidar.esFilaHaber(<String, String>{'debe': '', 'haber': '550000'}, 'debe', 'haber'), isTrue);
      expect(ClaseDetalleValidar.esFilaHaber(<String, String>{'debe': '0', 'haber': '120'}, 'debe', 'haber'), isTrue);
    });

    test('la fila del Debe, la que tiene los dos importes y la fila sin importe no son del Haber', () {
      expect(ClaseDetalleValidar.esFilaHaber(<String, String>{'debe': '550000', 'haber': ''}, 'debe', 'haber'), isFalse);
      expect(ClaseDetalleValidar.esFilaHaber(<String, String>{'debe': '100', 'haber': '100'}, 'debe', 'haber'), isFalse);
      expect(ClaseDetalleValidar.esFilaHaber(<String, String>{'debe': '', 'haber': ''}, 'debe', 'haber'), isFalse);
      expect(ClaseDetalleValidar.esFilaHaber(<String, String>{'debe': '0', 'haber': '0'}, 'debe', 'haber'), isFalse);
      expect(ClaseDetalleValidar.esFilaHaber(<String, String>{}, 'debe', 'haber'), isFalse);
    });

    test('usa el mismo criterio que getFilaConImporte: la fila del Haber tiene importe', () {
      final Map<String, String> mapFila = <String, String>{'debe': '', 'haber': '800'};
      expect(ClaseDetalleValidar.esFilaHaber(mapFila, 'debe', 'haber'), isTrue);
      expect(ClaseDetalleValidar.getFilaConImporte(mapFila, 'debe', 'haber'), isTrue);
    });
  });

  group('Grilla de detalles: Nombre de la cuenta de las filas del Haber (regla 41 de 00_03_01_ABMs)', () {

    testWidgets('la sangría de 2 caracteres va solo en el Nombre de la cuenta de la fila del Haber', (WidgetTester tester) async {
      final List<ClaseCampoAbm> listCampos = funcCrearCamposDetalleCuentas();
      final List<Map<String, String>> listFilas = <Map<String, String>>[
        funcFilaDetalle('1.1.1.01', 'CAJA', '550000', ''),
        funcFilaDetalle('4.1.1.01', 'VENTAS', '', '550000'),
      ];
      await funcMontarGrillaDetalles(tester, listCampos, listFilas);

      final double dAnchoSangria = funcAnchoSangriaHaber();
      final List<ClaseCeldaTexto> listCeldas =
          tester.widgetList<ClaseCeldaTexto>(funcCeldasTextoDeColumna(ClaseGrillaDetalles.sClaveNombreCuenta)).toList();
      expect(listCeldas.length, 2);
      // Fila 1 (Debe): sin sangría; fila 2 (Haber): 2 caracteres.
      expect(listCeldas[0].dSangriaIzquierda, 0);
      expect(listCeldas[1].dSangriaIzquierda, closeTo(dAnchoSangria, 0.0001));

      // El texto se dibuja corrido: el relleno izquierdo del campo de la fila del Haber suma la sangría y el resto del relleno queda igual.
      final Finder oCeldasNombre = funcCeldasTextoDeColumna(ClaseGrillaDetalles.sClaveNombreCuenta);
      final EdgeInsets oPaddingDebe = tester.widget<TextField>(
          find.descendant(of: oCeldasNombre.at(0), matching: find.byType(TextField))).decoration!.contentPadding! as EdgeInsets;
      final EdgeInsets oPaddingHaber = tester.widget<TextField>(
          find.descendant(of: oCeldasNombre.at(1), matching: find.byType(TextField))).decoration!.contentPadding! as EdgeInsets;
      expect(oPaddingDebe.left, closeTo(ClaseGenEspacios.dEspacio08, 0.0001));
      expect(oPaddingHaber.left, closeTo(ClaseGenEspacios.dEspacio08 + dAnchoSangria, 0.0001));
      expect(oPaddingHaber.right, oPaddingDebe.right);
      expect(oPaddingHaber.top, oPaddingDebe.top);
      expect(oPaddingHaber.bottom, oPaddingDebe.bottom);
    });

    testWidgets('las demás columnas no se mueven: Cuenta N° queda sin sangría en las dos filas', (WidgetTester tester) async {
      final List<ClaseCampoAbm> listCampos = funcCrearCamposDetalleCuentas();
      final List<Map<String, String>> listFilas = <Map<String, String>>[
        funcFilaDetalle('1.1.1.01', 'CAJA', '550000', ''),
        funcFilaDetalle('4.1.1.01', 'VENTAS', '', '550000'),
      ];
      await funcMontarGrillaDetalles(tester, listCampos, listFilas);

      final List<ClaseCeldaTexto> listCuentas =
          tester.widgetList<ClaseCeldaTexto>(funcCeldasTextoDeColumna(ClaseGrillaDetalles.sClaveCuenta)).toList();
      expect(listCuentas.length, 2);
      expect(listCuentas[0].dSangriaIzquierda, 0);
      expect(listCuentas[1].dSangriaIzquierda, 0);
    });

    testWidgets('la columna Nombre de la cuenta se ensancha lo que pide la sangría', (WidgetTester tester) async {
      final List<ClaseCampoAbm> listCampos = funcCrearCamposDetalleCuentas();
      final List<Map<String, String>> listFilas = <Map<String, String>>[
        funcFilaDetalle('1.1.1.01', 'CAJA', '550000', ''),
        funcFilaDetalle('4.1.1.01', 'VENTAS', '', '550000'),
      ];
      await funcMontarGrillaDetalles(tester, listCampos, listFilas);

      final double dAnchoSangria = funcAnchoSangriaHaber();
      final ClaseCampoAbm oCampoNombre = listCampos.firstWhere((ClaseCampoAbm oCampo) => oCampo.sClave == ClaseGrillaDetalles.sClaveNombreCuenta);
      final ClaseCampoAbm oCampoCuenta = listCampos.firstWhere((ClaseCampoAbm oCampo) => oCampo.sClave == ClaseGrillaDetalles.sClaveCuenta);
      expect(funcAnchoColumnaDetalle(tester, oCampoNombre.sEtiqueta), closeTo(oCampoNombre.getAnchoColumna() + dAnchoSangria, 0.01));
      expect(funcAnchoColumnaDetalle(tester, oCampoCuenta.sEtiqueta), closeTo(oCampoCuenta.getAnchoColumna(), 0.01));
    });
  });

  group('ClaseDetalleValidar.ordenarDebeAntesDeHaber (regla 42 de 00_03_01_ABMs)', () {

    test('deja primero todas las filas del Debe y después todas las del Haber, sin cambiar el orden dentro de cada grupo', () {
      final List<Map<String, String>> listFilas = <Map<String, String>>[
        funcFilaDetalle('4.1.1.01', 'VENTAS 10%', '',       '500000'),   // Haber
        funcFilaDetalle('1.1.1.01', 'CAJA',       '300000', ''),         // Debe
        funcFilaDetalle('4.1.1.02', 'VENTAS 5%',  '',       '200000'),   // Haber
        funcFilaDetalle('1.1.2.01', 'BANCO',      '400000', ''),         // Debe
      ];
      final List<Map<String, String>> listOrdenadas = ClaseDetalleValidar.ordenarDebeAntesDeHaber(listFilas, 'debe', 'haber');
      expect(listOrdenadas.map((Map<String, String> mapFila) => mapFila['cuenta']).toList(), <String>['1.1.1.01', '1.1.2.01', '4.1.1.01', '4.1.1.02']);
      // La lista recibida no se toca.
      expect(listFilas.first['cuenta'], '4.1.1.01');
    });

    test('las filas sin importe (la fila vacía de Agregar) quedan al final, en su orden', () {
      final List<Map<String, String>> listFilas = <Map<String, String>>[
        funcFilaDetalle('',         '',       '',   ''),
        funcFilaDetalle('4.1.1.01', 'VENTAS', '',   '500000'),
        funcFilaDetalle('1.1.1.01', 'CAJA',   '500000', ''),
        funcFilaDetalle('4.1.9.99', 'CERO',   '0',  '0'),
      ];
      final List<Map<String, String>> listOrdenadas = ClaseDetalleValidar.ordenarDebeAntesDeHaber(listFilas, 'debe', 'haber');
      expect(listOrdenadas.map((Map<String, String> mapFila) => mapFila['nombreCuenta']).toList(), <String>['CAJA', 'VENTAS', '', 'CERO']);
    });

    test('la fila con importe en el Debe y en el Haber cuenta como fila del Debe', () {
      final List<Map<String, String>> listFilas = <Map<String, String>>[
        funcFilaDetalle('4.1.1.01', 'VENTAS', '',    '100'),
        funcFilaDetalle('1.1.1.01', 'CAJA',   '100', '100'),
      ];
      final List<Map<String, String>> listOrdenadas = ClaseDetalleValidar.ordenarDebeAntesDeHaber(listFilas, 'debe', 'haber');
      expect(listOrdenadas.map((Map<String, String> mapFila) => mapFila['cuenta']).toList(), <String>['1.1.1.01', '4.1.1.01']);
    });

    test('devuelve las mismas filas (no las clona) y respeta las claves del Debe y del Haber recibidas', () {
      final Map<String, String> mapDebe  = <String, String>{'cuenta': '1.1.1.01', 'importeDebe': '700', 'importeHaber': ''};
      final Map<String, String> mapHaber = <String, String>{'cuenta': '4.1.1.01', 'importeDebe': '', 'importeHaber': '700'};
      final List<Map<String, String>> listOrdenadas =
          ClaseDetalleValidar.ordenarDebeAntesDeHaber(<Map<String, String>>[mapHaber, mapDebe], 'importeDebe', 'importeHaber');
      expect(listOrdenadas.length, 2);
      expect(identical(listOrdenadas[0], mapDebe), isTrue);
      expect(identical(listOrdenadas[1], mapHaber), isTrue);
    });

    test('una lista ya ordenada queda igual y una lista vacía devuelve una lista vacía', () {
      final List<Map<String, String>> listFilas = <Map<String, String>>[
        funcFilaDetalle('1.1.1.01', 'CAJA',   '500000', ''),
        funcFilaDetalle('4.1.1.01', 'VENTAS', '',       '500000'),
      ];
      final List<Map<String, String>> listOrdenadas = ClaseDetalleValidar.ordenarDebeAntesDeHaber(listFilas, 'debe', 'haber');
      expect(listOrdenadas.map((Map<String, String> mapFila) => mapFila['cuenta']).toList(), <String>['1.1.1.01', '4.1.1.01']);
      expect(ClaseDetalleValidar.ordenarDebeAntesDeHaber(<Map<String, String>>[], 'debe', 'haber'), isEmpty);
      expect(ClaseDetalleValidar.ordenarDebeAntesDeHaber(<Map<String, String>>[funcFilaDetalle('', '', '', '')], 'debe', 'haber').length, 1);
    });
  });
}
