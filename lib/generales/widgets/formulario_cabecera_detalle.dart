import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../idiomas/idiomas.dart';
import '../modelos/campo_abm.dart';
import '../preferencias/preferencias.dart';
import '../temas/espacios.dart';
import '../utilitarios/formatos.dart';
import '../validaciones/detalle_validar.dart';
import 'abm_comun.dart';
import 'campo_formulario.dart';
import 'grilla_detalles.dart';
import 'registro_grabado.dart';
import 'ventana_mensaje.dart';

/// Formulario ABM con grilla editable de detalles (Asientos, Libro Compras y
/// Libro Ventas).
///
/// Cabecera (con pestañas si los campos tienen grupo) + grilla de filas con
/// totales. Cada registro lleva la cabecera en sus claves y la lista de
/// filas en la clave 'detalles'.
///
/// La grilla editable vive en grilla_detalles.dart y las validaciones de
/// detalle en validaciones/detalle_validar.dart (ClaseDetalleValidar) y validaciones/cap_validar.dart:
///   · Cada fila con importe valida sus campos ("Fila N: …").
///   · Debe o Haber: uno solo de los dos por fila (al escribir uno se borra el otro).
///   · Al menos una fila de detalle con importe (las filas sin importe se descartan al grabar).
///   · La suma del Debe debe ser igual a la suma del Haber.
class ClaseFormularioCabeceraDetalle extends StatefulWidget {

  const ClaseFormularioCabeceraDetalle({
    super.key,
    this.bPermitirEncontrar   = true,
    this.bTablaUnSoloRegistro = false,
    this.funcActualizarCampos,
    this.funcActualizarCamposConClave,
    this.funcActualizarDetalles,
    this.funcActualizarFila,
    this.funcAlPerderFoco,
    this.funcAlTocarPestana,
    this.funcBorrar,
    this.funcGrabar,
    this.funcRegistroBloqueado,
    this.funcValidarRegistro,
    required this.listCamposCabecera,
    required this.listCamposDetalle,
    required this.listRegistros,
    required this.oPreferencias,
    this.sClaveCampoAlPie,
    this.sClaveDebe  = 'debe',
    this.sClaveHaber = 'haber',
    this.sGrupoConDetalles,
    this.sFocoInicial,
    required this.sTitulo,
  });

  /// Clave del registro donde se guarda la lista de filas de detalle.
  static const String sClaveDetalles = 'detalles';

  /// false deshabilita el botón Encontrar.
  final bool bPermitirEncontrar;

  /// true si la tabla admite un solo registro.
  final bool bTablaUnSoloRegistro;

  /// Auto-cálculos de la cabecera: recibe los valores internos y devuelve
  /// los campos a actualizar (o null si no hay cambios).
  final Map<String, String>? Function(Map<String, String> mapValores)? funcActualizarCampos;

  /// Auto-cálculos de la cabecera con la clave del campo que cambió: igual que [funcActualizarCampos], pero también recibe la clave del campo que el usuario acaba de escribir
  /// (si viene, reemplaza a [funcActualizarCampos] al cambiar un campo; los demás llamados siguen usando [funcActualizarCampos]). Primer uso: Compras recalcula los seis
  /// importes de la pestaña Resolución 90/2021 cuando cambia un importe del Grupo 1 (ClaseCompras._actualizarCamposAlCambiar).
  final Map<String, String>? Function(String sClave, Map<String, String> mapValores)? funcActualizarCamposConClave;

  /// Detalle automático de la cabecera (regla 36 de 00_03_01_ABMs): el padre recibe los valores internos y las filas que hay en la grilla y devuelve las filas que le corresponden
  /// (lista vacía = grilla sin filas; null = la grilla no se toca). Se llama al cambiar un campo de la cabecera, al tocar una pestaña y en grabar() antes de validar el detalle; al
  /// cargar un registro de la grilla lateral, en un alta, al grabar o al borrar solo se le avisa, para que sincronice su estado con la cabecera que se está mostrando (el resultado se
  /// ignora). Primer uso: Compras arma el asiento de la compra con las Cuentas Asignadas (ClaseCompras._actualizarDetalles).
  final FutureOr<List<Map<String, String>>?> Function(Map<String, String> mapValores, List<Map<String, String>> listDetalles)? funcActualizarDetalles;

  /// Auto-cálculos por fila de detalle: recibe los valores internos de la
  /// fila y devuelve los campos a actualizar (o null si no hay cambios).
  final Map<String, String>? Function(Map<String, String> mapFila)? funcActualizarFila;

  /// Validación cruzada del registro completo (cabecera + detalles). Devuelve FutureOr porque las pantallas que consultan la Base de Datos deben llamar a ClaseCanValidar (async).
  final FutureOr<String?> Function(Map<String, dynamic> oRegistro)? funcValidarRegistro;

  /// Campos de la cabecera.
  final List<ClaseCampoAbm> listCamposCabecera;

  /// Columnas de la grilla de detalles (una por campo).
  final List<ClaseCampoAbm> listCamposDetalle;

  /// Registros de la tabla (se modifica al grabar y borrar).
  final List<Map<String, dynamic>> listRegistros;

  final ClasePreferencias oPreferencias;

  /// Claves de las columnas del Debe y del Haber.
  final String? sClaveCampoAlPie;
  final String sClaveDebe;
  final String sClaveHaber;
  /// Grupo cuya pestaña contiene la grilla de detalles (ej: Compras,
  /// 'comDetalles'). Si es null, la grilla se muestra al pie del formulario
  /// (ej: Asientos).
  final String? sGrupoConDetalles;
  /// Clave del campo de la cabecera que debe recibir el foco al entrar en modo edición (Agregar/Modificar). Si es null, se enfoca el primer campo habilitado según listCamposCabecera
  /// (comportamiento por defecto, regla 25 de 00_03_02_ABMs).
  final String? sFocoInicial;
  final String sTitulo;

