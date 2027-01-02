import 'package:flutter/services.dart';



/// Límites de años admitidos en toda la aplicación.
/// Única fuente de estos límites (validaciones y selectores de fecha).
///
/// Regla: ningún año puede ser mayor que el año actual — por eso el tope
/// superior es un getter y no una constante.
abstract final class ClaseFechas {

  static        int getAnoMaximo() => DateTime.now().year;
  static        int getAnoMaximoVigencia() => DateTime.now().year + 1;
  static const  int iAnoMinimo = 2020; 

}

// ── Fechas y horas ──────────────────────────────────────────────────────────

/// Formatea una fecha como dd/mm/aaaa.
String funcFormatearFecha(DateTime fFecha) {
  return '${fFecha.day.toString().padLeft(2, '0')}/'
         '${fFecha.month.toString().padLeft(2, '0')}/'
         '${fFecha.year}';
}

/// Formatea una hora como hh:mm.
String funcFormatearHora(int iHora, int iMinuto) {
  return '${iHora.toString().padLeft(2, '0')}:'
         '${iMinuto.toString().padLeft(2, '0')}';
}

/// Convierte una cadena dd/mm/aaaa a DateTime.
/// Devuelve null si el formato no es válido, si la fecha no existe
/// (31/02/2026, 30/02/2026, 29/02 fuera de año bisiesto) o si el año está
/// fuera del rango admitido por ClaseFechas (hasta el año que viene, para
/// poder validar las vigencias de los timbrados; los movimientos acotan el
/// año con validarFechaEnRango, validarEjercicio y validarFechaEnEjercicio).
DateTime? funcParsearFecha(String sValor) {
  final RegExpMatch? oMatch =
      RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(sValor.trim());
  if (oMatch == null) return null;
  final int? iDia  = int.tryParse(oMatch.group(1)!);
  final int? iMes  = int.tryParse(oMatch.group(2)!);
  final int? iAno = int.tryParse(oMatch.group(3)!);
  if (iDia == null || iMes == null || iAno == null) return null;
  if (iAno < ClaseFechas.iAnoMinimo || iAno > ClaseFechas.getAnoMaximoVigencia()) return null;
  final DateTime fFecha = DateTime(iAno, iMes, iDia);
  // DateTime normaliza las fechas imposibles (31/02/2026 → 03/03/2026):
  // si los componentes cambiaron, la fecha original no existía.
  if (fFecha.day != iDia || fFecha.month != iMes || fFecha.year != iAno) return null;
  return fFecha;
}

/// Convierte una cadena hh:mm a los minutos contados desde las 00:00.
/// Devuelve null si el formato no es válido o si la hora está fuera
/// del rango 00:00–23:59.
int? funcParsearHora(String sValor) {
  final RegExpMatch? oMatch =
      RegExp(r'^(\d{1,2}):(\d{1,2})$').firstMatch(sValor.trim());
  if (oMatch == null) return null;
  final int? iHora   = int.tryParse(oMatch.group(1)!);
  final int? iMinuto = int.tryParse(oMatch.group(2)!);
  if (iHora == null || iMinuto == null) return null;
  if (iHora > 23 || iMinuto > 59) return null;
  return iHora * 60 + iMinuto;
}


// ── Números ─────────────────────────────────────────────────────────────────

/// Convierte "1.234.567" a 1234567 (elimina separadores de miles).
/// Devuelve 0 si el texto no representa un número entero.
int funcParsearEnteroMiles(String sValor) {
  return funcParsearEnteroMilesEstricto(sValor) ?? 0;
}

/// Igual que funcParsearEnteroMiles pero devuelve null cuando el texto no
/// representa un número entero válido. Pensada para validaciones estrictas.
int? funcParsearEnteroMilesEstricto(String sValor) {
  final String sLimpio = sValor.trim().replaceAll('.', '').replaceAll(' ', '');
  if (sLimpio.isEmpty) return null;
  return int.tryParse(sLimpio);
}

