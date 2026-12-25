# Contexto Actual del Proyecto — VS_CONTA (Front-end Flutter)

## 1. Resumen del Sistema
- **Nombre:** VS_CONTA (Contabilidad multi-país, multi-moneda, multi-sucursal, multi-usuario y multi-idioma: Español / Francés).
- **Plataformas:** Principalmente Web (desplegado en VPS Ubuntu 22.04 + Nginx bajo `/vs_conta/`), además de Windows Desktop (táctil) y Android.
- **Backend / Base de Datos:** API REST en Dart (`/opt/apis` en VPS, puerto 8080) conectada a **Firebird 2.5.9** multi-tenant físico (`seguridad.fdb` + bases contables por empresa).
- **Autenticación y Sesión:** Login con 3 datos (`tenant`, `username`, `password`) vía `AuthService` (`Dio` + `FlutterSecureStorage` con JWT y refresh automático en 401). Cada request contable envía el header `X-BaseDatos` leído desde `ClaseSesion.getBaseDatos()`.

## 2. Estructura Actual de `lib/`
- `lib/main.dart`: Punto de entrada, `ProviderScope`, carga de preferencias/países, observador de rutas (`oObservadorRutas`), supresión del menú contextual del navegador en Web y `TextScaler.noScaling`.
- `lib/rutas/`: `rutas.dart` (`ClaseRutas`) y `generador_rutas.dart` (`funcGenerarRuta`).
- `lib/generales/`:
  - `config/app_config.dart`: URL base de la API (`--dart-define=API_BASE_URL` o producción `https://vanguardiasystems.net`).
  - `servicios/`: `auth_service.dart` (login, refresh, logout) y `conta_service.dart` (CRUD HTTP hacia `/api/conta/*`).
  - `modelos/`: `campo_abm.dart` (`ClaseCampoAbm`, `EnumTipoCampoAbm`, `EnumAlineacion`, cálculo de anchos reales con `TextPainter`), `documentos.dart`, `opcion_menu.dart`, `permisos.dart`, `sesion.dart`, `sesion_notifier.dart`.
  - `inicio/`: `login.dart`, `pantalla_principal.dart` (drawer automático), `menu_lateral.dart` (filtrado por país y scrollbar visible).
  - `idiomas/`: `idiomas.dart` + módulos separados (`idiomas_general`, `idiomas_interfaz`, `idiomas_validaciones`, `idiomas_catalogos`, `idiomas_empresa`, `idiomas_configuracion`, `idiomas_sucursales`, `idiomas_clientes`, `idiomas_proveedores`, `idiomas_timbrados`, `idiomas_cuentas`, `idiomas_asientos`, `idiomas_compras`, `idiomas_ventas`).
  - `temas/`: `colores.dart`, `espacios.dart`, `estilos_textos.dart`, `layout.dart`, `radios.dart`, `temas.dart`.
  - `utilitarios/`: `formatos.dart` (`ClaseFechas`, parseo/formateo estricto de fechas, horas y números), `menu_navegador_web.dart` / `movil.dart`.
  - `validaciones/`: `cap_validar.dart` (en memoria: RUC módulo 11, cuentas, fechas, importes, timbrados) y `can_validar.dart` (stubs async para BD).
  - `varios/`: `listas.dart`, `paises.dart`, `pantalla_proximamente.dart`, `timbrados_comun.dart`.
  - `widgets/`: `abm_comun.dart`, `campo_formulario.dart`, `controles_preferencias.dart`, `detalle_validar.dart`, `dialogo_buscar_asistido.dart`, `formulario_abm.dart`, `formulario_cabecera_detalle.dart`, `grilla_detalles.dart`, `ventana_configuracion.dart`, `ventana_mensaje.dart`.
- `lib/opciones/`:
  - `tablas/` (datos maestros): `empresa.dart`, `configuracion.dart`, `sucursales.dart`, `clientes.dart`, `proveedores.dart`, `timbrados_propios.dart`, `timbrados_proveedores.dart`, `cuentas_asignadas.dart`.
  - `archivos/` (movimientos y plan): `cuentas.dart` (Plan de Cuentas), `asientos.dart`, `compras.dart` (+ `_campos`, `_logica`, `_datos`), `ventas.dart` (+ `_campos`, `_logica`, `_datos`), y pendientes `retenciones_*.dart`.

## 3. Reglas de Negocio Clave Ya Implementadas
- **Cuentas contables:** Formato `99.99.99.99.99` (hasta 5 grupos). Subcuenta de 5 dígitos (`00001`..`99999`) con `bCompletarCeros: true`. Árbol Principal y Árbol Alternativo independientes. Solo cuentas no asentables (`asentable = 'N'`) pueden tener hijas.
- **Ejercicio contable:** Numérico de 4 dígitos con máscara `'9.999'` (rango `2020`..año actual).
- **Importes y fechas:** Máscara `'999.999.999.999'` (máximo 12 enteros, 2 decimales). Fechas en formato `dd/mm/aaaa` y horas en `hh:mm`.
- **Compras y Ventas:** Tres pestañas (`Generales`, `Detalles` con grilla editable + importes, `Resolución 90/2021` con los importes reflejados deshabilitados para Marangatú; en Compras el Total del comprobante y los tres importes espejo (gravado 10%, gravado 5% y exento) se recalculan siempre a partir de los importes escritos en `Detalles`). Partida doble obligatoria (`Suma Debe == Suma Haber`).
- **Búsqueda asistida:** Campos con `funcBuscarAsistida` y `sClaveEtiqueta` abren `DialogoBuscarAsistido` con Enter, guardan el ID interno en `sClave` y muestran la etiqueta legible en `sClaveEtiqueta` (tanto en el formulario como en la grilla lateral).
- **Grilla lateral (texto visible):** las celdas muestran lo mismo que el control: la etiqueta del asistido (`sClaveEtiqueta`) o la opción de la lista/casillas (`ClaseCampoAbm.getTextoValor()`: `listValores` → `listOpciones`, ej. `S` → «Sí», el ID del tipo de documento → «R.U.C.»); el mismo texto lo usan el menú contextual (Copiar valor / Copiar fila), el orden por columna y la búsqueda de la grilla (`ClaseGrillaAbmRegistros._getTextoValor`, regla 28 de `00_03_02_ABMs`).

## 4. Estado Actual y Próximos Frentes
1. **Completado y conectado al backend real:** Login/Auth, Empresa, Configuración, Sucursales, Clientes, Proveedores, Timbrados Propios, Timbrados Proveedores, y Plan de Cuentas (en fase final de pulido).
2. **Con UI en datos de prueba (pendiente conectar a endpoints reales):** Cuentas Asignadas, Asientos, Compras, Ventas.
3. **Pendientes de desarrollo:** Retenciones a Clientes y Proveedores, Procesos (Marangatú `.zip`, Cierre Anual, Reapertura, Reorganizar), Informes (con `data_table_2`), Usuarios y Bases de Datos.