  final String? Function(String sClave, String sValor, Map<String, String> mapValores)? funcAlPerderFoco;

  /// Aviso del clic en la ficha de una pestaña (regla 32 de 00_03_01_ABMs): recibe la clave del grupo tocado, los valores internos de la cabecera y si hay edición abierta, y
  /// devuelve los campos que el padre quiere cambiar (o null si ninguno). Los campos se aplican igual que al escribir en un campo (mapValores + funcActualizarCampos). Lo usa
  /// Compras para escribir el comentario por defecto al abrir la pestaña Detalles (ClaseCompras._alTocarPestana).
  final Map<String, String>? Function(String sGrupo, Map<String, String> mapValores, bool bModoEdicion)? funcAlTocarPestana;

  /// Callback de grabación al backend. Recibe el registro completo (campos de la cabecera + la clave [sClaveDetalles] con las filas + _pk_servidor/_pk_identificador). Devuelve null si OK, string si falló. Si es null, graba solo en listRegistros (modo sin persistencia).
  final Future<String?> Function(Map<String, dynamic> oRegistro)? funcGrabar;

  /// Callback de borrado al backend. Recibe el registro a borrar (cabecera + 'detalles'). Devuelve null si OK, string si falló. Si es null, borra solo de listRegistros.
  final Future<String?> Function(Map<String, dynamic> oRegistro)? funcBorrar;

  /// true si el registro no se puede Modificar ni Borrar desde esta pantalla (con él seleccionado, los dos botones quedan deshabilitados; Agregar y Encontrar siguen igual).
  /// Lo usa Asientos: el asiento de una compra (lo marca el backend con 'bloqueado') se cambia o se borra desde Compras, que al grabar rehace su asiento. Si es null, ningún
  /// registro está bloqueado.
  final bool Function(Map<String, dynamic> oRegistro)? funcRegistroBloqueado;

  @override
  State<ClaseFormularioCabeceraDetalle> createState() =>
      ClaseEstadoFormularioCabeceraDetalle();
}

