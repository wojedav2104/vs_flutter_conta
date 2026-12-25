# VS_CONTA — Contexto para retomar la sesión (20-dic-2026)

Documento de traspaso. Lo escribió el asistente al cierre de la sesión del 20-dic-2026 (madrugada) a pedido del usuario, para retomar el trabajo desde el punto exacto en que quedó sin depender del historial de Cline.

**Estado del repositorio al cerrar esta sesión:** NO se editó ningún archivo de código. Todo el trabajo de la sesión fue lectura, análisis y plan (modo Plan). El único archivo nuevo es este.

## 0. Cómo retomar (orden sugerido)

1. Leer `Documentación/CLAUDE.md` y `AGENTS.md` (raíz): reglas de trabajo, nomenclatura y UI/UX.
2. Leer este archivo: las secciones 3 a 6 son el punto exacto donde quedamos.
3. Confirmar con el usuario los puntos **P1–P5** (sección 6) y pasar a modo Act.
4. Aplicar el plan de la sección 5 y verificar con `flutter analyze` (gate del proyecto: 0 errores/warnings; los ~7 info preexistentes no se tocan).

## 1. Índice

- 2. Visión general del proyecto y del código (lo verificado en esta sesión).
- 3. Cuentas Asignadas: qué existe hoy y qué dice la spec 01_08.
- 4. Decisiones tomadas por el usuario el 20-dic-2026 (puntos 2.x y D1–D5).
- 5. Plan acordado, pendiente de aplicar (archivos, bosquejo de código, contrato de API).
- 6. Puntos para confirmar antes de aplicar (P1–P5).
- 7. Pendientes generales del proyecto (fuera de Cuentas Asignadas).
- 8. Comandos, verificación y lecciones aprendidas de la sesión.
- 9. Archivos leídos y líneas citadas (mapa de referencias).

## 2. Visión general del proyecto y del código (verificado en esta sesión)

- Flutter (web + escritorio). Contabilidad multi-país, multi-moneda, multi-sucursal, multi-usuario y multi-idioma (español / francés). Estado: Riverpod (`flutter_riverpod ^2.6.1`, sin codegen). HTTP con `Dio`; tokens con `FlutterSecureStorage`. El backend (API REST en Dart + Firebird 2.5.9) está fuera de este repositorio.
- Reglas del proyecto en `Documentación/00_*` (calidad, nomenclatura, UI/UX, specs ABM) y specs por tabla (`01_*`, `02_0X_*`). Ante conflicto entre specs y código, ganan las specs.

### 2.1 `ContaService` (`lib/generales/servicios/conta_service.dart`)

- `_oDio` con `_opcionesConAuth()` (headers `Authorization: Bearer` y `X-BaseDatos` desde `ClaseSesion.getBaseDatos()`).
- Listados: `Future<List<Map<String, dynamic>>>`, ante `DioException` devuelven lista vacía (sin mensaje).
- Grabar/borrar: `Future<String?>`, `null` = OK, si no el texto de `_mensajeError(oError)` (líneas 262-265) para mostrar al usuario.
- **Bloque patrón a imitar — Timbrados Proveedores (líneas 203-224):** `listarTimbradosProveedores()` GET `/conta/timbrados-proveedores`; `grabarTimbradoProveedor(Map<String, dynamic>)` POST `/conta/timbrados-proveedores`; `borrarTimbradoProveedor(int iServidor, int iIdentificador)` DELETE `/conta/timbrados-proveedores/$iServidor/$iIdentificador`.
- **Plan de Cuentas (líneas 228-250):** `listarCuentas({required int ejercicio, required int sucursal})` GET `/conta/cuentas?ejercicio=$ejercicio&sucursal=$sucursal`; `grabarCuenta(Map<String, dynamic>)` POST `/conta/cuentas`; `borrarCuenta(int iServidor, int iIdentificador)` DELETE `/conta/cuentas/$iServidor/$iIdentificador`.
- **NO existen** endpoints de Cuentas Asignadas: hay que agregarlos en el servicio y en el backend.

### 2.2 Patrón de ABM asíncrono (modelos: `lib/opciones/archivos/cuentas.dart`, `lib/opciones/tablas/timbrados_proveedores.dart`)

- Campos de la pantalla: `List<ClaseCampoAbm> listCampos`; datos: `List<Map<String, dynamic>> listRegistros` (no `late final` si se cargan por API).
- `initState` → `_initializeAsync()`: precargar cachés (sucursales, etc.), `listCampos = crearCampos()`, cargar registros de la API, `setState(() => _bCargado = true)`. `build` devuelve spinner mientras `!_bCargado`.
- Conversión API → registro: `_xDesdeApi(Map<String, dynamic>)` arma el mapa con `'servidor'`, `'identificador'` y los campos del formulario como texto (los ID como `''` si son `0`).
- `ClaseFormularioAbm` (`lib/generales/widgets/formulario_abm.dart`):
  - `funcActualizarCampos`: `Map<String, String>? Function(Map<String, String> mapValores)` (null o mapa vacío = sin cambios). Se llama al pulsar Agregar y al cambiar cualquier campo (`_alCambiarCampo`), **no** al seleccionar un registro de la grilla (`seleccionar()`, líneas 304-310, solo copia `mapValores`).
  - Orden de grabación: (1) obligatorios / longitudes / `funcValidarCampo` por campo; (2) `funcValidarRegistro(Map<String, dynamic> oRegistro)` (validaciones cruzadas del registro completo); (3) `funcGrabar`.
  - Antes de `funcGrabar`, inyecta `mapValores['_pk_servidor']` y `mapValores['_pk_identificador']` desde `widget.listRegistros[iRegistro]` (líneas 259-267).
  - `sFocoInicial`: `sClave` del campo que recibe el foco al abrir; `sTitulo`: título de la ventana.
  - `funcBorrar`: `Future<String?> Function(Map<String, dynamic> oRegistro)`; si devuelve `null` recarga la lista (llama `funcCargarRegistros`), si hay error lo muestra.
  - Patrón `grabar` (timbrados): `oDatos['identificador'] = (mapValores['_pk_identificador'] as int?) ?? 0;` y tras éxito `_cargarX()`.

### 2.3 Búsqueda asistida (campos con ID + etiqueta)

