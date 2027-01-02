import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../idiomas/idiomas.dart';
import '../modelos/campo_abm.dart';
import '../temas/estilos_textos.dart';
import '../temas/espacios.dart';
import '../temas/layout.dart';
import '../utilitarios/formatos.dart';
import 'abm_comun.dart';
import 'campo_formulario.dart';
import 'ventana_mensaje.dart';

/// Ventana modal genérica para dar de alta un registro seleccionable (proveedor, cliente, sucursal, timbrado, …) sin salir de la pantalla en la que se está trabajando:
/// muestra los campos de [listCampos] con [ClaseFormularioCampos] y la botonera Grabar / Cancelar. Es el único punto de cambio de las ventanas de formulario reutilizables: no
/// sabe nada de la entidad que se graba (eso lo declara quien llama: los campos, la validación y la grabación). Para el alta rápida desde la búsqueda asistida de un campo se usa
/// [funcMostrarAltaRapidaAsistida], que la envuelve (ej: el Timbrado N° de proveedor de Archivo Compras, ver ClaseCompras._agregarTimbrado).
///
/// Devuelve los valores escritos (un Map con las claves de los campos y, si los tienen, las de sClaveEtiqueta) cuando la grabación salió bien, o null si se canceló con el botón
/// Cancelar, la X o la tecla ESC. La grabación la hace quien llama (funcGrabar): si devuelve un mensaje de error, la ventana queda abierta con los datos escritos.
///
/// Igual que en los formularios ABM: al grabar se completan los ceros a la izquierda y el último grupo de las máscaras de 2+ grupos ANTES de validar, se validan los campos con
/// funcValidarCampoAbm y, si hay funcValidarRegistro, el registro completo; al abrir la ventana el foco va a sFocoInicial o, si no hay, al primer campo habilitado (regla 25 de
/// 00_03_02_ABMs).
Future<Map<String, String>?> funcMostrarVentanaFormulario({
  required BuildContext oContexto,
  required Future<String?> Function(Map<String, dynamic> oRegistro) funcGrabar,
  required List<ClaseCampoAbm> listCampos,
  required String sIdioma,
  required String sTitulo,
  Map<String, String>? Function(Map<String, String> mapValores)? funcActualizarCampos,
  String? Function(String sClave, String sValor, Map<String, String> mapValores)? funcAlPerderFoco,
  Future<String?> Function(Map<String, dynamic> oRegistro)? funcValidarRegistro,
  Map<String, String> mapValoresIniciales = const <String, String>{},
  double dAlto  = ClaseGenLayout.dAltoVentanaFormulario,
  double dAncho = ClaseGenLayout.dAnchoVentanaFormulario,
  IconData? oIcono,
  String? sFocoInicial,
}) {
  return showDialog<Map<String, String>>(
    context            : oContexto,
    barrierDismissible : false,
    builder            : (BuildContext oContextoVentana) => ClaseVentanaFormulario(
      dAlto                : dAlto,
      dAncho               : dAncho,
      funcActualizarCampos : funcActualizarCampos,
      funcAlPerderFoco     : funcAlPerderFoco,
      funcGrabar           : funcGrabar,
      funcValidarRegistro  : funcValidarRegistro,
      listCampos           : listCampos,
      mapValoresIniciales  : mapValoresIniciales,
      oIcono               : oIcono,
      sFocoInicial         : sFocoInicial,
      sIdioma              : sIdioma,
      sTitulo              : sTitulo,
    ),
  );
}

