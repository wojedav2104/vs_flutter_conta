/// Textos del idioma: catálogos compartidos entre varios formularios (tipos de documento de identidad, opciones Local/Exterior, errores de la cuenta en el Plan de Cuentas, y a
/// futuro tipos de IVA/IRE, tipos de contribuyente, condiciones de pago, etc.).
abstract final class ClaseIdiomasCatalogos {

  static const Map<String, String> mapEs = <String, String>{
    // ── Errores de la cuenta en el Plan de Cuentas (todas las pantallas que piden una cuenta) ──
    'asiErrCuentaAmbigua'  : 'La cuenta {0} tiene varias subcuentas: escribe la Subc.',
    'asiErrCuentaNoExiste' : 'La cuenta {0} no existe o no es asentable en el ejercicio y la sucursal',
    'asiErrSubcNoValida'   : 'La subcuenta {0} no existe o no es asentable en la cuenta {1} del ejercicio y la sucursal',
    // ── Alta rápida de un proveedor desde la búsqueda asistida del campo Proveedor (Compras, Timbrados y Retenciones de Proveedores) ──
    'catAgregarProveedor' : 'Agregar proveedor',
    // ── Alta rápida de un cliente desde la búsqueda asistida del campo Cliente (Ventas y las futuras pantallas que piden un cliente) ──
    'catAgregarCliente'   : 'Agregar cliente',
    // ── Estado actual frente al Marangatú (pestaña Resolución 90/2021 de Compras y Ventas; en la base, D_BOOLEAN 'T'/'F') ──
    'catEstadoMarangatu'          : 'Estado actual',
    'catEstadoMarangatuNoEnviado' : 'Aún no fue enviado al Marangatú',
    'catEstadoMarangatuYaEnviado' : 'Ya fue enviado al Marangatú',
    // ── Departamento que se completa al elegir la Localidad (Empresa, Sucursales) ──
    'catHintDepartamento' : 'Se completa al elegir la Localidad',
    // ── Tipos de documento de identidad (Cliente, Proveedor, Empresa unipersonal) ──
    'docCedulaExtranjera' : 'Cédula Extranjera',
    'docCedulaIdentidad'  : 'Cédula de Identidad',
    'docCarnetResidencia' : 'Carnet de residencia',
    'docDiplomatico'      : 'Diplomático',
    'docOtro'             : 'Otro',
    'docPasaporte'        : 'Pasaporte',
    'docRuc'              : 'R.U.C.',
    'docSinNombre'        : 'Sin Nombre',
    // ── Opciones Local / Exterior (Cliente, Proveedor) ────────────────────
    'valorExterior'       : 'Exterior',
    'valorLocal'          : 'Local',
  };

  static const Map<String, String> mapFr = <String, String>{
    // ── Erreurs du compte dans le Plan de Comptes (toutes les écrans qui demandent un compte) ──
    'asiErrCuentaAmbigua'  : 'Le compte {0} a plusieurs sous-comptes : écris le Sous-c.',
    'asiErrCuentaNoExiste' : 'Le compte {0} n\'existe pas ou n\'est pas imputable dans l\'exercice et la succursale',
    'asiErrSubcNoValida'   : 'Le sous-compte {0} n\'existe pas ou n\'est pas imputable dans le compte {1} de l\'exercice et la succursale',
    // ── Ajout rapide d'un fournisseur depuis la recherche assistée du champ Fournisseur (Achats, Timbrados et Retenues de Fournisseurs) ──
    'catAgregarProveedor' : 'Ajouter un fournisseur',
    // ── Ajout rapide d'un client depuis la recherche assistée du champ Client (Ventes et les futurs écrans qui demandent un client) ──
    'catAgregarCliente'   : 'Ajouter un client',
    // ── État actuel face au Marangatú (onglet Résolution 90/2021 des Achats et des Ventes ; dans la base, D_BOOLEAN 'T'/'F') ──
    'catEstadoMarangatu'          : 'État actuel',
    'catEstadoMarangatuNoEnviado' : 'Pas encore envoyé au Marangatú',
    'catEstadoMarangatuYaEnviado' : 'Déjà envoyé au Marangatú',
    // ── Département qui se complète en choisissant la Localité (Entreprise, Succursales) ──
    'catHintDepartamento' : 'Se complète en choisissant la Localité',
    // ── Types de pièce d'identité (Client, Fournisseur, Entreprise individuelle) ──
    'docCedulaExtranjera' : 'Carte d\'identité étrangère',
    'docCedulaIdentidad'  : 'Carte d\'identité',
    'docCarnetResidencia' : 'Carte de séjour',
    'docDiplomatico'      : 'Diplomatique',
    'docOtro'             : 'Autre',
    'docPasaporte'        : 'Passeport',
    'docRuc'              : 'R.U.C.',
    'docSinNombre'        : 'Sans nom',
    // ── Options Local / Étranger (Client, Fournisseur) ────────────────────
    'valorExterior'       : 'Étranger',
    'valorLocal'          : 'Local',
  };

}