- `ClaseCampoAbm` (`lib/generales/modelos/campo_abm.dart`): `funcBuscarAsistida` (línea 112) es hoy `Future<List<Map<String, String>>?> Function()?` — **sin parámetros**; `sClaveEtiqueta` en el **modelo** es la clave del mapa de valores donde se guarda la etiqueta visible (ej. `'cajaEtiqueta'`), no una clave de idioma; `sTituloBuscar` es el título del diálogo.
- `campo_formulario.dart`: `_construirAsistido` (líneas 656-696) usa `widget.oCampo.sClaveEtiqueta ?? '${widget.oCampo.sClave}_etiqueta'`, dibuja la etiqueta como texto no editable y sólo abre el diálogo si la etiqueta está **vacía** (para cambiar hay que borrar con la X, `_construirBotonBorrarAsistido`, líneas 698-720, que limpia ID y etiqueta). Al elegir: `funcAlCambiarCampoConClave(sClave, id, sEtiqueta)` escribe ambos en `mapValores` y llama `funcActualizarCampos`.
- Usos actuales de `funcBuscarAsistida` (8, todos a actualizar si cambia la firma): `lib/opciones/archivos/cuentas.dart` (`_buscarSucursales`), `lib/opciones/tablas/clientes.dart` (`_buscarLocalidades`), `lib/opciones/tablas/configuracion.dart`, `lib/opciones/tablas/empresa.dart` (2), `lib/opciones/tablas/proveedores.dart`, `lib/opciones/tablas/sucursales.dart`, `lib/opciones/tablas/timbrados_proveedores.dart` (`_buscarProveedores`, línea 164).
- Modelo oficial de `ejercicio` (`lib/opciones/archivos/cuentas.dart:436-458`): `bObligatorio: true`, `funcValidarCampo` con `ClaseCapValidar.validarEjercicio`, `oAlineacion: EnumAlineacion.centro`, `EnumTipoCampoAbm.numero`, `sMascara: '9.999'`, `sValorDefecto` = año.
- Modelo oficial de sucursal asistida (`cuentas.dart`): `sClave: 'sucursal'`, `sClaveEtiqueta: 'sucursalEtiqueta'`, `sTituloBuscar`, `funcBuscarAsistida: _buscarSucursales`; `_actualizarCampos` completa `sucursalEtiqueta` desde `_lstSucursalesCache` buscando por `identificador`.

### 2.4 Grilla lateral y campos

- `lib/generales/widgets/abm_comun.dart:694-698`: la grilla muestra sólo los **primeros 3** campos con `bEnGrilla: true` (`.take(3)`), en columnas `Expanded` dentro de 500 px (`ClaseGenLayout.dAnchoGrillaRegistros`). La celda muestra el valor de `sClaveEtiqueta` si el campo lo declara (línea 873).
- `ClaseCampoAbm.bEnGrilla` es `true` por defecto (línea 23) → todo campo que no deba salir en la grilla necesita `bEnGrilla: false`.

### 2.5 Validaciones y varios (verificado)

- `lib/generales/validaciones/cap_validar.dart`: `validarEjercicio` (líneas 376-389, rango `ClaseFechas.iAnoMinimo` = 2020 .. `ClaseFechas.getAnoMaximo()` = año actual), `validarFormatoCuenta` (vacío → `null`; luego exige `esFormatoCuenta`), `esFormatoCuenta` = `^(?:\d{2}| ?\d)(?:\.\d{2}){0,4}$` (hasta **5** grupos), `contarGruposCuenta`, `validarCuentaSuperior`.
- **Inconsistencia detectada:** el mensaje `validFormatoCuenta` en `lib/generales/idiomas/idiomas_validaciones.dart:15` (es) y `:52` (fr) dice todavía **"9.99.99.99"** (ver P5). Es el único lugar con ese texto desactualizado.
- `lib/generales/varios/listas.dart:8-14`: `ClaseSiNo.si = 'S'`, `ClaseSiNo.no = 'N'`.
- Números con máscara: en `mapValores` el valor es plano (`'2026'`); se formatea (`'2.026'`) sólo en pantalla y al salir del foco (`campo_formulario.dart`, `_mostrarNumeroFormateado`, líneas 221-243). `bCompletarCeros` rellena con ceros al perder foco: **no usarlo** para cuentas (son IDs).
- `ClaseFormularioAbm` `initState` / `didUpdateWidget` (líneas 102-123): si cambia `listRegistros` (no idéntico) y no hay edición en curso, selecciona el registro 0.
- Idiomas: un archivo `idiomas_<modulo>.dart` por pantalla con `mapEs` y `mapFr` en orden alfabético y paridad exacta; `ClaseIdiomas.getTexto(clave, sIdioma)` devuelve la clave si falta. Cuentas Asignadas usa `lib/generales/idiomas/idiomas_cuentas.dart` (compartido con Plan de Cuentas: prefijo `cta`).
- Ruta/menú de Cuentas Asignadas ya funcionan: `lib/rutas/rutas.dart:15`, `lib/rutas/generador_rutas.dart:85-88`, `lib/generales/inicio/menu_lateral.dart:64`, `lib/generales/idiomas/idiomas_interfaz.dart:15` y `:96` (clave `menuCuentasAsignadas`).

## 3. Cuentas Asignadas: qué existe hoy y qué dice la spec 01_08

### 3.1 Estado actual de `lib/opciones/tablas/cuentas_asignadas.dart` (167 líneas)

- **Datos de prueba**: `late final` `listCampos` / `listRegistros` inicializados en `initState` con `crearCampos()` y `crearRegistrosPrueba()` (2 registros con números escritos a mano). No usa `ContaService` ni `AuthService`; no hay `_bCargado`, ni `grabar`, ni `borrar`, ni `funcActualizarCampos`, ni `funcValidarRegistro`, ni `sFocoInicial`. `ClaseFormularioAbm` se instancia sólo con `listCampos`, `listRegistros`, `oPreferencias`, `sTitulo`.
- Ejercicio: correcto (`bObligatorio`, `validarEjercicio`, `iAnchoCaracteres: 4`, `EnumTipoCampoAbm.numero`, `sMascara: '9.999'`, `sValorDefecto` = año actual). Falta `oAlineacion: EnumAlineacion.centro` (opcional).
- Sucursal: **texto libre** (44), sin `sClaveEtiqueta` ni búsqueda asistida → debe pasar a ID + etiqueta.
- Las 16 cuentas: texto plano con `validarFormatoCuenta` (correcto como texto, pero la decisión es reemplazarlo por búsqueda asistida contra el Plan). Orden en pantalla: `caja`, `ivaCredito10`, `ivaCredito5`, `ivaDebito10`, `ivaDebito5`, `mercaderiasExentas`, `mercaderiasGravadas10`, `mercaderiasGravadas5`, `ventasExentas`, `ventasGravadas10`, `ventasGravadas5`, `debeVentaContado`, `debeVentaCredito`, `haberCompraContado`, `haberCompraCredito`, `resultadosEjercicio`. Todas con `iAnchoCaracteres: 58`, sin `bEnGrilla: false` (→ hoy salen las 3 primeras en la grilla: Ejercicio, Sucursal, Caja).
- `crearCampoCuenta(String sClave, String sClaveEtiqueta, String sClaveHint)` (línea 59): ver la explicación del choque de nombres en la sección 4 (punto 2.6).
- Comentario de cabecera (línea 17): dice **"formato 9.99.99.99"** → corregir a `9.99.99.99.99`.
- Claves de idioma existentes usadas: `menuCuentasAsignadas`, `ctaEjercicio`, `ctaSucursal`, `ctaHintSucursal`, `ctaCaja`…`ctaResultadosEjercicio`, `ctaHintCaja`…`ctaHintResultadosEjercicio` (4 con nombre abreviado: `ctaHintMercExentas`, `ctaHintMercGravadas10`, `ctaHintMercGravadas5`, `ctaHintResultados`), todas en `lib/generales/idiomas/idiomas_cuentas.dart`.
- **No hay** `print` en este archivo (sí los hay en `cuentas.dart`; no copiarlos).

### 3.2 Spec `Documentación/01_08_Tabla_Cuentas_Asignadas.txt` (resumen literal)