/// Convierte 1234567 a "1.234.567" (o "1 234 567"), usando el separador de
/// miles del formato elegido ('latino' usa punto; 'frances' usa espacio).
String funcFormatearEnteroMiles(int iValor, String sSeparadorMiles) {
  final String sDato = iValor.abs().toString();
  final StringBuffer oBuffer = StringBuffer();
  if (iValor < 0) oBuffer.write('-');
  for (int i = 0; i < sDato.length; i++) {
    if (i > 0 && (sDato.length - i) % 3 == 0) oBuffer.write(sSeparadorMiles);
    oBuffer.write(sDato[i]);
  }
  return oBuffer.toString();
}

/// Formatea un número según la máscara de entrada y el separador de miles
/// del formato elegido.
///
/// · Limita la cantidad de dígitos enteros a la que admite la máscara.
/// · Si se ingresaron más decimales de los que admite la máscara, el valor
///   se redondea HACIA ARRIBA (regla Paraguay: 1000,7 se convierte en 1001).
String funcFormatearNumero(String sValor, String sMascara, String sSeparadorMiles) {

  final int iPosComa   = sMascara.indexOf(',');
  final int iDecimales = (iPosComa < 0) ? 0 : sMascara.length - iPosComa - 1;
  final int iMaxEnteros = (iPosComa < 0)
      ? sMascara.split('').where((s) => s == '9').length
      : sMascara.substring(0, iPosComa).split('').where((s) => s == '9').length;

  final List<String> listPartes = sValor.split(',');
  String sEnteros   = listPartes[0].replaceAll(RegExp(r'[^0-9]'), '');
  String sDecimales = (listPartes.length > 1)
      ? listPartes[1].replaceAll(RegExp(r'[^0-9]'), '')
      : '';

  if (sEnteros.isEmpty && sDecimales.isEmpty) return '';
  if (sEnteros.length > iMaxEnteros) sEnteros = sEnteros.substring(0, iMaxEnteros);

  // Valor escalado a iDecimales decimales, redondeando hacia arriba cuando
  // el usuario ingresó decimales de más.
  int iValor;
  if (sDecimales.length <= iDecimales) {
    iValor = int.parse(
        (sEnteros.isEmpty ? '0' : sEnteros) + sDecimales.padRight(iDecimales, '0'));
  } else {
    iValor = int.parse(
        (sEnteros.isEmpty ? '0' : sEnteros) + sDecimales.substring(0, iDecimales));
    if (sDecimales.substring(iDecimales).contains(RegExp(r'[1-9]'))) iValor += 1;
  }

  final String sEscalar      = iValor.toString().padLeft(iDecimales + 1, '0');
  final String sParteEntera  = sEscalar.substring(0, sEscalar.length - iDecimales);
  final String sParteDecimal = sEscalar.substring(sEscalar.length - iDecimales);

    // Agrupa de a miles solo si la máscara trae el separador ('999.999.999');
  // una máscara sin separadores ('9999') se muestra tal cual, respetando la
  // máscara (spec 00_00_03). Así el texto mostrado nunca supera el ancho
  // reservado, que es el largo de la máscara.
  final bool bAgruparMiles = sMascara.contains(sSeparadorMiles);
  final StringBuffer oBuffer = StringBuffer();
  for (int i = 0; i < sParteEntera.length; i++) {
    if (bAgruparMiles && i > 0 && (sParteEntera.length - i) % 3 == 0) {
      oBuffer.write(sSeparadorMiles);
    }
    oBuffer.write(sParteEntera[i]);
  }
  
  String sResultado = oBuffer.toString();
  if (iDecimales > 0) sResultado = '$sResultado,$sParteDecimal';
  return sResultado;

}

/// Formatea un valor plano según la máscara del campo para mostrarlo (regla UI/UX: fuera de la edición el número siempre se ve con su máscara).
/// funcFormatearNumero espera la coma como separador decimal y el separador de miles sale de la propia máscara ('999.999.999' → '.'). Un valor vacío se muestra vacío.
String funcFormatearNumeroConMascara(String sValor, String sMascara) {
  if (sValor.trim().isEmpty) return '';
  String sSeparadorMiles = '.';
  for (int i = 0; i < sMascara.length; i++) {
    if (sMascara[i] != '9') {
      sSeparadorMiles = sMascara[i];
      break;
    }
  }
  return funcFormatearNumero(sValor.replaceAll('.', ','), sMascara, sSeparadorMiles);
}


