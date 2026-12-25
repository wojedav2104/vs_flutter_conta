import '../utilitarios/formatos.dart';
import '../varios/listas.dart';
import '../widgets/dialogo_buscar_asistido.dart';

/// Reglas del Plan de Cuentas compartidas por TODAS las pantallas que lo muestran en la búsqueda asistida (Asientos, Cuentas Asignadas, Compras, Ventas y Retenciones) y por las que
/// lo usan para resolver la cuenta escrita en una celda o para validar antes de grabar (regla de UI/UX: todas las pantallas que piden una cuenta se comportan igual).
///
/// Acá viven el orden jerárquico del árbol (cuenta padre antes que sus hijas, subcuentas después de su cuenta), las claves de presentación de la fila (código, nombre y nivel), la
/// marca de deshabilitada de las cuentas no asentables ('S': las demás se ven en gris en la lista y no se eligen, sin texto adicional) y las consultas puras del Plan.
/// Las claves de presentación son internas del diálogo: se las usa para dibujar la fila como árbol y el diálogo las quita de la opción elegida.
abstract final class ClasePlanCuentas {

  // ── Opciones de la búsqueda asistida ─────────────────────────────────────

  /// Agrega a la opción de búsqueda asistida las claves de presentación de una fila del Plan: [ClaseOpcionBuscarAsistida.sClaveCodigo] (número de cuenta y, si hay, número de
  /// subcuenta), [ClaseOpcionBuscarAsistida.sClaveNombre] (nombre de la cuenta) y [ClaseOpcionBuscarAsistida.sClaveNivel] (nivel para la sangría del árbol). Si la fila es una
  /// cuenta NO asentable agrega [ClaseOpcionBuscarAsistida.sClaveDeshabilitado]: se ve en la lista pero no se elige. Devuelve la opción nueva (no modifica [mapOpcion]).
  static Map<String, String> agregarPresentacion(Map<String, String> mapOpcion, Map<String, dynamic> oCuenta) {
    return <String, String>{
      ...mapOpcion,
      ClaseOpcionBuscarAsistida.sClaveCodigo : getCodigoCuenta(oCuenta),
      ClaseOpcionBuscarAsistida.sClaveNombre : _texto(oCuenta['nombre']),
      ClaseOpcionBuscarAsistida.sClaveNivel  : getNivelCuenta(oCuenta).toString(),
      if (!esAsentable(oCuenta)) ClaseOpcionBuscarAsistida.sClaveDeshabilitado: ClaseSiNo.si,
    };
  }

  /// true si la fila del Plan es una cuenta asentable ('S'): son las únicas que se pueden elegir en la búsqueda asistida y las únicas que la resolución de una fila del detalle
  /// acepta. Las cuentas asentables nunca tienen subcuenta.
  static bool esAsentable(Map<String, dynamic> oCuenta) => _texto(oCuenta['asentable']).toUpperCase() == ClaseSiNo.si;

  /// Opciones de la búsqueda asistida de la Cuenta N°: TODO el Plan en orden de árbol (cuenta padre antes que sus hijas y subcuentas después de su cuenta). [funcCrearOpcion] arma
  /// el id y la etiqueta de cada fila (lo que viaja a la celda) y [funcIncluir] descarta filas (por defecto no se descarta ninguna). La presentación en árbol y el estado
  /// deshabilitado de las cuentas no asentables los agrega [agregarPresentacion].
  static List<Map<String, String>> getOpciones(
    List<Map<String, dynamic>> listPlan, {
    required Map<String, String> Function(Map<String, dynamic> oCuenta) funcCrearOpcion,
    bool Function(Map<String, dynamic> oCuenta)? funcIncluir,
  }) {
    final List<Map<String, dynamic>> lstOrdenada = List<Map<String, dynamic>>.of(listPlan)..sort(compararCuentas);
    return <Map<String, String>>[
      for (final Map<String, dynamic> oCuenta in lstOrdenada)
        if (funcIncluir == null || funcIncluir(oCuenta)) agregarPresentacion(funcCrearOpcion(oCuenta), oCuenta),
    ];
  }