/// Alta rápida genérica de un registro seleccionable (timbrados, proveedores, sucursales, clientes, …) desde la búsqueda asistida de un campo: abre
/// [funcMostrarVentanaFormulario] y devuelve la opción que la búsqueda devuelve como elección ({id, etiqueta}), o null si la ventana se cancela. Es el único punto de cambio del
/// alta rápida: quien llama solo declara los campos, la validación y la grabación, y cómo se arma la opción del registro grabado (funcOpcion).
///
/// Al grabar se corre primero funcRefrescar (ej: recargar la lista que alimenta la búsqueda, así el registro nuevo se ve igual que los que ya estaban) y recién entonces se arma
/// la opción con funcOpcion, que recibe los valores escritos en la ventana y puede devolver null si la pantalla ya no está (en ese caso el alta se descarta).
Future<Map<String, String>?> funcMostrarAltaRapidaAsistida({
  required BuildContext oContexto,
  required Future<String?> Function(Map<String, dynamic> oRegistro) funcGrabar,
  required Future<Map<String, String>?> Function(Map<String, String> mapEscrito) funcOpcion,
  required List<ClaseCampoAbm> listCampos,
  required String sIdioma,
  required String sTitulo,
  Map<String, String>? Function(Map<String, String> mapValores)? funcActualizarCampos,
  String? Function(String sClave, String sValor, Map<String, String> mapValores)? funcAlPerderFoco,
  Future<String?> Function(Map<String, dynamic> oRegistro)? funcValidarRegistro,
  Future<void> Function()? funcRefrescar,
  Map<String, String> mapValoresIniciales = const <String, String>{},
  String? sFocoInicial,
}) async {
  final Map<String, String>? mapEscrito = await funcMostrarVentanaFormulario(
    oContexto           : oContexto,
    funcActualizarCampos : funcActualizarCampos,
    funcAlPerderFoco    : funcAlPerderFoco,
    funcGrabar          : funcGrabar,
    funcValidarRegistro : funcValidarRegistro,
    listCampos          : listCampos,
    mapValoresIniciales : mapValoresIniciales,
    sFocoInicial        : sFocoInicial,
    sIdioma             : sIdioma,
    sTitulo             : sTitulo,
  );
  if (mapEscrito == null) return null;
  await funcRefrescar?.call();
  return funcOpcion.call(mapEscrito);
}

/// Ventana de formulario genérica (ver funcMostrarVentanaFormulario, que es la que la usa para abrirse como diálogo).
class ClaseVentanaFormulario extends StatefulWidget {

  const ClaseVentanaFormulario({
    super.key,
    required this.dAlto,
    required this.dAncho,
    required this.funcGrabar,
    required this.listCampos,
    required this.sIdioma,
    required this.sTitulo,
    this.funcActualizarCampos,
    this.funcAlPerderFoco,
    this.funcValidarRegistro,
    this.mapValoresIniciales = const <String, String>{},
    this.oIcono,
    this.sFocoInicial,
  });

  /// Alto del contenido: el título y la botonera van aparte. Se acorta si la ventana del sistema es más baja (el formulario se desplaza solo).
  final double dAlto;

  /// Ancho del contenido: se acorta si la ventana del sistema es más angosta.
  final double dAncho;

  /// Auto-cálculos de los campos al escribirlos (igual que el funcActualizarCampos de los ABM): devuelve solo las claves que cambian.
  final Map<String, String>? Function(Map<String, String> mapValores)? funcActualizarCampos;

  /// Transformación del valor al salir de un campo (igual que en los ABM, ej: el Ejercicio de 2 dígitos se completa al año de 4 dígitos).
  final String? Function(String sClave, String sValor, Map<String, String> mapValores)? funcAlPerderFoco;

  /// Grabación del registro contra el backend (o donde corresponda): devuelve el mensaje de error o null si salió bien. Es la única función obligatoria del
  /// comportamiento: el formulario lo guarda quien llama, la ventana solo se lo pide y le muestra los errores.
  final Future<String?> Function(Map<String, dynamic> oRegistro) funcGrabar;

  /// Validación cruzada del registro completo (puede consultar la base de datos): devuelve el mensaje de error o null.
  final Future<String?> Function(Map<String, dynamic> oRegistro)? funcValidarRegistro;

  /// Campos del formulario, en el orden en que se muestran (con sGrupo se arman las pestañas; con el mismo iFila comparten fila).
  final List<ClaseCampoAbm> listCampos;

  /// Valores iniciales de los campos (ej: los datos que prellena la pantalla que abre la ventana). Las claves que no estén acá toman el sValorDefecto del campo.
  final Map<String, String> mapValoresIniciales;