- Contexto: cuentas usadas por la app en procesos automáticos (sugerir cuentas en compras/ventas, "Resultados del Ejercicio" en el cierre).
- **Ejercicio contable**: numérico 4, máscara `9.999`, obligatorio; 2020 ≤ año ≤ año actual.
- **Sucursal**: carácter 44, hint "Código y Nombre de la sucursal", obligatorio.
- **16 cuentas**: carácter 58, opcionales, hints literales de la spec ("Número de la cuenta Caja", "Número de la cuenta I.V.A Crédito Fiscal 10%", …). Validación escrita: formato de números de cuenta.
- **Nota 2**: "cuando tengamos conexión con la BD, el usuario tendrá la posibilidad de elegir el número de la cuenta desde una lista desplegable" → habilita la búsqueda asistida.
- **Nota 3**: formato `9.99.99.99.99`, sin completar todos los dígitos (válidos: `1`, `1.01`, `1.01.04`, `2.03.05.17`).
- "Lo que está entre comillas debe mostrarse como hint del campo."

### 3.3 Backend / tablas (según `Documentación/Proyecto VS_CONTA_22.txt`)

- Cuentas Asignadas figura sólo como carpeta de la estructura (líneas 236 y 242). **No hay** tabla `CUENTAS_ASIGNADAS` ni rutas de API definidas: las define el backend (fuera de este repo).
- Sí existen y están en uso: `CUENTAS` (`CUE_NUMSUB` = `''` o `'00001'`..`'99999'`), `V_CONTA_ABM_CUENTAS` y `SP_CONTA_GRABAR_CUENTA` (líneas 470-503). El Plan de Cuentas se consulta por ejercicio + sucursal (`listarCuentas`).

## 4. Decisiones tomadas por el usuario el 20-dic-2026

La numeración 2.x es la del "informe de brechas" que se le presentó (los puntos 2.1–2.9); D1–D5 son las decisiones de diseño que respondió.

| Punto | Decisión del usuario |
|---|---|
| 2.1 | Persistencia real contra la API (no datos de prueba). Al grabar se guarda el **ID** de la sucursal; la etiqueta es sólo para mostrar, en la clave `sucursalEtiqueta`. |
| 2.2 | La sucursal pasa a **búsqueda asistida**, igual que en `lib/opciones/archivos/cuentas.dart` (`sucursal` / `sucursalEtiqueta` / `_buscarSucursales`). |
| 2.3 | Las **16 cuentas** pasan a **búsqueda asistida** contra el Plan de Cuentas (ya no es texto plano). |
| 2.4 | Agregar todo lo que falta: `AuthService`/`ContaService`, `_bCargado`, carga desde la API, `funcGrabar`, `funcBorrar`, `funcValidarRegistro`, `funcActualizarCampos`, `sFocoInicial`. |
| 2.5 | Hasta **5 grupos** (`9.99.99.99.99`): corregir el comentario del archivo (dice 9.99.99.99) y, opcionalmente, el texto de `validFormatoCuenta` (ver P5). |
| 2.6 | El usuario pidió explicación clara del "choque de nombres" y una sugerencia → ver abajo. |
| 2.7 | **Al menos una** de las 16 cuentas obligatoria (normalmente están las 16): nueva validación en `funcValidarRegistro`, **no** `bObligatorio` por campo. |
| 2.9 | Los `print('DEBUG…')` de `cuentas.dart` son sólo debug: no deben quedar en la app final (no copiarlos). |
| D1 | Persistencia ya, contra un endpoint nuevo `/conta/cuentas-asignadas` (lo implementa el backend). |
| D2 | Guardar el **ID** de cada una de las 16 cuentas (regla general del proyecto: en BD siempre el ID cuando exista). |
| D3 | La búsqueda de cuentas se **filtra por el ejercicio y la sucursal** que están en el formulario. |
| D4 | **Una sola columna con scroll**: sin pestañas ni `sGrupo`. |
| D5 | Sí a todas las limpiezas menores (comentarios, `late final`, `crearRegistrosPrueba`, etc.). |

### 2.6 — Explicación del choque de nombres (redactada para el usuario)

- `crearCampoCuenta(String sClave, String sClaveEtiqueta, String sClaveHint)` (línea 59) recibe tres **claves de idioma**; el segundo parámetro se llama `sClaveEtiqueta` y significa "clave del texto visible del campo" (`'ctaCaja'` → "Caja").
- En `ClaseCampoAbm` existe la propiedad `sClaveEtiqueta` con **otro** significado: "clave del mapa de valores donde se guarda la etiqueta visible de un campo asistido" (ej. `'cajaEtiqueta'` → `' 1.01.01 - 00001  Caja'`).
- Al pasar las cuentas a búsqueda asistida, la misma función tendría adentro `ClaseIdiomas.getTexto(sClaveEtiqueta, ...)` (idioma) y `sClaveEtiqueta: '${sClave}Etiqueta'` (dato). Si alguien cruza los argumentos, el error es silencioso (se ve la clave literal o la etiqueta vacía).
- **Sugerencia elegida (P3)**: eliminar los 3 parámetros y derivar las claves por convención desde `sClave`: etiqueta = `'cta'` + clave capitalizada; hint = `'ctaHint'` + clave capitalizada. Requiere renombrar 4 claves de hint para que la convención se cumpla en las 16 (sólo se usan en esta pantalla):
  - `ctaHintMercExentas` → `ctaHintMercaderiasExentas`
  - `ctaHintMercGravadas10` → `ctaHintMercaderiasGravadas10`
  - `ctaHintMercGravadas5` → `ctaHintMercaderiasGravadas5`
  - `ctaHintResultados` → `ctaHintResultadosEjercicio`
- Alternativa conservadora: mantener 3 parámetros renombrados `sClave`, `sClaveTextoEtiqueta`, `sClaveTextoHint`.

## 5. Plan acordado, pendiente de aplicar (nada de esto está hecho)

### 5.1 Archivos y cambios

| Archivo | Cambio |
|---|---|
| `lib/generales/servicios/conta_service.dart` | Bloque nuevo "Cuentas Asignadas" (5.2) después del de Plan de Cuentas. |
| `lib/opciones/tablas/cuentas_asignadas.dart` | Reescritura completa según el bosquejo 5.5. |
| `lib/generales/idiomas/idiomas_cuentas.dart` | 5 claves nuevas es+fr (5.4) + 4 renombres de hint (si P3). |
| `lib/generales/idiomas/idiomas_validaciones.dart` | `validFormatoCuenta` "9.99.99.99" → "9.99.99.99.99" en es (línea 15) y fr (línea 52), si P5. |
| `lib/generales/modelos/campo_abm.dart` | `funcBuscarAsistida` con parámetro `Map<String, String> mapValores` (línea 112), si P2. |
| `lib/generales/widgets/campo_formulario.dart` | Llamada `funcBuscarAsistida!.call(widget.mapValores)` (línea 678), si P2. |
| 7 archivos con búsquedas asistidas | Agregar `(Map<String, String> mapValores)` a los `_buscar…`: `cuentas.dart`, `clientes.dart`, `configuracion.dart`, `empresa.dart` (2), `proveedores.dart`, `sucursales.dart`, `timbrados_proveedores.dart`, si P2. |
| `Documentación/01_08_Tabla_Cuentas_Asignadas.txt` | Nota 4 con las decisiones (ID por cuenta, búsqueda asistida filtrada, ≥1 cuenta obligatoria), si P4. |
| `Documentación/Proyecto VS_CONTA_22.txt` | Tabla `CUENTAS_ASIGNADAS` + rutas de la API, si P4. |
| Verificación | `flutter analyze` (0 errores/warnings) y `dart run tool/partir_lectura.dart` (sólo si se tocó `lib/`; el script NO incluye `Documentación/`). |

