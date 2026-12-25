import '../idiomas/idiomas.dart';
import '../modelos/campo_abm.dart';
import '../utilitarios/formatos.dart';
import '../validaciones/cap_validar.dart';
import 'listas.dart';

/// Campos, validaciones, auto-cálculos y datos de la tabla Proveedores: los comparten la pantalla Proveedores (ABM) y el alta rápida desde la búsqueda asistida del campo
/// Proveedor de las demás pantallas (Archivo Compras, Timbrados de Proveedores y Retenciones a Proveedores; ver ClaseProveedoresAsistido), así las dos vistas muestran lo
/// mismo y validan con las mismas reglas.
///
/// Reglas propias:
///   · Código autogenerado por trigger PROVEEDORES_BI (2 letras del nombre + secuencial): solo lectura.
///   · Localidad se elige por búsqueda asistida (ENTER) y el Departamento se deriva de ella (solo lectura).
///   · Tipo de documento se elige por combobox (lista de TIPOS_DOC_ID; R.U.C. por defecto).
///   · Al salir de la Identificación N° se completa el R.U.C. con ceros a la izquierda (ClaseCapValidar.funcCompletarRuc).
abstract final class ClaseProveedoresComun {

  /// Los 12 campos de un proveedor, en el orden de la pantalla Proveedores. [lstTiposDocId] es la lista de TIPOS_DOC_ID del backend (arma el combo Tipo de identificación y da su
  /// valor por defecto, R.U.C.). [funcBuscarLocalidades] es la búsqueda asistida de la Localidad (cada consumidor la resuelve con su servicio).
  static List<ClaseCampoAbm> crearCampos({
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarLocalidades,
    required List<Map<String, dynamic>> lstTiposDocId,
    required String sIdioma,
  }) {

    final List<String> listTiposDocOpciones = lstTiposDocId
        .map((Map<String, dynamic> o) => (o['nombre'] ?? '').toString())
        .toList();
    final List<String> listTiposDocValores = lstTiposDocId
        .map((Map<String, dynamic> o) => (o['id'] ?? '').toString())
        .toList();

    return <ClaseCampoAbm>[
      // Código generado por trigger PROVEEDORES_BI (2 letras del nombre + secuencial). Read-only.
      ClaseCampoAbm(
        bSiempreDeshabilitado: true,
        iAnchoCaracteres : 6,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'codigo',
        sEtiqueta        : ClaseIdiomas.getTexto('prvCodigo', sIdioma),
      ),
      ClaseCampoAbm(
        bMayusculas      : true,
        bObligatorio     : true,
        iAnchoCaracteres : 40,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'nombre',
        sEtiqueta        : ClaseIdiomas.getTexto('prvNombre', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintNombre', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 60,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'direccion',
        sEtiqueta        : ClaseIdiomas.getTexto('prvDireccion', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintDireccion', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'telefono',
        sEtiqueta        : ClaseIdiomas.getTexto('prvTelefono', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintTelefono', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'celular',
        sEtiqueta        : ClaseIdiomas.getTexto('prvCelular', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintCelular', sIdioma),
      ),
      ClaseCampoAbm(
        bEnGrilla            : false,
        bSiempreDeshabilitado: true,
        iAnchoCaracteres     : 22,
        oTipo                : EnumTipoCampoAbm.texto,
        sClave               : 'departamento',
        sEtiqueta            : ClaseIdiomas.getTexto('empDepartamento', sIdioma),
        sHint                : ClaseIdiomas.getTexto('empHintDepartamento', sIdioma),
      ),
      ClaseCampoAbm(
        bObligatorio      : true,
        iAnchoCaracteres  : 40,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'localidad',
        sClaveEtiqueta    : 'localidadEtiqueta',
        sEtiqueta         : ClaseIdiomas.getTexto('prvLocalidad', sIdioma),
        sTituloBuscar     : ClaseIdiomas.getTexto('prvLocalidad', sIdioma),
        funcBuscarAsistida: funcBuscarLocalidades,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 40,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'email',
        sEtiqueta        : ClaseIdiomas.getTexto('prvEmail', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintEmail', sIdioma),
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(listTiposDocOpciones),
        listOpciones     : listTiposDocOpciones,
        listValores      : listTiposDocValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'tipoIdentificacion',
        sEtiqueta        : ClaseIdiomas.getTexto('prvTipoIdentificacion', sIdioma),
        sValorDefecto    : getIdRucPorDefecto(lstTiposDocId),
      ),
      ClaseCampoAbm(
        bMayusculas      : true,
        bObligatorio     : true,
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'identificacion',
        sEtiqueta        : ClaseIdiomas.getTexto('prvIdentificacion', sIdioma),
        sHint            : ClaseIdiomas.getTexto('prvHintIdentificacion', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseLocalExterior.getListOpciones(sIdioma)),
        listOpciones     : ClaseLocalExterior.getListOpciones(sIdioma),
        listValores      : ClaseLocalExterior.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'tipoProveedor',
        sEtiqueta        : ClaseIdiomas.getTexto('prvTipoProveedor', sIdioma),
        sValorDefecto    : ClaseLocalExterior.local,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'esServicioPublico',
        sEtiqueta        : ClaseIdiomas.getTexto('prvEsServicioPublico', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('prvGrillaServicioPublico', sIdioma),
        sValorDefecto    : ClaseSiNo.no,
      ),
    ];
  }

  // ── Catálogos del proveedor ───────────────────────────────────────────────

  /// Código de TIPOS_DOC_ID ('8' = R.U.C., etc.) a partir del identificador del documento de identidad guardado en el campo. '' si no se encuentra.
  static String getCodigoTipoDoc(List<Map<String, dynamic>> lstTiposDocId, String sId) {
    final Map<String, dynamic> o = lstTiposDocId.firstWhere(
      (Map<String, dynamic> x) => (x['id'] ?? '').toString() == sId,
      orElse: () => <String, dynamic>{},
    );
    return (o['codigo'] ?? '').toString().trim();
  }

  /// Identificador de TIPOS_DOC_ID del R.U.C. (TDI_CODIGO = '8'): valor por defecto del combo Tipo de identificación.
  static String getIdRucPorDefecto(List<Map<String, dynamic>> lstTiposDocId) {
    final Map<String, dynamic> o = lstTiposDocId.firstWhere(
      (Map<String, dynamic> x) => (x['codigo'] ?? '').toString().trim() == '8',
      orElse: () => <String, dynamic>{},
    );
    return (o['id'] ?? '').toString();
  }

  /// Tipo de proveedor tal como lo guarda la tabla PROVEEDORES: 'L' (Local) o 'E' (Exterior). Vacío = 'L'.
  static String normalizarTipoProveedor(String? sValor) {
    final String s = (sValor ?? '').toString().trim();
    if (s.isEmpty) return 'L';
    return (s[0].toUpperCase() == 'E') ? 'E' : 'L';
  }

  // ── Datos que viajan entre la API y el formulario ─────────────────────────

  /// Fila del proveedor que llega de la API con los nombres de los campos del formulario: agrega 'identificacion' (numeroDocumento) y 'tipoIdentificacion' (tipoDocumento).
  static Map<String, dynamic> desdeApi(Map<String, dynamic> oProveedor) => <String, dynamic>{
    ...oProveedor,
    'identificacion'     : oProveedor['numeroDocumento'],
    'tipoIdentificacion' : oProveedor['tipoDocumento'],
  };

  /// Cuerpo que espera la API para grabar el proveedor (/api/conta/proveedores). En el alta el identificador es 0 (en la ventana de alta rápida _pk_identificador arranca en 0).
  static Map<String, dynamic> datosGrabar(Map<String, dynamic> mapValores) => <String, dynamic>{
    'identificador'     : (mapValores['_pk_identificador'] as int?) ?? 0,
    'codigo'            : mapValores['codigo']             ?? '',
    'nombre'            : mapValores['nombre']             ?? '',
    'direccion'         : mapValores['direccion']          ?? '',
    'telefono'          : mapValores['telefono']           ?? '',
    'celular'           : mapValores['celular']            ?? '',
    'localidad'         : int.tryParse((mapValores['localidad'] ?? '').toString()) ?? 0,
    'email'             : mapValores['email']              ?? '',
    'tipoDocumento'     : int.tryParse((mapValores['tipoIdentificacion'] ?? '').toString()) ?? 0,
    'numeroDocumento'   : mapValores['identificacion']     ?? '',
    'tipoProveedor'     : normalizarTipoProveedor((mapValores['tipoProveedor'] ?? '').toString()),
    'esServicioPublico' : mapValores['esServicioPublico']  ?? 'N',
  };

  /// Etiqueta visible de un proveedor ('Código - Nombre' de PRO_CNPROV; si el backend no la trajera, se arma con el código y el nombre).
  static String getEtiqueta(Map<String, dynamic> oProveedor) {
    final String sEtiqueta = (oProveedor['etiqueta'] ?? '').toString().trim();
    if (sEtiqueta.isNotEmpty) return sEtiqueta;
    final String sCodigo = (oProveedor['codigo'] ?? '').toString().trim();
    final String sNombre = (oProveedor['nombre'] ?? '').toString().trim();
    return (sCodigo.isEmpty) ? sNombre : '$sCodigo - $sNombre';
  }

  /// Opción de la búsqueda asistida del Proveedor: el id es lo que guarda la pantalla ([sClaveId]: 'codigo' en Compras y Retenciones, 'identificador' en Timbrados de
  /// Proveedores) y lo que se ve es la etiqueta 'Código - Nombre'.
  static Map<String, String> getOpcion(Map<String, dynamic> oProveedor, {required String sClaveId}) => <String, String>{
    'id'       : (oProveedor[sClaveId] ?? '').toString().trim(),
    'etiqueta' : getEtiqueta(oProveedor),
  };

  // ── Auto-cálculos, validaciones y transformaciones del formulario ─────────

  /// Departamento derivado de la Localidad: el del registro de la localidad elegida. Devuelve solo la clave que cambia; sin localidad elegida limpia el Departamento.
  static Map<String, String>? actualizarCampos(Map<String, String> mapValores, List<Map<String, dynamic>> lstLocalidades) {
    final String sLocalidad = mapValores['localidad'] ?? '';
    if (sLocalidad.isEmpty) return <String, String>{'departamento': ''};
    final Map<String, dynamic> oLoc = lstLocalidades.firstWhere(
      (Map<String, dynamic> o) => (o['id'] ?? '').toString() == sLocalidad,
      orElse: () => <String, dynamic>{},
    );
    final String sDepa = (oLoc['departamento'] ?? '').toString();
    if (sDepa.isEmpty) return null;
    return <String, String>{'departamento': sDepa};
  }

  /// Transformación al salir de un campo: la Identificación N° se completa con ceros a la izquierda cuando el documento es R.U.C. (TDI_CODIGO = '8'); los demás tipos se dejan
  /// como están (ClaseCapValidar.funcCompletarRuc).
  static String? completarIdentificacion(String sClave, String sValor, Map<String, String> mapValores, List<Map<String, dynamic>> lstTiposDocId) {
    if (sClave != 'identificacion') return null;
    if (getCodigoTipoDoc(lstTiposDocId, mapValores['tipoIdentificacion'] ?? '') != '8') return null;
    return ClaseCapValidar.funcCompletarRuc(sValor);
  }

  /// Validación cruzada del registro completo: la Identificación N° según el tipo de documento elegido (regla de ClaseCapValidar.validarIdentificacion).
  static String? validarRegistro(Map<String, dynamic> oRegistro, String sIdioma, List<Map<String, dynamic>> lstTiposDocId) {
    return ClaseCapValidar.validarIdentificacion(
      (oRegistro['identificacion']     ?? '').toString(),
      getCodigoTipoDoc(lstTiposDocId, (oRegistro['tipoIdentificacion'] ?? '').toString()),
      ClaseIdiomas.getTexto('prvIdentificacion', sIdioma),
      sIdioma,
    );
  }

}