  /// Icono del título. null = el de alta (Icons.add_circle_outline).
  final IconData? oIcono;

  /// Campo que se lleva el foco al abrir la ventana. null = el primer campo habilitado.
  final String? sFocoInicial;

  final String sIdioma;

  /// Título de la ventana (ya traducido con ClaseIdiomas.getTexto).
  final String sTitulo;

  @override
  State<ClaseVentanaFormulario> createState() => ClaseEstadoVentanaFormulario();
}

class ClaseEstadoVentanaFormulario extends State<ClaseVentanaFormulario> {

  final GlobalKey<ClaseEstadoFormularioCampos> _oLlaveFormulario = GlobalKey<ClaseEstadoFormularioCampos>();

  late final Map<String, String> mapValores;

  bool bGrabando = false;

  @override
  void initState() {
    super.initState();
    // Valores iniciales + sValorDefecto de cada campo; después los auto-cálculos iniciales (como hace el ABM al entrar en modo Agregar).
    mapValores = <String, String>{...widget.mapValoresIniciales};
    for (final ClaseCampoAbm oCampo in widget.listCampos) {
      mapValores.putIfAbsent(oCampo.sClave, () => oCampo.sValorDefecto ?? '');
    }
    final Map<String, String>? mapActualizaciones = widget.funcActualizarCampos?.call(mapValores);
    if (mapActualizaciones != null) mapValores.addAll(mapActualizaciones);
    WidgetsBinding.instance.addPostFrameCallback((_) => _enfocarInicial());
  }

  /// Foco al abrir la ventana: el campo sFocoInicial si está (y se puede enfocar) o, si no, el primer campo habilitado (los ocultos y los deshabilitados no cuentan).
  void _enfocarInicial() {
    if (!mounted) return;
    final ClaseEstadoFormularioCampos? oFormulario = _oLlaveFormulario.currentState;
    if (oFormulario == null) return;
    final String sClave = widget.sFocoInicial ?? '';
    for (final ClaseCampoAbm oCampo in widget.listCampos) {
      if (oCampo.sClave != sClave) continue;
      if (!oCampo.bOculto && _getHabilitado(oCampo)) {
        oFormulario.enfocarCampo(sClave);
      } else {
        oFormulario.enfocarPrimerCampoHabilitado();
      }
      return;
    }
    oFormulario.enfocarPrimerCampoHabilitado();
  }

  /// Habilitación de un campo (la misma cuenta que la botonera y los campos de los ABM): nunca habilitado si bSiempreDeshabilitado o bSoloLecturaPorRol, y
  /// funcActualizarEstado manda cuando está definida.
  bool _getHabilitado(ClaseCampoAbm oCampo) {
    if (oCampo.bSiempreDeshabilitado) return false;
    if (oCampo.bSoloLecturaPorRol) return false;
    return oCampo.funcActualizarEstado?.call(mapValores) ?? true;
  }

  void _alCambiarCampo(String sClave, String sValor) {
    setState(() {
      mapValores[sClave] = sValor;
      final Map<String, String>? mapActualizaciones = widget.funcActualizarCampos?.call(mapValores);
      if (mapActualizaciones != null) mapValores.addAll(mapActualizaciones);
    });
  }

  Future<void> _mostrarError(String sTexto) async {
    if (!mounted) return;
    await funcMostrarError(context, widget.sIdioma, ClaseIdiomas.getTexto('aplicacion', widget.sIdioma), sTexto);
  }