### 5.2 `conta_service.dart` — bloque a agregar (patrón Timbrados Proveedores, mismas firmas y manejo de error)

```dart
  // ── Cuentas Asignadas ───────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> listarCuentasAsignadas() async {
    try {
      final Response<List<dynamic>> oResp = await _oDio.get<List<dynamic>>(
        '/conta/cuentas-asignadas',
        options: await _opcionesConAuth(),
      );
      return (oResp.data ?? <dynamic>[]).cast<Map<String, dynamic>>();
    } on DioException {
      return <Map<String, dynamic>>[];
    }
  }

  Future<String?> grabarCuentaAsignada(Map<String, dynamic> mapDatos) async {
    try {
      await _oDio.post<void>('/conta/cuentas-asignadas', data: mapDatos, options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) {
      return _mensajeError(oError);
    }
  }

  Future<String?> borrarCuentaAsignada(int iServidor, int iIdentificador) async {
    try {
      await _oDio.delete<void>('/conta/cuentas-asignadas/$iServidor/$iIdentificador', options: await _opcionesConAuth());
      return null;
    } on DioException catch (oError) {
      return _mensajeError(oError);
    }
  }
```

### 5.3 Contrato JSON con el backend (lo implementa el servidor, fuera de este repo)

`GET /conta/cuentas-asignadas` → lista de registros:

```json
[
  {
    "servidor": 1, "identificador": 7, "ejercicio": 2026,
    "sucursal": 1, "sucursalEtiqueta": "0001 - Sucursal Central",
    "caja": 5, "cajaEtiqueta": " 1.01.01 - 00001  Caja",
    "ivaCredito10": 12, "ivaCredito10Etiqueta": " 1.03.01 - 00003  IVA Crédito 10%",
    "ivaCredito5": 0, "ivaCredito5Etiqueta": "",
    "...": "las 16 cuentas con el mismo par <clave> + <clave>Etiqueta"
  }
]
```

`POST /conta/cuentas-asignadas` (insert si `identificador` = 0, update si > 0):

```json
{ "identificador": 0, "ejercicio": 2026, "sucursal": 1, "caja": 5, "ivaCredito10": 12, "ivaCredito5": 0, "...": "..." }
```

`DELETE /conta/cuentas-asignadas/{servidor}/{identificador}` → 200 sin cuerpo, o 4xx con `{"error": "..."}` (se muestra tal cual vía `_mensajeError`).

Reglas que debe cumplir el backend (el front hace una verificación amable previa, la autoridad es el backend):
1. Tabla `CUENTAS_ASIGNADAS`: servidor, identificador, ejercicio, sucursal (FK a sucursales), 16 columnas enteras FK a cuentas (`0`/`NULL` = sin asignar); única por (servidor, ejercicio, sucursal). Nombres propuestos: `CUA_SERVID`, `CUA_IDENTI`, `CUA_ANOEJE`, `CUA_IDESUC`, `CUA_CAJA`, `CUA_IVAC10`, … (a definir con el estilo de `CUE_*`).
2. Rechazar (400 con `error` claro) si: ejercicio fuera de 2020..año actual; sucursal inexistente; **ninguna** cuenta asignada; alguna cuenta no existe en el Plan del mismo servidor+ejercicio+sucursal o no es asentable; ya existe registro para ese (ejercicio, sucursal).
3. `sucursalEtiqueta` = etiqueta de la sucursal; `<clave>Etiqueta` = `etiquetaCuenta` de la cuenta (JOIN a `CUENTAS`).
4. `asentable` en el front se maneja con `ClaseSiNo` (`'S'`/`'N'`, ver `cuentas.dart:91,147` y `cap_validar.dart:540`); en Firebird `CUE_ASENTA` usa `'T'`/`'F'` (`Proyecto VS_CONTA_22.txt:549-560`) → verificar cómo lo devuelve hoy la API de cuentas y usar el mismo criterio al filtrar en `_buscarCuentas` (`o['asentable'] == ClaseSiNo.si`, con el valor real que entregue el backend).

### 5.4 `lib/generales/idiomas/idiomas_cuentas.dart` — claves nuevas (es + fr, orden alfabético y paridad exacta en `mapEs` y `mapFr`)

| Clave | Español | Francés |
|---|---|---|
| `ctaErrCuentaNoPertenece` | La cuenta elegida no pertenece al ejercicio y la sucursal del registro | Le compte choisi n'appartient pas à l'exercice et à la succursale du registre |
| `ctaErrEjercicio` | El ejercicio contable no es válido | L'exercice comptable n'est pas valide |
| `ctaErrSinCuentas` | Asigna al menos una de las 16 cuentas | Assigne au moins un des 16 comptes |
| `ctaErrSucursal` | La sucursal es obligatoria | La succursale est obligatoire |
| `ctaRegistroInvalido` | Registro inválido para borrar | Registre invalide à supprimer |

- No existen hoy (verificado con búsqueda): `ctaErr*` y `ctaRegistro*` son nuevos. `ctaRegistroInvalido` sigue la convención ya usada por `cliRegistroInvalido`, `prvRegistroInvalido`, `sucRegistroInvalido`, `timRegistroInvalido`.
- Los 4 renombres de hint (ver 2.6) están en las líneas 21-24 (es) y 81-84 (fr) de ese archivo.
- Hints de las cuentas: ya existen y coinciden con la spec (`'Número de la cuenta …'`), no se tocan (salvo los 4 renombres).

### 5.5 Bosquejo de `lib/opciones/tablas/cuentas_asignadas.dart` (el que se le mostró al usuario; se ajusta al aplicar)

