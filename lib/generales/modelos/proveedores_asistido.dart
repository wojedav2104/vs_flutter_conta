import 'package:flutter/material.dart';

import '../idiomas/idiomas.dart';
import '../servicios/conta_service.dart';
import '../varios/proveedores_comun.dart';
import '../widgets/ventana_formulario.dart';

/// Proveedores para las pantallas que piden un proveedor (Archivo Compras, Timbrados de Proveedores y Retenciones a Proveedores): todas se comportan igual (regla de UI/UX).
///
/// Guarda en memoria las listas del backend (proveedores, localidades y tipos de documento de identidad) y ofrece lo que esperan los campos asistidos:
///  - [buscarProveedores]: búsqueda asistida con TODOS los proveedores, que se ven como 'Código - Nombre' (PRO_CNPROV). El id de la opción es lo que guarda la pantalla (el
///    código en Compras y Retenciones, el identificador en Timbrados de Proveedores). Sin proveedores devuelve la lista vacía (no null): la ventana abre igual, avisa "No se
///    encontró ningún registro" en el lugar de la lista y deja a mano el botón Agregar.
///  - [agregarProveedor]: alta rápida (botón Agregar de esa búsqueda): abre la ventana genérica (funcMostrarAltaRapidaAsistida) con los mismos campos y reglas que la pantalla
///    Proveedores (ClaseProveedoresComun), graba con ContaService.grabarProveedor, recarga la lista y devuelve la opción del proveedor grabado.
///  - [buscarLocalidades], [actualizarCampos] y [completarIdentificacion]: los campos del alta de un proveedor (Localidad asistida, Departamento derivado y R.U.C. completado).
class ClaseProveedoresAsistido {

  ClaseProveedoresAsistido({required this.funcIdioma, required this.oContaService});

  /// Idioma de la aplicación (lo lee de las preferencias la pantalla que usa esta clase).
  final String Function() funcIdioma;

  /// Servicio con el que se piden y graban los proveedores, las localidades y los tipos de documento de identidad.
  final ContaService oContaService;

  /// Proveedores del backend (caché de la pantalla).
  List<Map<String, dynamic>> lstProveedores = <Map<String, dynamic>>[];

  /// Localidades del backend (caché): alimentan la búsqueda de la Localidad y el Departamento derivado del alta rápida.
  List<Map<String, dynamic>> lstLocalidades = <Map<String, dynamic>>[];

  /// Tipos de documento de identidad (TIPOS_DOC_ID): arman el combo Tipo de identificación del alta rápida.
  List<Map<String, dynamic>> lstTiposDocId = <Map<String, dynamic>>[];

  bool _bCargado = false;

  // ── Listas del backend (caché) ────────────────────────────────────────────

  /// Carga (una sola vez) los proveedores, las localidades y los tipos de documento de identidad del backend.
  Future<void> cargar() async {
    if (_bCargado) return;
    final List<List<Map<String, dynamic>>> listRespuestas = await Future.wait(<Future<List<Map<String, dynamic>>>>[
      oContaService.listarProveedores(),
      oContaService.listarLocalidades(),
      oContaService.listarTiposDocId(),
    ]);
    lstProveedores = listRespuestas[0];
    lstLocalidades = listRespuestas[1];
    lstTiposDocId  = listRespuestas[2];
    _bCargado      = true;
  }

  /// Recarga la lista de proveedores desde el backend (es el funcRefrescar del alta rápida: la opción del registro grabado sale de la lista recargada).
  Future<void> recargarProveedores() async {
    lstProveedores = await oContaService.listarProveedores();
  }

  /// Proveedor de la caché por su código (Compras, Retenciones) o por su identificador (Timbrados de Proveedores). Null si no existe.
  Map<String, dynamic>? getProveedor(String sValor, {required String sClaveId}) {
    final String sClave = sValor.trim();
    if (sClave.isEmpty) return null;
    for (final Map<String, dynamic> o in lstProveedores) {
      if ((o[sClaveId] ?? '').toString().trim() == sClave) return o;
    }
    return null;
  }

  // ── Búsqueda asistida del Proveedor ───────────────────────────────────────

  /// Opciones de la búsqueda asistida del Proveedor: TODOS los proveedores con la etiqueta 'Código - Nombre' (PRO_CNPROV). Sin proveedores devuelve la lista vacía (no null):
  /// con funcAgregarAsistida la ventana abre igual, avisa "No se encontró ningún registro" en el lugar de la lista y deja a mano el botón Agregar.
  Future<List<Map<String, String>>?> buscarProveedores(Map<String, String> mapValores, {required String sClaveId}) async {
    if (!_bCargado) await cargar();
    return lstProveedores
        .map((Map<String, dynamic> o) => ClaseProveedoresComun.getOpcion(o, sClaveId: sClaveId))
        .toList();
  }

