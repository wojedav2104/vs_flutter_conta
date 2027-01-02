import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/modelos/campo_abm.dart';
import '../../generales/modelos/sesion.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/utilitarios/formatos.dart';
import '../../generales/validaciones/cap_validar.dart';
import '../../generales/varios/listas.dart';
import '../../generales/servicios/auth_service.dart';
import '../../generales/servicios/conta_service.dart';
import '../../generales/widgets/formulario_abm.dart';


/// Pantalla de la tabla Empresa (primer ABM con pestañas).
///
/// Reglas propias de esta tabla:
///   · Debe tener un solo registro: Agregar se deshabilita si ya hay uno.
///   · El botón Encontrar debe estar siempre deshabilitado.
class ClaseEmpresa extends StatefulWidget {

  const ClaseEmpresa({
    super.key,
    required this.oPreferencias,
  });

  final ClasePreferencias oPreferencias;

  /// País (código de paises.json) que se usa mientras la sesión todavía no informó el país de la Base de Datos conectada.
  static const String sPaisDefecto = 'PRY';

  /// País de la Base de Datos conectada: lo envía el backend en el login y es el país al que pertenece el plan de cuentas que se muestra. Si la sesión todavía tiene su valor
  /// predefinido (arranque previo al login) devuelve sPaisDefecto.
  static String getPaisElegido() {
    final String sPais = ClaseSesion.getPais();
    return sPais.isEmpty ? sPaisDefecto : sPais;
  }

  /// Ejercicio contable en curso de la Empresa (EMPRESA.EMP_EJECON: la clave 'ejercicio' del registro que devuelve GET /api/conta/empresa): es el valor por defecto del
  /// campo Ejercicio de las pantallas que lo piden (Plan de Cuentas, Cuentas Asignadas, Asientos, Compras, Ventas, Retenciones a Clientes y a Proveedores, Cobranzas).
  /// Si la Empresa no está cargada (oEmpresa en null) o el ejercicio falta o está fuera del rango admitido por ClaseFechas, devuelve el año actual, que es el mismo
  /// tope de las validaciones. Cada pantalla lo carga con listarEmpresas() y se lo pasa a esta función.
  static int getEjercicioContable(Map<String, dynamic>? oEmpresa) {
    final dynamic oValor = oEmpresa?['ejercicio'];
    // Si ya es un número se toma tal cual (un double 2026.0 se convertiría a '2026.0' y dejaría de ser un ejercicio); si es texto, se normaliza ('2.026' → 2026).
    final int iEjercicio = (oValor is num) ? oValor.toInt() : funcAnoEjercicio((oValor ?? '').toString());
    if (iEjercicio <= 0) return ClaseFechas.getAnoMaximo();
    if (iEjercicio < ClaseFechas.iAnoMinimo) return ClaseFechas.iAnoMinimo;
    if (iEjercicio > ClaseFechas.getAnoMaximo()) return ClaseFechas.getAnoMaximo();
    return iEjercicio;
  }

  @override
  State<ClaseEmpresa> createState() => ClaseEstadoEmpresa();

}


class ClaseEstadoEmpresa extends State<ClaseEmpresa> {

  late final List<ClaseCampoAbm>        listCampos;
  late       List<Map<String, dynamic>> listRegistros;

  final AuthService  _oAuthService  = AuthService();
  late final ContaService _oContaService = ContaService(oAuth: _oAuthService);

