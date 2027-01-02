import '../idiomas/idiomas.dart';
import '../modelos/campo_abm.dart';
import '../modelos/documentos.dart';
import '../utilitarios/formatos.dart';
import '../varios/listas.dart';


/// ÚNICO punto de cambio de las validaciones en memoria (sin Base de Datos): validaciones por campo y reglas cruzadas del registro completo.
/// Todas devuelven null si el valor es válido, o un mensaje de error traducido. Las cadenas de error admiten {0}, {1} (cuando el texto traducido se construye por partes).
/// Las validaciones que consultan la Base de Datos viven en can_validar.dart (ClaseCanValidar).
///
/// Los textos de error (valid*, det*, plan*, cta*, asi*, tim*, ...) se usan con ClaseIdiomas.getTexto + replaceAll.
class ClaseCapValidar {

  // ── Texto ─────────────────────────────────────────────────────────────

  /// El valor no puede estar vacío.
  static String? validarObligatorio(String sValor, String sEtiqueta, String sIdioma) {
    if (sValor.trim().isEmpty) {
      return ClaseIdiomas.getTexto('validObligatorio', sIdioma).replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// La longitud del valor no puede superar iMaximo caracteres.
  static String? validarLongitudMaxima(
      String sValor, String sEtiqueta, int iMaximo, String sIdioma) {
    if (sValor.length > iMaximo) {
      return ClaseIdiomas.getTexto('validLongMaxima', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', '$iMaximo');
    }
    return null;
  }

  /// La longitud del valor debe ser de al menos iMinimo caracteres.
  static String? validarLongitudMinima(
      String sValor, String sEtiqueta, int iMinimo, String sIdioma) {
    if (sValor.trim().length < iMinimo) {
      return ClaseIdiomas.getTexto('validLongMinima', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', '$iMinimo');
    }
    return null;
  }

  // ── Números ───────────────────────────────────────────────────────────

  /// El valor debe ser un número entero dentro del rango [iMinimo, iMaximo].
  static String? validarRangoEntero(
      String sValor, String sEtiqueta, int iMinimo, int iMaximo, String sIdioma) {
    final int? iNumero = int.tryParse(sValor.trim());
    if (iNumero == null) {
      return ClaseIdiomas.getTexto('validSoloEntero', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    if (iNumero < iMinimo || iNumero > iMaximo) {
      return ClaseIdiomas.getTexto('validRangoEntero', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', '$iMinimo')
          .replaceAll('{2}', '$iMaximo');
    }
    return null;
  }

  /// El valor debe ser un número entero (con signo opcional).
  static String? validarSoloEntero(String sValor, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    if (!RegExp(r'^[+-]?\d+$').hasMatch(sTexto)) {
      return ClaseIdiomas.getTexto('validSoloEntero', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// El valor debe tener exactamente iCantidad dígitos (se ignoran los espacios en blanco).
  static String? validarDigitosExactos(
      String sValor, String sEtiqueta, int iCantidad, String sIdioma) {
    final String sDigitos = sValor.replaceAll(' ', '');
    if (sDigitos.length != iCantidad || !RegExp(r'^\d+$').hasMatch(sDigitos)) {
      return ClaseIdiomas.getTexto('validDigitosExactos', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', '$iCantidad');
    }
    return null;
  }

  /// Moneda: máximo 12 dígitos enteros y 2 decimales. Con los puntos de separación de miles, el valor mostrado no supera los 15 caracteres (la máscara '999.999.999.999').
  static String? validarNumeroValor(
      String sValor, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    if (!RegExp(r'^\d{1,12}([.,]\d{1,2})?$').hasMatch(sTexto)) {
      return ClaseIdiomas.getTexto('validNumeroValor', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', '12');
    }
    return null;
  }

  /// Valor según el Tipo de documento: el máximo es el mismo para todos los tipos (12 dígitos enteros y 2 decimales). Se conserva el parámetro del tipo por si en el futuro algún tipo admite otro ancho.
  static String? validarNumeroValorPorTipo(
      String sValor, String sTipoDocumento, String sEtiqueta, String sIdioma) {
    return validarNumeroValor(sValor, sEtiqueta, sIdioma);
  }

  // ── Documentos de compra/venta ────────────────────────────────────────

  /// Dígitos del número de documento con máscara 999-999-9999999: solamente se aceptan dígitos entre "0" y "9" y los guiones de la máscara (con o sin ellos). Devuelve los 13
  /// dígitos sin guiones, o null si la forma no es válida (faltan dígitos o hay otro carácter, ej: letras).
  static String? _getDigitosNumeroDocumento(String sValor) {
    final String sDigitos = sValor.trim().replaceAll('-', '');
    return RegExp(r'^\d{13}$').hasMatch(sDigitos) ? sDigitos : null;
  }

  /// Grupos del número de documento con máscara 999-999-9999999: ninguno puede estar compuesto solamente por ceros. Valores válidos: primer grupo "001" a "999",
  /// segundo grupo "001" a "999", tercer grupo "0000001" a "9999999". Recibe el valor con o sin los guiones de la máscara. Único punto de cambio: lo usan
  /// validarNumeroDocumento (Compras, Ventas, Retenciones Clientes y Proveedores) y validarUltimoDocumento (Timbrados Propios).
  static bool esNumeroDocumentoValido(String sValor) {
    final String? sDigitos = _getDigitosNumeroDocumento(sValor);
    if (sDigitos == null) return false;
    return int.parse(sDigitos.substring(0, 3)) >= 1
        && int.parse(sDigitos.substring(3, 6)) >= 1
        && int.parse(sDigitos.substring(6))     >= 1;
  }

  /// El valor debe ser un número de documento con máscara 999-999-9999999: exactamente 13 dígitos y con los grupos válidos (ver esNumeroDocumentoValido).
  static String? validarNumeroDocumento(
      String sValor, String sEtiqueta, String sIdioma) {
    if (_getDigitosNumeroDocumento(sValor) == null) {
      return ClaseIdiomas.getTexto('validNumeroDocumento', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    if (!esNumeroDocumentoValido(sValor)) {
      return ClaseIdiomas.getTexto('validNumeroDocumentoGrupo', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// Grupos completos del número de documento con la máscara 999-999-9999999 al SALIR del campo (regla 27 de 00_03_01_ABMs): el valor tiene que tener los tres grupos
  /// completos y en rango (primer grupo "001" a "999", segundo grupo "001" a "999", tercer grupo "0000001" a "9999999"). Recién con los tres grupos completos corre el
  /// relleno del último grupo con ceros a la izquierda ('001-002-3' → '001-002-0000003', funcCompletarUltimoGrupoMascara) y el valor se acepta. Es la MISMA regla del
  /// botón Grabar (validarNumeroDocumento / esNumeroDocumentoValido). Vacío = OK (el obligatorio del campo decide, ej: Último Documento). Con otra máscara (ej: '99999999'
  /// del Timbrado) no aplica. Único punto de cambio para Compras, Ventas, Retenciones Clientes y Proveedores, Timbrados Propios y los campos futuros.
  static String? validarNumeroDocumentoAlSalir(String sValor, String? sMascara, String sEtiqueta, String sIdioma) {
    if (sMascara != ClaseTipoDocumento.sMascaraNumero) return null;
    if (sValor.trim().isEmpty)                        return null;
    return validarNumeroDocumento(sValor, sEtiqueta, sIdioma);
  }

  /// Formato del N° de documento según el Tipo de documento.
  ///
  /// - Los comprobantes con timbrado (01, 02, 03, 04, 06, 09, 10) admiten solo dígitos y deben tener 13 (con o sin los guiones).
  /// - Los tipos 05, 07, 08, 11 admiten de 5 a 13 dígitos.
  /// - Los tipos 12 a 18 (boletas, controles internos, entradas) requieren exactamente 7 dígitos.
  static String? validarNumeroDocumentoPorTipo(
      String sValor, String sTipoDocumento, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    if (ClaseTipoDocumento.esConMascara(sTipoDocumento)) {
      return validarNumeroDocumento(sTexto, sEtiqueta, sIdioma);
    }
    // Tipo 05 (Comprobante de Tributo Único) y similares: entre 5 y 13 dígitos.
    if (sTipoDocumento == '05' || sTipoDocumento == '07' ||
        sTipoDocumento == '08' || sTipoDocumento == '11') {
      final String sDigitos = sTexto.replaceAll(RegExp(r'[^0-9]'), '');
      if (!RegExp(r'^\d+$').hasMatch(sDigitos)
          || sDigitos.length < 5 || sDigitos.length > 13) {
        return ClaseIdiomas.getTexto('validNumeroDocumentoRango', sIdioma)
            .replaceAll('{0}', sEtiqueta);
      }
      return null;
    }
    // Tipos 12 a 18 (boletas, controles internos, entradas): 7 dígitos.
    final int? iCodigo = int.tryParse(sTipoDocumento);
    if (iCodigo != null && iCodigo >= 12 && iCodigo <= 18) {
      return validarDigitosExactos(sTexto, sEtiqueta, 7, sIdioma);
    }
    return null;
  }

  // ── Identificación ────────────────────────────────────────────────────

  /// Validación general de la identificación según el tipo:
  ///   · Cédula de Identidad: 5 a 8 dígitos (se permiten puntos).
  ///   · R.U.C.: 6 a 8 dígitos + dígito verificador.
  ///   · Pasaporte: letras mayúsculas, dígitos y guiones (hasta 20).
  ///   · Cédula Extranjera: 5 a 15 caracteres (letras, dígitos, puntos o guiones).
  ///   · Diplomático: 3 a 20 caracteres (letras, dígitos o guiones).
  ///   · Sin Nombre: siempre '0'.
  static String? validarIdentificacion(
      String sValor, String sTipoIdentificacion, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;

    // Cédula de identidad: de 5 a 8 dígitos (se permiten puntos).
    if (sTipoIdentificacion == ClaseTipoIdentificacion.cedula) {
      final String sDigitos = sTexto.replaceAll('.', '');
      if (!RegExp(r'^\d{5,8}$').hasMatch(sDigitos)) {
        return ClaseIdiomas.getTexto('validIdentCedula', sIdioma)
            .replaceAll('{0}', sEtiqueta);
      }
      return null;
    }

    // RUC: con dígito verificador.
    if (sTipoIdentificacion == ClaseTipoIdentificacion.ruc) {
      return validarRuc(sTexto, sEtiqueta, sIdioma);
    }

    // Pasaporte: letras mayúsculas, dígitos y guiones, hasta 20 caracteres
    // (el campo se pone en mayúsculas al escribir).
    if (sTipoIdentificacion == ClaseTipoIdentificacion.pasaporte) {
      if (!RegExp(r'^[A-Z0-9-]{1,20}$').hasMatch(sTexto)) {
        return ClaseIdiomas.getTexto('validIdentPasaporte', sIdioma)
            .replaceAll('{0}', sEtiqueta);
      }
      return null;
    }

    // Cédula extranjera: de 5 a 15 caracteres (letras, dígitos, puntos o guiones).
    if (sTipoIdentificacion == ClaseTipoIdentificacion.cedulaExtranjera) {
      if (!RegExp(r'^[A-Za-z0-9.\-]{5,15}$').hasMatch(sTexto)) {
        return ClaseIdiomas.getTexto('validIdentOtros', sIdioma)
            .replaceAll('{0}', sEtiqueta);
      }
      return null;
    }

    // Diplomático: de 3 a 20 caracteres (letras, dígitos o guiones).
    if (sTipoIdentificacion == ClaseTipoIdentificacion.diplomatico) {
      if (!RegExp(r'^[A-Za-z0-9\-]{3,20}$').hasMatch(sTexto)) {
        return ClaseIdiomas.getTexto('validIdentDiplomatico', sIdioma)
            .replaceAll('{0}', sEtiqueta);
      }
      return null;
    }

    // Sin Nombre: siempre '0'.
    if (sTipoIdentificacion == ClaseTipoIdentificacion.sinNombre) {
      if (sTexto != '0') {
        return ClaseIdiomas.getTexto('validIdentSinNombre', sIdioma)
            .replaceAll('{0}', sEtiqueta);
      }
      return null;
    }

    // Otros tipos: de 5 a 15 caracteres.
    if (!RegExp(r'^[A-Za-z0-9.\-]{5,15}$').hasMatch(sTexto)) {
      return ClaseIdiomas.getTexto('validIdentOtros', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// RUC con dígito verificador (módulo 11).
  static String? validarRuc(String sValor, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    if (!RegExp(r'^\d{6,8}-\d$').hasMatch(sTexto)) {
      return ClaseIdiomas.getTexto('validIdentRuc', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    final int iDv = funcDigitoVerificador(sTexto.split('-')[0]);
    if (iDv != int.parse(sTexto.split('-')[1])) {
      return ClaseIdiomas.getTexto('validIdentRucDv', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// Dígito verificador del R.U.C. (algoritmo Módulo 11 de la DNIT/SET).
  ///
  /// Los dígitos de la base se multiplican de derecha a izquierda por los factores 2, 3, 4, 5, 6, 7, 8, 9, 10 y 11 (el factor crece con la posición y NO se recicla). Se calcula el resto de la suma dividida por 11:
  /// si el resto es 0 o 1 el dígito verificador es 0; si no, es 11 menos el resto (equivalente a: si el resultado es 10 o 11, DV = 0).
  ///
  /// Recibe la base del RUC (por ejemplo '80101319') o el RUC completo (por ejemplo '80101319-4') y devuelve el dígito verificador calculado.
  /// Ejemplos verificados: 80101319 → 4, 1069218 → 5, 80031238 → 4, 80014477 → 5.
  static int funcDigitoVerificador(String sRuc) {
    final String sBase = sRuc.split('-').first.replaceAll(RegExp(r'[^0-9]'), '');
    int iSuma   = 0;
    int iFactor = 2;
    for (int i = sBase.length - 1; i >= 0; i--) {
      iSuma += int.parse(sBase[i]) * iFactor;
      iFactor++;
    }
    int iDv = 11 - (iSuma % 11);
    if (iDv >= 10) iDv = 0;
    return iDv;
  }

  /// Completa un RUC escrito solo con la base, agregando el guion y el dígito verificador ('1069218' → '1069218-5'). También completa '1069218-'. Devuelve null si no hay nada que completar (valor vacío, ya con 
  /// dígito verificador o con formato no reconocido). Es la ayuda al usuario al salir del campo; la validación al grabar (validarRuc) sigue exigiendo el formato completo.
  static String? funcCompletarRuc(String sValor) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    if (RegExp(r'^\d{6,8}-\d$').hasMatch(sTexto)) return null;
    if (!RegExp(r'^\d{6,8}-?$').hasMatch(sTexto)) return null;
    final String sBase = sTexto.replaceAll('-', '');
    return '$sBase-${funcDigitoVerificador(sBase)}';
  }

  // ── Fechas ────────────────────────────────────────────────────────────

  /// La fecha debe ser válida (dd/mm/aaaa y existir en el calendario).
  static String? validarFechaValida(String sValor, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    if (funcParsearFecha(sTexto) == null) {
      return ClaseIdiomas.getTexto('validFechaInvalida', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// La fecha debe ser válida y estar entre fMinima y fMaxima (ambas incluidas). Vacío se acepta (la obligatoriedad la define el campo).
  /// Ej: fechas de movimientos → hasta el 31/12 del año actual;
  /// vigencia de los timbrados → hasta el 31/12 del año que viene.
  static String? validarFechaEnRango(
      String sValor, String sEtiqueta, DateTime fMinima, DateTime fMaxima,
      String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    final DateTime? fValor = funcParsearFecha(sTexto);
    if (fValor == null) {
      return ClaseIdiomas.getTexto('validFechaInvalida', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    if (fValor.isBefore(fMinima) || fValor.isAfter(fMaxima)) {
      return ClaseIdiomas.getTexto('validFechaRango', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', funcFormatearFecha(fMinima))
          .replaceAll('{2}', funcFormatearFecha(fMaxima));
    }
    return null;
  }

  /// La fecha no puede ser anterior a la mínima (ej: no antes del 01/01/2020).
  /// Una fecha no vacía con formato inválido también es error.
  static String? validarFechaNoAnterior(
      String sValor, String sEtiqueta, DateTime fMinima, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    final DateTime? fValor = funcParsearFecha(sTexto);
    if (fValor == null) {
      return ClaseIdiomas.getTexto('validFechaInvalida', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    if (fValor.isBefore(fMinima)) {
      return ClaseIdiomas.getTexto('validFechaAnterior', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', funcFormatearFecha(fMinima));
    }
    return null;
  }

  /// La fecha de fin no puede ser anterior a la fecha de inicio.
  static String? validarFechaFinPosterior(
      String sValorInicio, String sValorFin, String sIdioma) {
    final DateTime? fInicio = funcParsearFecha(sValorInicio);
    final DateTime? fFin    = funcParsearFecha(sValorFin);
    if (fInicio == null || fFin == null) return null;
    if (fFin.isBefore(fInicio)) {
      return ClaseIdiomas.getTexto('validFechaFinPosterior', sIdioma);
    }
    return null;
  }

  /// El año de la fecha debe ser el año actual o el anterior (spec 02_05: fecha de la retención). Una fecha no vacía con formato inválido también es error.
  static String? validarFechaAnoActualOAnterior(
    String sValor, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    final DateTime? fValor = funcParsearFecha(sTexto);
    if (fValor == null) {
      return ClaseIdiomas.getTexto('validFechaInvalida', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    final int iAnoActual = DateTime.now().year;
    if (fValor.year < iAnoActual - 1 || fValor.year > iAnoActual) {
      return ClaseIdiomas.getTexto('validFechaAnoActualOAnterior', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// La fecha debe estar entre el 1 de enero del ejercicio contable y:
  /// a) la fecha de hoy si el ejercicio es el año actual, o 
  /// b) el 31 de diciembre del ejercicio si es anterior al año actual.
  static String? validarFechaEnEjercicio(
      String sValor, String sEjercicio, String sEtiqueta, String sIdioma) {
    final int?      iEjercicio = int.tryParse(sEjercicio.trim());
    final DateTime? fFecha     = funcParsearFecha(sValor);
    if (iEjercicio == null || fFecha == null) return null;
    final DateTime fDesde = DateTime(iEjercicio, 1, 1);
    final DateTime fHasta = (iEjercicio == DateTime.now().year)
        ? DateTime.now()
        : DateTime(iEjercicio, 12, 31);
    if (fFecha.isBefore(fDesde) || fFecha.isAfter(fHasta)) {
      return ClaseIdiomas.getTexto('validFechaRango', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', funcFormatearFecha(fDesde))
          .replaceAll('{2}', funcFormatearFecha(fHasta));
    }
    return null;
  }

  /// El ejercicio debe ser un año dentro del rango admitido por la aplicación (ClaseFechas es la única fuente de esos límites).
  static String? validarEjercicio(String sValor, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    final int? iAno = int.tryParse(sTexto);
    if (iAno == null
        || iAno < ClaseFechas.iAnoMinimo
        || iAno > ClaseFechas.getAnoMaximo()) {
      return ClaseIdiomas.getTexto('validEjercicioRango', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', '${ClaseFechas.iAnoMinimo}')
          .replaceAll('{2}', '${ClaseFechas.getAnoMaximo()}');
    }
    return null;
  }

  /// El día debe ser válido para el mes y año indicados (1..31, 1..30, etc.).
  /// Ej: validarRangoDiasMes('31', '04', '2025', …) → error (abril tiene 30).
  static String? validarRangoDiasMes(
      String sValor, String sMes, String sAnio, String sEtiqueta, String sIdioma) {
    final int? iDia  = int.tryParse(sValor.trim());
    final int? iMes  = int.tryParse(sMes.trim());
    final int? iAnio = int.tryParse(sAnio.trim());
    if (iDia == null || iMes == null || iAnio == null) {
      return ClaseIdiomas.getTexto('validFechaInvalida', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    final DateTime fInicioMes = DateTime(iAnio, iMes, 1);
    final DateTime fFinMes    = DateTime(iAnio, iMes + 1, 0);
    if (iDia < fInicioMes.day || iDia > fFinMes.day) {
      return ClaseIdiomas.getTexto('validDiaRango', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', '${fInicioMes.day}')
          .replaceAll('{2}', '${fFinMes.day}');
    }
    return null;
  }

  // ── Horas ─────────────────────────────────────────────────────────────

  /// La hora debe tener el formato hh:mm (24 horas) y ser válida.
  static String? validarHoraValida(String sValor, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    if (!RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(sTexto)) {
      return ClaseIdiomas.getTexto('validHoraInvalida', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// La hora debe estar dentro del rango permitido (ej: 07:00 a 19:00).
  /// Ej: validarHoraRango('08:30', '07:00', '19:00', …) → null.
  static String? validarHoraRango(
      String sValor, String sMinima, String sMaxima, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    final String? sError = validarHoraValida(sTexto, sEtiqueta, sIdioma);
    if (sError != null) return sError;
    final int iMinima = funcParsearHora(sMinima) ?? 0;
    final int iMaxima = funcParsearHora(sMaxima) ?? 24 * 60 - 1;
    final int? iValor = funcParsearHora(sTexto);
    if (iValor == null || iValor < iMinima || iValor > iMaxima) {
      return ClaseIdiomas.getTexto('validHoraRango', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', sMinima)
          .replaceAll('{2}', sMaxima);
    }
    return null;
  }

  // ── Cuentas contables ─────────────────────────────────────────────────

  /// Formato de cuenta 99.99.99.99.99: hasta 5 grupos de números separados por puntos (el primero de 1 o 2 dígitos y los demás de exactamente 2 dígitos).
  static String? validarFormatoCuenta(String sValor, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    if (!esFormatoCuenta(sTexto)) {
      return ClaseIdiomas.getTexto('validFormatoCuenta', sIdioma);
    }
    return null;
  }

  /// true si sValor tiene el formato de cuenta 99.99.99.99.99: el primer grupo tiene 1 o 2 dígitos y los demás exactamente 2 dígitos, separados por puntos, hasta 5 grupos.
  /// Ejemplos válidos: 1, 1.01, 2.03.01, 3.05.02.09, 10.02.05.03.04.
  static bool esFormatoCuenta(String sValor) => RegExp(r'^(?:\d{2}| ?\d)(?:\.\d{2}){0,4}$').hasMatch(sValor.trim());

  /// Cantidad de grupos de la cuenta (1.01.04 → 3).
  static int contarGruposCuenta(String sNumeroCuenta) => sNumeroCuenta.trim().isEmpty ? 0 : sNumeroCuenta.trim().split('.').length;

  /// Cantidad de dígitos de la cuenta (ignora los puntos) (1.01.04 → 4).
  static int contarDigitosCuenta(String sNumeroCuenta) => sNumeroCuenta.trim().replaceAll('.', '').length;

  /// Cuenta superior determinística: el grupo anterior.
  /// 1.03.02 → '1.03' ; 10.02 → '10' ; raíz (un solo grupo) → ''.
  static String funcCuentaSuperior(String sNumeroCuenta) {
    final String sCuenta = sNumeroCuenta.trim();
    if (contarGruposCuenta(sCuenta) <= 1) return '';
    return sCuenta.substring(0, sCuenta.lastIndexOf('.'));
  }

  /// La cuenta superior es obligatoria en las cuentas con más de un grupo (las raíces —"1", "10"— no tienen superior).
  static String? validarCuentaSuperior(
      String sNumeroCuenta, String sCuentaSuperior, String sIdioma) {
    if (contarGruposCuenta(sNumeroCuenta) > 1 && sCuentaSuperior.trim().isEmpty) {
      return ClaseIdiomas.getTexto('validCuentaSuperior', sIdioma);
    }
    return null;
  }

  /// Normaliza el número de cuenta al formato canónico de la BD (opción 1):
  ///   "1"    → " 1"    (1 dígito → espacio + dígito)
  ///   "01"   → " 1"    (2 dígitos con 0 inicial → espacio + 2º dígito)
  ///   "10"   → "10"    (2 dígitos sin 0 inicial → sin cambio)
  ///   "1.01" → " 1.01" ; "01.01" → " 1.01" ; "10.01" → "10.01"
  /// Idempotente. Igual que el trigger BIU_CUENTAS_NORMALIZA en Firebird.
  static String funcNormalizarNumeroCuenta(String sValor) {
    final String s = sValor.trim();
    if (s.isEmpty) return s;
    final int iPunto = s.indexOf('.');
    final String sG1    = (iPunto >= 0) ? s.substring(0, iPunto) : s;
    final String sResto = (iPunto >= 0) ? s.substring(iPunto)    : '';
    if (sG1.length == 1 && sG1 != ' ') {
      return ' $sG1$sResto';
    }
    if (sG1.length == 2 && sG1.startsWith('0')) {
      return ' ${sG1.substring(1)}$sResto';
    }
    return s;
  }

  /// Valida que la cuenta tenga un padre válido en la lista actual (validación en memoria: no consulta la BD).
  ///   · Subcuenta (sNumeroSubcuenta != ''): debe existir en la lista la cuenta padre (mismo numeroCuenta, subcuenta vacía).
  ///   · Cuenta de nivel > 1: debe existir al menos una cuenta no asentable, con subcuenta vacía, nivel menor y número menor.
  ///   · Cuenta raíz (nivel 1): siempre OK (no tiene padre).
  /// sPrefijo: 'pri' (árbol principal) o 'alt' (árbol alternativo).
  static String? validarCuentaSuperiorEnLista(
    String sNumeroCuenta,
    String sNumeroSubcuenta,
    List<Map<String, dynamic>> listCuentas,
    String sPrefijo,
    String sIdioma,
  ) {

    final String sCuenta = sNumeroCuenta.trim();
    final String sSub    = sNumeroSubcuenta.trim();
    final int    iGrupos = contarGruposCuenta(sCuenta);

    if (iGrupos == 0) return null;

    if (sSub.isNotEmpty) {
      final bool bPadre = listCuentas.any((Map<String, dynamic> o) {
        final String n = (o['${sPrefijo}NumeroCuenta']    ?? '').toString().trim();
        final String s = (o['${sPrefijo}NumeroSubcuenta'] ?? '').toString().trim();
        return n == sCuenta && s.isEmpty;
      });
      if (!bPadre) return ClaseIdiomas.getTexto('planErrSubcuentaPadreNoExiste', sIdioma);
      return null;
    }

    if (iGrupos == 1) return null;

    final bool bPadre = listCuentas.any((Map<String, dynamic> o) {
      final String n = (o['${sPrefijo}NumeroCuenta']    ?? '').toString().trim();
      final String s = (o['${sPrefijo}NumeroSubcuenta'] ?? '').toString().trim();
      final String a = (o['${sPrefijo}Asentable']       ?? '').toString().trim();
      final int   iN = int.tryParse((o['${sPrefijo}Nivel'] ?? '').toString()) ?? 0;
      return s.isEmpty && a == 'N' && iN < iGrupos && n.compareTo(sCuenta) < 0;
    });

    if (!bPadre) return ClaseIdiomas.getTexto('planErrCuentaSuperiorNoExiste', sIdioma);

    return null;

  }

  /// El nivel de la cuenta debe estar entre 1 y 5.
  static String? validarNivelCuenta(String sValor, String sEtiqueta, String sIdioma) {
    final String? sError = validarSoloEntero(sValor, sEtiqueta, sIdioma);
    if (sError != null) return sError;
    final int iNivel = int.tryParse(sValor.trim()) ?? 0;
    if (iNivel < 1 || iNivel > 5) {
      return ClaseIdiomas.getTexto('validNivelCuenta', sIdioma).replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// Número de subcuenta: solo hay dos valores válidos (specs 02_01 y 02_02): (a) el campo totalmente vacío, que sigue vacío (nunca "00000", que no es válido) o (b) exactamente
  /// 5 dígitos entre "00001" y "99999", ambos incluidos. El valor tecleado con menos dígitos se completa con ceros a la izquierda antes de validar (regla: 1 → 00001, 123 → 00123).
  static String? validarNumeroSubcuenta(
      String sValor, String sEtiqueta, String sIdioma) {
    final String sTexto = sValor.trim();
    if (sTexto.isEmpty) return null;
    if (!RegExp(r'^\d{5}$').hasMatch(sTexto) || int.parse(sTexto) < 1) {
      return ClaseIdiomas.getTexto('validSubcuentaRango', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  // ── Importes y detalle ────────────────────────────────────────────────

  /// El importe debe ser mayor o igual que cero (se acepta vacío).
  static String? validarImporteNoNegativo(
      String sValor, String sEtiqueta, String sIdioma) {
    final double? dValor = funcParsearNumero(sValor);
    if (dValor == null || dValor >= 0) return null;
    return ClaseIdiomas.getTexto('validNoNegativo', sIdioma)
        .replaceAll('{0}', sEtiqueta);
  }

  /// La suma del Debe debe ser igual a la suma del Haber.
  static String? validarSumaDebeHaber(double dDebe, double dHaber, String sIdioma) {
    if ((dDebe - dHaber).abs() > 0.005) {
      return ClaseIdiomas.getTexto('validSumaDebeHaber', sIdioma);
    }
    return null;
  }

  // ── Listas ────────────────────────────────────────────────────────────

  /// El valor debe estar entre las opciones permitidas (lista de códigos).
  static String? validarOpciones(
      String sValor, String sEtiqueta, List<String> listValoresPermitidos,
      String sIdioma) {
    if (sValor.trim().isEmpty) return null;
    if (!listValoresPermitidos.contains(sValor)) {
      return ClaseIdiomas.getTexto('validValorLista', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// Al menos una opción seleccionada.
  static String? validarAlMenosUnoSeleccionado(
      String sValor, String sEtiqueta, String sIdioma) {
    if (sValor.trim().isEmpty) {
      return ClaseIdiomas.getTexto('validAlMenosUno', sIdioma)
          .replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  // ── Credenciales y correo ─────────────────────────────────────────────

  /// Credenciales iniciales. Más adelante vendrán del ABM de Usuarios y de la BD.
  /// TODO(prod): eliminar estas credenciales iniciales cuando ya haya conexión a la Base de Datos
  static const String sContrasenaInicial = '';
  static const String sEmpresaInicial    = '';
  static const String sNombreInicial     = '';

  /// Formato básico del e-mail.
  static bool esCorreoValido(String sCorreo) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(sCorreo);

  /// Campos obligatorios del inicio de sesión: empresa, usuario y contraseña.
  static String? validarCredencialesLogin(String sEmpresa, String sNombre, String sContrasena, String sIdioma) {
    if (sEmpresa.trim().isEmpty || sNombre.trim().isEmpty || sContrasena.isEmpty) {
      return ClaseIdiomas.getTexto('campoObligatorio', sIdioma);
    }
    return null;
  }

  // ── Timbrados ─────────────────────────────────────────────────────────

  /// Número de Timbrado: exactamente 8 dígitos, entre 10000001 y 99999998
  /// (coherente con el CHECK de D_TIMBRADO: VALUE > '10000000' AND VALUE < '99999999').
  /// La comparación es lexicográfica sobre strings de 8 chars, no numérica, para
  /// no perder los ceros a la izquierda (aunque en este rango no aplica).
  static String? validarNumeroTimbrado(String sValor, String sEtiqueta, String sIdioma) {
    final String s = sValor.trim();
    if (s.isEmpty) {
      return ClaseIdiomas.getTexto('validObligatorio', sIdioma).replaceAll('{0}', sEtiqueta);
    }
    if (s.length != 8 || !RegExp(r'^\d{8}$').hasMatch(s)) {
      return ClaseIdiomas.getTexto('validNumeroTimbradoOchoDigitos', sIdioma).replaceAll('{0}', sEtiqueta);
    }
    if (s.compareTo('10000001') < 0 || s.compareTo('99999998') > 0) {
      return ClaseIdiomas.getTexto('validNumeroTimbradoRango', sIdioma)
          .replaceAll('{0}', sEtiqueta)
          .replaceAll('{1}', '10000001')
          .replaceAll('{2}', '99999998');
    }
    return null;
  }

  /// Último Documento del Timbrado: opcional (vacío = OK). Si tiene valor, debe cumplir la máscara 999-999-9999999 con los grupos válidos: establecimiento 001-999, 
  /// punto de expedición 001-999, número 0000001-9999999. Ningún grupo puede estar compuesto solamente por ceros y solamente se aceptan dígitos entre "0" y "9"
  /// (ver esNumeroDocumentoValido).
  static String? validarUltimoDocumento(String sValor, String sEtiqueta, String sIdioma) {
    if (sValor.trim().isEmpty) return null;  // opcional
    if (_getDigitosNumeroDocumento(sValor) == null) {
      return ClaseIdiomas.getTexto('validUltimoDocumentoFormato', sIdioma).replaceAll('{0}', sEtiqueta);
    }
    if (!esNumeroDocumentoValido(sValor)) {
      return ClaseIdiomas.getTexto('validNumeroDocumentoGrupo', sIdioma).replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// Al menos uno de los valores (afectaciones de un timbrado) debe ser "Sí".
  static String? validarAlMenosUnSi(List<String> listValores, String sIdioma) {
    if (listValores.every((String s) => s != ClaseSiNo.si)) {
      return ClaseIdiomas.getTexto('timErrorSinAfectacion', sIdioma);
    }
    return null;
  }

  /// Un timbrado de Documentos Electrónicos no debe tener Fecha de Fin.
  static String? validarFechaFinVaciaSiElectronico(String sFechaFin, bool bEsElectronico, String sIdioma) {
    if (bEsElectronico && sFechaFin.trim().isNotEmpty) {
      return ClaseIdiomas.getTexto('timErrorFechaFinElectronico', sIdioma);
    }
    return null;
  }

  // ── Registro completo de Compras y Ventas ─────────────────────────────

  /// Cantidad de cuotas: se escribe solo en Factura Crédito (de 1 a 240). En los demás tipos el campo está deshabilitado y vale 0.
  static String? validarCuotasCredito(String sCuotas, bool bFacturaCredito, String sEtiqueta, String sIdioma) {
    if (!bFacturaCredito) return null;
    final String sValor = sCuotas.trim();
    if (sValor.isEmpty) {
      return ClaseIdiomas.getTexto('validObligatorio', sIdioma).replaceAll('{0}', sEtiqueta);
    }
    return validarRangoEntero(sValor, sEtiqueta, 1, 240, sIdioma);
  }

  /// Timbrado: obligatorio de 8 dígitos cuando el Tipo de documento lleva la máscara 999-999-9999999; en los demás tipos no se valida.
  static String? validarTimbradoConMascara(String sTimbrado, bool bConMascara, String sEtiqueta, String sIdioma) {
    if (!bConMascara) return null;
    final String sValor = sTimbrado.trim();
    if (sValor.isEmpty) {
      return ClaseIdiomas.getTexto('validObligatorio', sIdioma).replaceAll('{0}', sEtiqueta);
    }
    return validarDigitosExactos(sValor, sEtiqueta, 8, sIdioma);
  }

  /// Cuadre de los cuatro totales de una compra o una venta (regla general, con Enviar a Marangatú = Sí o No): el Total de la pestaña Detalles, el Total del comprobante, la suma
  /// del Debe y la suma del Haber del detalle tienen que ser el mismo número; si hay diferencias, no se graba.
  static String? validarCuatroTotalesIguales(double dTotal, double dTotalComprobante, double dDebe, double dHaber, String sIdioma) {
    final bool bIguales = (dTotal - dTotalComprobante).abs() <= 0.005 && (dTotal - dDebe).abs() <= 0.005 && (dTotal - dHaber).abs() <= 0.005;
    if (!bIguales) return ClaseIdiomas.getTexto('validTotalesIguales', sIdioma);
    return null;
  }

  /// Cuadre de la grilla del detalle de una retención: la grilla ES el asiento de la retención, así que la suma del Debe, la suma del Haber y el Importe total de la
  /// retención tienen que ser el mismo número (y mayor que cero). Si hay diferencias, la retención no se graba.
  static String? validarDetalleIgualTotalRetencion(double dDebe, double dHaber, double dTotalRetencion, String sIdioma) {
    final bool bIguales = dTotalRetencion > 0 && (dDebe - dTotalRetencion).abs() <= 0.005 && (dHaber - dTotalRetencion).abs() <= 0.005;
    if (!bIguales) return ClaseIdiomas.getTexto('retErrCuadre', sIdioma);
    return null;
  }

  /// Cuadre de la grilla del detalle de una cobranza: la grilla ES el asiento de la cobranza, así que la suma del Debe, la suma del Haber y el Monto cobrado tienen que ser el
  /// mismo número (y mayor que cero). Si hay diferencias, la cobranza no se graba.
  static String? validarDetalleIgualTotalCobranza(double dDebe, double dHaber, double dTotal, String sIdioma) {
    final bool bIguales = dTotal > 0 && (dDebe - dTotal).abs() <= 0.005 && (dHaber - dTotal).abs() <= 0.005;
    if (!bIguales) return ClaseIdiomas.getTexto('cobErrCuadre', sIdioma);
    return null;
  }

  // ── Registro completo del Plan de Cuentas y de Cuentas Asignadas ──────

  /// Pestaña Alternativo del Plan de Cuentas: es opcional, pero si se cargó algún dato, el Número de cuenta y el Nombre son obligatorios.
  static String? validarAlternativoCompleto(
      String sNumeroCuenta, String sNumeroSubcuenta, String sNombre, String sAsentable, String sIdioma) {
    final bool bTieneDatos = sNumeroCuenta.trim().isNotEmpty
                           || sNumeroSubcuenta.trim().isNotEmpty
                           || sNombre.trim().isNotEmpty
                           || sAsentable.trim() == ClaseSiNo.si;
    if (bTieneDatos && (sNumeroCuenta.trim().isEmpty || sNombre.trim().isEmpty)) {
      return ClaseIdiomas.getTexto('planErrAltIncompleto', sIdioma);
    }
    return null;
  }

  /// Cuentas Asignadas: al menos una de las cuentas debe estar asignada.
  static String? validarAlMenosUnaCuentaAsignada(List<String> listCuentas, String sIdioma) {
    if (listCuentas.every((String s) => s.trim().isEmpty)) {
      return ClaseIdiomas.getTexto('ctaErrSinCuentas', sIdioma);
    }
    return null;
  }

  // ── Detalle de comprobantes y asientos ────────────────────────────────

  /// Al menos una fila del detalle debe tener contenido.
  static String? validarDetalleConFilas(List<Map<String, String>> listDetalles, String sIdioma) {
    final bool bAlgunaFila = listDetalles.any((Map<String, String> mapFila) =>
        mapFila.values.any((String s) => s.trim().isNotEmpty));
    if (!bAlgunaFila) return ClaseIdiomas.getTexto('detDetalleVacio', sIdioma);
    return null;
  }

  /// Cada fila del detalle lleva el Debe o el Haber: nunca los dos ni ninguno. Se comparan los importes, no el texto: un lado en cero cuenta como vacío ('1000' en el Debe
  /// con '0' en el Haber es válido, porque el cero no es un importe).
  static String? validarDebeOHaber(String sDebe, String sHaber, String sIdioma) {
    final double dDebe  = funcParsearNumero(sDebe)  ?? 0;
    final double dHaber = funcParsearNumero(sHaber) ?? 0;
    if ((dDebe != 0) == (dHaber != 0)) {
      return ClaseIdiomas.getTexto('detErrorDebeHaber', sIdioma);
    }
    return null;
  }

  /// Mensaje de error de una fila de detalle con el formato "Fila N: …" (clave detErrorFila).
  static String funcMensajeFila(String sIdioma, int iFila, String sError) {
    return ClaseIdiomas.getTexto('detErrorFila', sIdioma)
        .replaceAll('{0}', '$iFila')
        .replaceAll('{1}', sError);
  }

  /// Valida el valor de un campo ABM: obligatorio, longitud máxima (según iAnchoCaracteres para texto y números) y la validación propia del campo. Es la MISMA regla que usa el
  /// Grabar y la que corre al perder el foco un campo (regla 27 de 00_03_01_ABMs). Con [bValidarObligatorio] en false se saltea solo el control de vacío: lo usa la grilla de
  /// detalles para las filas sin importe (el Grabar las descarta, igual que esta validación) y así el usuario puede pasar por la celda vacía de una fila nueva.
  /// Los campos OCULTOS (bOculto: true) NO se validan: son valores técnicos que pone la aplicación (ej: el IDENTIFICADOR de la cuenta padre en el Plan de Cuentas, 'priCuentaSuperiorId'),
  /// nunca los escribe el usuario, así que su iAnchoCaracteres es solo una referencia de ancho y no un largo máximo para validar.
  static String? validarCampoAbm(ClaseCampoAbm oCampo, String sValor, String sIdioma, {bool bValidarObligatorio = true}) {
    if (oCampo.bOculto) return null;
    String? sError;
    if (oCampo.bObligatorio && bValidarObligatorio) {
      sError = validarObligatorio(sValor, oCampo.sEtiqueta, sIdioma);
    }
    if (sError == null && (oCampo.oTipo == EnumTipoCampoAbm.texto || oCampo.oTipo == EnumTipoCampoAbm.numero)) {
      sError = validarLongitudMaxima(sValor, oCampo.sEtiqueta, oCampo.iAnchoCaracteres, sIdioma);
    }
    return sError ?? oCampo.funcValidarCampo?.call(sValor, sIdioma);
  }

  /// Como validarDigitosExactos, pero el valor vacío es válido (campo opcional).
  static String? validarDigitosExactosOpcional(String sValor, String sEtiqueta, int iCantidad, String sIdioma) {
    if (sValor.trim().isEmpty) return null;
    return validarDigitosExactos(sValor, sEtiqueta, iCantidad, sIdioma);
  }

  /// Como validarLongitudMinima, pero el valor vacío es válido (campo opcional).
  static String? validarLongitudMinimaOpcional(String sValor, String sEtiqueta, int iMinimo, String sIdioma) {
    if (sValor.trim().isEmpty) return null;
    return validarLongitudMinima(sValor, sEtiqueta, iMinimo, sIdioma);
  }

  // ── Defensas previas a la grabación y al borrado ──────────────────────

  /// El valor debe ser un número entero mayor que cero (ej: ejercicio y sucursal antes de grabar).
  static String? validarEnteroPositivo(String sValor, String sEtiqueta, String sIdioma) {
    final int iValor = int.tryParse(sValor.trim()) ?? 0;
    if (iValor <= 0) {
      return ClaseIdiomas.getTexto('validNumeroPositivo', sIdioma).replaceAll('{0}', sEtiqueta);
    }
    return null;
  }

  /// El registro a borrar debe tener servidor e identificador válidos (clave primaria compuesta).
  static String? validarRegistroParaBorrar(int iServidor, int iIdentificador, String sIdioma) {
    if (iServidor <= 0 || iIdentificador <= 0) {
      return ClaseIdiomas.getTexto('validRegistroParaBorrar', sIdioma);
    }
    return null;
  }

}