Puntos de diseño:
- 16 claves de cuenta en `static const List<String> listClavesCuenta` (orden = orden en pantalla).
- Cada campo de cuenta: `sClave` = ID (se guarda), `sClaveEtiqueta` = `'${sClave}Etiqueta'` (se muestra), `bEnGrilla: false`, `iAnchoCaracteres: 58`, `funcBuscarAsistida: _buscarCuentas`.
- Ejercicio: `bObligatorio`, `validarEjercicio`, `iAnchoCaracteres: 4`, `oAlineacion: EnumAlineacion.centro`, número, `sMascara: '9.999'`, `sValorDefecto` = año actual.
- Sucursal: `bObligatorio`, `iAnchoCaracteres: 44`, `sClave: 'sucursal'`, `sClaveEtiqueta: 'sucursalEtiqueta'`, `sTituloBuscar`, `funcBuscarAsistida: _buscarSucursales`, `sValorDefecto` = primera sucursal (`_iSucursal`).
- Grilla lateral: Ejercicio + Sucursal (las 16 cuentas con `bEnGrilla: false`).
- `_buscarCuentas` lee `mapValores['ejercicio']` y `mapValores['sucursal']` (necesita P2) y llama `listarCuentas(ejercicio:, sucursal:)`; filtra asentables; devuelve `{id, etiqueta}` (`o['identificador']`, `o['etiquetaCuenta']`). Si falta ejercicio o sucursal, o no hay cuentas, devuelve `null`.
- `_grabarCuentaAsignada`: arma `oDatos` con `identificador` (`_pk_identificador`), `ejercicio`, `sucursal` y las 16 como `int` (`0` si vacío); antes de enviar, si hay cuentas elegidas, verifica que pertenezcan al Plan asentable del ejercicio+sucursal actuales (si no → `ctaErrCuentaNoPertenece`); luego `grabarCuentaAsignada(oDatos)` y recarga.
- `_borrarCuentaAsignada`: valida `servidor > 0` e `identificador > 0` (si no → `ctaRegistroInvalido`), llama `borrarCuentaAsignada` y recarga.
- `_validarRegistro`: cuenta cuántas de las 16 tienen ID; si 0 → `ctaErrSinCuentas`. (No se controla duplicados entre cuentas: es legítimo.)
- `_cuentaAsignadaDesdeApi`: copia `servidor`, `identificador`, `ejercicio`, `sucursal`, `sucursalEtiqueta` y, por cada clave, ID como texto (`''` si 0) y etiqueta (si el backend no la manda y hay ID, muestra el ID para que el campo no parezca vacío).
- `_actualizarCampos`: completa `sucursalEtiqueta` desde `_lstSucursalesCache` cuando hay `sucursal` (ID) sin etiqueta.
- Sin `print`, sin `crearRegistrosPrueba`, sin literales en español en el código (todo por clave de idioma).

Código (dos bloques):

Bloque 1 — cabecera, carga y conversión desde la API:

```dart
import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/listas.dart';
import '../../generales/widgets/formulario_abm.dart';

/// Pantalla de la tabla Cuentas asignadas (ABM de múltiples registros).
///
/// Cada registro corresponde a un ejercicio contable y a una sucursal, y asigna las cuentas contables que la aplicación usará en sus
/// procesos automáticos (asientos de compra/venta, cierre del ejercicio, etc.).
/// Se guarda el IDENTIFICADOR de cada cuenta (la existencia de un registro siempre se valida por identificador); la etiqueta visible
/// se resuelve con la búsqueda asistida del Plan de Cuentas del ejercicio y la sucursal elegidos (formato 9.99.99.99.99).
class ClaseCuentasAsignadas extends StatefulWidget {

  const ClaseCuentasAsignadas({super.key, required this.oPreferencias});

  final ClasePreferencias oPreferencias;

  @override
  State<ClaseCuentasAsignadas> createState() => ClaseEstadoCuentasAsignadas();
}

class ClaseEstadoCuentasAsignadas extends State<ClaseCuentasAsignadas> {

  /// Claves de las 16 cuentas asignables, en el orden en que se muestran (una sola columna con scroll).
  /// Convención de idioma: etiqueta = 'cta' + clave capitalizada ; hint = 'ctaHint' + clave capitalizada.
  static const List<String> listClavesCuenta = <String>[
    'caja', 'ivaCredito10', 'ivaCredito5', 'ivaDebito10', 'ivaDebito5',
    'mercaderiasExentas', 'mercaderiasGravadas10', 'mercaderiasGravadas5',
    'ventasExentas', 'ventasGravadas10', 'ventasGravadas5',
    'debeVentaContado', 'debeVentaCredito', 'haberCompraContado', 'haberCompraCredito',
    'resultadosEjercicio',
  ];

  List<ClaseCampoAbm>        listCampos    = <ClaseCampoAbm>[];
  List<Map<String, dynamic>> listRegistros = <Map<String, dynamic>>[];

  final AuthService _oAuthService = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  int  _iSucursal = 0;
  bool _bCargado  = false;

  List<Map<String, dynamic>> _lstSucursalesCache = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _initializeAsync();
  }

  Future<void> _initializeAsync() async {
    _lstSucursalesCache = await _oContaService.listarSucursales();
    if (_lstSucursalesCache.isNotEmpty && _iSucursal == 0) {
      _iSucursal = (_lstSucursalesCache.first['identificador'] as int?) ?? 0;
    }
    listCampos = crearCampos();
    await _cargarCuentasAsignadas();
    if (mounted) setState(() => _bCargado = true);
  }

  Future<void> _cargarCuentasAsignadas() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarCuentasAsignadas();
    if (!mounted) return;
    setState(() => listRegistros = lst.map(_cuentaAsignadaDesdeApi).toList());
  }

  Map<String, dynamic> _cuentaAsignadaDesdeApi(Map<String, dynamic> o) {
    final Map<String, dynamic> oRegistro = <String, dynamic>{
      'servidor'        : o['servidor'],
      'identificador'   : o['identificador'],
      'ejercicio'       : (o['ejercicio']        ?? '').toString(),
      'sucursal'        : (o['sucursal']         ?? '').toString(),
      'sucursalEtiqueta': (o['sucursalEtiqueta'] ?? '').toString(),
    };
    for (final String sClave in listClavesCuenta) {
      final int    iId       = (o[sClave] as num?)?.toInt() ?? 0;
      final String sEtiqueta = (o['${sClave}Etiqueta'] ?? '').toString();
      oRegistro[sClave] = iId > 0 ? iId.toString() : '';
      // Defensivo: si el backend no envía la etiqueta, se muestra el ID para que el campo no parezca vacío.
      oRegistro['${sClave}Etiqueta'] = iId > 0 ? (sEtiqueta.isEmpty ? iId.toString() : sEtiqueta) : '';
    }
    return oRegistro;
  }

  String getIdioma() => widget.oPreferencias.getIdioma();
```

Bloque 2 — búsquedas asistidas, auto-cálculo, validación, grabación y borrado:

