/// Selección por letra en los combos (regla 35 de 00_03_01_ABMs): con el foco en un campo de tipo lista, pulsar una letra elige la opción que empieza con esa letra sin abrir la lista.
/// Punto único del plegado de mayúsculas y acentos ("Sí" → s, "Étranger" → e) y de las opciones candidatas de cada letra. La ventana del ciclo y el teclado viven en ClaseComboPorLetra
/// (lib/generales/widgets/combo_por_letra.dart).
abstract final class ClaseListaLetra {

  /// Letras con acento o diéresis del español y del francés, plegadas a su letra base en minúscula: la opción "Sí" responde a la "s" y el usuario que teclea "e" elige "Étranger".
  static const Map<String, String> _mapPlegado = <String, String>{
    'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a',
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
    'ñ': 'n', 'ç': 'c', 'ý': 'y', 'ÿ': 'y',
  };

  /// Letra del carácter tecleado, en minúscula y sin acento; null si el carácter no es una letra (dígito, signo, espacio): esas teclas no eligen nada en el combo.
  static String? getLetra(String sCaracter) {
    if (sCaracter.isEmpty) return null;
    final String sPrimera = sCaracter.substring(0, 1).toLowerCase();
    final String sLetra   = _mapPlegado[sPrimera] ?? sPrimera;
    return RegExp(r'^[a-z]$').hasMatch(sLetra) ? sLetra : null;
  }

  /// Letra inicial de una opción ("Sí" → s, "Étranger" → e), en minúscula y sin acento; null si la opción está vacía o no empieza con una letra.
  static String? getLetraInicial(String sOpcion) {
    final String sTexto = sOpcion.trim();
    if (sTexto.isEmpty) return null;
    return getLetra(sTexto);
  }

  /// Índices (en el orden de la lista) de las opciones que empiezan con [sLetra] (ya plegada con getLetra): vacía si ninguna empieza así.
  static List<int> getIndicesPorLetra(List<String> listOpciones, String sLetra) {
    final List<int> listIndices = <int>[];
    for (int i = 0; i < listOpciones.length; i++) {
      if (getLetraInicial(listOpciones[i]) == sLetra) listIndices.add(i);
    }
    return listIndices;
  }

  /// Candidata que sigue a [iIndiceActual] dentro de [listCandidatos], con vuelta al principio: al repetir la misma letra el combo va recorriendo las opciones que empiezan igual. Si el
  /// índice actual no está en la lista (o es -1) devuelve la primera; null si la lista está vacía.
  static int? getSiguienteCandidato(List<int> listCandidatos, int iIndiceActual) {
    if (listCandidatos.isEmpty) return null;
    final int iPosicion = listCandidatos.indexOf(iIndiceActual);
    if (iPosicion < 0) return listCandidatos.first;
    return listCandidatos[(iPosicion + 1) % listCandidatos.length];
  }

}