// ── Formateadores de entrada ────────────────────────────────────────────────

/// Formateador para números enteros con separador de miles.
/// Ejemplo: el usuario escribe 1234567 y se visualiza 1.234.567
class ClaseFormatoMiles extends TextInputFormatter {

  ClaseFormatoMiles({
    this.iMaxDigitos     = 12,
    this.sSeparadorMiles = '.',
  });

  final int    iMaxDigitos;
  final String sSeparadorMiles;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oValorAnterior, TextEditingValue oValorNuevo) {
    String sDigitos = oValorNuevo.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (sDigitos.length > iMaxDigitos) sDigitos = sDigitos.substring(0, iMaxDigitos);
    if (sDigitos.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    sDigitos = sDigitos.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final StringBuffer oBuffer = StringBuffer();
    for (int i = 0; i < sDigitos.length; i++) {
      if (i > 0 && (sDigitos.length - i) % 3 == 0) oBuffer.write(sSeparadorMiles);
      oBuffer.write(sDigitos[i]);
    }
    final String sResultado = oBuffer.toString();
    return TextEditingValue(
      text      : sResultado,
      selection : TextSelection.collapsed(offset: sResultado.length),
    );
  }

}

/// Formateador de entrada para máscaras fijas como '999-999-9999999', '99/99/9999' (fecha) o '99:99' (hora): el usuario teclea solo dígitos y los separadores de la máscara se
/// insertan solos (MÁSCARAS DE ENTRADA de 00_00_03). Los caracteres '9' representan un dígito (0-9); los demás son fijos y se muestran tal cual en la posición que ocupan en la
/// máscara (mientras se teclea también se ve el separador que sigue aunque todavía no haya dígitos para él: '2147' → '21/47/', '25' → '25:').
///
/// BACKSPACE borra SIEMPRE un dígito (regla 28 de 00_03_01_ABMs): si el usuario borra un separador, la máscara lo volvería a insertar y la tecla parecería no hacer nada; en ese
/// caso se borra también el último dígito ('21/47/' + BACKSPACE → '21/4'; '25:' + BACKSPACE → '2'; '001-002-' + BACKSPACE → '001-00'). Se detecta comparando con el valor
/// anterior: el texto nuevo es más corto, conserva los mismos dígitos y el cursor quedó al final.
class ClaseFormatoMascara extends TextInputFormatter {

  ClaseFormatoMascara({
    required this.sMascara,
  });

  final String sMascara;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oValorAnterior, TextEditingValue oValorNuevo) {
    String sDigitos = oValorNuevo.text.replaceAll(RegExp(r'[^0-9]'), '');
    // BACKSPACE sobre un separador: el texto nuevo es más corto, conserva los mismos dígitos y el cursor quedó al final → se borra también el último dígito.
    final String sDigitosAnteriores = oValorAnterior.text.replaceAll(RegExp(r'[^0-9]'), '');
    final bool   bCaretAlFinal      = oValorNuevo.selection.baseOffset < 0 || oValorNuevo.selection.baseOffset >= oValorNuevo.text.length;
    if (bCaretAlFinal && oValorNuevo.text.length < oValorAnterior.text.length && sDigitos == sDigitosAnteriores && sDigitos.isNotEmpty) {
      sDigitos = sDigitos.substring(0, sDigitos.length - 1);
    }
    final int iMaxDigitos = sMascara.split('').where((String s) => s == '9').length;
    if (sDigitos.length > iMaxDigitos) sDigitos = sDigitos.substring(0, iMaxDigitos);
    final String sResultado = funcAplicarMascara(sDigitos, sMascara);
    return TextEditingValue(
      text      : sResultado,
      selection : TextSelection.collapsed(offset: sResultado.length),
    );
  }

}


// ── Ordenamiento de grillas ─────────────────────────────────────────────────

/// Interpreta un valor de grilla como número para ordenarlo.
/// Ej: "1.234.567" → 1234567 ; "12,5" → 12.5
num? funcNumeroOrden(String sValor) {
  final String sLimpio = sValor.trim()
      .replaceAll(' ', '')
      .replaceAll('.', '')
      .replaceAll(',', '.');
  return num.tryParse(sLimpio);
}