  /// Opciones de la búsqueda asistida de la Subc.: solo las subcuentas de la cuenta [sNumeroCuenta], ordenadas por número de subcuenta (la lista vacía cuando la cuenta no tiene
  /// subcuentas: las cuentas asentables nunca tienen).
  static List<Map<String, String>> getOpcionesSubcuentas(
    List<Map<String, dynamic>> listPlan,
    String sNumeroCuenta,
    Map<String, String> Function(Map<String, dynamic> oCuenta) funcCrearOpcion,
  ) {
    final String sCuenta = _texto(sNumeroCuenta);
    if (sCuenta.isEmpty) return <Map<String, String>>[];
    final List<Map<String, dynamic>> lstOrdenada = listPlan
        .where((Map<String, dynamic> o) => _texto(o['numeroCuenta']) == sCuenta && _texto(o['numeroSubcuenta']).isNotEmpty)
        .toList()
      ..sort(compararCuentas);
    return <Map<String, String>>[
      for (final Map<String, dynamic> oCuenta in lstOrdenada) agregarPresentacion(funcCrearOpcion(oCuenta), oCuenta),
    ];
  }

  /// Etiqueta visible de una fila del Plan: la que envía el backend ('etiquetaCuenta'); si viniera vacía se arma con el número de cuenta (más la subcuenta y el nombre, si la fila
  /// es una subcuenta).
  static String getEtiquetaCuenta(Map<String, dynamic> oCuenta) {
    final String sEtiqueta = _texto(oCuenta['etiquetaCuenta']);
    if (sEtiqueta.isNotEmpty) return sEtiqueta;
    final String sCuenta = _texto(oCuenta['numeroCuenta']);
    final String sSub    = _texto(oCuenta['numeroSubcuenta']);
    return sSub.isEmpty ? sCuenta : '$sCuenta  $sSub  ${_texto(oCuenta['nombre'])}';
  }

  /// Código de la cuenta para la columna fija de la lista: el número de cuenta y, separado por dos espacios, el número de subcuenta cuando la fila es una subcuenta.
  static String getCodigoCuenta(Map<String, dynamic> oCuenta) {
    final String sCuenta = _texto(oCuenta['numeroCuenta']);
    final String sSub    = _texto(oCuenta['numeroSubcuenta']);
    return sSub.isEmpty ? sCuenta : '$sCuenta  $sSub';
  }

  /// Nivel de la cuenta (1 = cuenta de primer grado, 5 = máximo) para la sangría del árbol: usa el que envía el backend; si viniera vacío lo deduce de la forma del número de
  /// cuenta (grupos separados por '.') y suma un nivel si la fila es una subcuenta.
  static int getNivelCuenta(Map<String, dynamic> oCuenta) {
    final int? iNivel = int.tryParse(_texto(oCuenta['nivel']));
    if (iNivel != null && iNivel > 0) return iNivel;
    final String sCuenta = _texto(oCuenta['numeroCuenta']);
    final int iGrupos = sCuenta.isEmpty ? 1 : sCuenta.split('.').length;
    return iGrupos + (_texto(oCuenta['numeroSubcuenta']).isEmpty ? 0 : 1);
  }

  // ── Búsqueda de la cuenta de una fila del detalle ────────────────────────

  /// Busca la cuenta en el Plan asentable por número de cuenta y, si se indicó, por número de subcuenta (la subcuenta se guarda con 5 dígitos: '1' → '00001').
  ///
  /// Las cuentas asentables nunca tienen subcuenta: si el Plan tiene la fila de la cuenta con la subcuenta vacía, esa fila manda aunque la fila de detalle tenga escrito un número
  /// de subcuenta (la subcuenta se descarta: no se valida y la columna Subc. queda en blanco).
  /// Sin cuenta asentable: con subcuenta escrita se busca esa subcuenta (null si no está en la cuenta); sin subcuenta escrita se prefiere la fila sin subcuenta, si no hay se
  /// devuelve la única coincidencia de ese número y si hay varias se devuelve null (ambiguo: el usuario debe escribir la subcuenta). Devuelve null si la cuenta no existe en el Plan.
  static Map<String, dynamic>? buscarCuentaEnPlan(
      List<Map<String, dynamic>> listPlan, String sNumeroCuenta, String sNumeroSubcuenta) {
    final String sCuenta = _texto(sNumeroCuenta);
    if (sCuenta.isEmpty) return null;
    final List<Map<String, dynamic>> listCuenta = listPlan
        .where((Map<String, dynamic> o) => _texto(o['numeroCuenta']) == sCuenta)
        .toList();
    if (listCuenta.isEmpty) return null;
    for (final Map<String, dynamic> o in listCuenta) {
      if (_texto(o['numeroSubcuenta']).isEmpty) return o;
    }
    final String sSub = _texto(sNumeroSubcuenta);
    if (sSub.isNotEmpty) {
      final String sSub5 = funcCompletarCeros(sSub, 5);
      for (final Map<String, dynamic> o in listCuenta) {
        if (_texto(o['numeroSubcuenta']) == sSub5) return o;
      }
      return null;
    }
    return (listCuenta.length == 1) ? listCuenta.first : null;
  }

