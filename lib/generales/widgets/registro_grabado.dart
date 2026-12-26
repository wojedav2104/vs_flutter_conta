/// Ubicación del registro recién grabado dentro de la lista que el padre recargó desde el backend.
///
/// Regla UI/UX: después de grabar, el formulario (ABM o Cabecera/Detalle) muestra el registro que se agregó o se modificó, no el primero de la lista, mientras está la ventana
/// de "grabación exitosa" (tras un ALTA el formulario queda como si se hubiera hecho clic en Agregar y Cancelar vuelve a este registro; regla 34 de 00_03_01_ABMs). El
/// formulario guarda la PK compuesta del registro grabado y el conjunto de PKs que había antes de grabar; con eso ubica el registro en la lista nueva, sin que el padre tenga
/// que informar nada más.
abstract final class ClaseRegistroGrabado {

  /// Clave única 'servidor|identificador' de un registro (cadena vacía si no tiene PK o si el identificador es 0: registro todavía no grabado).
  static String clavePk(Map<String, dynamic> oRegistro) {
    final String sIdentificador = (oRegistro['identificador'] ?? '').toString().trim();
    if (sIdentificador.isEmpty || sIdentificador == '0') return '';
    final String sServidor = (oRegistro['servidor'] ?? '').toString().trim();
    return '$sServidor|$sIdentificador';
  }

  /// Conjunto de PKs de la lista (para distinguir después qué registro es el nuevo).
  static Set<String> clavesPks(List<Map<String, dynamic>> listRegistros) {
    return <String>{
      for (final Map<String, dynamic> oRegistro in listRegistros) clavePk(oRegistro),
    }..remove('');
  }

  /// Índice del registro grabado en [listRegistros] (la lista que recargó el padre) o -1 si no está
  /// (el padre no recargó la lista: el formulario lo refleja localmente).
  ///
  /// 1) Modificación (o alta cuyo identificador ya volvió en el registro): se busca por PK compuesta.
  /// 2) Alta: es el registro cuya PK no estaba en [setPksAntes]. Si hay más de uno (otro usuario grabó al mismo tiempo), se desempata por los valores enviados y, si no,
  ///    por el identificador mayor (el último insertado).
  static int indiceGrabado(
      List<Map<String, dynamic>> listRegistros, Map<String, dynamic> mapGrabado, Set<String> setPksAntes) {
    if (listRegistros.isEmpty) return -1;
    final String sPkGrabada = clavePk(<String, dynamic>{
      'servidor'      : mapGrabado['servidor']      ?? mapGrabado['_pk_servidor'],
      'identificador' : mapGrabado['identificador'] ?? mapGrabado['_pk_identificador'],
    });
    if (sPkGrabada.isNotEmpty) {
      for (int i = 0; i < listRegistros.length; i++) {
        if (clavePk(listRegistros[i]) == sPkGrabada) return i;
      }
    }
    final List<int> listNuevos = <int>[
      for (int i = 0; i < listRegistros.length; i++)
        if (clavePk(listRegistros[i]).isNotEmpty && !setPksAntes.contains(clavePk(listRegistros[i]))) i,
    ];
    if (listNuevos.length == 1) return listNuevos.first;
    if (listNuevos.length > 1) {
      for (final int i in listNuevos) {
        if (_coincide(listRegistros[i], mapGrabado)) return i;
      }
      int iMayor = listNuevos.first;
      for (final int i in listNuevos) {
        if (funcIdentificador(listRegistros[i]) > funcIdentificador(listRegistros[iMayor])) iMayor = i;
      }
      return iMayor;
    }
    return -1;
  }

  /// Identificador numérico de un registro (0 si no lo tiene o si es un alta: `_pk_identificador` = 0). Acepta también el registro enviado a grabar, que lleva la PK en
  /// '_pk_identificador'.
  static int funcIdentificador(Map<String, dynamic> oRegistro) {
    final dynamic oValor = oRegistro['identificador'] ?? oRegistro['_pk_identificador'];
    if (oValor is num) return oValor.toInt();
    return int.tryParse((oValor ?? '').toString().trim()) ?? 0;
  }

  /// true si todos los valores no vacíos enviados al grabar coinciden con los del registro.
  static bool _coincide(Map<String, dynamic> oRegistro, Map<String, dynamic> mapGrabado) {
    for (final MapEntry<String, dynamic> oEntrada in mapGrabado.entries) {
      if (oEntrada.key.startsWith('_pk_')) continue;
      if (oEntrada.key == 'detalles') continue;
      final String sEnviado = oEntrada.value.toString().trim();
      if (sEnviado.isEmpty) continue;
      if (!oRegistro.containsKey(oEntrada.key)) continue;
      if (oRegistro[oEntrada.key].toString().trim() != sEnviado) return false;
    }
    return true;
  }

}