  /// Opciones de la búsqueda asistida de la Localidad del alta rápida de un proveedor (refresca la caché, que también alimenta el Departamento derivado). Sin localidades
  /// devuelve null ("No se encontró ningún registro").
  Future<List<Map<String, String>>?> buscarLocalidades(Map<String, String> mapValores) async {
    lstLocalidades = await oContaService.listarLocalidades();
    if (lstLocalidades.isEmpty) return null;
    return lstLocalidades.map((Map<String, dynamic> o) => <String, String>{
      'id'       : (o['id']       ?? '').toString(),
      'etiqueta' : (o['etiqueta'] ?? '').toString(),
    }).toList();
  }

  // ── Formulario de un proveedor (alta rápida) ──────────────────────────────

  /// Auto-cálculos del formulario de un proveedor: el Departamento derivado de la Localidad.
  Map<String, String>? actualizarCampos(Map<String, String> mapValores) =>
      ClaseProveedoresComun.actualizarCampos(mapValores, lstLocalidades);

  /// Transformación al salir de un campo del formulario de un proveedor: completa el R.U.C. con ceros a la izquierda.
  String? completarIdentificacion(String sClave, String sValor, Map<String, String> mapValores) =>
      ClaseProveedoresComun.completarIdentificacion(sClave, sValor, mapValores, lstTiposDocId);

  /// Grabación del alta rápida de un proveedor: manda el cuerpo que espera la API (/api/conta/proveedores) y devuelve el mensaje de error o null si salió bien. El alta es
  /// siempre nueva (identificador 0): la ventana no modifica proveedores existentes.
  Future<String?> grabarProveedor(Map<String, dynamic> mapValores) =>
      oContaService.grabarProveedor(ClaseProveedoresComun.datosGrabar(mapValores));

  // ── Alta rápida (botón Agregar de la búsqueda) ────────────────────────────

  /// Alta rápida de un proveedor desde la búsqueda asistida del campo Proveedor (botón Agregar): abre la ventana genérica (funcMostrarAltaRapidaAsistida, la misma de la regla 26 de
  /// 00_03_01_ABMs) con los campos, auto-cálculos y reglas de la pantalla Proveedores (ClaseProveedoresComun), graba en el backend y devuelve la opción del proveedor grabado
  /// ({id: código o identificador, etiqueta: 'Código - Nombre'}) para que el campo lo elija como si viniera de la lista. Devuelve null si se cancela la ventana.
  Future<Map<String, String>?> agregarProveedor(BuildContext oContexto, {required String sClaveId}) async {
    await cargar();
    if (!oContexto.mounted) return null;
    final String sIdioma = funcIdioma();
    final Set<String> setIdsAnteriores = lstProveedores
        .map((Map<String, dynamic> o) => (o['identificador'] ?? '').toString().trim())
        .toSet();
    return funcMostrarAltaRapidaAsistida(
      oContexto            : oContexto,
      funcActualizarCampos : actualizarCampos,
      funcAlPerderFoco     : completarIdentificacion,
      funcGrabar           : grabarProveedor,
      // Con la lista ya recargada (funcRefrescar), la opción sale del proveedor recién grabado para que se vea igual que los anteriores.
      funcOpcion           : (Map<String, String> mapEscrito) async {
        final Map<String, dynamic>? oNuevo = _getProveedorNuevo(setIdsAnteriores, mapEscrito);
        if (oNuevo == null) return null;
        return ClaseProveedoresComun.getOpcion(oNuevo, sClaveId: sClaveId);
      },
      funcRefrescar        : recargarProveedores,
      funcValidarRegistro  : (Map<String, dynamic> oRegistro) async =>
          ClaseProveedoresComun.validarRegistro(oRegistro, sIdioma, lstTiposDocId),
      listCampos           : ClaseProveedoresComun.crearCampos(
        funcBuscarLocalidades : buscarLocalidades,
        lstTiposDocId         : lstTiposDocId,
        sIdioma               : sIdioma,
      ),
      sFocoInicial         : 'nombre',
      sIdioma              : sIdioma,
      sTitulo              : ClaseIdiomas.getTexto('catAgregarProveedor', sIdioma),
    );
  }

  /// Proveedor recién grabado: el de la lista recargada cuyo identificador no estaba antes de abrir la ventana (si hubiera más de uno, el primero). Respaldo: el que coincide en
  /// nombre e Identificación N° con lo escrito en la ventana.
  Map<String, dynamic>? _getProveedorNuevo(Set<String> setIdsAnteriores, Map<String, String> mapEscrito) {
    for (final Map<String, dynamic> o in lstProveedores) {
      if (!setIdsAnteriores.contains((o['identificador'] ?? '').toString().trim())) return o;
    }
    final String sNombre = (mapEscrito['nombre'] ?? '').trim().toUpperCase();
    final String sNumero = (mapEscrito['identificacion'] ?? '').trim().toUpperCase();
    if (sNombre.isEmpty) return null;
    for (final Map<String, dynamic> o in lstProveedores) {
      final bool bNombre = (o['nombre'] ?? '').toString().trim().toUpperCase() == sNombre;
      final bool bNumero = (o['numeroDocumento'] ?? '').toString().trim().toUpperCase() == sNumero;
      if (bNombre && bNumero) return o;
    }
    return null;
  }

}
