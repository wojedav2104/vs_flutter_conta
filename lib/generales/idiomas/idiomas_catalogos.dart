/// Textos del idioma: catálogos compartidos entre varios formularios (tipos de documento de identidad, opciones Local/Exterior, y a futuro tipos de IVA/IRE, tipos de contribuyente, 
/// condiciones de pago, etc.).
abstract final class ClaseIdiomasCatalogos {

  static const Map<String, String> mapEs = <String, String>{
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