```dart
  // ── Búsquedas asistidas ──────────────────────────────────────────────────

  Future<List<Map<String, String>>?> _buscarSucursales(Map<String, String> mapValores) async {
    if (_lstSucursalesCache.isEmpty) return null;
    return _lstSucursalesCache.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['identificador'] ?? '').toString(),
      'etiqueta' : (o['etiqueta']      ?? '').toString(),
    }).toList();
  }

  /// Solo las cuentas asentables del Plan del ejercicio y la sucursal que están en el formulario (Nota 2 de la spec 01_08).
  Future<List<Map<String, String>>?> _buscarCuentas(Map<String, String> mapValores) async {
    final int iEjercicio = int.tryParse((mapValores['ejercicio'] ?? '').toString().trim()) ?? 0;
    final int iSucursal  = int.tryParse((mapValores['sucursal']  ?? '').toString().trim()) ?? 0;
    if (iEjercicio <= 0 || iSucursal <= 0) return null;
    final List<Map<String, dynamic>> lst = await _oContaService.listarCuentas(ejercicio: iEjercicio, sucursal: iSucursal);
    final List<Map<String, String>> lstOpciones = lst
        .where((Map<String, dynamic> o) => (o['asentable'] ?? ClaseSiNo.no).toString().trim() == ClaseSiNo.si)
        .map((Map<String, dynamic> o) => <String, String>{
          'id'       : ((o['identificador'] as num?)?.toInt() ?? 0).toString(),
          'etiqueta' : (o['etiquetaCuenta'] ?? '').toString(),
        })
        .where((Map<String, String> o) => o['id'] != '0' && (o['etiqueta'] ?? '').isNotEmpty)
        .toList();
    return lstOpciones.isEmpty ? null : lstOpciones;
  }

  // ── Auto-cálculos ────────────────────────────────────────────────────────

  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) {
    final Map<String, String> mapActualizaciones = <String, String>{};
    // Resolver la etiqueta de la sucursal cuando hay ID (ej. sValorDefecto al pulsar Agregar) pero no etiqueta.
    final String sSucId   = (mapValores['sucursal']         ?? '').trim();
    final String sSucEtiq = (mapValores['sucursalEtiqueta'] ?? '').trim();
    if (sSucId.isNotEmpty && sSucEtiq.isEmpty) {
      final Map<String, dynamic> oSuc = _lstSucursalesCache.firstWhere(
        (Map<String, dynamic> o) => (o['identificador'] ?? '').toString() == sSucId,
        orElse: () => <String, dynamic>{},
      );
      if (oSuc.isNotEmpty) mapActualizaciones['sucursalEtiqueta'] = (oSuc['etiqueta'] ?? '').toString();
    }
    return mapActualizaciones.isEmpty ? null : mapActualizaciones;
  }

  // ── Validación, grabación y borrado ──────────────────────────────────────

  /// Al menos una de las 16 cuentas debe estar asignada (decisión del usuario, 20-dic-2026).
  String? _validarRegistro(Map<String, dynamic> oRegistro) {
    int iAsignadas = 0;
    for (final String sClave in listClavesCuenta) {
      if ((oRegistro[sClave] ?? '').toString().trim().isNotEmpty) iAsignadas++;
    }
    if (iAsignadas == 0) return ClaseIdiomas.getTexto('ctaErrSinCuentas', getIdioma());
    return null;
  }

  Future<String?> _grabarCuentaAsignada(Map<String, dynamic> mapValores) async {
    final String sIdioma    = getIdioma();
    final int    iEjercicio = int.tryParse((mapValores['ejercicio'] ?? '').toString().trim()) ?? 0;
    final int    iSucursal  = int.tryParse((mapValores['sucursal']  ?? '').toString().trim()) ?? 0;
    if (iEjercicio <= 0) return ClaseIdiomas.getTexto('ctaErrEjercicio', sIdioma);
    if (iSucursal  <= 0) return ClaseIdiomas.getTexto('ctaErrSucursal',  sIdioma);

    final Map<String, dynamic> oDatos = <String, dynamic>{
      'identificador' : (mapValores['_pk_identificador'] as int?) ?? 0,
      'ejercicio'     : iEjercicio,
      'sucursal'      : iSucursal,
      for (final String sClave in listClavesCuenta) sClave: int.tryParse((mapValores[sClave] ?? '').toString().trim()) ?? 0,
    };

    // Las cuentas elegidas deben pertenecer al Plan del ejercicio y la sucursal del registro. Es el caso en que el usuario cambió
    // el ejercicio o la sucursal después de elegir las cuentas: se avisa antes de grabar (el backend también lo valida).
    final Set<int> setIdsAsignadas = <int>{
      for (final String sClave in listClavesCuenta)
        if ((oDatos[sClave] as int) > 0) oDatos[sClave] as int,
    };
    if (setIdsAsignadas.isNotEmpty) {
      final List<Map<String, dynamic>> lstPlan = await _oContaService.listarCuentas(ejercicio: iEjercicio, sucursal: iSucursal);
      if (lstPlan.isNotEmpty) {
        final Set<int> setIdsPlan = lstPlan
            .where((Map<String, dynamic> o) => (o['asentable'] ?? ClaseSiNo.no).toString().trim() == ClaseSiNo.si)
            .map((Map<String, dynamic> o) => (o['identificador'] as num?)?.toInt() ?? 0)
            .toSet();
        if (!setIdsAsignadas.every(setIdsPlan.contains)) return ClaseIdiomas.getTexto('ctaErrCuentaNoPertenece', sIdioma);
      }
    }

    final String? sError = await _oContaService.grabarCuentaAsignada(oDatos);
    if (sError == null) await _cargarCuentasAsignadas();
    return sError;
  }

  Future<String?> _borrarCuentaAsignada(Map<String, dynamic> oRegistro) async {
    final int iServidor      = (oRegistro['servidor']      as num?)?.toInt() ?? 0;
    final int iIdentificador = (oRegistro['identificador'] as num?)?.toInt() ?? 0;
    if (iServidor <= 0 || iIdentificador <= 0) return ClaseIdiomas.getTexto('ctaRegistroInvalido', getIdioma());
    final String? sError = await _oContaService.borrarCuentaAsignada(iServidor, iIdentificador);
    if (sError == null) await _cargarCuentasAsignadas();
    return sError;
  }
```

Bloque 3 — `build`, `crearCampos` y `crearCampoCuenta` (cierra la clase):

```dart
  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext oContexto) {
    final String sTitulo = ClaseIdiomas.getTexto('menuCuentasAsignadas', getIdioma());
    if (!_bCargado) {
      return Scaffold(
        appBar: AppBar(title: Text(sTitulo)),
        body  : const Center(child: CircularProgressIndicator()),
      );
    }
    return ClaseFormularioAbm(
      funcActualizarCampos : _actualizarCampos,
      funcBorrar           : _borrarCuentaAsignada,
      funcGrabar           : _grabarCuentaAsignada,
      funcValidarRegistro  : _validarRegistro,
      listCampos           : listCampos,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sFocoInicial         : 'ejercicio',
      sTitulo              : sTitulo,
    );
  }

  // ── Campos ───────────────────────────────────────────────────────────────

  List<ClaseCampoAbm> crearCampos() {

    final String sIdioma = getIdioma();

    return <ClaseCampoAbm>[

      // ── Identificación del registro ──────────────────────────────────────
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarEjercicio(sValor, ClaseIdiomas.getTexto('ctaEjercicio', sIdioma), sIdioma),
        iAnchoCaracteres : 4,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ejercicio',
        sEtiqueta        : ClaseIdiomas.getTexto('ctaEjercicio', sIdioma),
        sMascara         : '9.999',
        sValorDefecto    : DateTime.now().year.toString(),
      ),

      ClaseCampoAbm(
        bObligatorio      : true,
        iAnchoCaracteres  : 44,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'sucursal',
        sClaveEtiqueta    : 'sucursalEtiqueta',
        sEtiqueta         : ClaseIdiomas.getTexto('ctaSucursal', sIdioma),
        sHint             : ClaseIdiomas.getTexto('ctaHintSucursal', sIdioma),
        sTituloBuscar     : ClaseIdiomas.getTexto('ctaSucursal', sIdioma),
        funcBuscarAsistida: _buscarSucursales,
        sValorDefecto     : _iSucursal > 0 ? _iSucursal.toString() : '',
      ),

      // ── Cuentas (búsqueda asistida en el Plan del ejercicio + sucursal) ──
      for (final String sClave in listClavesCuenta) crearCampoCuenta(sClave),
    ];
  }

  /// Campo de cuenta: guarda el ID y muestra la etiqueta del Plan. Claves de idioma derivadas por convención desde sClave.
  ClaseCampoAbm crearCampoCuenta(String sClave) {
    final String sIdioma   = getIdioma();
    final String sSufijo   = sClave[0].toUpperCase() + sClave.substring(1);
    final String sEtiqueta = ClaseIdiomas.getTexto('cta$sSufijo', sIdioma);
    return ClaseCampoAbm(
      bEnGrilla         : false,
      iAnchoCaracteres  : 58,
      oTipo             : EnumTipoCampoAbm.texto,
      sClave            : sClave,
      sClaveEtiqueta    : '${sClave}Etiqueta',
      sEtiqueta         : sEtiqueta,
      sHint             : ClaseIdiomas.getTexto('ctaHint$sSufijo', sIdioma),
      sTituloBuscar     : sEtiqueta,
      funcBuscarAsistida: _buscarCuentas,
    );
  }

}
```