/// Interpreta un valor de grilla como fecha para ordenarlo.
DateTime? funcFechaOrden(String sValor) {
  return funcParsearFecha(sValor) ?? DateTime.tryParse(sValor);
}

// Para ordenar por hora se usa directamente funcParsearHora (devuelve los
// minutos desde las 00:00, comparables como enteros).


// ── Utilidades ──────────────────────────────────────────────────────────────

/// Ancho mínimo de un campo de lista: caracteres de la opción más larga.
int funcAnchoOpcion(List<String> listOpciones) {
  int iAncho = 0;
  for (final String sOpcion in listOpciones) {
    if (sOpcion.length > iAncho) iAncho = sOpcion.length;
  }
  return iAncho;
}

/// Completa con ceros a la izquierda hasta iLong caracteres.
/// Ej: funcCompletarCeros('123', 6) → '000123'. Un valor vacío se mantiene.
String funcCompletarCeros(String sValor, int iLong) {
  final String sDato = sValor.trim();
  if (sDato.isEmpty) return '';
  return sDato.padLeft(iLong, '0');
}

/// Aplica una máscara de entrada (ej: '999-999-9999999') sobre una cadena de
/// dígitos: cada '9' se reemplaza por un dígito disponible y los demás
/// caracteres se insertan tal cual. Los dígitos sobrantes se ignoran.
String funcAplicarMascara(String sDigitos, String sMascara) {
  final StringBuffer oSalida = StringBuffer();
  int i = 0;
  for (int j = 0; j < sMascara.length; j++) {
    if (sMascara[j] == '9') {
      if (i >= sDigitos.length) break;
      oSalida.write(sDigitos[i++]);
    } else {
      oSalida.write(sMascara[j]);
    }
  }
  return oSalida.toString();
}

/// Completa con ceros a la izquierda el ÚLTIMO grupo de una máscara con separadores (ej: '999-999-9999999') cuando los grupos anteriores ya están completos y el último quedó
/// incompleto: el usuario escribe '001-002-3' y queda '001-002-0000003'; '001-002-14' → '001-002-0000014'. Es la regla de todos los números de documento con la máscara de tres
/// grupos (Timbrados Propios, Compras, Ventas, Retenciones Clientes y Proveedores), al salir del campo o al grabar.
/// Devuelve el valor tal cual cuando: está vacío, la máscara tiene un solo grupo (ej: '99999999'), los grupos anteriores no están completos ('001-002-' o '001-00') o el último grupo
/// ya está completo ('001-002-0000003'). El campo vacío queda vacío: nunca se inventa un número.
String funcCompletarUltimoGrupoMascara(String sValor, String sMascara) {
  final String sDato = sValor.trim();
  if (sDato.isEmpty) return sValor;
  // Grupos de la máscara: cantidad de '9' entre separadores (ej: '999-999-9999999' → [3, 3, 7]).
  final List<int> listGrupos = <int>[];
  int iGrupo = 0;
  for (int i = 0; i < sMascara.length; i++) {
    if (sMascara[i] == '9') {
      iGrupo++;
    } else {
      if (iGrupo > 0) listGrupos.add(iGrupo);
      iGrupo = 0;
    }
  }
  if (iGrupo > 0) listGrupos.add(iGrupo);
  if (listGrupos.length < 2) return sValor;          // Un solo grupo (ej: timbrado): no aplica.
  final int iUltimo = listGrupos.removeLast();       // Posiciones del último grupo.
  int iPrevios = 0;
  for (final int iG in listGrupos) {
    iPrevios += iG;
  }
  final String sDigitos = sDato.replaceAll(RegExp(r'[^0-9]'), '');
  if (sDigitos.length <= iPrevios || sDigitos.length >= iPrevios + iUltimo) return sValor;
  final String sCompletado = sDigitos.substring(0, iPrevios) + sDigitos.substring(iPrevios).padLeft(iUltimo, '0');
  return funcAplicarMascara(sCompletado, sMascara);
}

