import 'dart:async';

import 'package:flutter/material.dart';

import '../idiomas/idiomas.dart';
import '../modelos/campo_abm.dart';
import '../preferencias/preferencias.dart';
import '../utilitarios/formatos.dart';
import 'abm_comun.dart';
import 'registro_grabado.dart';
import 'ventana_mensaje.dart';


/// Formulario ABM genérico para tablas de múltiples registros.
///
/// Cabecera con los botones ABM, formulario a la derecha (con pestañas si los campos tienen grupo) y grilla de registros a la izquierda. La estructura compartida vive en
/// abm_comun.dart.
///
/// Los valores de los registros y del formulario son internos (códigos): la traducción se hace al mostrar. Con listValores se guardan los códigos de listOpciones; con sValorDefecto
/// se inicializan los campos al agregar; con bCompletarCeros el valor se completa a la izquierda al grabar.
class ClaseFormularioAbm extends StatefulWidget {

  const ClaseFormularioAbm({
    super.key,
    this.bPermitirEncontrar   = true,
    this.bTablaUnSoloRegistro = false,
    this.funcActualizarCampos,
    this.funcAlPerderFoco,
    this.funcBorrar,
    this.funcCopiar,
    this.funcEtiquetaGrupo,
    this.funcGrabar,
    this.funcSiguienteFoco,
    this.funcValidarRegistro,
    this.sFocoInicial,
    required this.listCampos,
    required this.listRegistros,
    required this.oPreferencias,
    required this.sTitulo,
  });

  /// false deshabilita el botón Encontrar (ej: la tabla Empresa).
  final bool bPermitirEncontrar;

  /// true si la tabla admite un solo registro (ej: la tabla Empresa).
  final bool bTablaUnSoloRegistro;

  /// Auto-cálculos: recibe los valores internos y devuelve los campos a actualizar (o null si no hay cambios).
  final Map<String, String>? Function(Map<String, String> mapValores)? funcActualizarCampos;

  /// Transformación del valor al salir del campo (devuelve el valor nuevo o null si no cambia). Recibe la clave del campo, el valor actual y los valores internos del formulario.
  /// Ejemplo: completar el RUC al salir del campo de la identificación.
  final String? Function(String sClave, String sValor, Map<String, String> mapValores)? funcAlPerderFoco;

  /// Etiqueta personalizada de cada pestaña de grupo (opcional). Recibe la clave del grupo; si no se provee, se usa el texto traducido de la clave.
  final String Function(String sClaveGrupo)? funcEtiquetaGrupo;

  /// Validación cruzada del registro completo (o null si es válido). Devuelve FutureOr porque las pantallas que consultan la Base de Datos deben llamar a ClaseCanValidar (async).
  final FutureOr<String?> Function(Map<String, dynamic> oRegistro)? funcValidarRegistro;

  /// Al perder el foco de un campo, devuelve la clave del campo al que hay que mover el foco (o null si no hay que moverlo). Recibe la clave del campo que perdió el foco y los valores actuales del formulario.
  final String? Function(String sClave, Map<String, String> mapValores)? funcSiguienteFoco;

  /// Callback de grabación al backend. Recibe el registro (map de strings). Devuelve null si OK, string si falló. Si es null, el form graba solo en listRegistros (modo sin persistencia).
  final Future<String?> Function(Map<String, dynamic> oRegistro)? funcGrabar;

  /// Callback de borrado al backend. Recibe el registro a borrar. Devuelve null si OK, string si falló. Si es null, borra solo de listRegistros.
  final Future<String?> Function(Map<String, dynamic> oRegistro)? funcBorrar;

  /// Acción del botón Copiar (opcional): copia los datos de un ejercicio y una sucursal a otro. Si es null el botón no se muestra (y con él la botonera no cambia). La pantalla
  /// abre el diálogo de la copia (ClaseCopiarComun.funcMostrarCopiar) y recarga su lista al terminar. Solo lo declaran Plan de Cuentas y Cuentas Asignadas.
  final Future<void> Function()? funcCopiar;

  /// Clave del campo que debe recibir el foco al entrar en modo edición (Agregar/Modificar). Si es null, se enfoca el primer campo habilitado según listCampos (comportamiento por defecto).
  final String? sFocoInicial;

  /// Especificación de los campos del formulario.
  final List<ClaseCampoAbm> listCampos;

  /// Registros de la tabla (se modifica al grabar y borrar).
  final List<Map<String, dynamic>> listRegistros;

  final ClasePreferencias oPreferencias;
  final String            sTitulo;

