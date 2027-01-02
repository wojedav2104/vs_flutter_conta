/// Textos del idioma: Cobranzas (specs 02_07_01 y 02_07_02). Paridad exacta es/fr y orden alfabético dentro de cada bloque.
abstract final class ClaseIdiomasCobranzas {

  static const Map<String, String> mapEs = <String, String>{
    // ── Grupos ────────────────────────────────────────────────────────────
    'cobGenerales'                : 'Generales',
    'cobDetalles'                 : 'Detalles',
    // ── Cabecera (pestaña Generales) ──────────────────────────────────────
    'cobEjercicio'                : 'Ejercicio contable',
    'cobSucursal'                 : 'Sucursal',
    'cobNumeroAsiento'            : 'Número del asiento',
    'cobFecha'                    : 'Fecha de la cobranza',
    'cobCliente'                  : 'Cliente',
    'cobTipoIdentificacion'       : 'Tipo de identificación',
    'cobIdentificacion'           : 'Identificación N°',
    'cobRecibo'                   : 'Recibo N°',
    'cobFactura'                  : 'Factura N°',
    'cobVentaId'                  : 'ID de la venta',
    'cobFechaFactura'             : 'Fecha Factura',
    'cobTotalFactura'             : 'Total de la factura',
    'cobComentarios'              : 'Comentarios',
    // ── Detalles (pestaña Detalles) ───────────────────────────────────────
    'cobMontoCobrado'             : 'Monto cobrado',
    // ── Hints ─────────────────────────────────────────────────────────────
    'cobHintSucursal'             : 'Código y Nombre de la sucursal',
    'cobHintCliente'              : 'Código y Nombre del cliente',
    'cobHintRecibo'               : 'Número del recibo que se entrega al cliente',
    'cobHintComentarios'          : 'Comentarios sobre esta cobranza',
    // ── Títulos de la grilla lateral de registros (sEtiquetaGrilla) ───────
    'cobGrillaEjercicio'          : 'Ejercicio',
    'cobGrillaFecha'              : 'Fecha',
    'cobGrillaFechaFactura'       : 'Fecha de la factura',
    // ── Mensajes de la conexión con la Base de Datos ──────────────────────
    'cobErrSucursalNoExiste'      : 'La sucursal no existe',
    'cobErrClienteNoExiste'       : 'El cliente no existe',
    'cobErrFacturaNoExiste'       : 'La Factura N° no existe para este cliente',
    'cobErrFacturaOtroCliente'    : 'La Factura N° es de otro cliente',
    'cobErrMontoCero'             : 'El Monto cobrado debe ser mayor que cero',
    'cobErrCuadre'                : 'La suma del Debe y la suma del Haber deben ser iguales al Monto cobrado y mayores que cero',
    // ── Avisos del campo Factura N° (falta Cliente, o el cliente no tiene ninguna factura en ningún ejercicio) ──
    'cobFaltaCliente'             : 'Escribe primero el Cliente',
    'cobSinFacturasCliente'       : 'Este cliente no tiene ninguna Factura',
    // ── Comentario y Concepto por defecto de la cobranza ──────────────────
    'cobComentarioCobranza'       : 'Cobranza realizada por %C en fecha %D según recibo N° %N',
    'cobConceptoCobranza'         : 'Cobranza de %C',
  };

  static const Map<String, String> mapFr = <String, String>{
    // ── Grupos ────────────────────────────────────────────────────────────
    'cobGenerales'                : 'Généraux',
    'cobDetalles'                 : 'Détails',
    // ── Cabecera (pestaña Generales) ──────────────────────────────────────
    'cobEjercicio'                : 'Exercice comptable',
    'cobSucursal'                 : 'Succursale',
    'cobNumeroAsiento'            : 'Numéro de l\'écriture',
    'cobFecha'                    : 'Date de l\'encaissement',
    'cobCliente'                  : 'Client',
    'cobTipoIdentificacion'       : 'Identification',
    'cobIdentificacion'           : 'Identification N°',
    'cobRecibo'                   : 'N° du reçu',
    'cobFactura'                  : 'Facture N°',
    'cobVentaId'                  : 'ID de la vente',
    'cobFechaFactura'             : 'Date de la facture',
    'cobTotalFactura'             : 'Total de la facture',
    'cobComentarios'              : 'Commentaires',
    // ── Detalles (pestaña Detalles) ───────────────────────────────────────
    'cobMontoCobrado'             : 'Montant encaissé',
    // ── Hints ─────────────────────────────────────────────────────────────
    'cobHintSucursal'             : 'Code et nom de la succursale',
    'cobHintCliente'              : 'Code et nom du client',
    'cobHintRecibo'               : 'Numéro du reçu remis au client',
    'cobHintComentarios'          : 'Commentaires sur cet encaissement',
    // ── Títulos de la grilla lateral de registros (sEtiquetaGrilla) ───────
    'cobGrillaEjercicio'          : 'Exercice',
    'cobGrillaFecha'              : 'Date',
    'cobGrillaFechaFactura'       : 'Date de la facture',
    // ── Mensajes de la conexión con la Base de Datos ──────────────────────
    'cobErrSucursalNoExiste'      : 'La succursale n\'existe pas',
    'cobErrClienteNoExiste'       : 'Le client n\'existe pas',
    'cobErrFacturaNoExiste'       : 'La Facture N° n\'existe pas pour ce client',
    'cobErrFacturaOtroCliente'    : 'La Facture N° appartient à un autre client',
    'cobErrMontoCero'             : 'Le Montant encaissé doit être supérieur à zéro',
    'cobErrCuadre'                : 'La somme du Doit et la somme de l\'Avoir doivent être égales au Montant encaissé et supérieures à zéro',
    // ── Avisos del campo Factura N° (falta Cliente, o el cliente no tiene ninguna factura en ningún ejercicio) ──
    'cobFaltaCliente'             : 'Saisis d\'abord le Client',
    'cobSinFacturasCliente'       : 'Ce client n\'a aucune Facture',
    // ── Comentario y Concepto por defecto de la cobranza ──────────────────
    'cobComentarioCobranza'       : 'Encaissement effectué par %C en date du %D selon le reçu N° %N',
    'cobConceptoCobranza'         : 'Encaissement de %C',
  };

}