import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:vs_conta/generales/idiomas/idiomas.dart';
import 'package:vs_conta/generales/modelos/campo_abm.dart';
import 'package:vs_conta/generales/preferencias/preferencias.dart';
import 'package:vs_conta/generales/temas/temas.dart';
import 'package:vs_conta/generales/widgets/campo_formulario.dart';
import 'package:vs_conta/generales/widgets/formulario_abm.dart';
import 'package:vs_conta/generales/widgets/formulario_cabecera_detalle.dart';
import 'package:vs_conta/generales/widgets/grilla_detalles.dart';


// Reglas 25 y 26 de 00_03_02_ABMs, que se aplican a TODOS los formularios:
//   25. Al hacer clic en Agregar o Modificar, el foco va al primer campo habilitado del formulario (aunque esté dentro de una pestaña; los deshabilitados y los ocultos no cuentan).
//   26. Al presionar ENTER o TAB estando en un campo, el foco pasa al campo siguiente: el de la derecha si lo hay, si no el de abajo.
//
// El comportamiento vive en los widgets compartidos (campo_formulario.dart, abm_comun.dart, formulario_abm.dart, formulario_cabecera_detalle.dart y grilla_detalles.dart), así que
// estas pruebas lo cubren una sola vez para todas las pantallas, con el mismo patrón que usa cuentas.dart (campos comunes arriba y dos pestañas) y con el formulario de cabecera y
// detalles (Compras, Ventas, Retenciones y Asientos).

const String sIdioma = 'es';


/// Clave del campo del formulario que tiene el foco del teclado (null si el foco está en otro lugar: grilla lateral, botonera o una ventana).
String? funcClaveCampoConFoco() {
  final BuildContext? oContexto = FocusManager.instance.primaryFocus?.context;
  return oContexto?.findAncestorWidgetOfExactType<ClaseCampoFormulario>()?.oCampo.sClave;
}


/// Clave de la celda de la grilla de detalles que tiene el foco del teclado (null si el foco está en otro lugar).
String? funcClaveCeldaConFoco() {
  final BuildContext? oContexto = FocusManager.instance.primaryFocus?.context;
  return oContexto?.findAncestorWidgetOfExactType<ClaseCeldaTexto>()?.oCampo.sClave
      ?? oContexto?.findAncestorWidgetOfExactType<ClaseCeldaNumero>()?.oCampo.sClave
      ?? oContexto?.findAncestorWidgetOfExactType<ClaseCeldaLista>()?.oCampo.sClave;
}


/// Valor elegido en el combo del campo de tipo lista indicado (el DropdownButton que arma su DropdownButtonFormField).
String? funcValorCombo(WidgetTester tester, String sClave) {
  final Finder oCombo = find.descendant(of: funcCamposConClave(sClave), matching: find.byType(DropdownButton<String>));
  return tester.widget<DropdownButton<String>>(oCombo.first).value;
}


/// Valor elegido en el combo de la celda de lista de la grilla de detalles con la clave indicada.
String? funcValorComboCelda(WidgetTester tester, String sClave) {
  final Finder oCelda = find.byWidgetPredicate((Widget oWidget) => oWidget is ClaseCeldaLista && oWidget.oCampo.sClave == sClave);
  final Finder oCombo = find.descendant(of: oCelda.first, matching: find.byType(DropdownButton<String>));
  return tester.widget<DropdownButton<String>>(oCombo.first).value;
}


/// true si hay una lista de combo desplegada: el menú del DropdownButton se dibuja en una ruta con _DropdownMenu.
bool funcListaDesplegada(WidgetTester tester) {
  return tester.widgetList(find.byWidgetPredicate((Widget oWidget) => oWidget.runtimeType.toString().startsWith('_DropdownMenu'))).isNotEmpty;
}


/// Campos montados con la clave indicada: en un formulario con pestañas solo se construye la pestaña visible.
Finder funcCamposConClave(String sClave) {
  return find.byWidgetPredicate((Widget oWidget) => oWidget is ClaseCampoFormulario && oWidget.oCampo.sClave == sClave);
}