  @override
  State<ClaseFormularioAbm> createState() => ClaseEstadoFormularioAbm();
}

class ClaseEstadoFormularioAbm extends State<ClaseFormularioAbm> {

  bool   bModoEdicion = false;
  int    iRegistro    = -1;

  /// Registro que se estaba viendo antes de hacer clic en Agregar (-1 si ninguno): al cancelar se vuelve a él y se muestra de nuevo.
  int    iRegistroAnterior = -1;

  /// Llave del formulario de campos: para colocar el foco en el primer campo con error al fallar el grabado (item 14).
  final GlobalKey<ClaseEstadoFormularioCampos> _oLlaveFormulario =
      GlobalKey<ClaseEstadoFormularioCampos>();

  /// Nodo de foco de la grilla lateral: al cancelar la edición, el foco vuelve a la grilla.
  final FocusNode _oFocoGrilla = FocusNode();

  Map<String, String> mapValores = <String, String>{};

  /// Registro enviado al backend mientras la grabación está en curso: evita que didUpdateWidget re-seleccione el primer registro cuando el padre recarga la lista
  /// (el registro grabado lo selecciona grabar() al volver del backend).
  Map<String, dynamic>? _oGrabadoPendiente;

  @override
  void initState() {
    super.initState();
    if (widget.listRegistros.isNotEmpty) {
      iRegistro  = 0;
      mapValores = _desdeRegistro(widget.listRegistros[0]);
    }
  }

