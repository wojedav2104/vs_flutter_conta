import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vs_conta/generales/idiomas/idiomas.dart';
import 'package:vs_conta/generales/modelos/campo_abm.dart';
import 'package:vs_conta/generales/preferencias/preferencias.dart';
import 'package:vs_conta/generales/temas/temas.dart';
import 'package:vs_conta/generales/widgets/abm_comun.dart';
import 'package:vs_conta/generales/widgets/campo_formulario.dart';
import 'package:vs_conta/generales/widgets/ventana_formulario.dart';


// Ventana de formulario genérica (lib/generales/widgets/ventana_formulario.dart): mientras espera al backend (bGrabando) la ventana queda BLOQUEADA y no se puede
// cerrar ni repetir la grabación; si la grabación falla, la ventana sigue abierta con los datos escritos y el foco vuelve a su campo inicial.
//
// El comportamiento vive en el widget compartido (lo usan el alta rápida del Timbrado N° de Compras, la de Proveedor y la de Cliente), así que estas pruebas lo cubren una
// sola vez, con la misma ventana y dos campos de prueba.

const String sIdioma = 'es';


/// Campos de la ventana de prueba: Nombre (obligatorio, el campo que se lleva el foco al abrir) y Documento.
List<ClaseCampoAbm> funcCamposPrueba() {
  return <ClaseCampoAbm>[
    ClaseCampoAbm(
      bObligatorio     : true,
      iAnchoCaracteres : 20,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : 'nombre',
      sEtiqueta        : 'Nombre',
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 15,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : 'documento',
      sEtiqueta        : 'Documento',
    ),
  ];
}


/// Clave del campo de la ventana que tiene el foco del teclado (null si el foco está en otro lugar: la ventana, la botonera o una ventana de mensaje).
String? funcClaveCampoConFoco() {
  final BuildContext? oContexto = FocusManager.instance.primaryFocus?.context;
  return oContexto?.findAncestorWidgetOfExactType<ClaseCampoFormulario>()?.oCampo.sClave;
}


/// Campos montados de la ventana con la clave indicada.
Finder funcCamposConClave(String sClave) {
  return find.byWidgetPredicate((Widget oWidget) => oWidget is ClaseCampoFormulario && oWidget.oCampo.sClave == sClave);
}


/// Botón de la botonera de la ventana cuya etiqueta traducida es la clave indicada (el FilledButton de Grabar o el OutlinedButton de Cancelar).
Finder funcBotonVentana(String sClaveBoton) {
  return find.ancestor(
    of       : find.text(ClaseIdiomas.getTexto(sClaveBoton, sIdioma)),
    matching : find.byWidgetPredicate((Widget oWidget) => oWidget is ButtonStyleButton),
  ).first;
}


/// Botón X del título de la ventana (el último IconButton con Icons.close que está dentro de la ventana de formulario: la ventana de error tiene el suyo).
Finder funcBotonCerrarVentana() {
  return find.descendant(of: find.byType(ClaseVentanaFormulario), matching: find.widgetWithIcon(IconButton, Icons.close));
}


/// Bloqueo de los campos de la ventana mientras espera al backend: AbsorbPointer (se come el clic, el toque y la rueda) y ExcludeFocus (los saca del recorrido del teclado).
AbsorbPointer funcAbsorbibleVentana(WidgetTester tester) {
  return tester.widget<AbsorbPointer>(find.ancestor(of: find.byType(ClaseFormularioCampos), matching: find.byType(AbsorbPointer)).first);
}


/// Lo que pasó con la ventana de prueba: si se cerró, con qué valores, y cada grabación que pidió (el registro que recibió y la respuesta que el test le da).
class ClaseVentanaPrueba {

  bool                             bCerrada        = false;
  final List<Completer<String?>>   listCompleters  = <Completer<String?>>[];
  final List<Map<String, dynamic>> listGrabaciones = <Map<String, dynamic>>[];
  Map<String, String>?             mapDevuelto;

  /// Respuesta de la grabación en curso: la ventana espera a que el test la complete (null = grabó bien, un texto = el backend la rechazó).
  Completer<String?> get oUltimaGrabacion => listCompleters.last;

}