  /// Grabar: los mismos pasos que ClaseFormularioAbm.grabar (ceros y máscaras, obligatorios y validación por campo, validación cruzada y grabación). Si la grabación
  /// falla, la ventana queda abierta con los datos escritos; si sale bien, se cierra y devuelve los valores a quien la abrió.
  Future<void> _grabar() async {
    if (bGrabando) return;
    final String sIdioma = widget.sIdioma;

    // 0) Ceros a la izquierda y último grupo de las máscaras de 2+ grupos ANTES de validar (igual que los ABM).
    for (final ClaseCampoAbm oCampo in widget.listCampos) {
      if (oCampo.bCompletarCeros) {
        mapValores[oCampo.sClave] = funcCompletarCeros(mapValores[oCampo.sClave] ?? '', oCampo.iAnchoCaracteres);
      }
      final String sValorCampo = mapValores[oCampo.sClave] ?? '';
      final String sCompletado = funcCompletarMascaraCampoAbm(oCampo, sValorCampo, mapValores);
      if (sCompletado != sValorCampo) mapValores[oCampo.sClave] = sCompletado;
    }

    // 1) Obligatorios, longitud máxima y validación de cada campo; el foco va al primer campo con error.
    for (final ClaseCampoAbm oCampo in widget.listCampos) {
      final String? sError = funcValidarCampoAbm(oCampo, mapValores[oCampo.sClave] ?? '', sIdioma);
      if (sError != null) {
        await _mostrarError(sError);
        _oLlaveFormulario.currentState?.enfocarCampo(oCampo.sClave);
        return;
      }
    }

    // 2) Validación cruzada del registro completo.
    final String? sErrorRegistro = await widget.funcValidarRegistro?.call(Map<String, dynamic>.from(mapValores));
    if (sErrorRegistro != null) {
      await _mostrarError(sErrorRegistro);
      return;
    }

    // 3) Grabación. La PK compuesta (_pk_servidor, _pk_identificador) arranca en (1, 0) como en ClaseFormularioAbm: 0 = alta.
    final Map<String, dynamic> mapGrabar = Map<String, dynamic>.from(mapValores);
    mapGrabar['_pk_servidor']      ??= 1;
    mapGrabar['_pk_identificador'] ??= 0;
    setState(() => bGrabando = true);
    // Mientras la ventana espera al backend queda BLOQUEADA (ver build: los campos quedan absorbidos y fuera del recorrido del foco, la botonera deshabilitada con el
    // indicador de progreso en Grabar, la X y la tecla ESC sin efecto y el botón Atrás bloqueado con PopScope). El foco se suelta con la guarda de "el foco lo mueve la
    // aplicación", así el campo que lo deja no valida al salir ni avisa al formulario (regla 27 de 00_03_01_ABMs).
    funcSostenerFocoDeLaAplicacion();
    FocusManager.instance.primaryFocus?.unfocus();
    String? sErrorBackend;
    try {
      sErrorBackend = await widget.funcGrabar(mapGrabar);
    } finally {
      funcSoltarFocoDeLaAplicacion();
      // El estado vuelve a "no grabando" aunque funcGrabar lance una excepción: la ventana no puede quedar trabada con el candado puesto.
      if (mounted) setState(() => bGrabando = false);
    }
    if (!mounted) return;
    if (sErrorBackend != null) {
      await _mostrarError(sErrorBackend);
      if (!mounted) return;
      // La ventana sigue abierta con los datos escritos y vuelve a escuchar el teclado: el foco regresa a su campo inicial (igual que al abrirse la ventana).
      _enfocarInicial();
      return;
    }
    Navigator.of(context).pop(Map<String, String>.from(mapValores));
  }