  @override
  void didUpdateWidget(covariant ClaseFormularioAbm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!bModoEdicion && !identical(widget.listRegistros, oldWidget.listRegistros)) {
      if (_oGrabadoPendiente != null) return;         // lo resuelve grabar() al volver del backend
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          if (widget.listRegistros.isEmpty) { iRegistro = -1; mapValores = <String, String>{}; }
          else { iRegistro = 0; mapValores = _desdeRegistro(widget.listRegistros[0]); }
        });
      });
    }
  }

  @override
  void dispose() {
    _oFocoGrilla.dispose();
    super.dispose();
  }

  String getIdioma() => widget.oPreferencias.getIdioma();

  // ── Acciones del formulario ──────────────────────────────────────────────

  void agregar() {
    setState(() {
      mapValores = <String, String>{
        for (final ClaseCampoAbm oCampo in widget.listCampos) ...<String, String>{
          oCampo.sClave: oCampo.sValorDefecto ?? '',
          if (oCampo.sClaveEtiqueta != null) oCampo.sClaveEtiqueta!: '',
        },
      };
      // Aplicar auto-cálculos iniciales (resolver etiquetas derivadas de sValorDefecto, ej: sucursal).
      final Map<String, String>? mapActualizaciones = widget.funcActualizarCampos?.call(mapValores);
      if (mapActualizaciones != null) mapValores.addAll(mapActualizaciones);
      iRegistroAnterior = iRegistro;                    // para Cancelar
      iRegistro    = -1;
      bModoEdicion = true;
    });
    _pedirFocoAlEditar();
  }

  void modificar() {
    if (iRegistro < 0) return;
    setState(() {
      iRegistroAnterior = iRegistro;                    // para Cancelar
      mapValores   = _desdeRegistro(widget.listRegistros[iRegistro]);
      bModoEdicion = true;
    });
    _pedirFocoAlEditar();
  }

  /// Foco al entrar en edición (regla 25 de 00_03_02_ABMs): el campo sFocoInicial de la pantalla o, por defecto, el primer campo habilitado (los ocultos y los deshabilitados no
  /// cuentan; si vive en una pestaña, se muestra esa pestaña). Se pide después del cuadro que dibuja el formulario en modo edición.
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

    // Si el padre recargó la lista desde el backend, la fila ya no está: no se quita también acá (se quitaría una fila de más).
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
      iRegistro    = -1;
      iRegistroAnterior = -1;
      bModoEdicion = false;
    });

    await _mostrarInformacion(ClaseIdiomas.getTexto('mensajeBorrado', getIdioma()));

  }

  void cancelar() {
    setState(() {
      // Si se estaba agregando, volver al registro que se estaba viendo.
      if (iRegistro < 0 && iRegistroAnterior >= 0) {
        iRegistro = iRegistroAnterior;
      }
      mapValores = (iRegistro >= 0)
          ? _desdeRegistro(widget.listRegistros[iRegistro])
          : <String, String>{};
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

    // 0) Ceros a la izquierda ANTES de validar (regla de la subcuenta:
    //    '1' → '00001' y recién entonces se valida como de 5 dígitos).
    //    También los campos con máscara de varios grupos (ej: '999-999-9999999') completan el último grupo con ceros a la izquierda ('001-002-3' → '001-002-0000003').
    for (final ClaseCampoAbm oCampo in widget.listCampos) {
      if (oCampo.bCompletarCeros) {
        mapValores[oCampo.sClave] =
            funcCompletarCeros(mapValores[oCampo.sClave] ?? '', oCampo.iAnchoCaracteres);
      }
      final String sValorCampo = mapValores[oCampo.sClave] ?? '';
      final String sCompletado = funcCompletarMascaraCampoAbm(oCampo, sValorCampo, mapValores);
      if (sCompletado != sValorCampo) mapValores[oCampo.sClave] = sCompletado;
    }

    // 1) Obligatorios, longitud máxima (regla 14) y validación por campo.
    for (final ClaseCampoAbm oCampo in widget.listCampos) {
      final String? sError =
          funcValidarCampoAbm(oCampo, mapValores[oCampo.sClave] ?? '', sIdioma);
      if (sError != null) {
        await _mostrarError(sError);
        // ← CAMBIO item 14: el foco se coloca en el primer campo con error.
        _oLlaveFormulario.currentState?.enfocarCampo(oCampo.sClave);
        return;
      }
    }

    // 2) Validación cruzada del registro (puede ser async: validaciones con BD).
    final String? sError = await widget.funcValidarRegistro
        ?.call(Map<String, dynamic>.from(mapValores));
    if (sError != null) {
      await _mostrarError(sError);
      return;
    }

    // 3) Grabación contra el backend (si funcGrabar está definido). Si falla, error y NO tocar el estado local.
    // Inyecta la PK compuesta (_pk_servidor, _pk_identificador) del registro actual si existe en listRegistros. Formularios multi-registro (SUCURSALES) la necesitan;
    // el resto la ignora.
    if (widget.funcGrabar != null) {
      final Map<String, dynamic> mapGrabar = Map<String, dynamic>.from(mapValores);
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
      // El padre pudo recargar la lista: se espera el fin del cuadro para ver la lista nueva y se deja seleccionado el registro que se grabó (regla UI/UX).
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      setState(() => _seleccionarGrabado(mapGrabar, setPksAntes));
      _oGrabadoPendiente = null;
    } else {
      // Sin backend: agregar localmente (modo prueba).
      setState(() {
        if (iRegistro < 0) { widget.listRegistros.add(Map<String, dynamic>.from(mapValores)); iRegistro = widget.listRegistros.length - 1; }
        else { widget.listRegistros[iRegistro] = Map<String, dynamic>.from(mapValores); }
        iRegistroAnterior = -1; bModoEdicion = false;
      });
    }
    // Regla UI/UX: la ventana de "grabación exitosa" se cierra sola a los 3 segundos si el usuario no la cierra antes.
    await _mostrarInformacion(ClaseIdiomas.getTexto('grabacionExitosa', sIdioma), iSegundosAutoCierre : 3);

    // Regla 34 de 00_03_01_ABMs: tras un ALTA exitosa el formulario queda EXACTAMENTE como si el usuario hubiera hecho clic en Agregar (campos vacíos con sus valores por
    // defecto y habilitados, Agregar/Borrar/Modificar/Encontrar/Fin deshabilitados, Grabar y Cancelar habilitados y el foco en sFocoInicial o en el primer campo habilitado),
    // así carga el registro siguiente sin volver a tocar el botón; el modo edición se abandona solo con Cancelar, que vuelve a mostrar el registro recién grabado
    // (iRegistroAnterior). En las tablas de un solo registro (Empresa, Configuración) el botón Agregar ya está deshabilitado (bTablaUnSoloRegistro) y no se hace nada.
    if (mounted && bAlta && _getPuedeSeguirAgregando()) agregar();

  }

  Future<void> encontrar() async {
    final String sIdioma = getIdioma();
    final String? sTexto =
        await funcMostrarEncontrar(context, sIdioma, widget.listCampos.first);
    if (sTexto == null) return;
    final String sBusqueda = sTexto.toLowerCase();
    for (int i = 0; i < widget.listRegistros.length; i++) {
      if ((widget.listRegistros[i][widget.listCampos.first.sClave] ?? '')
          .toString().toLowerCase().contains(sBusqueda)) {
        seleccionar(i);
        return;
      }
    }
    await _mostrarInformacion(ClaseIdiomas.getTexto('abmNoEncontrado', sIdioma));
  }

  // ── Selección y auto-cálculos ────────────────────────────────────────────

  void seleccionar(int iIndice) {
    setState(() {
      iRegistro    = iIndice;
      mapValores   = _desdeRegistro(widget.listRegistros[iIndice]);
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
    mapValores        = (iIndice >= 0)
        ? _desdeRegistro(widget.listRegistros[iIndice])
        : <String, String>{};
  }

  Map<String, String> _desdeRegistro(Map<String, dynamic> oRegistro) {
    return <String, String>{
      for (final ClaseCampoAbm oCampo in widget.listCampos) ...<String, String>{
        oCampo.sClave: (oRegistro[oCampo.sClave] ?? '').toString(),
        if (oCampo.sClaveEtiqueta != null) oCampo.sClaveEtiqueta!: (oRegistro[oCampo.sClaveEtiqueta] ?? '').toString(),
      },
    };
  }

  void _alCambiarCampo(String sClave, String sValor) {
    setState(() {
      mapValores[sClave] = sValor;
      final Map<String, String>? mapActualizaciones =
          widget.funcActualizarCampos?.call(mapValores);
      if (mapActualizaciones != null) mapValores.addAll(mapActualizaciones);
    });
  }

  /// Al perder foco un campo, si el form define funcSiguienteFoco, mueve el foco al campo indicado.
  void _alPerderFocoCampo(String sClave) {
    final String? sSiguiente = widget.funcSiguienteFoco?.call(sClave, mapValores);
    if (sSiguiente == null) return;
    _oLlaveFormulario.currentState?.enfocarCampo(sSiguiente);
  }

  bool _getHabilitado(ClaseCampoAbm oCampo) {
    return bModoEdicion
        && !oCampo.bSiempreDeshabilitado
        && !oCampo.bSoloLecturaPorRol
        && (oCampo.funcActualizarEstado?.call(mapValores) ?? true);
  }

  // ── Botonera ─────────────────────────────────────────────────────────────

  /// true si el botón Agregar está habilitado en modo consulta (la MISMA condición de _getBotonesHabilitados): las tablas de un solo registro (Empresa, Configuración) no
  /// ofrecen Agregar cuando ya tienen su registro. Lo usa grabar() para dejar el formulario listo para el registro siguiente (regla 34 de 00_03_01_ABMs).
  bool _getPuedeSeguirAgregando() => !(widget.bTablaUnSoloRegistro && widget.listRegistros.isNotEmpty);

  Set<EnumBotonAbm> _getBotonesHabilitados() {
    return <EnumBotonAbm>{
      // El botón Copiar solo existe en los formularios que lo declaran (funcCopiar) y solo en modo consulta: mientras el formulario está en edición no se copia (regla 40 de
      // 00_03_01_ABMs: todo control con el que no se pueda ingresar ni seleccionar un dato queda deshabilitado).
      if (!bModoEdicion && widget.funcCopiar != null) EnumBotonAbm.copiar,
      if (!bModoEdicion
          && !(widget.bTablaUnSoloRegistro && widget.listRegistros.isNotEmpty))
        EnumBotonAbm.agregar,
      if (iRegistro >= 0 && !bModoEdicion) ...<EnumBotonAbm>[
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
      case EnumBotonAbm.copiar:    widget.funcCopiar?.call();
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

    return ClaseAndamiajeAbm(
      bConCopiar      : widget.funcCopiar != null,
      bModoEdicion    : bModoEdicion,
      funcAlClicar    : _alClicarBoton,
      funcSeleccionar : seleccionar,
      iRegistro       : iRegistro,
      listCampos      : widget.listCampos,
      listRegistros   : widget.listRegistros,
      oFocoGrilla     : _oFocoGrilla,
      oFormulario     : ClaseFormularioCampos (
        key                         : _oLlaveFormulario,
        funcAlCambiarCampo          : _alCambiarCampo,
        funcAlCambiarCampoConClave  : _alCambiarCampo,
        funcAlPerderFoco            : widget.funcAlPerderFoco,
        funcAlPerderFocoCampo       : _alPerderFocoCampo,
        funcEsHabilitado            : _getHabilitado,
        funcEtiquetaGrupo           : widget.funcEtiquetaGrupo,
        listCampos                  : widget.listCampos,
        mapValores                  : mapValores,
        sIdioma                     : getIdioma(),
      ),
      setHabilitados : _getBotonesHabilitados(),
      sIdioma        : getIdioma(),
      sTitulo        : widget.sTitulo,
    );
  }

}