/// Monta una pantalla con un botón «Abrir» que llama a funcMostrarVentanaFormulario (igual que la aplicación) y la abre; la grabación la controla el test completando
/// oVentana.oUltimaGrabacion. La ventana queda abierta con el foco en su campo inicial.
Future<void> funcMontarVentanaPrueba(WidgetTester tester, ClaseVentanaPrueba oVentana, {Map<String, String> mapValoresIniciales = const <String, String>{}}) async {
  tester.view.physicalSize     = const Size(2400, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await ClasePreferencias().cargar();
  await tester.pumpWidget(MaterialApp(
    theme: ClaseGenTemas.getTemaClaro,
    home : Scaffold(
      body: Builder(
        builder: (BuildContext oContexto) => Center(
          child: TextButton(
            child: const Text('Abrir'),
            onPressed: () async {
              oVentana.mapDevuelto = await funcMostrarVentanaFormulario(
                oContexto           : oContexto,
                funcGrabar          : (Map<String, dynamic> oRegistro) {
                  final Completer<String?> oCompleter = Completer<String?>();
                  oVentana.listGrabaciones.add(Map<String, dynamic>.from(oRegistro));
                  oVentana.listCompleters.add(oCompleter);
                  return oCompleter.future;
                },
                listCampos          : funcCamposPrueba(),
                mapValoresIniciales : mapValoresIniciales,
                sIdioma             : sIdioma,
                sTitulo             : 'Proveedor',
              );
              oVentana.bCerrada = true;
            },
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}


/// Campo de texto (TextField) de la ventana con la clave indicada.
Finder funcCampoTexto(String sClave) {
  return find.descendant(of: funcCamposConClave(sClave), matching: find.byType(TextField));
}


/// Texto que muestra el campo de la ventana con la clave indicada.
String funcTextoCampo(WidgetTester tester, String sClave) {
  return tester.widget<TextField>(funcCampoTexto(sClave)).controller?.text ?? '';
}


/// Pulsar Grabar y dejar la ventana esperando la respuesta del backend: no se puede usar pumpAndSettle porque el indicador de progreso anima sin parar.
Future<void> funcGrabarYEsperarBackend(WidgetTester tester) async {
  await tester.tap(funcBotonVentana('abmGrabar'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}



/// Escribir el texto de un campo de la ventana (deja el foco en el campo escrito).
Future<void> funcEscribirCampo(WidgetTester tester, String sClave, String sTexto) async {
  await tester.enterText(funcCampoTexto(sClave), sTexto);
  await tester.pump();
}


/// ExcludeFocus que envuelve a los campos de la ventana mientras espera al backend.
ExcludeFocus funcExcluibleVentana(WidgetTester tester) {
  return tester.widget<ExcludeFocus>(find.ancestor(of: find.byType(ClaseFormularioCampos), matching: find.byType(ExcludeFocus)).first);
}


/// Tecla física del teclado (ESC, ENTER). No usa pumpAndSettle: mientras la ventana espera al backend el indicador de progreso anima sin parar.
Future<void> funcTeclaVentana(WidgetTester tester, LogicalKeyboardKey oTecla) async {
  await tester.sendKeyEvent(oTecla);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}


/// Cerrar la ventana de error que abrió la grabación: su botón Aceptar tiene el foco, así que ENTER la cierra y queda la ventana del formulario.
Future<void> funcCerrarVentanaError(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
}


void main() {

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('ClaseVentanaFormulario (ventana de formulario genérica)', () {

    testWidgets('Mientras espera al backend la ventana queda bloqueada: progreso a la vista, botones y X deshabilitados, campos sin foco y ESC ni Atrás la cierran',
        (WidgetTester tester) async {
      final ClaseVentanaPrueba oVentana = ClaseVentanaPrueba();
      await funcMontarVentanaPrueba(tester, oVentana);
      expect(funcClaveCampoConFoco(), 'nombre');

      // El usuario escribe los dos campos y pulsa Grabar: el pedido al backend sale y queda pendiente (lo completa el test).
      await funcEscribirCampo(tester, 'nombre', 'Juan');
      await funcEscribirCampo(tester, 'documento', '1234');
      await funcGrabarYEsperarBackend(tester);
      expect(oVentana.listGrabaciones, hasLength(1));
      expect(oVentana.listGrabaciones.first['nombre'], 'Juan');
      expect(oVentana.listGrabaciones.first['documento'], '1234');

      // El progreso se ve arriba del formulario, los campos quedan bloqueados (AbsorbPointer + ExcludeFocus) y sin foco del teclado.
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(funcAbsorbibleVentana(tester).absorbing, isTrue);
      expect(funcExcluibleVentana(tester).excluding, isTrue);
      expect(funcClaveCampoConFoco(), isNull);

      // La botonera queda deshabilitada: Grabar con su indicador circular y Cancelar, los dos con onPressed nulo, y la X del título también.
      expect(tester.widget<ButtonStyleButton>(funcBotonVentana('abmGrabar')).onPressed, isNull);
      expect(tester.widget<ButtonStyleButton>(funcBotonVentana('abmCancelar')).onPressed, isNull);
      expect(find.descendant(of: funcBotonVentana('abmGrabar'), matching: find.byType(CircularProgressIndicator)), findsOneWidget);
      expect(tester.widget<IconButton>(funcBotonCerrarVentana()).onPressed, isNull);

      // Ni el clic en Grabar, ni ESC, ni el botón Atrás de la plataforma cierran la ventana ni repiten la grabación.
      await tester.tap(funcBotonVentana('abmGrabar'), warnIfMissed: false);
      await tester.pump();
      expect(oVentana.listGrabaciones, hasLength(1));
      await funcTeclaVentana(tester, LogicalKeyboardKey.escape);
      expect(find.byType(ClaseVentanaFormulario), findsOneWidget);
      await Navigator.of(tester.element(find.byType(ClaseVentanaFormulario))).maybePop();
      await tester.pump();
      expect(find.byType(ClaseVentanaFormulario), findsOneWidget);
      expect(oVentana.bCerrada, isFalse);

      // Cuando el backend responde, la ventana se cierra y devuelve los valores escritos.
      oVentana.oUltimaGrabacion.complete(null);
      await tester.pumpAndSettle();
      expect(find.byType(ClaseVentanaFormulario), findsNothing);
      expect(oVentana.bCerrada, isTrue);
      expect(oVentana.mapDevuelto, isNotNull);
      expect(oVentana.mapDevuelto!['nombre'], 'Juan');
      expect(oVentana.mapDevuelto!['documento'], '1234');
    });

    testWidgets('Si el backend rechaza la grabación, la ventana sigue abierta con los datos escritos y el foco vuelve a su campo inicial',
        (WidgetTester tester) async {
      final ClaseVentanaPrueba oVentana = ClaseVentanaPrueba();
      await funcMontarVentanaPrueba(tester, oVentana);
      await funcEscribirCampo(tester, 'nombre', 'Juan');
      await funcEscribirCampo(tester, 'documento', '1234');
      await funcGrabarYEsperarBackend(tester);

      // El backend rechaza el registro: se ve la ventana de error con su mensaje y su botón Aceptar.
      oVentana.oUltimaGrabacion.complete('El proveedor ya existe');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('El proveedor ya existe'), findsOneWidget);
      expect(find.text(ClaseIdiomas.getTexto('aceptar', sIdioma)), findsOneWidget);

      // Con ENTER (el botón Aceptar tiene el foco) se cierra la ventana de error y queda la del formulario: abierta, con los datos escritos y el foco en su campo inicial.
      await funcCerrarVentanaError(tester);
      expect(find.text('El proveedor ya existe'), findsNothing);
      expect(find.byType(ClaseVentanaFormulario), findsOneWidget);
      expect(funcTextoCampo(tester, 'nombre'), 'Juan');
      expect(funcTextoCampo(tester, 'documento'), '1234');
      expect(funcClaveCampoConFoco(), 'nombre');

      // La ventana vuelve a estar habilitada: sin progreso, los campos libres y la botonera activa.
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(funcAbsorbibleVentana(tester).absorbing, isFalse);
      expect(tester.widget<ButtonStyleButton>(funcBotonVentana('abmGrabar')).onPressed, isNotNull);
      expect(tester.widget<ButtonStyleButton>(funcBotonVentana('abmCancelar')).onPressed, isNotNull);
      expect(tester.widget<IconButton>(funcBotonCerrarVentana()).onPressed, isNotNull);

      // El usuario vuelve a pulsar Grabar con los mismos datos: el segundo pedido al backend sale y cierra la ventana con los valores escritos.
      await funcGrabarYEsperarBackend(tester);
      expect(oVentana.listGrabaciones, hasLength(2));
      expect(oVentana.listGrabaciones.last['nombre'], 'Juan');
      oVentana.oUltimaGrabacion.complete(null);
      await tester.pumpAndSettle();
      expect(find.byType(ClaseVentanaFormulario), findsNothing);
      expect(oVentana.bCerrada, isTrue);
      expect(oVentana.mapDevuelto, isNotNull);
      expect(oVentana.mapDevuelto!['nombre'], 'Juan');
      expect(oVentana.mapDevuelto!['documento'], '1234');
    });

  });

}