/// true si el campo con la clave indicada está habilitado (lo decide el formulario con bSiempreDeshabilitado, bSoloLecturaPorRol y funcActualizarEstado).
bool funcCampoHabilitado(WidgetTester tester, String sClave) {
  return tester.widget<ClaseCampoFormulario>(funcCamposConClave(sClave).first).bHabilitado;
}


/// Monta el formulario de prueba en una ventana grande (evita desbordes de la botonera y de la grilla lateral) con el tema de la aplicación.
Future<ClasePreferencias> funcMontarPrueba(WidgetTester tester, Widget Function(ClasePreferencias oPreferencias) funcCrear) async {
  tester.view.physicalSize     = const Size(2400, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final ClasePreferencias oPreferencias = ClasePreferencias();
  await oPreferencias.cargar();
  await tester.pumpWidget(MaterialApp(
    theme : ClaseGenTemas.getTemaClaro,
    home  : funcCrear(oPreferencias),
  ));
  await tester.pumpAndSettle();
  return oPreferencias;
}


/// Toca el botón de la botonera ABM cuya etiqueta traducida es la clave indicada (ej: 'abmAgregar', 'abmModificar').
Future<void> funcTocarBoton(WidgetTester tester, String sClaveBoton) async {
  await tester.tap(find.text(ClaseIdiomas.getTexto(sClaveBoton, sIdioma)));
  await tester.pumpAndSettle();
}


/// ENTER sobre un campo de texto común: el escritorio y el navegador mandan la acción "done" del campo (es el mismo camino que en la aplicación real).
Future<void> funcEnterCampo(WidgetTester tester) async {
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pumpAndSettle();
}


/// Tecla física del teclado (TAB, o ENTER en los campos que lo manejan con un atajo, como el de búsqueda asistida).
Future<void> funcTecla(WidgetTester tester, LogicalKeyboardKey oTecla) async {
  await tester.sendKeyEvent(oTecla);
  await tester.pumpAndSettle();
}


/// Letra minúscula del teclado, con su carácter (como la manda el teclado real): los combos eligen con ella la opción que empieza así (regla 35 de 00_03_01_ABMs).
Future<void> funcLetra(WidgetTester tester, String sLetra) async {
  final Map<String, LogicalKeyboardKey> mapTeclas = <String, LogicalKeyboardKey>{
    'n' : LogicalKeyboardKey.keyN,
    's' : LogicalKeyboardKey.keyS,
  };
  await tester.sendKeyEvent(mapTeclas[sLetra]!, character: sLetra);
  await tester.pumpAndSettle();
}


/// Auto-cálculo de la sucursal (mismo caso que cuentas.dart): con el ID y sin etiqueta, completa la etiqueta visible.
Map<String, String>? funcResolverEtiquetaSucursal(Map<String, String> mapValores) {
  if ((mapValores['sucursal'] ?? '').isEmpty || (mapValores['sucursalEtiqueta'] ?? '').isNotEmpty) return null;
  return <String, String>{'sucursalEtiqueta': '001 - CASA CENTRAL'};
}


/// Campos del formulario de prueba con la estructura de cuentas.dart: Ejercicio y Sucursal (búsqueda asistida) arriba de las pestañas, y los campos de cada pestaña. La pestaña
/// Principal empieza con un campo deshabilitado (Nivel), que el foco debe saltear.
List<ClaseCampoAbm> funcCrearCamposCuentas({
  bool bComunesDeshabilitados = false,
  bool bEjercicioDeshabilitado = false,
}) {
  return <ClaseCampoAbm>[
    ClaseCampoAbm(
      bSiempreDeshabilitado : bComunesDeshabilitados || bEjercicioDeshabilitado,
      iAnchoCaracteres      : 4,
      oTipo                 : EnumTipoCampoAbm.numero,
      sClave                : 'ejercicio',
      sEtiqueta             : 'Ejercicio',
      sValorDefecto         : '2026',
    ),
    ClaseCampoAbm(
      bSiempreDeshabilitado : bComunesDeshabilitados,
      funcBuscarAsistida    : (Map<String, String> mapValores) async => <Map<String, String>>[
        <String, String>{'id': '1', 'etiqueta': '001 - CASA CENTRAL'},
        <String, String>{'id': '2', 'etiqueta': '002 - SUCURSAL NORTE'},
      ],
      iAnchoCaracteres : 44,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : 'sucursal',
      sClaveEtiqueta   : 'sucursalEtiqueta',
      sEtiqueta        : 'Sucursal',
      sTituloBuscar    : 'Sucursal',
      sValorDefecto    : '1',
    ),
    ClaseCampoAbm(
      bSiempreDeshabilitado : true,
      iAnchoCaracteres      : 1,
      oTipo                 : EnumTipoCampoAbm.numero,
      sClave                : 'priNivel',
      sEtiqueta             : 'Nivel',
      sGrupo                : 'planPrincipal',
    ),
    ClaseCampoAbm(
      bObligatorio     : true,
      iAnchoCaracteres : 16,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : 'priNumeroCuenta',
      sEtiqueta        : 'Número de la cuenta',
      sGrupo           : 'planPrincipal',
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 10,
      oTipo            : EnumTipoCampoAbm.fecha,
      sClave           : 'priFecha',
      sEtiqueta        : 'Fecha',
      sGrupo           : 'planPrincipal',
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 40,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : 'priNombre',
      sEtiqueta        : 'Nombre de la cuenta',
      sGrupo           : 'planPrincipal',
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 16,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : 'altNumeroCuenta',
      sEtiqueta        : 'Número de la cuenta (alternativo)',
      sGrupo           : 'planAlternativo',
    ),
  ];
}


/// Campos del formulario de prueba del teclado de los combos (regla 35 de 00_03_01_ABMs): un campo de lista (Sí/No) y un campo de texto detrás, para ver el avance del foco.
List<ClaseCampoAbm> funcCrearCamposLista() {
  return <ClaseCampoAbm>[
    ClaseCampoAbm(
      iAnchoCaracteres : 10,
      listOpciones     : <String>['Sí', 'No'],
      listValores      : <String>['S', 'N'],
      oTipo            : EnumTipoCampoAbm.lista,
      sClave           : 'selGraba',
      sEtiqueta        : 'Graba',
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 20,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : 'sNombre',
      sEtiqueta        : 'Nombre',
    ),
  ];
}


/// Campos del formulario de prueba del aviso al elegir una opción de una lista (regla 38 de 00_03_01_ABMs), con la misma forma que Compras: «Factura electrónica»
/// avisa por funcAlElegirLista cuando el usuario la pasa de Sí a No (el aviso se anota en listAvisos) y «Enviar a Marangatú» queda deshabilitado mientras
/// Factura electrónica = Sí (funcActualizarEstado, igual que en lib/opciones/archivos/compras_campos.dart). Detrás va un campo de texto para ver que el foco avanza.
List<ClaseCampoAbm> funcCrearCamposAvisoLista(List<String> listAvisos) {
  return <ClaseCampoAbm>[
    ClaseCampoAbm(
      funcAlElegirLista : (String sValorAnterior, String sValorNuevo, Map<String, String> mapValores) {
        if (sValorAnterior == 'S' && sValorNuevo == 'N') listAvisos.add('aviso');
      },
      iAnchoCaracteres : 20,
      listOpciones     : <String>['Sí', 'No'],
      listValores      : <String>['S', 'N'],
      oTipo            : EnumTipoCampoAbm.lista,
      sClave           : 'facturaElectronica',
      sEtiqueta        : 'Factura electrónica',
      sValorDefecto    : 'S',
    ),
    ClaseCampoAbm(
      funcActualizarEstado : (Map<String, String> mapValores) => (mapValores['facturaElectronica'] ?? '') != 'S',
      iAnchoCaracteres     : 20,
      listOpciones         : <String>['Sí', 'No'],
      listValores          : <String>['S', 'N'],
      oTipo                : EnumTipoCampoAbm.lista,
      sClave               : 'enviarMarangatu',
      sEtiqueta            : 'Enviar a Marangatú',
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 20,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : 'sNombre',
      sEtiqueta        : 'Nombre',
    ),
  ];
}


/// Registro de cuenta para las pruebas (con o sin sucursal elegida).
Map<String, dynamic> funcRegistroCuenta({
  String sSucursal         = '1',
  String sSucursalEtiqueta = '001 - CASA CENTRAL',
}) {
  return <String, dynamic>{
    'altNumeroCuenta'  : '',
    'ejercicio'        : '2026',
    'priFecha'         : '',
    'priNombre'        : 'ACTIVO',
    'priNumeroCuenta'  : '1',
    'sucursal'         : sSucursal,
    'sucursalEtiqueta' : sSucursalEtiqueta,
  };
}


/// Monta el formulario ABM de prueba con el mismo patrón que cuentas.dart.
Future<void> funcMontarFormularioCuentas(
  WidgetTester tester, {
  required List<Map<String, dynamic>> listRegistros,
  List<ClaseCampoAbm>? listCampos,
}) async {
  await funcMontarPrueba(tester, (ClasePreferencias oPreferencias) => ClaseFormularioAbm(
    funcActualizarCampos : funcResolverEtiquetaSucursal,
    funcSiguienteFoco    : (String sClave, Map<String, String> mapValores) => (sClave == 'sucursal') ? 'priNumeroCuenta' : null,
    listCampos           : listCampos ?? funcCrearCamposCuentas(),
    listRegistros        : listRegistros,
    oPreferencias        : oPreferencias,
    sTitulo              : 'Plan de Cuentas',
  ));
}


/// Campos de la cabecera del formulario de prueba de cabecera y detalles (con o sin pestañas, como Compras y Asientos respectivamente).
List<ClaseCampoAbm> funcCrearCamposCabecera({bool bConGrupos = true}) {
  return <ClaseCampoAbm>[
    ClaseCampoAbm(
      iAnchoCaracteres : 4,
      oTipo            : EnumTipoCampoAbm.numero,
      sClave           : 'cabEjercicio',
      sEtiqueta        : 'Ejercicio',
      sGrupo           : bConGrupos ? 'genGeneral' : null,
      sValorDefecto    : '2026',
    ),
    ClaseCampoAbm(
      bSiempreDeshabilitado : bConGrupos,
      iAnchoCaracteres      : 20,
      oTipo                 : EnumTipoCampoAbm.texto,
      sClave                : 'cabProveedor',
      sEtiqueta             : 'Proveedor',
      sGrupo                : bConGrupos ? 'genGeneral' : null,
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 10,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : 'cabOtro',
      sEtiqueta        : 'Otro dato',
      sGrupo           : bConGrupos ? 'genDetalles' : null,
    ),
  ];
}


/// Columnas de la grilla de detalles del formulario de prueba (dos columnas de texto para poder seguir el orden del foco).
List<ClaseCampoAbm> funcCrearCamposDetalle() {
  return <ClaseCampoAbm>[
    ClaseCampoAbm(
      bColumnaExpansible : true,
      iAnchoCaracteres   : 30,
      oTipo              : EnumTipoCampoAbm.texto,
      sClave             : 'detConcepto',
      sEtiqueta          : 'Concepto',
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 15,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : 'detDetalle',
      sEtiqueta        : 'Detalle',
    ),
  ];
}


/// Columnas de la grilla de detalles con una columna de lista en el medio (texto, lista, texto) para probar el teclado de la celda de lista.
List<ClaseCampoAbm> funcCrearCamposDetalleLista() {
  return <ClaseCampoAbm>[
    ClaseCampoAbm(
      bColumnaExpansible : true,
      iAnchoCaracteres   : 24,
      oTipo              : EnumTipoCampoAbm.texto,
      sClave             : 'detConcepto',
      sEtiqueta          : 'Concepto',
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 10,
      listOpciones     : <String>['Sí', 'No'],
      listValores      : <String>['S', 'N'],
      oTipo            : EnumTipoCampoAbm.lista,
      sClave           : 'detGraba',
      sEtiqueta        : 'Graba',
    ),
    ClaseCampoAbm(
      iAnchoCaracteres : 15,
      oTipo            : EnumTipoCampoAbm.texto,
      sClave           : 'detDetalle',
      sEtiqueta        : 'Detalle',
    ),
  ];
}


void main() {

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('ClaseFormularioAbm (mismo patrón que cuentas.dart)', () {

    testWidgets('Agregar enfoca el primer campo habilitado y ENTER avanza igual que TAB', (WidgetTester tester) async {
      await funcMontarFormularioCuentas(tester, listRegistros: <Map<String, dynamic>>[]);
      await funcTocarBoton(tester, 'abmAgregar');
      expect(funcClaveCampoConFoco(), 'ejercicio');
      // ENTER en Ejercicio (número) → Sucursal (asistido, con la etiqueta que resolvió el auto-cálculo).
      await funcEnterCampo(tester);
      expect(funcClaveCampoConFoco(), 'sucursal');
      // ENTER en Sucursal con valor elegido → primer campo habilitado de la pestaña Principal (saltea Nivel, deshabilitado).
      await funcTecla(tester, LogicalKeyboardKey.enter);
      expect(funcClaveCampoConFoco(), 'priNumeroCuenta');
      // TAB también va al campo siguiente; ENTER en la fecha avanza igual (el icono del calendario queda fuera del orden de foco).
      await funcTecla(tester, LogicalKeyboardKey.tab);
      expect(funcClaveCampoConFoco(), 'priFecha');
      await funcEnterCampo(tester);
      expect(funcClaveCampoConFoco(), 'priNombre');
    });

    testWidgets('Agregar saltea los campos deshabilitados del principio', (WidgetTester tester) async {
      await funcMontarFormularioCuentas(
        tester,
        listCampos    : funcCrearCamposCuentas(bEjercicioDeshabilitado: true),
        listRegistros : <Map<String, dynamic>>[],
      );
      await funcTocarBoton(tester, 'abmAgregar');
      expect(funcClaveCampoConFoco(), 'sucursal');
    });

    testWidgets('Agregar muestra la pestaña del primer campo habilitado y le da el foco', (WidgetTester tester) async {
      await funcMontarFormularioCuentas(
        tester,
        listCampos    : funcCrearCamposCuentas(bComunesDeshabilitados: true),
        listRegistros : <Map<String, dynamic>>[],
      );
      // Dejar visible la segunda pestaña antes de entrar en edición.
      await tester.tap(find.text(ClaseIdiomas.getTexto('planAlternativo', sIdioma)));
      await tester.pumpAndSettle();
      expect(funcCamposConClave('altNumeroCuenta'), findsOneWidget);
      await funcTocarBoton(tester, 'abmAgregar');
      // El primer campo habilitado vive en la pestaña Principal: se muestra esa pestaña y el foco va a su primer campo habilitado (Nivel está deshabilitado).
      expect(funcClaveCampoConFoco(), 'priNumeroCuenta');
      expect(funcCamposConClave('priNumeroCuenta'), findsOneWidget);
      expect(funcCamposConClave('altNumeroCuenta'), findsNothing);
    });

    testWidgets('Modificar: ENTER en Sucursal con valor va al primer campo de la primera pestaña', (WidgetTester tester) async {
      await funcMontarFormularioCuentas(tester, listRegistros: <Map<String, dynamic>>[funcRegistroCuenta()]);
      await funcTocarBoton(tester, 'abmModificar');
      expect(funcClaveCampoConFoco(), 'ejercicio');
      await funcEnterCampo(tester);
      expect(funcClaveCampoConFoco(), 'sucursal');
      await funcTecla(tester, LogicalKeyboardKey.enter);
      expect(funcClaveCampoConFoco(), 'priNumeroCuenta');
    });


    testWidgets('Modificar: TAB en Sucursal con valor va al primer campo de la primera pestaña', (WidgetTester tester) async {
      await funcMontarFormularioCuentas(tester, listRegistros: <Map<String, dynamic>>[funcRegistroCuenta()]);
      await funcTocarBoton(tester, 'abmModificar');
      await funcEnterCampo(tester);
      expect(funcClaveCampoConFoco(), 'sucursal');
      await funcTecla(tester, LogicalKeyboardKey.tab);
      expect(funcClaveCampoConFoco(), 'priNumeroCuenta');
    });

    testWidgets('Modificar: ENTER en Sucursal vacía abre la búsqueda asistida y al elegir va al primer campo de la pestaña', (WidgetTester tester) async {
      await funcMontarFormularioCuentas(
        tester,
        listRegistros: <Map<String, dynamic>>[funcRegistroCuenta(sSucursal: '', sSucursalEtiqueta: '')],
      );
      await funcTocarBoton(tester, 'abmModificar');
      await funcEnterCampo(tester);
      expect(funcClaveCampoConFoco(), 'sucursal');
      await funcTecla(tester, LogicalKeyboardKey.enter);
      expect(find.text('001 - CASA CENTRAL'), findsOneWidget);
      await tester.tap(find.text('001 - CASA CENTRAL'));
      await tester.pumpAndSettle();
      expect(funcClaveCampoConFoco(), 'priNumeroCuenta');
      expect(find.text('001 - CASA CENTRAL'), findsOneWidget);
    });

    testWidgets('En macOS/web la acción "done" del navegador no le quita el foco al campo asistido', (WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      try {
        await funcMontarFormularioCuentas(tester, listRegistros: <Map<String, dynamic>>[funcRegistroCuenta()]);
        await funcTocarBoton(tester, 'abmModificar');
        await funcEnterCampo(tester);
        expect(funcClaveCampoConFoco(), 'sucursal');
        // El navegador manda la acción "done" al presionar ENTER en un campo de solo lectura: el campo conserva el foco (no se desenfoca).
        await funcEnterCampo(tester);
        expect(funcClaveCampoConFoco(), 'sucursal');
        // El ENTER físico del teclado (atajo del campo asistido) avanza al campo siguiente.
        await funcTecla(tester, LogicalKeyboardKey.enter);
        expect(funcClaveCampoConFoco(), 'priNumeroCuenta');
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  });

  group('ClaseFormularioCabeceraDetalle (Compras, Ventas, Retenciones y Asientos)', () {

    testWidgets('Agregar muestra la primera pestaña y enfoca su primer campo habilitado', (WidgetTester tester) async {
      await funcMontarPrueba(tester, (ClasePreferencias oPreferencias) => ClaseFormularioCabeceraDetalle(
        listCamposCabecera : funcCrearCamposCabecera(),
        listCamposDetalle  : funcCrearCamposDetalle(),
        listRegistros      : <Map<String, dynamic>>[],
        oPreferencias      : oPreferencias,
        sGrupoConDetalles  : 'genDetalles',
        sTitulo            : 'Compras',
      ));
      // Dejar visible la segunda pestaña antes de entrar en edición.
      await tester.tap(find.text(ClaseIdiomas.getTexto('genDetalles', sIdioma)));
      await tester.pumpAndSettle();
      expect(funcCamposConClave('cabOtro'), findsOneWidget);
      await funcTocarBoton(tester, 'abmAgregar');
      expect(funcClaveCampoConFoco(), 'cabEjercicio');
      expect(funcCamposConClave('cabEjercicio'), findsOneWidget);
      expect(funcCamposConClave('cabOtro'), findsNothing);
    });

    testWidgets('ENTER en una celda de la grilla de detalles avanza al campo siguiente igual que TAB', (WidgetTester tester) async {
      await funcMontarPrueba(tester, (ClasePreferencias oPreferencias) => ClaseFormularioCabeceraDetalle(
        listCamposCabecera : funcCrearCamposCabecera(bConGrupos: false),
        listCamposDetalle  : funcCrearCamposDetalle(),
        listRegistros      : <Map<String, dynamic>>[],
        oPreferencias      : oPreferencias,
        sTitulo            : 'Asientos',
      ));
      await funcTocarBoton(tester, 'abmAgregar');
      expect(funcClaveCampoConFoco(), 'cabEjercicio');
      // Foco en la primera celda editable de la fila de detalle (Concepto) y ENTER → Detalle.
      await tester.tap(find.byType(ClaseCeldaTexto).first);
      await tester.pumpAndSettle();
      expect(funcClaveCeldaConFoco(), 'detConcepto');
      await funcEnterCampo(tester);
      expect(funcClaveCeldaConFoco(), 'detDetalle');
    });
  });

  group('Teclado de los combos (reglas 26 de 00_03_02_ABMs y 35 de 00_03_01_ABMs)', () {

    testWidgets('ENTER avanza igual que TAB, la letra elige sin mover el foco y la flecha abajo despliega la lista', (WidgetTester tester) async {
      await funcMontarFormularioCuentas(tester, listCampos: funcCrearCamposLista(), listRegistros: <Map<String, dynamic>>[]);
      await funcTocarBoton(tester, 'abmAgregar');
      expect(funcClaveCampoConFoco(), 'selGraba');
      expect(funcValorCombo(tester, 'selGraba'), isNull);
      // Letra: elige la opción que empieza con esa letra y la muestra en el campo, sin abrir la lista y SIN mover el foco (se pueden pulsar varias letras seguidas).
      await funcLetra(tester, 's');
      expect(funcValorCombo(tester, 'selGraba'), 'S');
      expect(funcClaveCampoConFoco(), 'selGraba');
      expect(funcListaDesplegada(tester), isFalse);
      await funcLetra(tester, 'n');
      expect(funcValorCombo(tester, 'selGraba'), 'N');
      expect(funcClaveCampoConFoco(), 'selGraba');
      await funcLetra(tester, 's');
      expect(funcValorCombo(tester, 'selGraba'), 'S');
      expect(funcClaveCampoConFoco(), 'selGraba');
      // ENTER: avanza al campo siguiente igual que TAB (regla 26) y no abre la lista.
      await funcTecla(tester, LogicalKeyboardKey.enter);
      expect(funcClaveCampoConFoco(), 'sNombre');
      expect(funcListaDesplegada(tester), isFalse);
      expect(funcValorCombo(tester, 'selGraba'), 'S');
      // SHIFT+TAB vuelve al combo: la flecha abajo despliega la lista (igual que un clic) y ESC la cierra sin mover el foco.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await funcTecla(tester, LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(funcClaveCampoConFoco(), 'selGraba');
      expect(funcListaDesplegada(tester), isFalse);
      await funcTecla(tester, LogicalKeyboardKey.arrowDown);
      expect(funcListaDesplegada(tester), isTrue);
      await funcTecla(tester, LogicalKeyboardKey.escape);
      expect(funcListaDesplegada(tester), isFalse);
      expect(funcClaveCampoConFoco(), 'selGraba');
    });

    testWidgets('Celda de lista de la grilla de detalles: la letra elige sin mover el foco y ENTER avanza como TAB', (WidgetTester tester) async {
      await funcMontarPrueba(tester, (ClasePreferencias oPreferencias) => ClaseFormularioCabeceraDetalle(
        listCamposCabecera : funcCrearCamposCabecera(bConGrupos: false),
        listCamposDetalle  : funcCrearCamposDetalleLista(),
        listRegistros      : <Map<String, dynamic>>[],
        oPreferencias      : oPreferencias,
        sTitulo            : 'Asientos',
      ));
      await funcTocarBoton(tester, 'abmAgregar');
      expect(funcClaveCampoConFoco(), 'cabEjercicio');
      // Foco en la celda Concepto y TAB hasta la celda de lista (Graba): la letra elige la opción sin abrir la lista y sin mover el foco.
      await tester.tap(find.byType(ClaseCeldaTexto).first);
      await tester.pumpAndSettle();
      expect(funcClaveCeldaConFoco(), 'detConcepto');
      await funcTecla(tester, LogicalKeyboardKey.tab);
      expect(funcClaveCeldaConFoco(), 'detGraba');
      expect(funcValorComboCelda(tester, 'detGraba'), isNull);
      await funcLetra(tester, 'n');
      expect(funcValorComboCelda(tester, 'detGraba'), 'N');
      expect(funcClaveCeldaConFoco(), 'detGraba');
      expect(funcListaDesplegada(tester), isFalse);
      await funcLetra(tester, 's');
      expect(funcValorComboCelda(tester, 'detGraba'), 'S');
      expect(funcClaveCeldaConFoco(), 'detGraba');
      // ENTER: avanza a la celda siguiente igual que TAB y no abre la lista.
      await funcTecla(tester, LogicalKeyboardKey.enter);
      expect(funcClaveCeldaConFoco(), 'detDetalle');
      expect(funcListaDesplegada(tester), isFalse);
    });

    testWidgets('funcAlElegirLista avisa solo cuando la opción la elige el usuario (Sí → No) y funcActualizarEstado habilita el campo', (WidgetTester tester) async {
      final List<String> listAvisos = <String>[];
      await funcMontarFormularioCuentas(tester, listCampos: funcCrearCamposAvisoLista(listAvisos), listRegistros: <Map<String, dynamic>>[]);
      await funcTocarBoton(tester, 'abmAgregar');
      expect(funcClaveCampoConFoco(), 'facturaElectronica');
      expect(funcValorCombo(tester, 'facturaElectronica'), 'S');
      expect(funcValorCombo(tester, 'enviarMarangatu'), isNull);
      // Con Factura electrónica = Sí, Enviar a Marangatú está deshabilitado y abrir el formulario no avisó nada (solo avisa la elección del usuario).
      expect(funcCampoHabilitado(tester, 'enviarMarangatu'), isFalse);
      expect(listAvisos, isEmpty);
      // El usuario elige No con la letra: avisa, el campo queda habilitado (conserva su valor vacío) y el foco sigue en el combo.
      await funcLetra(tester, 'n');
      expect(funcValorCombo(tester, 'facturaElectronica'), 'N');
      expect(listAvisos, hasLength(1));
      expect(funcCampoHabilitado(tester, 'enviarMarangatu'), isTrue);
      expect(funcClaveCampoConFoco(), 'facturaElectronica');
      expect(funcListaDesplegada(tester), isFalse);
      // Volver a Sí (No → Sí) no avisa y el campo se deshabilita otra vez (la lógica fuerza el No: acá solo se mira el estado habilitado).
      await funcLetra(tester, 's');
      expect(funcValorCombo(tester, 'facturaElectronica'), 'S');
      expect(listAvisos, hasLength(1));
      expect(funcCampoHabilitado(tester, 'enviarMarangatu'), isFalse);
      // Elegir del menú desplegado con ENTER también entra por _elegirDeLista: con el foco en el combo, la flecha abajo abre la lista (el resaltado está en la opción
      // elegida, No) y ENTER la elige sin cambiar el valor (No → No no avisa) y recién ahí el foco avanza al campo siguiente.
      await funcLetra(tester, 'n');
      expect(listAvisos, hasLength(2));
      await funcTecla(tester, LogicalKeyboardKey.arrowDown);
      expect(funcListaDesplegada(tester), isTrue);
      await funcTecla(tester, LogicalKeyboardKey.enter);
      expect(funcValorCombo(tester, 'facturaElectronica'), 'N');
      expect(listAvisos, hasLength(2));
      expect(funcClaveCampoConFoco(), 'enviarMarangatu');
      expect(funcCampoHabilitado(tester, 'enviarMarangatu'), isTrue);
    });
  });

}
