import '../idiomas/idiomas.dart';

/// Tipos de documento de compra/venta (Libro Compras y Libro Ventas).
///
/// Los códigos '01'..'18' son los valores que se guardan en la base; las
/// etiquetas se traducen con las claves comTipoDocNN de ClaseIdiomas.
/// Las validaciones de estos documentos viven en ClaseCapValidar.
abstract final class ClaseTipoDocumento {

  /// Máscara del N° de documento para los tipos que la usan.
  static const String sMascaraNumero = '999-999-9999999';

  /// Valores internos, en el orden en que se muestran
  /// (etiquetas comTipoDoc01..comTipoDoc18).
  static const List<String> listValores = <String>[
    '01', '02', '03', '04', '05', '06', '07', '08', '09', '10',
    '11', '12', '13', '14', '15', '16', '17', '18',
  ];

  /// Tipos cuyo N° de documento usa la máscara.
  static const List<String> _listConMascara = <String>[
    '01', '02', '03', '04', '06', '09', '10',
  ];

  static bool esConMascara(String sValor) {
    return _listConMascara.contains(sValor);
  }

  static bool esFacturaCredito(String sValor) {
    return (sValor == '02');
  }

  static String getEtiqueta(String sValor, String sIdioma) {
    return ClaseIdiomas.getTexto('comTipoDoc$sValor', sIdioma);
  }

  static List<String> getListOpciones(String sIdioma) {
    return listValores.map((String s) => getEtiqueta(s, sIdioma)).toList();
  }

}

/// Tipos de documento de venta (Libro Ventas).
///
/// Los códigos '01'..'14' son los valores que se guardan en la base; las
/// etiquetas se traducen con las claves venTipoDocNN de ClaseIdiomas.
/// Las validaciones de estos documentos viven en ClaseCapValidar.
abstract final class ClaseTipoDocumentoVentas {

  /// Máscara del N° de documento para los tipos que la usan.
  static const String sMascaraNumero = '999-999-9999999';

  /// Valores internos, en el orden en que se muestran
  /// (etiquetas venTipoDoc01..venTipoDoc14).
  static const List<String> listValores = <String>[
    '01', '02', '03', '04', '05', '06', '07', '08', '09', '10', '11', '12', '13', '14',
  ];

  /// Tipos cuyo N° de documento usa la máscara: Factura Contado,
  /// Factura Crédito, Comprobante de Venta, Nota de Débito, Nota de
  /// Crédito y Ticket Máquina Registradora.
  static const List<String> _listConMascara = <String>[
    '01', '02', '03', '06', '07', '11',
  ];

  static bool esConMascara(String sValor) {
    return _listConMascara.contains(sValor);
  }

  static bool esFacturaCredito(String sValor) {
    return (sValor == '02');
  }

  static String getEtiqueta(String sValor, String sIdioma) {
    return ClaseIdiomas.getTexto('venTipoDoc$sValor', sIdioma);
  }

  static List<String> getListOpciones(String sIdioma) {
    return listValores.map((String s) => getEtiqueta(s, sIdioma)).toList();
  }

}

/// Tipos de documento de identidad (Clientes, Proveedores y Compras).
///
/// Los códigos son los valores que se guardan en la base; las etiquetas se
/// traducen con las claves doc* de ClaseIdiomas.
abstract final class ClaseTipoIdentificacion {

  static const String cedula           = 'CI';
  static const String cedulaExtranjera = 'CEX';
  static const String diplomatico      = 'DIP';
  static const String pasaporte        = 'PAS';
  static const String ruc              = 'RUC';
  static const String sinNombre        = 'SD';

  /// Valores internos, en el orden en que se muestran.
  static const List<String> listValores = <String>[
    ruc, cedula, pasaporte, cedulaExtranjera, sinNombre, diplomatico,
  ];

  static const Map<String, String> _mapClaves = <String, String>{
    ruc              : 'docRuc',
    cedula           : 'docCedulaIdentidad',
    pasaporte        : 'docPasaporte',
    cedulaExtranjera : 'docCedulaExtranjera',
    sinNombre        : 'docSinNombre',
    diplomatico      : 'docDiplomatico',
  };

  static String getEtiqueta(String sValor, String sIdioma) {
    return ClaseIdiomas.getTexto(_mapClaves[sValor] ?? sValor, sIdioma);
  }

  /// Valor interno del combo a partir del código de TIPOS_DOC_ID (el TDI_CODIGO que la API manda en tipoDocumentoCodigo). Espejo de _tipoIdentificacionCompras del backend
  /// (vs_api_firebird/lib/routes/conta_routes.dart): se usa cuando el proveedor llega sin 'tipoIdentificacion' resuelto. Sin código conocido vale R.U.C.
  static String getValorDesdeCodigoTdi(String sCodigoTdi) {
    switch (sCodigoTdi.trim()) {
      case '1' : return cedula;
      case '2' : return pasaporte;
      case '3' : return cedulaExtranjera;
      case '4' : return cedulaExtranjera;
      case '5' : return sinNombre;
      case '6' : return diplomatico;
      case '7' : return sinNombre;
      case '8' : return ruc;
      case '9' : return sinNombre;
      default  : return ruc;
    }
  }

  static List<String> getListOpciones(String sIdioma) {
    return listValores.map((String s) => getEtiqueta(s, sIdioma)).toList();
  }

}