  /// true si el número de cuenta es de una cuenta asentable del Plan (fila con la subcuenta vacía): las cuentas asentables nunca tienen subcuentas.
  static bool getCuentaAsentable(List<Map<String, dynamic>> listPlan, String sNumeroCuenta) {
    final String sCuenta = _texto(sNumeroCuenta);
    if (sCuenta.isEmpty) return false;
    return listPlan.any((Map<String, dynamic> o) =>
        _texto(o['numeroCuenta']) == sCuenta && _texto(o['numeroSubcuenta']).isEmpty);
  }

  /// true si el número de cuenta existe en el Plan asentable con alguna subcuenta (aunque la subcuenta escrita en la fila no esté en ella): permite distinguir la subcuenta
  /// inexistente de la cuenta inexistente en el mensaje de error.
  static bool getCuentaEnPlan(List<Map<String, dynamic>> listPlan, String sNumeroCuenta) {
    final String sCuenta = _texto(sNumeroCuenta);
    if (sCuenta.isEmpty) return false;
    return listPlan.any((Map<String, dynamic> o) => _texto(o['numeroCuenta']) == sCuenta);
  }

  /// Claves de la fila de detalle que completa la cuenta encontrada en el Plan: número de cuenta, número de subcuenta y nombre de la cuenta. Con [bConCuentaId] agrega el
  /// identificador que viaja al backend (las filas de Asientos tienen la columna oculta cuentaId; las de Compras, Ventas y Retenciones no).
  static Map<String, String> mapFilaDesdePlan(Map<String, dynamic> oCuenta, {bool bConCuentaId = true}) {
    return <String, String>{
      'cuenta'       : _texto(oCuenta['numeroCuenta']),
      'subcuenta'    : _texto(oCuenta['numeroSubcuenta']),
      'nombreCuenta' : (oCuenta['nombre'] ?? '').toString(),
      if (bConCuentaId) 'cuentaId': _texto(oCuenta['identificador']),
    };
  }

  /// Claves de la fila que se limpian cuando una cuenta o subcuenta escrita no existe en el Plan (la ventana de aviso ya se mostró al salir de la celda; al grabar, el mismo error
  /// se informa como "Fila N: …").
  static Map<String, String> getMapSinCuenta({bool bConCuentaId = true}) => <String, String>{
    'nombreCuenta' : '',
    if (bConCuentaId) 'cuentaId': '',
  };

  // ── Orden de las filas del Plan en la búsqueda asistida ──────────────────

  /// Comparador para ordenar las filas del Plan por número de cuenta y, dentro de la misma cuenta, por número de subcuenta: "1", "1.01", "1.01.01", ..., "1.02", "2".
  /// Lo usa la búsqueda asistida de cuentas (ver [_compararNumeroCuenta]).
  static int compararCuentas(Map<String, dynamic> oA, Map<String, dynamic> oB) {
    final int iCuenta = _compararNumeroCuenta(_texto(oA['numeroCuenta']), _texto(oB['numeroCuenta']));
    if (iCuenta != 0) return iCuenta;
    return _texto(oA['numeroSubcuenta']).compareTo(_texto(oB['numeroSubcuenta']));
  }

  /// Compara dos números de cuenta grupo a grupo (separador '.'): "1.01" contra "1.01.01" da negativo porque la cuenta más corta va primero (la cuenta padre antes que su hija).
  static int _compararNumeroCuenta(String sA, String sB) {
    if (sA == sB) return 0;
    final List<String> listA = sA.split('.');
    final List<String> listB = sB.split('.');
    final int iGrupos = (listA.length < listB.length) ? listA.length : listB.length;
    for (int i = 0; i < iGrupos; i++) {
      final int iComparacion = _compararGrupo(listA[i], listB[i]);
      if (iComparacion != 0) return iComparacion;
    }
    return listA.length.compareTo(listB.length);
  }

  /// Compara dos grupos de un número de cuenta: como números si los dos son numéricos ('01' < '2' < '10') y si no alfabéticamente.
  static int _compararGrupo(String sA, String sB) {
    if (sA == sB) return 0;
    final int? iA = int.tryParse(sA);
    final int? iB = int.tryParse(sB);
    if (iA != null && iB != null && iA != iB) return iA.compareTo(iB);
    return sA.compareTo(sB);
  }

  static String _texto(dynamic oValor) => (oValor == null) ? '' : oValor.toString().trim();

}