  /// Cache de localidades (id, etiqueta, departamento). Se usa para resolver el departamento al elegir una localidad sin volver a llamar al backend.
  List<Map<String, dynamic>> _lstLocalidadesCache = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    listCampos    = crearCampos();
    listRegistros = <Map<String, dynamic>>[];
    _cargarEmpresa();
    _cargarLocalidades();
  }

  Future<void> _cargarLocalidades() async {
    _lstLocalidadesCache = await _oContaService.listarLocalidades();
  }

  Future<void> _cargarEmpresa() async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarEmpresas();
    if (!mounted) return;
    setState(() { listRegistros = List<Map<String, dynamic>>.from(lst); });
  }

  Future<String?> _grabarEmpresa(Map<String, dynamic> mapValores) async {
    final Map<String, dynamic> oDatos = <String, dynamic>{
      'nombre'                 : mapValores['nombre']    ?? '',
      'apellidos'              : mapValores['apellidos'] ?? '',
      'nombres'                : mapValores['nombres']   ?? '',
      'ramo'                   : mapValores['ramo']      ?? '',
      'direccion'              : mapValores['direccion'] ?? '',
      'telefono'               : mapValores['telefono']  ?? '',
      'pais'                   : int.tryParse(mapValores['pais']      ?? '') ?? 0,
      'localidad'              : int.tryParse(mapValores['localidad'] ?? '') ?? 0,
      'email'                  : mapValores['email'] ?? '',
      'ruc'                    : mapValores['ruc']   ?? '',
      'ejercicio'              : int.tryParse(mapValores['ejercicio'] ?? '') ?? 0,
      'emiteFacturaElectronica': mapValores['emiteFacturaElectronica'] ?? 'NO',
      'iva'                    : mapValores['iva'] ?? 'NPG',
      'ire'                    : mapValores['ire'] ?? 'NPG',
      'irp'                    : mapValores['irp'] ?? ClaseSiNo.no,
    };
    final String? sError = await _oContaService.grabarEmpresa(oDatos);
    if (sError == null) await _cargarEmpresa();
    return sError;
  }

  Future<String?> _borrarEmpresa(Map<String, dynamic> _) async {
    final String? sError = await _oContaService.borrarEmpresa();
    if (sError == null) await _cargarEmpresa();
    return sError;
  }

  Future<List<Map<String, String>>?> _buscarPaises(Map<String, String> mapValores) async {
    final List<Map<String, dynamic>> lst = await _oContaService.listarPaises();
    if (lst.isEmpty) return null;
    return lst.map((Map<String, dynamic> o) => <String, String>{'id': (o['id'] ?? '').toString(), 'etiqueta': (o['etiqueta'] ?? '').toString()}).toList();
  }

  Future<List<Map<String, String>>?> _buscarLocalidades(Map<String, String> mapValores) async {
    if (_lstLocalidadesCache.isEmpty) await _cargarLocalidades();
    if (_lstLocalidadesCache.isEmpty) return null;
    return _lstLocalidadesCache.map((Map<String, dynamic> o) => <String, String>{'id': (o['id'] ?? '').toString(), 'etiqueta': (o['etiqueta'] ?? '').toString()}).toList();
  }

  /// Auto-actualiza el campo derivado 'departamento' a partir de 'localidad'. Se llama desde ClaseFormularioAbm después de cada cambio de campo. Si 'localidad' está vacía, 
  /// limpia 'departamento'. Si no está en el cache, devuelve null y no toca el valor actual.
  Map<String, String>? _actualizarCampos(Map<String, String> mapValores) {
    final String sLocalidad = mapValores['localidad'] ?? '';
    if (sLocalidad.isEmpty) return <String, String>{'departamento': ''};
    final Map<String, dynamic> oLoc = _lstLocalidadesCache.firstWhere(
      (Map<String, dynamic> o) => (o['id'] ?? '').toString() == sLocalidad,
      orElse: () => <String, dynamic>{},
    );
    final String sDepa = (oLoc['departamento'] ?? '').toString();
    if (sDepa.isEmpty) return null;
    return <String, String>{'departamento': sDepa};
  }

  @override
  Widget build(BuildContext oContexto) {
    return ClaseFormularioAbm(
      bPermitirEncontrar   : false,
      bTablaUnSoloRegistro : true,
      funcActualizarCampos : _actualizarCampos,
      funcAlPerderFoco     : completarRuc,
      funcBorrar           : _borrarEmpresa,
      funcGrabar           : _grabarEmpresa,
      listCampos           : listCampos,
      listRegistros        : listRegistros,
      oPreferencias        : widget.oPreferencias,
      sTitulo              : ClaseIdiomas.getTexto('menuEmpresa', getIdioma()),
    );

  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  // ── Auto-completado al salir del campo ──────────────────────────────────

  /// Completa el guion y el dígito verificador del RUC cuando el usuario escribe solo la base ('80012345' → '80012345-0'), al salir del campo. Es una ayuda para el usuario: 
  /// la validación al grabar sigue exigiendo el formato completo.
  String? completarRuc(String sClave, String sValor, Map<String, String> mapValores) {
    if (sClave != 'ruc') return null;
    return ClaseCapValidar.funcCompletarRuc(sValor);
  }
  // ── Campos de los tres grupos ───────────────────────────────────────────

  List<ClaseCampoAbm> crearCampos() {

    final String sIdioma = getIdioma();

    // Códigos internos del tipo de IVA (solo se usan en esta pantalla).
    final List<String> listIvaOpciones = <String>[
      ClaseIdiomas.getTexto('empIvaGeneral', sIdioma),
      ClaseIdiomas.getTexto('empIvaSimplificado', sIdioma),
      ClaseIdiomas.getTexto('empNoPagaIva', sIdioma),
    ];
    const List<String> listIvaValores = <String>['GEN', 'SIM', 'NPG'];

    // Códigos internos del tipo de I.R.E. (solo se usan en esta pantalla).
    final List<String> listIreOpciones = <String>[
      ClaseIdiomas.getTexto('empIreGeneral', sIdioma), ClaseIdiomas.getTexto('empIreSimple', sIdioma), ClaseIdiomas.getTexto('empIreResimple', sIdioma), ClaseIdiomas.getTexto('empNoPagaIre', sIdioma),
    ];

    const List<String> listIreValores = <String>['GEN', 'SIM', 'RES', 'NPG'];

    // Los países y localidades se cargan desde la BD por búsqueda asistida (ENTER).
    
    return <ClaseCampoAbm>[

      // ── Grupo 1: Generales ──────────────────────────────────────────────
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : 50,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'nombre',
        sEtiqueta        : ClaseIdiomas.getTexto('empNombre', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('empGrillaNombre', sIdioma),
        sGrupo           : 'empGrupoGenerales',
        sHint            : ClaseIdiomas.getTexto('empHintNombre', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 25,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'apellidos',
        sEtiqueta        : ClaseIdiomas.getTexto('empApellidos', sIdioma),
        sGrupo           : 'empGrupoGenerales',
        sHint            : ClaseIdiomas.getTexto('empHintApellidos', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 25,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'nombres',
        sEtiqueta        : ClaseIdiomas.getTexto('empNombres', sIdioma),
        sGrupo           : 'empGrupoGenerales',
        sHint            : ClaseIdiomas.getTexto('empHintNombres', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 60,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'ramo',
        sEtiqueta        : ClaseIdiomas.getTexto('empRamo', sIdioma),
        sGrupo           : 'empGrupoGenerales',
        sHint            : ClaseIdiomas.getTexto('empHintRamo', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 60,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'direccion',
        sEtiqueta        : ClaseIdiomas.getTexto('empDireccion', sIdioma),
        sGrupo           : 'empGrupoGenerales',
        sHint            : ClaseIdiomas.getTexto('empHintDireccion', sIdioma),
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 15,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'telefono',
        sEtiqueta        : ClaseIdiomas.getTexto('empTelefono', sIdioma),
        sGrupo           : 'empGrupoGenerales',
        sHint            : ClaseIdiomas.getTexto('empHintTelefono', sIdioma),
      ),
      ClaseCampoAbm(
        bObligatorio      : true,
        iAnchoCaracteres  : 30,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'pais',
        sClaveEtiqueta    : 'paisEtiqueta',
        sEtiqueta         : ClaseIdiomas.getTexto('empPais', sIdioma),
        sGrupo            : 'empGrupoGenerales',
        sTituloBuscar     : ClaseIdiomas.getTexto('empPais', sIdioma),
        funcBuscarAsistida: _buscarPaises,
      ),
      ClaseCampoAbm(
        bEnGrilla          : false,
        bSiempreDeshabilitado: true,
        iAnchoCaracteres   : 22,
        oTipo              : EnumTipoCampoAbm.texto,
        sClave             : 'departamento',
        sEtiqueta          : ClaseIdiomas.getTexto('empDepartamento', sIdioma),
        sGrupo             : 'empGrupoGenerales',
        sHint              : ClaseIdiomas.getTexto('catHintDepartamento', sIdioma),
      ),
      ClaseCampoAbm(
        bObligatorio      : true,
        iAnchoCaracteres  : 40,
        oTipo             : EnumTipoCampoAbm.texto,
        sClave            : 'localidad',
        sClaveEtiqueta    : 'localidadEtiqueta',
        sEtiqueta         : ClaseIdiomas.getTexto('empLocalidad', sIdioma),
        sGrupo            : 'empGrupoGenerales',
        sTituloBuscar     : ClaseIdiomas.getTexto('empLocalidad', sIdioma),
        funcBuscarAsistida: _buscarLocalidades,
      ),
      ClaseCampoAbm(
        iAnchoCaracteres : 40,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'email',
        sEtiqueta        : ClaseIdiomas.getTexto('empEmail', sIdioma),
        sGrupo           : 'empGrupoGenerales',
        sHint            : ClaseIdiomas.getTexto('empHintEmail', sIdioma),
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarRuc(sValor, ClaseIdiomas.getTexto('empRuc', sIdioma), sIdioma),
        iAnchoCaracteres : 10,
        oTipo            : EnumTipoCampoAbm.texto,
        sClave           : 'ruc',
        sEtiqueta        : ClaseIdiomas.getTexto('empRuc', sIdioma),
        sGrupo           : 'empGrupoGenerales',
        sHint            : ClaseIdiomas.getTexto('empHintRuc', sIdioma),
      ),

      // ── Grupo 2: Varios ─────────────────────────────────────────────────
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarEjercicio(sValor, ClaseIdiomas.getTexto('empEjercicio', sIdioma), sIdioma),
        iAnchoCaracteres : 4,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ejercicio',
        sEtiqueta        : ClaseIdiomas.getTexto('empEjercicio', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('empGrillaEjercicio', sIdioma),
        sMascara         : '9.999',
        sGrupo           : 'empGrupoVarios',
      ),

      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'emiteFacturaElectronica',
        sEtiqueta        : ClaseIdiomas.getTexto('empEmiteFacturaElectronica', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('empGrillaFacturaElectronica', sIdioma),
        sGrupo           : 'empGrupoVarios',
      ),

      // ── Grupo 3: Impuestos ──────────────────────────────────────────────
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(listIvaOpciones),
        listOpciones     : listIvaOpciones,
        listValores      : listIvaValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'iva',
        sEtiqueta        : ClaseIdiomas.getTexto('empIva', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('empGrillaIva', sIdioma),
        sGrupo           : 'empGrupoImpuestos',
        sValorDefecto    : 'GEN',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(listIreOpciones),
        listOpciones     : listIreOpciones,
        listValores      : listIreValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'ire',
        sEtiqueta        : ClaseIdiomas.getTexto('empIre', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('empGrillaIre', sIdioma),
        sGrupo           : 'empGrupoImpuestos',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        iAnchoCaracteres : funcAnchoOpcion(ClaseSiNo.getListOpciones(sIdioma)),
        listOpciones     : ClaseSiNo.getListOpciones(sIdioma),
        listValores      : ClaseSiNo.listValores,
        oTipo            : EnumTipoCampoAbm.lista,
        sClave           : 'irp',
        sEtiqueta        : ClaseIdiomas.getTexto('empIrp', sIdioma),
        sEtiquetaGrilla  : ClaseIdiomas.getTexto('empGrillaIrp', sIdioma),
        sGrupo           : 'empGrupoImpuestos',
        sValorDefecto    : ClaseSiNo.no,
      ),
    ];
  }

}