class ClaseEstadoFormularioCabeceraDetalle

    extends State<ClaseFormularioCabeceraDetalle> {

  bool   bModoEdicion = false;
  int    iRegistro    = -1;

  /// Registro que se estaba viendo antes de hacer clic en Agregar (-1 si
  /// ninguno): al cancelar se vuelve a él y se muestra de nuevo.
  int    iRegistroAnterior = -1;

  /// Llave del formulario de cabecera: para colocar el foco en el primer
  /// campo con error al fallar el grabado (item 14).
  final GlobalKey<ClaseEstadoFormularioCampos> _oLlaveFormulario =
      GlobalKey<ClaseEstadoFormularioCampos>();           // ← CAMBIO item 14

  /// Nodo de foco de la grilla lateral: al cancelar la edición, el foco
  /// vuelve a la grilla.
  final FocusNode _oFocoGrilla = FocusNode();

  /// Filas de detalle que se están editando (valores internos).
  List<Map<String, String>> listDetalles = <Map<String, String>>[];

  /// Un control por celda, para conservar el cursor y actualizar valores
  /// derivados (ej: el nombre de la cuenta).
  List<Map<String, TextEditingController>> listControles =
      <Map<String, TextEditingController>>[];

  Map<String, String> mapValores = <String, String>{};

  /// Registro enviado al backend mientras la grabación está en curso: evita que didUpdateWidget re-seleccione el primer registro cuando el padre recarga la lista
  /// (el registro grabado lo selecciona grabar() al volver del backend).
  Map<String, dynamic>? _oGrabadoPendiente;

  @override
  void initState() {
    super.initState();
    // ← CAMBIO item 23: al ingresar, seleccionar la primera fila de la
    //   grilla si hay registros, para que el formulario muestre sus datos.
    if (widget.listRegistros.isNotEmpty) {
      iRegistro  = 0;
      mapValores = _desdeRegistro(widget.listRegistros[0]);
      _reemplazarDetalles(_desdeDetalles(widget.listRegistros[0]));
    }
  }

  @override
  void didUpdateWidget(covariant ClaseFormularioCabeceraDetalle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!bModoEdicion && !identical(widget.listRegistros, oldWidget.listRegistros)) {
      if (_oGrabadoPendiente != null) return;         // lo resuelve grabar() al volver del backend
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          if (widget.listRegistros.isEmpty) {
            iRegistro  = -1;
            mapValores = <String, String>{};
            _reemplazarDetalles(<Map<String, String>>[]);
          } else {
            final Map<String, dynamic> oRegistro = widget.listRegistros[0];
            iRegistro  = 0;
            mapValores = _desdeRegistro(oRegistro);
            _reemplazarDetalles(_desdeDetalles(oRegistro));
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _liberarControles();
    _oFocoGrilla.dispose();
    super.dispose();
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  // ── Controles de las celdas ──────────────────────────────────────────────

  Map<String, TextEditingController> _crearControles(Map<String, String> mapFila) {
    return <String, TextEditingController>{
      for (final ClaseCampoAbm oCampo in widget.listCamposDetalle)
        oCampo.sClave: TextEditingController(text: mapFila[oCampo.sClave] ?? ''),
    };
  }

  void _liberarControles() {
    for (final Map<String, TextEditingController> mapCtrl in listControles) {
      for (final TextEditingController oCtrl in mapCtrl.values) {
        oCtrl.dispose();
      }
    }
    listControles = <Map<String, TextEditingController>>[];
  }

  void _reemplazarDetalles(List<Map<String, String>> listNuevas, {bool bAvisar = true}) {
    _liberarControles();
    // Orden del detalle (regla 42 de 00_03_01_ABMs): todas las filas del Debe antes que las del Haber y las filas sin importe al final. Rige para todo lo que entra o sale
    // de la grilla (carga desde la API, seleccionar, agregar, modificar, cancelar, borrar, grabación sin backend y el detalle automático de la cabecera).
    listDetalles  = ClaseDetalleValidar.ordenarDebeAntesDeHaber(listNuevas, widget.sClaveDebe, widget.sClaveHaber);
    listControles = <Map<String, TextEditingController>>[
      for (final Map<String, String> mapFila in listDetalles) _crearControles(mapFila),
    ];
    if (bAvisar) _avisarDetalleCargado();
  }

  void _sincronizarControles(int iFila, Map<String, String> mapFila) {
    for (final ClaseCampoAbm oCampo in widget.listCamposDetalle) {
      final TextEditingController? oCtrl = listControles[iFila][oCampo.sClave];
      final String sValor = mapFila[oCampo.sClave] ?? '';
      if (oCtrl != null && oCtrl.text != sValor) oCtrl.text = sValor;
    }
  }

  // ── Detalle automático de la cabecera (funcActualizarDetalles) ───────────

  /// Número de pedido del detalle automático: el resultado de un pedido viejo se descarta (los cambios de la cabecera se encadenan mientras el padre arma las filas).
  int _iPedidoDetalles = 0;

  /// Aviso al padre de que la grilla cambió por una carga (registro de la grilla lateral, alta, grabación, cancelación o borrado): lo usa para sincronizar su estado con la
  /// cabecera que se está mostrando y el resultado se ignora.
  void _avisarDetalleCargado() {
    final FutureOr<List<Map<String, String>>?> Function(Map<String, String>, List<Map<String, String>>)? oFunc = widget.funcActualizarDetalles;
    if (oFunc == null) return;
    final Object? oResultado = oFunc(mapValores, listDetalles);
    if (oResultado is Future) oResultado.catchError((Object _) => null);
  }

  /// Detalle automático (funcActualizarDetalles, regla 36 de 00_03_01_ABMs): tras un cambio de la cabecera pide al padre las filas que le corresponden y, si son distintas de las que
  /// hay en la grilla, reemplaza el detalle (una lista vacía deja una fila vacía, igual que Agregar). Con null o sin cambios no se toca la grilla, así no se pierden las filas
  /// escritas a mano ni el foco.
  Future<void> _actualizarDetalleAutomatico() async {
    final FutureOr<List<Map<String, String>>?> Function(Map<String, String>, List<Map<String, String>>)? oFunc = widget.funcActualizarDetalles;
    if (oFunc == null) return;
    final int iPedido = ++_iPedidoDetalles;
    final List<Map<String, String>>? listNuevas = await oFunc(mapValores, listDetalles);
    if (!mounted || iPedido != _iPedidoDetalles || listNuevas == null) return;
    if (_listDetallesIguales(listNuevas, listDetalles)) return;
    setState(() => _reemplazarDetalles(
      listNuevas.isEmpty ? <Map<String, String>>[_crearFilaVacia()] : listNuevas,
      bAvisar : false,
    ));
  }

  /// true si las dos listas de filas son iguales clave por clave (el orden importa: es el orden de la grilla).
  bool _listDetallesIguales(List<Map<String, String>> listA, List<Map<String, String>> listB) {
    if (listA.length != listB.length) return false;
    for (int i = 0; i < listA.length; i++) {
      for (final ClaseCampoAbm oCampo in widget.listCamposDetalle) {
        if ((listA[i][oCampo.sClave] ?? '') != (listB[i][oCampo.sClave] ?? '')) return false;
      }
    }
    return true;
  }

  // ── Acciones del formulario ──────────────────────────────────────────────

  void agregar() {
    setState(() {
      mapValores = <String, String>{
        for (final ClaseCampoAbm oCampo in widget.listCamposCabecera) ...<String, String>{
          oCampo.sClave: oCampo.sValorDefecto ?? '',
          if (oCampo.sClaveEtiqueta != null) oCampo.sClaveEtiqueta!: '',
        },
      };
      // Aplicar auto-cálculos iniciales (resolver etiquetas derivadas de sValorDefecto, ej: sucursal).
      final Map<String, String>? mapActualizaciones = widget.funcActualizarCampos?.call(mapValores);
      if (mapActualizaciones != null) mapValores.addAll(mapActualizaciones);
      _reemplazarDetalles(<Map<String, String>>[_crearFilaVacia()]);
      iRegistroAnterior = iRegistro;                    // para Cancelar
      iRegistro    = -1;
      bModoEdicion = true;
    });
    _pedirFocoAlEditar();
  }

  void modificar() {
    if (iRegistro < 0) return;
    final Map<String, dynamic> oRegistro = widget.listRegistros[iRegistro];
    setState(() {
      iRegistroAnterior = iRegistro;                    // para Cancelar
      mapValores        = _desdeRegistro(oRegistro);
      _reemplazarDetalles(_desdeDetalles(oRegistro));
      bModoEdicion = true;
    });
    _pedirFocoAlEditar();
  }

  /// Foco al entrar en edición (regla 25 de 00_03_02_ABMs): el campo sFocoInicial de la pantalla o, por defecto, el primer campo habilitado de la cabecera (los ocultos y los
  /// deshabilitados no cuentan; si vive en una pestaña, se muestra esa pestaña). Se pide después del cuadro que dibuja la cabecera en modo edición.
  void _pedirFocoAlEditar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ClaseEstadoFormularioCampos? oFormulario = _oLlaveFormulario.currentState;
      if (oFormulario == null) return;
      final String? sClave = widget.sFocoInicial;
      if (sClave != null) {
        oFormulario.enfocarCampo(sClave);
      } else {
        oFormulario.enfocarPrimerCampoHabilitado();
      }
    });
  }

  Future<void> borrar() async {
    if (iRegistro < 0) return;
    final EnumRespuestaConfirmacion oRespuesta = await funcMostrarConfirmacion(
      context,
      getIdioma(),
      widget.sTitulo,
      ClaseIdiomas.getTexto('confirmarBorrar', getIdioma()),
      bMostrarCancelar : false,
    );
    if (oRespuesta != EnumRespuestaConfirmacion.si || !mounted) return;

    // Borrado contra el backend (si funcBorrar está definido): mismo patrón que
    // ClaseFormularioAbm. Si falla, error y NO se toca el estado local.
    // Si el padre ya recargó la lista desde el backend, la fila no está: no se quita también acá (se quitaría una fila de más).
    bool bListaRecargada = false;
    if (widget.funcBorrar != null) {
      final List<Map<String, dynamic>> listAntes = widget.listRegistros;
      final String? sErrorBackend = await widget.funcBorrar!(widget.listRegistros[iRegistro]);
      if (sErrorBackend != null) { await _mostrarError(sErrorBackend); return; }
      if (!mounted) return;
      await WidgetsBinding.instance.endOfFrame;       // deja que el padre aplique la lista recargada
      if (!mounted) return;
      bListaRecargada = !identical(widget.listRegistros, listAntes);
    }

    setState(() {
      if (!bListaRecargada) widget.listRegistros.removeAt(iRegistro);
      mapValores   = <String, String>{};
      _reemplazarDetalles(<Map<String, String>>[]);
      iRegistro         = -1;
      iRegistroAnterior = -1;
      bModoEdicion      = false;
    });
    await _mostrarInformacion(ClaseIdiomas.getTexto('mensajeBorrado', getIdioma()));
  }

  void cancelar() {
    setState(() {
      // Si se estaba agregando, volver al registro que se estaba viendo.
      if (iRegistro < 0 && iRegistroAnterior >= 0) {
        iRegistro = iRegistroAnterior;
      }
      if (iRegistro >= 0) {
        final Map<String, dynamic> oRegistro = widget.listRegistros[iRegistro];
        mapValores = _desdeRegistro(oRegistro);
        _reemplazarDetalles(_desdeDetalles(oRegistro));
      } else {
        mapValores = <String, String>{};
        _reemplazarDetalles(<Map<String, String>>[]);
      }
      iRegistroAnterior = -1;
      bModoEdicion      = false;
    });
    // El foco vuelve a la grilla lateral: el usuario sigue viendo el registro.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _oFocoGrilla.requestFocus();
    });
  }

  Future<void> grabar() async {
    final String sIdioma = getIdioma();

    // Regla 34 de 00_03_01_ABMs: solo el ALTA (Agregar) deja el formulario listo para cargar el registro siguiente al terminar la grabación; al modificar se vuelve al modo
    // consulta mostrando el registro modificado, como siempre.
    final bool bAlta = iRegistro < 0;

    // 0-bis) Detalle automático (regla 36 de 00_03_01_ABMs): si el padre todavía tenía un pedido en curso, la grilla se pone al día antes de validar (sin cambios no hace nada).
    await _actualizarDetalleAutomatico();
    if (!mounted) return;

    // 0) Ceros a la izquierda en cabecera y detalles ANTES de validar
    //    (regla de la subcuenta: '1' → '00001').
    //    También los campos de cabecera con máscara de varios grupos (ej: '999-999-9999999') completan el último grupo con ceros a la izquierda ('001-002-3' → '001-002-0000003').
    for (final ClaseCampoAbm oCampo in widget.listCamposCabecera) {
      if (oCampo.bCompletarCeros) {
        mapValores[oCampo.sClave] =
            funcCompletarCeros(mapValores[oCampo.sClave] ?? '', oCampo.iAnchoCaracteres);
      }
      final String sValorCampo = mapValores[oCampo.sClave] ?? '';
      final String sCompletado = funcCompletarMascaraCampoAbm(oCampo, sValorCampo, mapValores);
      if (sCompletado != sValorCampo) mapValores[oCampo.sClave] = sCompletado;
    }
    for (int i = 0; i < listDetalles.length; i++) {
      for (final ClaseCampoAbm oCampo in widget.listCamposDetalle) {
        if (oCampo.bCompletarCeros) {
          listDetalles[i][oCampo.sClave] = funcCompletarCeros(
              listDetalles[i][oCampo.sClave] ?? '', oCampo.iAnchoCaracteres);
        }
      }
      _sincronizarControles(i, listDetalles[i]);
    }

    // 1) Campos de cabecera.
    for (final ClaseCampoAbm oCampo in widget.listCamposCabecera) {
      final String? sError =
          funcValidarCampoAbm(oCampo, mapValores[oCampo.sClave] ?? '', sIdioma);
      if (sError != null) {
        await _mostrarError(sError);
        // ← CAMBIO item 14: el foco se coloca en el primer campo con error.
        _oLlaveFormulario.currentState?.enfocarCampo(oCampo.sClave);
        return;
      }
    }

    // 2) Filas de detalle (validación en validaciones/detalle_validar.dart).
    final String? sErrorDetalle = ClaseDetalleValidar.validarDetalles(
      listDetalles,
      widget.listCamposDetalle,
      widget.sClaveDebe,
      widget.sClaveHaber,
      sIdioma,
    );
    if (sErrorDetalle != null) {
      await _mostrarError(sErrorDetalle);
      return;
    }

    // 3) Validación cruzada del registro completo (puede ser async: validaciones con BD).
    //    Lo que se graba va en el orden del detalle (regla 42 de 00_03_01_ABMs): todas las filas del Debe antes que las del Haber. La validación de arriba ya corrió sobre
    //    el orden que el usuario ve en la grilla (los «Fila N» de los mensajes son los de la pantalla).
    final List<Map<String, String>> listLimpias = ClaseDetalleValidar.ordenarDebeAntesDeHaber(
      ClaseDetalleValidar.listDetallesLimpias(listDetalles, widget.sClaveDebe, widget.sClaveHaber),
      widget.sClaveDebe,
      widget.sClaveHaber,
    );
    final Map<String, dynamic> oRegistro = Map<String, dynamic>.from(mapValores)
      ..[ClaseFormularioCabeceraDetalle.sClaveDetalles] = listLimpias;
    final String? sError = await widget.funcValidarRegistro?.call(oRegistro);
    if (sError != null) {
      await _mostrarError(sError);
      return;
    }

    // 4) Grabación contra el backend (si funcGrabar está definido): se envía el
    //    registro completo (cabecera + 'detalles') con la PK compuesta del
    //    registro actual (mismo patrón que ClaseFormularioAbm). Si falla, error
    //    y NO se toca el estado local.
    final Map<String, dynamic> oNuevo = Map<String, dynamic>.from(mapValores)
      ..[ClaseFormularioCabeceraDetalle.sClaveDetalles] =
          ClaseDetalleValidar.clonarDetalles(listLimpias);
    if (widget.funcGrabar != null) {
      final Map<String, dynamic> mapGrabar = Map<String, dynamic>.from(oNuevo);
      if (iRegistro >= 0) {
        final Map<String, dynamic> oActual = widget.listRegistros[iRegistro];
        if (oActual.containsKey('servidor'))      mapGrabar['_pk_servidor']      = oActual['servidor'];
        if (oActual.containsKey('identificador')) mapGrabar['_pk_identificador'] = oActual['identificador'];
      } else {
        mapGrabar['_pk_servidor']      = 1;
        mapGrabar['_pk_identificador'] = 0;
      }
      final Set<String> setPksAntes = ClaseRegistroGrabado.clavesPks(widget.listRegistros);
      _oGrabadoPendiente = mapGrabar;
      final String? sErrorBackend = await widget.funcGrabar!(mapGrabar);
      if (sErrorBackend != null) { _oGrabadoPendiente = null; await _mostrarError(sErrorBackend); return; }
      if (!mounted) return;
      // El padre pudo recargar la lista: se espera el fin del cuadro para ver la lista nueva y se deja seleccionado el registro grabado (regla UI/UX).
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      setState(() => _seleccionarGrabado(mapGrabar, setPksAntes));
      _oGrabadoPendiente = null;
    } else {
      // 5) Estado local: cerrar la edición y reflejar el registro grabado (los
      //    ceros ya se aplicaron en el paso 0).
      setState(() {
        _reemplazarDetalles(ClaseDetalleValidar.clonarDetalles(listLimpias));
        if (iRegistro < 0) {
          widget.listRegistros.add(oNuevo);
          iRegistro = widget.listRegistros.length - 1;
        } else {
          widget.listRegistros[iRegistro] = oNuevo;
        }
        iRegistroAnterior = -1;
        bModoEdicion      = false;
      });
    }
    // Regla UI/UX: la ventana de "grabación exitosa" se cierra sola a los 3
    // segundos si el usuario no la cierra antes.
    await _mostrarInformacion(
      ClaseIdiomas.getTexto('grabacionExitosa', sIdioma),
      iSegundosAutoCierre : 3,
    );

    // Regla 34 de 00_03_01_ABMs: tras un ALTA exitosa el formulario queda EXACTAMENTE como si el usuario hubiera hecho clic en Agregar (campos vacíos con sus valores por
    // defecto y habilitados, una fila de detalle vacía, Agregar/Borrar/Modificar/Encontrar/Fin deshabilitados, Grabar y Cancelar habilitados y el foco en sFocoInicial o en el
    // primer campo habilitado), así carga el registro siguiente sin volver a tocar el botón; el modo edición se abandona solo con Cancelar, que vuelve a mostrar el registro
    // recién grabado (iRegistroAnterior). En las tablas de un solo registro el botón Agregar ya está deshabilitado (bTablaUnSoloRegistro) y no se hace nada.
    if (mounted && bAlta && _getPuedeSeguirAgregando()) agregar();
  }

  Future<void> encontrar() async {
    final String sIdioma = getIdioma();
    final String? sTexto = await funcMostrarEncontrar(
        context, sIdioma, widget.listCamposCabecera.first);
    if (sTexto == null) return;
    final String sBusqueda = sTexto.toLowerCase();
    for (int i = 0; i < widget.listRegistros.length; i++) {
      if ((widget.listRegistros[i][widget.listCamposCabecera.first.sClave] ?? '')
          .toString().toLowerCase().contains(sBusqueda)) {
        seleccionar(i);
        return;
      }
    }
    await _mostrarInformacion(ClaseIdiomas.getTexto('abmNoEncontrado', sIdioma));
  }

  // ── Filas de detalle ─────────────────────────────────────────────────────

  Map<String, String> _crearFilaVacia() {
    return <String, String>{
      for (final ClaseCampoAbm oCampo in widget.listCamposDetalle)
        oCampo.sClave: oCampo.sValorDefecto ?? '',
    };
  }

  /// Regla UI/UX: la fila nueva solo se agrega si la última fila de la grilla tiene escrito un número de cuenta en la columna Cuenta N° (si está vacía, el botón
  /// "Agregar fila" queda deshabilitado). Sin filas (se borraron todas) se puede agregar la primera.
  bool _getPuedeAgregarFila() {
    if (listDetalles.isEmpty) return true;
    return (listDetalles.last[ClaseGrillaDetalles.sClaveCuenta] ?? '').trim().isNotEmpty;
  }

  void agregarFila() {
    if (!_getPuedeAgregarFila()) return;
    setState(() {
      listDetalles.add(_crearFilaVacia());
      listControles.add(_crearControles(listDetalles.last));
    });
  }

  void borrarFila(int iFila) {
    setState(() {
      for (final TextEditingController oCtrl in listControles[iFila].values) {
        oCtrl.dispose();
      }
      listControles.removeAt(iFila);
      listDetalles.removeAt(iFila);
    });
  }

  void subirFila(int iFila) {
    if (iFila <= 0) return;
    setState(() {
      listDetalles.insert(iFila - 1, listDetalles.removeAt(iFila));
      listControles.insert(iFila - 1, listControles.removeAt(iFila));
    });
  }

  void bajarFila(int iFila) {
    if (iFila >= listDetalles.length - 1) return;
    setState(() {
      listDetalles.insert(iFila + 1, listDetalles.removeAt(iFila));
      listControles.insert(iFila + 1, listControles.removeAt(iFila));
    });
  }

  /// Clave de la columna opuesta en la fila: Debe → Haber y Haber → Debe (null si la clave no es ninguna de las dos).
  String? _getClaveOpuesta(String sClave) {
    if (sClave == widget.sClaveDebe)  return widget.sClaveHaber;
    if (sClave == widget.sClaveHaber) return widget.sClaveDebe;
    return null;
  }

  void _alCambiarFila(int iFila, String sClave, String sValor) {
    String sSalida = sValor;
    for (final ClaseCampoAbm oCampo in widget.listCamposDetalle) {
      if (oCampo.sClave == sClave && oCampo.bMayusculas) {
        sSalida = sValor.toUpperCase();
        final TextEditingController? oCtrl = listControles[iFila][sClave];
        if (oCtrl != null && oCtrl.text != sSalida) {
          oCtrl.value = TextEditingValue(
            text      : sSalida,
            selection : TextSelection.collapsed(offset: sSalida.length),
          );
        }
        break;
      }
    }
    setState(() {
      listDetalles[iFila][sClave] = sSalida;
      // Regla: el Debe y el Haber son excluyentes en la misma fila. Al escribir un importe (distinto de cero) en una columna se borra el de la otra.
      final String? sClaveOpuesta = _getClaveOpuesta(sClave);
      if (sClaveOpuesta != null && (funcParsearNumero(sSalida) ?? 0) != 0) {
        listDetalles[iFila][sClaveOpuesta] = '';
      }
      final Map<String, String>? mapActualizaciones =
          widget.funcActualizarFila?.call(listDetalles[iFila]);
      if (mapActualizaciones != null) listDetalles[iFila].addAll(mapActualizaciones);
      // Regla: las celdas muestran siempre el valor de la fila; si el valor cambió desde afuera (ej: resolución de la cuenta), el control se sincroniza. Mientras el usuario
      // escribe, el texto del control ya coincide con el de la fila y no se toca (no se mueve el cursor).
      _sincronizarControles(iFila, listDetalles[iFila]);
    });
  }

  // ── Selección y auto-cálculos de la cabecera ─────────────────────────────

  void seleccionar(int iIndice) {
    final Map<String, dynamic> oRegistro = widget.listRegistros[iIndice];
    setState(() {
      iRegistro    = iIndice;
      mapValores   = _desdeRegistro(oRegistro);
      _reemplazarDetalles(_desdeDetalles(oRegistro));
      bModoEdicion = false;
    });
  }

  /// Deja seleccionado el registro recién grabado dentro de la lista que recargó el padre (regla UI/UX: mientras está la ventana de "grabación exitosa" se ve el registro
  /// agregado o modificado, no el primero). Si no se encuentra (ej: la recarga de la lista falló), se cierra la edición sin selección, como antes. Tras un ALTA ese índice
  /// queda como iRegistroAnterior: agregar() (regla 34 de 00_03_01_ABMs) vacía el formulario para el registro siguiente y Cancelar vuelve a este.
  void _seleccionarGrabado(Map<String, dynamic> mapGrabar, Set<String> setPksAntes) {
    final int iIndice = ClaseRegistroGrabado.indiceGrabado(widget.listRegistros, mapGrabar, setPksAntes);
    iRegistroAnterior = -1;
    bModoEdicion      = false;
    iRegistro         = iIndice;
    if (iIndice >= 0) {
      final Map<String, dynamic> oRegistro = widget.listRegistros[iIndice];
      mapValores = _desdeRegistro(oRegistro);
      _reemplazarDetalles(_desdeDetalles(oRegistro));
    } else {
      mapValores = <String, String>{};
      _reemplazarDetalles(<Map<String, String>>[]);
    }
  }

  Map<String, String> _desdeRegistro(Map<String, dynamic> oRegistro) {
    final Map<String, String> mapCargado = <String, String>{
      for (final ClaseCampoAbm oCampo in widget.listCamposCabecera) ...<String, String>{
        oCampo.sClave: (oRegistro[oCampo.sClave] ?? '').toString(),
        if (oCampo.sClaveEtiqueta != null) oCampo.sClaveEtiqueta!: (oRegistro[oCampo.sClaveEtiqueta] ?? '').toString(),
      },
    };
    // Auto-cálculos de la cabecera también al cargar un registro (ej: la etiqueta de la sucursal cuando el registro solo trae su identificador).
    final Map<String, String>? mapActualizaciones = widget.funcActualizarCampos?.call(mapCargado);
    if (mapActualizaciones != null) mapCargado.addAll(mapActualizaciones);
    return mapCargado;
  }

  List<Map<String, String>> _desdeDetalles(Map<String, dynamic> oRegistro) {
    final dynamic oValor =
        oRegistro[ClaseFormularioCabeceraDetalle.sClaveDetalles];
    if (oValor is! List) return <Map<String, String>>[];
    return <Map<String, String>>[
      for (final dynamic oFila in oValor)
        <String, String>{
          for (final ClaseCampoAbm oCampo in widget.listCamposDetalle)
            oCampo.sClave: ((oFila as Map)[oCampo.sClave] ?? '').toString(),
        },
    ];
  }

  void _alCambiarCampo(String sClave, String sValor) {
    setState(() {
      mapValores[sClave] = sValor;
      final Map<String, String>? mapActualizaciones =
          (widget.funcActualizarCamposConClave != null) ? widget.funcActualizarCamposConClave!.call(sClave, mapValores) : widget.funcActualizarCampos?.call(mapValores);
      if (mapActualizaciones != null) mapValores.addAll(mapActualizaciones);
    });
    // Detalle automático (regla 36 de 00_03_01_ABMs): la grilla sigue a la cabecera.
    unawaited(_actualizarDetalleAutomatico());
  }

  bool _getHabilitado(ClaseCampoAbm oCampo) {
    return bModoEdicion
        && !oCampo.bSiempreDeshabilitado
        && !oCampo.bSoloLecturaPorRol
        && (oCampo.funcActualizarEstado?.call(mapValores) ?? true);
  }

  /// Clic en la ficha de una pestaña (regla 32 de 00_03_01_ABMs): el padre puede devolver campos a cambiar en la cabecera (ej: el comentario por defecto de Compras). Los campos
  /// se aplican igual que al escribir en un campo (mapValores + funcActualizarCampos); la pestaña y el foco los maneja ClaseFormularioCampos (regla 30).
  void _alTocarPestana(String sGrupo) {
    final Map<String, String>? mapCambios = widget.funcAlTocarPestana?.call(sGrupo, mapValores, bModoEdicion);
    if (mapCambios == null || mapCambios.isEmpty) return;
    setState(() {
      mapValores.addAll(mapCambios);
      final Map<String, String>? mapActualizaciones = widget.funcActualizarCampos?.call(mapValores);
      if (mapActualizaciones != null) mapValores.addAll(mapActualizaciones);
    });
    // Detalle automático (regla 36 de 00_03_01_ABMs): la grilla sigue a la cabecera.
    unawaited(_actualizarDetalleAutomatico());
  }

  // ── Botonera ─────────────────────────────────────────────────────────────

  /// true si el botón Agregar está habilitado en modo consulta (la MISMA condición de _getBotonesHabilitados): las tablas de un solo registro no ofrecen Agregar cuando ya
  /// tienen su registro. Lo usa grabar() para dejar el formulario listo para el registro siguiente (regla 34 de 00_03_01_ABMs).
  bool _getPuedeSeguirAgregando() => !(widget.bTablaUnSoloRegistro && widget.listRegistros.isNotEmpty);

  /// true si el registro seleccionado está bloqueado para Modificar y Borrar (funcRegistroBloqueado; en Asientos, el asiento de una compra).
  bool _getRegistroBloqueado() {
    if (iRegistro < 0 || iRegistro >= widget.listRegistros.length) return false;
    return widget.funcRegistroBloqueado?.call(widget.listRegistros[iRegistro]) ?? false;
  }

  Set<EnumBotonAbm> _getBotonesHabilitados() {
    return <EnumBotonAbm>{
      if (!bModoEdicion
          && !(widget.bTablaUnSoloRegistro && widget.listRegistros.isNotEmpty))
        EnumBotonAbm.agregar,
      if (iRegistro >= 0 && !bModoEdicion && !_getRegistroBloqueado()) ...<EnumBotonAbm>[
        EnumBotonAbm.modificar,
        EnumBotonAbm.borrar,
      ],
      if (widget.bPermitirEncontrar && !widget.bTablaUnSoloRegistro && !bModoEdicion)
        EnumBotonAbm.encontrar,
      if (bModoEdicion) ...<EnumBotonAbm>[
        EnumBotonAbm.grabar,
        EnumBotonAbm.cancelar,
      ],
      if (!bModoEdicion) EnumBotonAbm.fin,
    };
  }

  void _alClicarBoton(EnumBotonAbm oBoton) {
    switch (oBoton) {
      case EnumBotonAbm.agregar:   agregar();
      case EnumBotonAbm.borrar:    borrar();
      case EnumBotonAbm.cancelar:  cancelar();
      // El botón Copiar solo existe en los formularios de ClaseFormularioAbm que lo declaran (Plan de Cuentas y Cuentas Asignadas): en una pantalla con cabecera y detalle
      // no se muestra (no está en _getBotonesHabilitados ni en la botonera), así que no hay nada que hacer.
      case EnumBotonAbm.copiar:    break;
      case EnumBotonAbm.encontrar: encontrar();
      case EnumBotonAbm.fin:       Navigator.of(context).pop();
      case EnumBotonAbm.grabar:    grabar();
      case EnumBotonAbm.modificar: modificar();
    }
  }

  // ── Ventanas de mensajes ─────────────────────────────────────────────────

  Future<void> _mostrarError(String sTexto) async {
    if (!mounted) return;
    await funcMostrarError(
      context,
      getIdioma(),
      ClaseIdiomas.getTexto('aplicacion', getIdioma()),
      sTexto,
    );
  }

  Future<void> _mostrarInformacion(
    String sTexto, {
    int iSegundosAutoCierre = 0,
  }) async {
    if (!mounted) return;
    await funcMostrarInformacion(
      context,
      getIdioma(),
      ClaseIdiomas.getTexto('aplicacion', getIdioma()),
      sTexto,
      iSegundosAutoCierre : iSegundosAutoCierre,
    );
  }

  // ── Construcción de la interfaz ──────────────────────────────────────────

  @override
  Widget build(BuildContext oContexto) {
    final List<ClaseCampoAbm> listCabecera = (widget.sClaveCampoAlPie == null)
        ? widget.listCamposCabecera
        : widget.listCamposCabecera
            .where((ClaseCampoAbm oCampo) => oCampo.sClave != widget.sClaveCampoAlPie)
            .toList();

    // Regla UI/UX: sin pestañas la cabecera se ajusta a su contenido y la
    // grilla queda justo debajo del último campo; con pestañas la cabecera
    // necesita altura propia y se mantiene la proporción 2:3.
    final bool bConPestanas = widget.listCamposCabecera
        .any((ClaseCampoAbm oCampo) => oCampo.sGrupo != null);
    final Widget oGrilla = ClaseGrillaDetalles(
      bModoEdicion      : bModoEdicion,
      bPuedeAgregarFila : _getPuedeAgregarFila(),
      funcAgregarFila   : agregarFila,
      funcAlCambiarFila : _alCambiarFila,
      funcBorrarFila    : borrarFila,
      funcBajarFila     : bajarFila,
      funcSubirFila     : subirFila,
      listCamposDetalle : widget.listCamposDetalle,
      listControles     : listControles,
      listDetalles      : listDetalles,
      mapValores        : mapValores,
      oPie              : _construirCampoAlPie(oContexto),
      sClaveDebe        : widget.sClaveDebe,
      sClaveHaber       : widget.sClaveHaber,
      sFormatoNumeros   : widget.oPreferencias.getFormatoNumeros(),
      sIdioma           : getIdioma(),
    );
    final Widget oCabecera = ClaseFormularioCampos(
      key                        : _oLlaveFormulario,       // ← CAMBIO item 14
      funcAlCambiarCampo         : _alCambiarCampo,
      // Los campos asistidos de la cabecera (ej: Sucursal de Asientos) reciben la clave además del valor: la búsqueda asistida y la X escriben la clave del campo y la de su
      // etiqueta (sucursal → sucursalEtiqueta), igual que en ClaseFormularioAbm.
      funcAlCambiarCampoConClave : _alCambiarCampo,
      funcAlPerderFoco           : widget.funcAlPerderFoco,
      funcAlTocarPestana         : _alTocarPestana,
      funcEsHabilitado           : _getHabilitado,
      // Regla UI/UX (Compras): la grilla de detalles se muestra dentro de su
      // pestaña, debajo de los campos del grupo.
      funcExtraGrupo             : (widget.sGrupoConDetalles == null)
          ? null
          : (String sGrupo) => (sGrupo == widget.sGrupoConDetalles)
              ? oGrilla
              : null,
      listCampos                 : listCabecera,
      mapValores                 : mapValores,
      sIdioma                    : getIdioma(),
    );

    return ClaseAndamiajeAbm(
      bModoEdicion    : bModoEdicion,
      funcAlClicar    : _alClicarBoton,
      funcSeleccionar : seleccionar,
      iRegistro       : iRegistro,
      listCampos      : widget.listCamposCabecera,
      listRegistros   : widget.listRegistros,
      oFocoGrilla     : _oFocoGrilla,
      // Regla UI/UX: con sGrupoConDetalles la grilla de detalles vive dentro
      // de su pestaña (ej: Compras, pestaña Detalles); sin él, la grilla
      // queda al pie del formulario (ej: Asientos).
      oFormulario: (widget.sGrupoConDetalles != null)
          ? oCabecera
          : Column(
              crossAxisAlignment : CrossAxisAlignment.stretch,
              children: <Widget>[
                if (bConPestanas)
                  Expanded(
                    flex  : 2,
                    child : oCabecera,
                  )
                else
                  oCabecera,
                const Divider(height: ClaseGenEspacios.dEspacio01),
                Expanded(
                  flex  : 3,
                  child : oGrilla,
                ),
              ],
            ),
      setHabilitados : _getBotonesHabilitados(),
      sIdioma        : getIdioma(),
      sTitulo        : widget.sTitulo,
    );
  }

  /// Campo de la cabecera que se muestra al pie, debajo de la fila de totales
  /// (spec 02_02, 02_03 y 02_04: el campo Comentarios).
  /// Regla UI/UX: la etiqueta queda arriba, en la misma fila que el contador
  /// de caracteres, y el campo ocupa el ancho de la grilla.
  Widget _construirCampoAlPie(BuildContext oContexto) {
    for (final ClaseCampoAbm oCampo in widget.listCamposCabecera) {
      if (oCampo.sClave != widget.sClaveCampoAlPie) continue;
      return Padding(
        padding : const EdgeInsets.symmetric(
          horizontal : ClaseGenEspacios.dEspacio08,
          vertical   : ClaseGenEspacios.dEspacio04,
        ),
        child : ClaseCampoFormulario(
          bEtiquetaArriba : true,
          bHabilitado   : _getHabilitado(oCampo),
          funcAlCambiar : (String sValor) => _alCambiarCampo(oCampo.sClave, sValor),
          mapValores    : mapValores,
          oCampo        : oCampo,
          sIdioma       : getIdioma(),
          sValor        : mapValores[oCampo.sClave] ?? '',
        ),
      );
    }
    return const SizedBox.shrink();
  }

}

