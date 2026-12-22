/// Textos del idioma: Asientos y detalle contable.
///
/// Las claves det* son compartidas por los formularios cabecera/detalle (Asientos y Libro Compras); las claves asi* son exclusivas de Asientos.
abstract final class ClaseIdiomasAsientos {

  static const Map<String, String> mapEs = <String, String>{
    // ── Detalle contable (compartido) ────────────────────────────────────
    'detAgregarFila'       : 'Agregar fila',
    'detBorrarFila'        : 'Eliminar esta fila',
    'detConcepto'          : 'Concepto',
    'detCuenta'            : 'Cuenta N°',
    'detDebe'              : 'Debe',
    'detDetalleVacio'      : 'Debes agregar al menos una fila de detalle con una cuenta y su importe en el Debe o en el Haber',
    'detErrorDebeHaber'    : 'Debes indicar el importe del Debe o el del Haber en cada fila de detalle (uno solo de los dos)',
    'detErrorFila'         : 'Fila {0}: {1}',
    'detFila'              : 'Fila',
    'detHaber'             : 'Haber',
    'detHintConcepto'      : 'Concepto del movimiento',
    'detHintCuenta'        : 'Número de cuenta',
    'detHintNombreCuenta'  : 'Nombre de la cuenta contable',
    'detHintSubcuenta'     : 'N° subcuenta',
    'detNombreCuenta'      : 'Nombre de la cuenta',
    'detSubcuenta'         : 'Subc.',
    'detTotales'           : 'TOTALES',
    // ── Pantalla Asientos ───────────────────────────────────────────────
    'asiComentarios'       : 'Comentarios',
    'asiEjercicio'         : 'Ejercicio',
    'asiErrCuentaAmbigua'  : 'La cuenta {0} tiene varias subcuentas: escribe la Subc.',
    'asiErrCuentaNoExiste' : 'La cuenta {0} no existe o no es asentable en el ejercicio y la sucursal',
    'asiErrSubcNoValida'   : 'La subcuenta {0} no existe o no es asentable en la cuenta {1} del ejercicio y la sucursal',
    'asiFecha'             : 'Fecha',
    'asiHintComentarios'   : 'Comentarios sobre este asiento contable',
    'asiHintSucursal'      : 'Código y Nombre de la sucursal',
    'asiNumero'            : 'Asiento N°',
    'asiSucursal'          : 'Sucursal',
  };

  static const Map<String, String> mapFr = <String, String>{
    // ── Detalle contable (compartido) ────────────────────────────────────
    'detAgregarFila'       : 'Ajouter une ligne',
    'detBorrarFila'        : 'Supprimer cette ligne',
    'detConcepto'          : 'Libellé',
    'detCuenta'            : 'Compte N°',
    'detDebe'              : 'Doit',
    'detDetalleVacio'      : 'Tu dois ajouter au moins une ligne de détail avec un compte et son montant au Doit ou à l\'Avoir',
    'detErrorDebeHaber'    : 'Tu dois indiquer le montant du Doit ou de l\'Avoir dans chaque ligne de détail (un seul des deux)',
    'detErrorFila'         : 'Ligne {0} : {1}',
    'detFila'              : 'Ligne',
    'detHaber'             : 'Avoir',
    'detHintConcepto'      : 'Libellé du mouvement',
    'detHintCuenta'        : 'Numéro de compte',
    'detHintNombreCuenta'  : 'Nom du compte comptable',
    'detHintSubcuenta'     : 'N° sous-compte',
    'detNombreCuenta'      : 'Nom du compte',
    'detSubcuenta'         : 'Sous-c.',
    'detTotales'           : 'TOTAUX',
    // ── Pantalla Asientos ───────────────────────────────────────────────
    'asiComentarios'       : 'Commentaires',
    'asiEjercicio'         : 'Exercice',
    'asiErrCuentaAmbigua'  : 'Le compte {0} a plusieurs sous-comptes : écris le Sous-c.',
    'asiErrCuentaNoExiste' : 'Le compte {0} n\'existe pas ou n\'est pas imputable dans l\'exercice et la succursale',
    'asiErrSubcNoValida'   : 'Le sous-compte {0} n\'existe pas ou n\'est pas imputable dans le compte {1} de l\'exercice et la succursale',
    'asiFecha'             : 'Date',
    'asiHintComentarios'   : 'Commentaires sur cette écriture comptable',
    'asiHintSucursal'      : 'Code et nom de la succursale',
    'asiNumero'            : 'Écriture N°',
    'asiSucursal'          : 'Succursale',
  };

}