Notas del bosquejo: se elimina `crearRegistrosPrueba()`; `_iEjercicio` no hace falta (el default del campo es el año actual y la búsqueda lee el formulario); no se copian de `cuentas.dart` los `print('DEBUG…')` ni sus literales en español (ej. `'Registro sin identificador'`, que acá es `ctaRegistroInvalido`).

## 6. Puntos para confirmar antes de aplicar (P1–P5)

Al cierre de la sesión **ninguno estaba respondido**: el usuario pasó a modo Act sólo para generar este archivo. Lo primero al retomar es confirmarlos.

| Punto | Propuesta | Recomendación | Por qué |
|---|---|---|---|
| P1 | Grilla lateral con 2 columnas (Ejercicio, Sucursal): `bEnGrilla: false` en las 16 cuentas | Sí | La etiqueta de cuenta (~22-30 caracteres) no cabe en ~150 px; la identidad del registro es (ejercicio, sucursal). Con el default `true` saldrían Ejercicio, Sucursal y Caja. |
| P2 | `funcBuscarAsistida` recibe `mapValores` (cambio en `campo_abm.dart:112`, `campo_formulario.dart:678` y firma de los 8 `_buscar…` en 7 archivos) | Sí | `seleccionar()` (`formulario_abm.dart:304-310`) no llama a `funcActualizarCampos`: sin el parámetro, la búsqueda de cuentas filtraría con el ejercicio/sucursal de la edición anterior. Alternativa sin tocar widgets: aceptar el defecto (no recomendada). |
| P3 | Renombrar las 4 claves de hint para derivar las claves de idioma por convención (es+fr, ver 2.6) | Sí | Deja `crearCampoCuenta(sClave)` con un solo argumento. Alternativa: 3 parámetros `sClave`, `sClaveTextoEtiqueta`, `sClaveTextoHint`. |
| P4 | Actualizar documentación: Nota 4 en `01_08_Tabla_Cuentas_Asignadas.txt` y tabla/endpoints en `Proyecto VS_CONTA_22.txt` | Sí | Deja las specs alineadas con las decisiones (ID por cuenta, búsqueda asistida filtrada, ≥1 cuenta obligatoria). |
| P5 | Corregir `validFormatoCuenta` en `idiomas_validaciones.dart:15` (es) y `:52` (fr): "9.99.99.99" → "9.99.99.99.99" | Opcional | Fuera de la pantalla, pero coherente con 2.5; afecta el mensaje de Plan de Cuentas, Compras, Ventas y Asientos. |

Texto propuesto para la Nota 4 de `01_08_Tabla_Cuentas_Asignadas.txt`:

> Nota 4: El número de cuenta se elige por búsqueda asistida desde el Plan de Cuentas del ejercicio y la sucursal del registro (ya no se escribe a mano; la validación de formato la garantiza el Plan). En la Base de Datos se guarda el identificador de cada cuenta; la etiqueta visible es la del Plan. Al menos una de las 16 cuentas debe estar asignada para poder grabar el registro.

## 7. Pendientes generales del proyecto (fuera de Cuentas Asignadas)

- **Completado y conectado al backend real:** Login/Auth, Empresa, Configuración, Sucursales, Clientes, Proveedores, Timbrados Propios, Timbrados Proveedores, Retenciones a Clientes (specs 02_05) y Retenciones a Proveedores (specs 02_04), Plan de Cuentas (en fase final de pulido).
- **Con datos de prueba, pendientes de API:** Cuentas Asignadas (en curso, este plan), Asientos, Compras, Ventas.
- **Pendientes de desarrollo:** Procesos (Marangatú `.zip`, Cierre Anual, Reapertura, Reorganizar), Informes (con `data_table_2`), Usuarios y Bases de Datos, módulo Monedas (sin definir).
- **Puntos en suspenso de `00_00_03`:** menú contextual con clic derecho; errata "paa" → "pa".
- **Otros pendientes:** NOTA opcional en specs sobre disposición de importes (no aplicar sin pedido); despliegue web; búsqueda de proveedor/cliente auto-completable; tablas SQL de vigencia de timbrado.
- **Decisión cerrada (20-nov-2026, no volver a plantear):** la etiqueta `comTipoIdentificacion`/`venTipoIdentificacion` queda **"Identificación"** (no cambiar a "Tipo de identificación" aunque las specs 02_03_01/02_04_01 lo digan).
- **Cerrados el 20-nov-2026:** H6 (`comHintProveedor`/`venHintCliente` = "Código y Nombre del proveedor/cliente" / "Code et nom du fournisseur/client"; `comIdentificacion`/`venIdentificacion` = "Identificación N°" / "Identification N°"; `iAnchoEtiqueta: 17`); hints de `idiomas_terceros.dart` alineados a specs 01_04/01_05/01_07 (incluida la clave nueva `prvHintDireccion`); `timPrvHintNombre` = "Nombre fiscal del proveedor", `timPrvHintRuc` = "RUC proveedor".
- **Países:** `PRY` y `PER` cargan datos; `FRA` es sólo lectura (`ClasePermisos.puedeEditar`); `AR`/`UY` próximamente. Catálogo `assets/datos/paises.json`; lista de países con datos en `lib/opciones/tablas/empresa.dart` (`['PRY', 'PER']`).
- **Base de datos (backend):** Firebird 2.5.9 con compatibilidad futura a Firebird 5/6 (SQL Dialect 3, `NEXT VALUE FOR`, `FIRST/SKIP`, `NUMERIC(18,4)`).
- **Carpetas placeholder vacías a propósito** (no borrar ni inventar contenido): `lib/generales/errores`, `lib/opciones/{sistema,procesos,consultas,informes,impresiones,graficos,utilitarios}`.
- **Deuda menor:** uniformizar el import de `campo_formulario.dart` en `grilla_detalles.dart` a relativo (hoy `package:vs_conta/...`); `print('DEBUG…')` en `cuentas.dart` (líneas 287 y 289) son debug y no deben quedar en la app final.

## 8. Comandos, verificación y lecciones aprendidas de la sesión

