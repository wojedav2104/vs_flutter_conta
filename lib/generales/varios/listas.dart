import '../idiomas/idiomas.dart';


/// Listas de referencia para los campos de tipo lista de los formularios.
///
/// Cada clase ofrece las etiquetas traducidas (getListOpciones) y los valores internos que se guardan en la base (listValores).
/// Las validaciones de estos valores viven en ClaseCapValidar.
abstract final class ClaseSiNo {

  static const String si = 'S';
  static const String no = 'N';

  /// Valores internos que se guardan en la base.
  static const List<String> listValores = <String>[si, no];

  static List<String> getListOpciones(String sIdioma) {
    return <String>[
      ClaseIdiomas.getTexto('si', sIdioma),
      ClaseIdiomas.getTexto('no', sIdioma),
    ];
  }

}


/// Estado actual de la operación frente al Marangatú (pestaña Resolución 90/2021 de Compras y Ventas). En la base (COMPRASCAB.CMC_YAENVI / VENTASCAB.VTC_YAENVI) se guarda
/// 'T'/'F'; en el formulario, 'S'/'N'. Las etiquetas son las claves compartidas catEstadoMarangatu* de idiomas_catalogos.dart.
abstract final class ClaseEstadoMarangatu {

  static const String yaEnviado = 'S';
  static const String noEnviado = 'N';

  /// Valores internos que se guardan en la base.
  static const List<String> listValores = <String>[yaEnviado, noEnviado];

  static const Map<String, String> _mapClaves = <String, String>{
    yaEnviado : 'catEstadoMarangatuYaEnviado',
    noEnviado : 'catEstadoMarangatuNoEnviado',
  };

  static String getEtiqueta(String sValor, String sIdioma) {
    return ClaseIdiomas.getTexto(_mapClaves[sValor] ?? sValor, sIdioma);
  }

  static List<String> getListOpciones(String sIdioma) {
    return listValores.map((String s) => getEtiqueta(s, sIdioma)).toList();
  }

}


/// Ámbito del tercero: Local o Exterior (Clientes y Proveedores).
abstract final class ClaseLocalExterior {
  
  static const String local    = 'L';
  static const String exterior = 'E';
  static const List<String> listValores = <String>[local, exterior];

  static List<String> getListOpciones(String sIdioma) {
    return <String>[
      ClaseIdiomas.getTexto('valorLocal', sIdioma),
      ClaseIdiomas.getTexto('valorExterior', sIdioma),
    ];
  }

}


/// Documentos que afecta un timbrado (Timbrados Propios y de Proveedores).
abstract final class ClaseAfectaA {

  static const String factura      = 'FAC';
  static const String notaCredito  = 'NCR';
  static const String notaDebito   = 'NDE';
  static const String notaRemision = 'NRE';

  /// Valores internos, en el orden en que se muestran.
  static const List<String> listValores = <String>[
    factura, notaCredito, notaDebito, notaRemision,
  ];

  static const Map<String, String> _mapClaves = <String, String>{
    factura      : 'timFactura',
    notaCredito  : 'timNotaCredito',
    notaDebito   : 'timNotaDebito',
    notaRemision : 'timNotaRemision',
  };

  static String getEtiqueta(String sValor, String sIdioma) {
    return ClaseIdiomas.getTexto(_mapClaves[sValor] ?? sValor, sIdioma);
  }

  static List<String> getListOpciones(String sIdioma) {
    return listValores.map((String s) => getEtiqueta(s, sIdioma)).toList();
  }

  /// Etiquetas de uno o varios valores guardados, separados por comas
  /// ('FAC,NCR' → 'Factura, Nota de crédito').
  static String getEtiquetas(String sValor, String sIdioma) {
    final List<String> listCodigos = sValor.trim().isEmpty
        ? <String>[]
        : sValor.trim().split(',');
    return listCodigos
        .map((String s) => getEtiqueta(s, sIdioma))
        .join(', ');
  }
  
}


/// Medio de generación del timbrado.
abstract final class ClaseMedioGeneracion {

  // Códigos DNIT del dominio D_MEDIO_GENERACION (CHECK: 1, 3, 6, 7). El backend valida estos valores y los guarda en TIM_MEDGEN (SMALLINT). 
  //No cambiar a strings alfabéticos: rompe la validación del backend.
  static const String autoImpresores         = '1';
  static const String preImpresos            = '3';
  static const String comprobantesVirtuales  = '6';
  static const String documentosElectronicos = '7';

  /// Valores internos, en el orden en que se muestran.
  static const List<String> listValores = <String>[
    autoImpresores, preImpresos, comprobantesVirtuales, documentosElectronicos,
  ];

  static const Map<String, String> _mapClaves = <String, String>{
    autoImpresores         : 'timAutoImpresores',
    preImpresos            : 'timPreImpresos',
    comprobantesVirtuales  : 'timComprobantesVirtuales',
    documentosElectronicos : 'timDocumentosElectronicos',
  };

  static String getEtiqueta(String sValor, String sIdioma) {
    return ClaseIdiomas.getTexto(_mapClaves[sValor] ?? sValor, sIdioma);
  }

  static List<String> getListOpciones(String sIdioma) {
    return listValores.map((String s) => getEtiqueta(s, sIdioma)).toList();
  }


}

/// Tipo de afectación del comprobante (Libro Compras).
abstract final class ClaseTipoAfectacion {

  static const String directo     = 'DIR';
  static const String indistinto  = 'IND';
  static const String exportacion = 'EXP';
  static const String importacion = 'IMP';

  /// Valores internos, en el orden en que se muestran.
  static const List<String> listValores = <String>[
    directo, indistinto, exportacion, importacion,
  ];

  static const Map<String, String> _mapClaves = <String, String>{
    directo     : 'comAfectDirecto',
    indistinto  : 'comAfectIndistinto',
    exportacion : 'comAfectExportacion',
    importacion : 'comAfectImportacion',
  };

  static String getEtiqueta(String sValor, String sIdioma) {
    return ClaseIdiomas.getTexto(_mapClaves[sValor] ?? sValor, sIdioma);
  }

  static List<String> getListOpciones(String sIdioma) {
    return listValores.map((String s) => getEtiqueta(s, sIdioma)).toList();
  }


}

