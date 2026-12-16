/// Textos del idioma: pantallas Timbrados Propios y Timbrados Proveedores (claves compartidas).
abstract final class ClaseIdiomasTimbrados {

  static const Map<String, String> mapEs = <String, String>{
    // ── Timbrados Propios/Proveedores — labels de campos ──────────────
    'timNumeroTimbrado'           : 'Número de Timbrado',
    'timAfectaAutoFactura'        : '¿Afecta a AutoFacturas?',
    'timAfectaFactura'            : '¿Afecta a Facturas?',
    'timAfectaNotaCredito'        : '¿Afecta a Notas de Crédito?',
    'timAfectaNotaDebito'         : '¿Afecta a Notas de Débito?',
    'timAfectaNotaRemision'       : '¿Afecta a Notas de Remisión?',
    'timAfectaRetencion'          : '¿Afecta a Retenciones?',
    'timErrorSinAfectacion'       : 'Debe afectar al menos a un tipo de documento',
    'timErrorFechaFinElectronico' : 'Un timbrado de Documentos Electrónicos no debe tener Fecha de Fin',
    'timErrorFechaFinAnterior'    : 'La Fecha de Fin debe ser posterior o igual a la Fecha de Inicio',
    'timRegistroInvalido'         : 'Registro inválido para borrar',
    'timFechaInicio'              : 'Fecha de Inicio',
    'timFechaFin'                 : 'Fecha de Fin',
    'timMedioGeneracion'          : 'Medio de Generación',
    'timProveedor'                : 'Proveedor',
    'timUltimoDocumento'          : 'Último Documento',
    // ── Medio de Generación (D_MEDIO_GENERACION: 1, 3, 6, 7) ──────────
    'timAutoImpresores'         : 'Autoimpresores',
    'timPreImpresos'            : 'Preimpresos',
    'timComprobantesVirtuales'  : 'Comprobantes virtuales',
    'timDocumentosElectronicos' : 'Documentos electrónicos',
    // ── Error de máscara del último documento ─────────────────────────
    'timErrorUltimoDocFormato' : 'Formato inválido. Debe ser 999-999-9999999 con los valores en rango: establecimiento 001-999, punto de expedición 001-999, número 0000001-9999999',  
  };

  static const Map<String, String> mapFr = <String, String>{
    // ── Timbrados Propios/Proveedores — labels de campos ──────────────
    'timNumeroTimbrado'           : 'Numéro de Timbrado',
    'timAfectaAutoFactura'        : 'Affecte-t-il les AutoFactures ?',
    'timAfectaFactura'            : 'Affecte-t-il les Factures ?',
    'timAfectaNotaCredito'        : 'Affecte-t-il les Notes de Crédit ?',
    'timAfectaNotaDebito'         : 'Affecte-t-il les Notes de Débit ?',
    'timAfectaNotaRemision'       : 'Affecte-t-il les Notes de Remise ?',
    'timAfectaRetencion'          : 'Affecte-t-il les Retenues ?',
    'timErrorSinAfectacion'       : 'Doit affecter au moins un type de document',
    'timErrorFechaFinElectronico' : 'Un Timbrado de Documents Électroniques ne doit pas avoir de Date de Fin',
    'timErrorFechaFinAnterior'    : 'La Date de Fin doit être postérieure ou égale à la Date de Début',
    'timRegistroInvalido'         : 'Registre invalide à supprimer',
    'timFechaInicio'              : 'Date de Début',
    'timFechaFin'                 : 'Date de Fin',
    'timMedioGeneracion'          : 'Moyen de Génération',
    'timProveedor'                : 'Fournisseur',
    'timUltimoDocumento'          : 'Dernier Document',
    // ── Moyen de Génération (D_MEDIO_GENERACION: 1, 3, 6, 7) ──────────
    'timAutoImpresores'         : 'Auto-imprimeurs',
    'timPreImpresos'            : 'Pré-imprimés',
    'timComprobantesVirtuales'  : 'Justificatifs virtuels',
    'timDocumentosElectronicos' : 'Documents électroniques',
    // ── Erreur de masque du dernier document ──────────────────────────
    'timErrorUltimoDocFormato' : 'Format invalide. Doit être 999-999-9999999 avec les valeurs dans les plages : établissement 001-999, point d\'expédition 001-999, numéro 0000001-9999999',
  };

}