/// Convierte un importe tecleado a double ('1234.56' o '1234,56').
/// Devuelve null si el texto no es un importe válido.
double? funcParsearNumero(String sValor) {
  final String sDato = sValor.trim().replaceAll(' ', '');
  if (sDato.isEmpty) return null;
  final String sNormalizado = sDato.replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(sNormalizado)) return null;
  return double.tryParse(sNormalizado);
}


// ── Funciones auxiliares para formularios ─────────────────────────────────

/// Formatea un importe para mostrarlo en la fila de totales:
/// '1.234.567,00' en formato latino o '1 234 567,00' en formato francés.
/// Los decimales solo se muestran si son distintos de cero.
String funcFormatearImporte(double dValor, String sFormato) {
  final bool   bLatino           = (sFormato != 'frances');
  final String sSeparadorMiles   = bLatino ? '.' : ' ';
  final String sSeparadorDecimal = bLatino ? ',' : '.';
  final String sBase    = dValor.abs().toStringAsFixed(2);
  final List<String> listPartes = sBase.split('.');
  final String sEnteros = listPartes[0];
  final StringBuffer oSalida = StringBuffer();
  for (int i = 0; i < sEnteros.length; i++) {
    if (i > 0 && (sEnteros.length - i) % 3 == 0) oSalida.write(sSeparadorMiles);
    oSalida.write(sEnteros[i]);
  }
  if (listPartes[1] != '00') {
    oSalida..write(sSeparadorDecimal)..write(listPartes[1]);
  }
  return '${dValor < 0 ? '-' : ''}$oSalida';
}

/// Formatea un importe sin separador de miles ('2200000.5'), para escribirlo
/// en un campo que se parsea con funcParsearNumero.
String funcFormatearNumeroPlano(double dValor) {
  final String sBase = dValor.toStringAsFixed(2);
  return sBase.endsWith('.00') ? sBase.substring(0, sBase.length - 3) : sBase;
}

/// Importe del backend (numérico o texto) → texto plano del formulario ('2000000' o '2000000.5'). Un importe en cero queda vacío: en la grilla, un cero es una fila sin importe en ese lado.
String funcImporteATexto(dynamic oValor) {
  final double dValor = (oValor is num)
      ? oValor.toDouble()
      : (funcParsearNumero('$oValor') ?? 0);
  if (dValor == 0) return '';
  return funcFormatearNumeroPlano(dValor);
}

/// Entero de un valor que llega del JSON de la API (un número o un texto como '1' o '2026'): 0 si no se puede leer. Es la conversión tolerante de los identificadores,
/// los ejercicios y las sucursales que el backend puede mandar como texto (las columnas de Firebird llegan como cadenas) y el formulario necesita como número.
int funcEnteroApi(dynamic oValor) {
  if (oValor is num) return oValor.toInt();
  return int.tryParse((oValor ?? '').toString().trim()) ?? 0;
}


// ── Ejercicio contable ──────────────────────────────────────────────────────

/// Completa el Ejercicio tecleado con 2 dígitos al año de 4 dígitos ('26' → '2026'; spec 02_02: el ejercicio va de 2020 al año actual). También devuelve el valor plano cuando
/// llega con el separador de miles ('2.026' → '2026'). Devuelve null si no hay nada que cambiar (vacío, 4 dígitos u otra cantidad: el rango lo valida ClaseCapValidar.validarEjercicio).
String? funcCompletarEjercicio(String sValor) {
  final String sDigitos = sValor.replaceAll(RegExp(r'[^0-9]'), '');
  if (sDigitos.length == 2) return '20$sDigitos';
  return (sDigitos.isNotEmpty && sDigitos != sValor) ? sDigitos : null;
}

/// Valor del Ejercicio listo para validar y grabar ('26' → '2026', '2.026' → '2026'); cualquier otro valor queda tal cual (sin espacios).
String funcNormalizarEjercicio(String sValor) => funcCompletarEjercicio(sValor) ?? sValor.trim();

/// Año del Ejercicio de la cabecera ('26' → 2026, '2.026' → 2026). Devuelve 0 si no hay ejercicio.
int funcAnoEjercicio(String sValor) => int.tryParse(funcNormalizarEjercicio(sValor)) ?? 0;