  @override
  Widget build(BuildContext oContexto) {
    // El contenido nunca supera a la ventana del sistema: si la pantalla es chica, el formulario se acorta y se desplaza solo (en vez de desbordar la ventana).
    final Size oTamanoSistema = MediaQuery.sizeOf(oContexto);
    final double dAncho = math.min(widget.dAncho, oTamanoSistema.width  - ClaseGenLayout.dAnchoReservaVentanaFormulario);
    final double dAlto  = math.min(widget.dAlto,  oTamanoSistema.height - ClaseGenLayout.dAltoReservaVentanaFormulario);
    return funcConstruirEnvoltorioTeclado(
      // Mientras la ventana espera al backend (bGrabando) no se cierra de ninguna manera: ni con ESC, ni con la X, ni con un clic afuera (barrierDismissible en false),
      // ni con el botón Atrás de la plataforma (PopScope).
      oAlEscape  : () {
        if (bGrabando) return;
        Navigator.of(oContexto).pop();
      },
      // El foco no lo toma la ventana sino el campo inicial (ver _enfocarInicial); la tecla ESC sube por la cadena de foco hasta este atajo.
      bTomarFoco : false,
      oVentana   : PopScope(
        canPop: !bGrabando,
        child: AlertDialog(
          title: Row(
            children: <Widget>[
              Icon(widget.oIcono ?? Icons.add_circle_outline, color: Theme.of(oContexto).colorScheme.primary, size: ClaseGenLayout.dTamanoIconoVentana),
              const SizedBox(width: ClaseGenEspacios.dEspacio08),
              Expanded(
                child: Text(widget.sTitulo, style: ClaseGenEstilosTexto.subtituloMediano(oContexto)),
              ),
              IconButton(
                tooltip   : ClaseIdiomas.getTexto('cerrar', widget.sIdioma),
                icon      : const Icon(Icons.close),
                onPressed : bGrabando ? null : () => Navigator.of(oContexto).pop(),
              ),
            ],
          ),
          // Ancho y alto fijos: la ventana no depende del ancho natural de los controles y el formulario se desplaza solo si los campos no caben.
          content: SizedBox(
            width  : dAncho,
            height : dAlto,
            child  : Column(
              children: <Widget>[
                // Mientras la ventana espera al backend (bGrabando) se ve la barra de progreso arriba y los campos quedan BLOQUEADOS: AbsorbPointer se come el clic, el
                // toque y la rueda del ratón y ExcludeFocus los saca del recorrido del teclado (no se puede escribir ni mover el foco mientras se espera).
                if (bGrabando)
                  const Padding(
                    padding : EdgeInsets.only(bottom: ClaseGenEspacios.dEspacio08),
                    child   : LinearProgressIndicator(minHeight: ClaseGenEspacios.dEspacio04),
                  ),
                Expanded(
                  child: ExcludeFocus(
                    excluding : bGrabando,
                    child     : AbsorbPointer(
                      absorbing : bGrabando,
                      child     : ClaseFormularioCampos(
                        key                        : _oLlaveFormulario,
                        funcAlCambiarCampo         : _alCambiarCampo,
                        funcAlCambiarCampoConClave : _alCambiarCampo,
                        funcAlPerderFoco           : widget.funcAlPerderFoco,
                        funcEsHabilitado           : _getHabilitado,
                        listCampos                 : widget.listCampos,
                        mapValores                 : mapValores,
                        sIdioma                    : widget.sIdioma,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Botonera: Grabar primero y Cancelar después (regla 29 de 00_03_01_ABMs: en un formulario con Grabar y Cancelar el botón que queda seleccionado es Grabar). El orden
          // de la lista es el del recorrido del foco (lectura, de izquierda a derecha), así al salir del último campo con TAB o ENTER el foco cae en Grabar (se pinta con
          // colorBotonConFoco) y nunca en Cancelar, y ENTER graba; igual que la botonera ABM (ClaseBotoneraAbm).
          actions: <Widget>[
            // Mientras espera al backend: Grabar queda deshabilitado con su indicador de progreso (bCargando) y Cancelar deshabilitado (bHabilitado), así no se repite la
            // grabación ni se descarta la ventana en medio del pedido.
            funcConstruirBoton(
              oContexto : oContexto,
              sTexto    : ClaseIdiomas.getTexto('abmGrabar', widget.sIdioma),
              oIcono    : Icons.save_outlined,
              oAlClicar : _grabar,
              bCargando : bGrabando,
            ),
            funcConstruirBoton(
              oContexto   : oContexto,
              sTexto      : ClaseIdiomas.getTexto('abmCancelar', widget.sIdioma),
              oIcono      : Icons.cancel_outlined,
              bRelleno    : false,
              bHabilitado : !bGrabando,
              oAlClicar   : () => Navigator.of(oContexto).pop(),
            ),
          ],
        ),
      ),
    );
  }

}