- `flutter pub get` — tras tocar `pubspec` o si el IDE se pone rojo. Después de `flutter clean`, SIEMPRE `flutter clean && flutter pub get` (si no, `.dart_tool/package_config.json` queda roto).
- `flutter analyze` — verificación principal (gate del proyecto). Baseline actual: 0 errores/warnings, ~7 info preexistentes (lints cosméticos en `lib/generales/widgets/` y `tool/`); no tocar el baseline salvo pedido.
- `dart run tool/partir_lectura.dart` — regenera `lectura/` tras cambios en `lib/`. El script recorre sólo `lib/`, `assets/` y `pubspec.yaml`: **no** incluye `Documentación/`. `lectura/` es espejo generado: no editarlo a mano.
- `flutter test` puede colgarse (`SharedPreferences` sin mock / `pumpAndSettle`). Único test: `test/widget_test.dart` (login). Ante duda, confiar en `flutter analyze`.
- Leer el repo remoto con el scraper: `https://r.jina.ai/` delante de la URL de `raw.githubusercontent.com`.
- En este entorno Windows/PowerShell: `git` no está en PATH; PowerShell destruye `$` dentro de comillas dobles y en patrones → usar `cmd /c findstr /s /n /i "patrón" d:\ruta\*.dart` o `Select-String` con comillas simples (sin `-Recurse` sobre directorios; para recorrer usar `Get-ChildItem -Recurse`).
- Error en VS Code ("Main isolate is paused in the debugger"): el error real está en la consola de depuración.
- Tras tocar clases `State` o archivos de idiomas, el hot reload no basta: reinicio completo.
- Reglas de entrega vigentes (`AGENTS.md` / `CLAUDE.md`): los cambios se aplican directamente en los archivos del disco con las herramientas de edición (no se pega código para pegar); resumen breve al usuario; `flutter analyze` al cerrar cada tarea.
- Ancho de línea 176 caracteres; nomenclatura obligatoria (prefijos por tipo, `Clase*`, `func*`, `abstract final class`, sin ñ ni tildes en identificadores, `=` y `:` alineados).

## 9. Archivos leídos y líneas citadas (mapa de referencias)

| Archivo | Referencias útiles |
|---|---|
| `lib/opciones/tablas/cuentas_asignadas.dart` | archivo completo actual (167 líneas): `crearCampoCuenta` línea 59; comentario erróneo línea 17; `crearRegistrosPrueba` 122-165. |
| `lib/opciones/archivos/cuentas.dart` | `_cuentaDesdeApi` 77-105; `_buscarSucursales` 111-117; `_actualizarCampos` 120+; `print` DEBUG 287 y 289; `_borrarCuenta` 301-308; `build` 312-337; campos 340+ (ejercicio 436-458, sucursal 453-454). |
| `lib/opciones/tablas/timbrados_proveedores.dart` | `_grabarTimbrado` ~40-80; `_borrarTimbrado` 82-89; `build` 91-102; `validarRegistro` 107+; `_buscarProveedores` 164. |
| `lib/generales/servicios/conta_service.dart` | Timbrados Proveedores 203-224; Plan de Cuentas `listarCuentas` 228, `grabarCuenta` ~236-242, `borrarCuenta` 245-250; `_mensajeError` 262-265. |
| `lib/generales/widgets/formulario_abm.dart` | `initState`/`didUpdateWidget` 102-123; inyección `_pk_servidor`/`_pk_identificador` 259-267; `seleccionar()` 304-310. |
| `lib/generales/widgets/campo_formulario.dart` | `_mostrarNumeroFormateado` 221-243; `_construirAsistido` 656-696; llamada a `funcBuscarAsistida` 678; `_construirBotonBorrarAsistido` 698-720. |
| `lib/generales/modelos/campo_abm.dart` | `bEnGrilla` default línea 23; `funcBuscarAsistida` línea 112. |
| `lib/generales/widgets/abm_comun.dart` | `.take(3)` de campos con `bEnGrilla` 694-698; celda con `sClaveEtiqueta` ~873. |
| `lib/generales/validaciones/cap_validar.dart` | `validarEjercicio` 376-389; `validarFormatoCuenta` / `esFormatoCuenta` ~446+; `validarCuentaSuperior` ~508+ (`${sPrefijo}Asentable` línea 540). |
| `lib/generales/idiomas/idiomas_validaciones.dart` | `validFormatoCuenta` línea 15 (es) y 52 (fr) — dicen "9.99.99.99". |
| `lib/generales/idiomas/idiomas_cuentas.dart` | hints abreviados 21-24 (es) y 81-84 (fr). |
| `lib/generales/varios/listas.dart` | `ClaseSiNo` 8-14. |
| `Documentación/01_08_Tabla_Cuentas_Asignadas.txt` | spec completa (29 líneas). |
| `Documentación/Proyecto VS_CONTA_22.txt` | estructura 236 y 242; `CUENTAS` 465/481/486; `V_CONTA_ABM_CUENTAS` 489-490; `SP_CONTA_GRABAR_CUENTA` 502; `CUE_ASENTA` `'T'`/`'F'` 549-560; bug JOIN 807 y 815. |
| Rutas y menú | `lib/rutas/rutas.dart:15`; `lib/rutas/generador_rutas.dart:85-88`; `lib/generales/inicio/menu_lateral.dart:64`; `lib/generales/idiomas/idiomas_interfaz.dart:15,96`. |

---

## 10. Actualización 24-dic-2026 (sesión de Compras: Timbrado N° asistido escribible)

- Campo asistido escribible: `ClaseCampoAbm.bAsistidaEscribible` (`lib/generales/modelos/campo_abm.dart`); en `lib/generales/widgets/campo_formulario.dart` `_construirControl` dibuja `_construirTexto(bAsistidaEscribible: true)` y ENTER lo atiende `_alEnterAsistidoEscribible` (vacío y habilitado → búsqueda asistida; con texto o deshabilitado → TAB), compartiendo `_elegirOpcionAsistida` con `_abrirBusquedaAsistida`.
- Compras: el Timbrado N° (`lib/opciones/archivos/compras_campos.dart`) usa `bAsistidaEscribible: true` + `funcBuscarAsistida: funcBuscarTimbrados`; `ClaseCompras._buscarTimbrados` (`lib/opciones/archivos/compras.dart`) filtra `_lstTimbradosProveedor` por estado A, proveedor elegido (`proveedorCodigo`) y vigencia en la Fecha de la compra con `ClaseTimbradosComun.esVigenteEnFecha` (`lib/generales/varios/timbrados_comun.dart`), y arma la etiqueta con `comVigenteDesde`/`comVigenteHasta`.
- `ClaseComprasCampos.crearCamposCabecera` ahora recibe `funcBuscarTimbrados` (required).
- Documentación: regla 25 en `Documentación/00_03_01_ABMs.txt` y NOTA 24-dic-2026 en `Documentación/02_03_01_Archivo_Compras.txt`. `flutter analyze` limpio (solo infos preexistentes) y `flutter build web --release --base-href /vs_conta/` OK.

---

Fin del documento. Generado el 20-dic-2026 al cierre de la sesión (madrugada), sin cambios de código aplicados. Al retomar: confirmar P1–P5, pasar a modo Act y aplicar el plan de la sección 5.











