import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../idiomas/idiomas.dart';
import '../modelos/campo_abm.dart';
import '../modelos/permisos.dart';
import '../modelos/sesion.dart';
import '../temas/espacios.dart';
import '../temas/estilos_textos.dart';
import '../temas/layout.dart';
import '../temas/medidas_campo.dart';
import '../temas/radios.dart';
import '../temas/temas.dart';
import '../utilitarios/formatos.dart';
import '../validaciones/cap_validar.dart';
import '../widgets/campo_formulario.dart';
import '../widgets/icono_expandir_grilla.dart';
import '../widgets/ventana_mensaje.dart';

/// Botones de la botonera ABM.
enum EnumBotonAbm { agregar, borrar, cancelar, copiar, encontrar, fin, grabar, modificar }


/// Valida el valor de un campo: obligatorio, longitud máxima (según
/// iAnchoCaracteres) y la validación específica del campo.
/// La regla vive en ClaseCapValidar.validarCampoAbm; esta función es el puente que usan los formularios ABM.
String? funcValidarCampoAbm(ClaseCampoAbm oCampo, String sValor, String sIdioma) {
  return ClaseCapValidar.validarCampoAbm(oCampo, sValor, sIdioma);
}


/// Prepara el valor de un campo ANTES de validarlo al grabar: si es un campo de texto con una máscara de 2 o más grupos (ej: '999-999-9999999'), completa el último grupo con ceros
/// a la izquierda ('001-002-3' → '001-002-0000003'). Es la misma regla que se aplica al salir del campo (funcCompletarUltimoGrupoMascara, usado en campo_formulario.dart): el número
/// de documento se valida y se graba siempre completo. La máscara efectiva sale de ClaseCampoAbm.getMascara (la dinámica de funcMascara manda sobre sMascara); en el resto de los
/// campos devuelve el valor tal cual.
String funcCompletarMascaraCampoAbm(ClaseCampoAbm oCampo, String sValor, Map<String, String> mapValores) {
  if (oCampo.oTipo != EnumTipoCampoAbm.texto) return sValor;
  final String? sMascara = oCampo.getMascara(mapValores);
  if (sMascara == null) return sValor;
  return funcCompletarUltimoGrupoMascara(sValor, sMascara);
}


/// Diálogo de Encontrar: devuelve el texto buscado (o null si se cancela o
/// queda vacío). La tecla ESC cierra igual que la X; ENTER busca (onSubmitted).
Future<String?> funcMostrarEncontrar(
  BuildContext  oContexto,
  String        sIdioma,
  ClaseCampoAbm oCampo,
) async {
  final TextEditingController oControl = TextEditingController();
  await showDialog<void>(
    context : oContexto,
    builder : (oContextoDialogo) => funcConstruirEnvoltorioTeclado(
      oAlEscape  : () => Navigator.of(oContextoDialogo).pop(),
      bTomarFoco : false,
      oVentana   : AlertDialog(
        title: Row(
          children: <Widget>[
            Expanded(
              child: Text(ClaseIdiomas.getTexto('abmEncontrar', sIdioma),
                  style: ClaseGenEstilosTexto.subtituloMediano(oContextoDialogo)),
            ),
            IconButton(
              tooltip   : ClaseIdiomas.getTexto('cerrar', sIdioma),
              icon      : const Icon(Icons.close),
              onPressed : () => Navigator.of(oContextoDialogo).pop(),
            ),
          ],
        ),
        content: ClaseCampoTextoVentana(
          oControlador : oControl,
          sEtiqueta    : oCampo.sEtiqueta,
          sHint        : oCampo.sHint,
          oAlEnviar    : (String sValor) => Navigator.of(oContextoDialogo).pop(),
        ),
        actions: <Widget>[
          FilledButton.icon(
            onPressed : () => Navigator.of(oContextoDialogo).pop(),
            icon      : const Icon(Icons.search),
            label     : Text(ClaseIdiomas.getTexto('abmBuscar', sIdioma),
                style: ClaseGenEstilosTexto.normalMediano(oContextoDialogo)),
          ),
        ],
      ),
    ),
  );
  final String sTexto = oControl.text.trim();
  // oControl lo libera ClaseCampoTextoVentana cuando la ventana terminó de cerrarse (ver ventana_mensaje.dart).
  return sTexto.isEmpty ? null : sTexto;
}

/// Título de los AppBar: el nombre de la pantalla y, debajo, la Base de
/// Datos conectada y el país (regla: la Base de Datos se muestra en el
/// drawer y en todos los AppBar de la aplicación).
Widget funcConstruirTituloAppBar(BuildContext oContexto, String sIdioma, String sTitulo) {
  return Column(
    crossAxisAlignment : CrossAxisAlignment.start,
    mainAxisAlignment  : MainAxisAlignment.center,
    children: <Widget>[
      Text(sTitulo,
           style: ClaseGenEstilosTexto.tituloMediano(oContexto)
                    .copyWith(fontWeight: FontWeight.w600)),
      Text('${ClaseSesion.getBaseDatos()} · ${ClaseIdiomas.getTexto(ClaseSesion.getClavePais(), sIdioma)}',
           style: ClaseGenEstilosTexto.normalChico(oContexto)),
    ],
  );
}


/// Formulario de campos de cabecera: sin grupo, una sola columna; con grupos, los campos comunes arriba y una pestaña por grupo.
class ClaseFormularioCampos extends StatefulWidget {

  const ClaseFormularioCampos({
    super.key,
    required this.funcAlCambiarCampo,
    this.funcAlCambiarCampoConClave,
    this.funcAlPerderFoco,
    this.funcAlPerderFocoCampo,
    this.funcAlTocarPestana,
    required this.funcEsHabilitado,
    this.funcEtiquetaGrupo,
    this.funcExtraGrupo,
    required this.listCampos,
    required this.mapValores,
    required this.sIdioma,
  });

  final void Function(String sClave, String sValor) funcAlCambiarCampo;

  /// Variante con clave explícita. La usan los campos asistidos para actualizar dos claves a la vez (ID + etiqueta). Si es null, el campo asistido cae al modo simple.
  final void Function(String sClave, String sValor) ? funcAlCambiarCampoConClave;

  /// Transformación del valor al salir del campo (devuelve el valor nuevo o null si no cambia). Recibe la clave del campo, el valor actual y los valores internos del 
  /// formulario.  Se pasa a cada ClaseCampoFormulario.
  final String? Function(String sClave, String sValor, Map<String, String> mapValores)? funcAlPerderFoco;

  /// Notificación de pérdida de foco. Se pasa a cada ClaseCampoFormulario.
  final void Function(String sClave)? funcAlPerderFocoCampo;

  /// Aviso del clic (o toque) en la ficha de una pestaña (regla 32 de 00_03_01_ABMs): recibe la clave del grupo tocado y corre después de mostrar la pestaña y ANTES de mover el
  /// foco a su primer campo habilitado (regla 30), así el campo recibe los valores que el padre cambie en ese aviso. Es el mismo punto único para todas las pantallas con pestañas.
  final void Function(String sGrupo)? funcAlTocarPestana;

  final bool Function(ClaseCampoAbm oCampo)        funcEsHabilitado;

  /// Etiqueta personalizada de cada pestaña de grupo (opcional). Recibe la clave del grupo; si no se provee, se usa el texto traducido de la clave.
  final String Function(String sClaveGrupo)?       funcEtiquetaGrupo;

  /// Contenido extra que se muestra debajo de los campos de un grupo, dentro de su pestaña (ej: la grilla de detalles de Compras, en la pestaña Detalles, debajo de los 
  /// importes). Recibe la clave del grupo y devuelve null si el grupo no tiene contenido extra.
  final Widget? Function(String sGrupo)?           funcExtraGrupo;
  final List<ClaseCampoAbm>                        listCampos;
  final Map<String, String>                        mapValores;
  final String                                     sIdioma;

  @override
  State<ClaseFormularioCampos> createState() => ClaseEstadoFormularioCampos();
}


class ClaseEstadoFormularioCampos extends State<ClaseFormularioCampos>  with SingleTickerProviderStateMixin {

  /// Controlador de las pestañas de los grupos (si los hay).
  late final TabController oControladorPestanas;

  /// Un nodo de foco por campo: lo usa el campo y también el formulario para colocar el foco en el primer campo con error (item 14). La llave es el campo mismo: una clave 
  /// puede repetirse en varios grupos (ej: los importes de solo lectura de la pestaña Detalles de Compras) y cada campo necesita su propio nodo.
  late final Map<ClaseCampoAbm, FocusNode> mapFocos;

  /// Número del último pedido de foco del formulario: los pedidos anteriores se descartan y el foco queda donde pidió el último. Evita que dos pedidos se peleen cuadro a cuadro
  /// (ej: funcSiguienteFoco al salir de un campo y, enseguida, el clic en la ficha de una pestaña).
  int  _iPedidoFoco    = 0;

  /// true mientras el foco se está moviendo por el clic en una ficha de pestaña (ver _alTocarPestana): la guarda de "el foco lo mueve la aplicación" se sostiene hasta que el campo
  /// toma el foco, se agotan los reintentos o el formulario se cierra.
  bool _bFocoPorPestana = false;

  @override
  void initState() {
    super.initState();
    final List<String> listGrupos = _getListGrupos();
    oControladorPestanas = TabController(
      length : listGrupos.isEmpty ? 1 : listGrupos.length,
      vsync  : this,
    );
    mapFocos = <ClaseCampoAbm, FocusNode>{
      for (final ClaseCampoAbm oCampo in widget.listCampos)
        oCampo: FocusNode(),
    };
  }

  @override
  void dispose() {
    _soltarFocoPorPestana();
    oControladorPestanas.dispose();
    for (final FocusNode oFoco in mapFocos.values) {
      oFoco.dispose();
    }
    super.dispose();
  }

  /// Coloca el foco del teclado en el campo indicado (item 14: primer campo con error al grabar, o el que indique funcSiguienteFoco). Si el campo está en una pestaña, primero la
  /// muestra y luego pide el foco.
  void enfocarCampo(String sClave) {
    for (final ClaseCampoAbm oCampo in widget.listCampos) {
      if (oCampo.sClave != sClave) continue;
      _enfocarEnCampo(oCampo);
      return;
    }
  }

  /// Coloca el foco en el primer campo habilitado del formulario (regla 25 de 00_03_02_ABMs: al entrar en edición el foco va al primer campo habilitado; los ocultos y los
  /// deshabilitados no cuentan). Es el ÚNICO punto de cambio de esa regla: lo usan todos los formularios (ClaseFormularioAbm y ClaseFormularioCabeceraDetalle). Si el campo vive en
  /// una pestaña, la muestra primero. Devuelve false si no hay ningún campo habilitado.
  bool enfocarPrimerCampoHabilitado() {
    final ClaseCampoAbm? oCampo = _getPrimerCampoHabilitado(widget.listCampos);
    if (oCampo == null) return false;
    _enfocarEnCampo(oCampo);
    return true;
  }

  /// Primer campo que el usuario puede escribir de la lista indicada: ni oculto ni deshabilitado (regla 25 de 00_03_02_ABMs). Único punto de cambio de "qué campo cuenta" para el
  /// foco: lo usan enfocarPrimerCampoHabilitado y el clic en una ficha de pestaña (_alTocarPestana).
  ClaseCampoAbm? _getPrimerCampoHabilitado(Iterable<ClaseCampoAbm> listCampos) {
    for (final ClaseCampoAbm oCampo in listCampos) {
      if (oCampo.bOculto || !widget.funcEsHabilitado(oCampo)) continue;
      return oCampo;
    }
    return null;
  }

  /// Clic (o toque) en la ficha de una pestaña (regla 30 de 00_03_01_ABMs): se muestra la pestaña y el foco pasa al primer campo habilitado de esa pestaña, en el orden de lectura
  /// (el orden de widget.listCampos). Si la pestaña no tiene ningún campo habilitado (sólo lectura, campos deshabilitados u ocultos) el foco no se mueve. El movimiento es por acción
  /// de la aplicación (funcSostenerFocoDeLaAplicacion): el campo que se deja no valida al salir ni avisa al formulario; si no, un campo con error en la pestaña que se abandona
  /// abriría la ventana de error y en Asientos funcSiguienteFoco devolvería la pestaña al campo siguiente (Grabar sigue validando todo, regla 14 de 00_03_01_ABMs).
  void _alTocarPestana(int iIndice) {
    oControladorPestanas.animateTo(iIndice);
    final List<String> listGrupos = _getListGrupos();
    if (iIndice < 0 || iIndice >= listGrupos.length) return;
    final String sGrupo = listGrupos[iIndice];
    // Regla 32 de 00_03_01_ABMs: el formulario avisa del clic en la ficha (ej: Compras escribe el comentario por defecto al abrir Detalles) antes de mover el foco.
    widget.funcAlTocarPestana?.call(sGrupo);
    final ClaseCampoAbm? oCampo = _getPrimerCampoHabilitado(
      widget.listCampos.where((ClaseCampoAbm o) => o.sGrupo == sGrupo),
    );
    if (oCampo != null) _enfocarEnCampo(oCampo, bFocoPorPestana: true);
  }

  /// Pide el foco para un campo puntual. Si vive en una pestaña que no es la activa, la muestra primero. Con [bFocoPorPestana] (clic en una ficha) el movimiento del foco es propio
  /// de la aplicación: se sostiene la guarda hasta que el campo toma el foco o se agotan los reintentos (ver _soltarFocoPorPestana).
  void _enfocarEnCampo(ClaseCampoAbm oCampo, {bool bFocoPorPestana = false}) {
    _soltarFocoPorPestana();
    if (bFocoPorPestana) {
      _bFocoPorPestana = true;
      funcSostenerFocoDeLaAplicacion();
    }
    final int iPedido = ++_iPedidoFoco;
    final int iGrupo  = (oCampo.sGrupo == null) ? -1 : _getListGrupos().indexOf(oCampo.sGrupo!);
    if (iGrupo >= 0 && iGrupo != oControladorPestanas.index) {
      oControladorPestanas.animateTo(iGrupo);
      WidgetsBinding.instance.addPostFrameCallback((_) => _pedirFoco(oCampo, iPedido: iPedido));
    } else {
      _pedirFoco(oCampo, iPedido: iPedido);
    }
  }

  /// Suelta la guarda de "el foco lo mueve la aplicación" que sostuvo el clic en una ficha de pestaña (ver _alTocarPestana). Nunca suelta una guarda que no sea suya.
  void _soltarFocoPorPestana() {
    if (!_bFocoPorPestana) return;
    _bFocoPorPestana = false;
    funcSoltarFocoDeLaAplicacion();
  }

  /// Pide el foco para el campo indicado y, mientras el nodo no lo acepte, lo reintenta en los cuadros siguientes hasta [iIntentos] veces. Hace falta porque el foco pedido a un campo
  /// de una pestaña que recién se está mostrando no se aplica en el acto: el contenido de la pestaña se construye durante la animación de las fichas y, hasta que el campo no se
  /// vuelve a montar habilitado, su nodo de foco no acepta el pedido (queda con canRequestFocus en false, como cuando se dibujó deshabilitado). Si el campo no está montado, el
  /// FocusManager recuerda el pedido y lo aplica al montarse. Si el formulario queda tapado por una ventana, el pedido no se aplica y los reintentos se agotan sin efecto.
  /// [iPedido] es el número de pedido (ver _iPedidoFoco): si ya hay uno posterior, este se descarta. Al terminar (el campo tomó el foco o se agotaron los reintentos) suelta la
  /// guarda que hubiera sostenido el clic en una ficha de pestaña.
  void _pedirFoco(ClaseCampoAbm? oCampo, {int iIntentos = 20, int iPedido = 0}) {
    if (!mounted || oCampo == null) return;
    if (iPedido != _iPedidoFoco) return;
    final FocusNode? oNodo = mapFocos[oCampo];
    if (oNodo == null || oNodo.hasFocus) {
      _soltarFocoPorPestana();
      return;
    }
    if (oNodo.canRequestFocus) oNodo.requestFocus();
    if (iIntentos <= 0) {
      _soltarFocoPorPestana();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _pedirFoco(oCampo, iIntentos: iIntentos - 1, iPedido: iPedido));
  }

  List<String> _getListGrupos() {
    final List<String> listSalida = <String>[];
    for (final ClaseCampoAbm oCampo in widget.listCampos) {
      final String? sGrupo = oCampo.sGrupo;
      if (sGrupo != null && !listSalida.contains(sGrupo)) listSalida.add(sGrupo);
    }
    return listSalida;
  }

  /// Ficha de pestaña (regla UI/UX "fácil visualización"): las pestañas se distinguen a simple vista como fichas con fondo y borde propios. La pestaña activa usa el color 
  /// primario del contenedor, borde marcado y texto en negrita; las inactivas, un fondo neutro con borde suave. Toda pestaña futura de la aplicación debe seguir esta misma 
  /// regla.
  Widget _construirPestana(
    BuildContext oContexto, {
    required String sTexto,
    required bool  bActiva,
    required int   iIndice,
  }) {
    final ColorScheme oEsquema = Theme.of(oContexto).colorScheme;
    return Material(
      type : MaterialType.transparency,
      child: InkWell(
        canRequestFocus : false,
        borderRadius    : BorderRadius.circular(ClaseGenRadios.dPequeno),
        onTap           : () => _alTocarPestana(iIndice),          // regla 30 de 00_03_01_ABMs: el foco va al primer campo habilitado de la pestaña
        child : Container(
          alignment : Alignment.center,
          padding   : const EdgeInsets.symmetric(
            vertical : ClaseGenEspacios.dEspacio08,
          ),
          decoration : BoxDecoration(
            color        : bActiva
                ? ClaseGenTemas.colorFondoPestanaActiva(oContexto)
                : ClaseGenTemas.colorFondoPestanaInactiva(oContexto),
            borderRadius : BorderRadius.circular(ClaseGenRadios.dPequeno),
            border       : Border.all(
              color : bActiva ? oEsquema.primary : oEsquema.outline,
            ),
          ),
          child : Text(
            sTexto,
            maxLines  : 1,
            overflow  : TextOverflow.ellipsis,
            textAlign : TextAlign.center,
            style     : ClaseGenEstilosTexto.normalMediano(oContexto).copyWith(
              color      : bActiva ? oEsquema.onPrimaryContainer : oEsquema.onSurfaceVariant,
              fontWeight : bActiva ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext oContexto) {

    // Ancho real de un carácter del texto (medido con el estilo y la escala con los que se dibuja): se mide antes de calcular los anchos de los campos 
    //(regla UI/UX: el valor del campo nunca se corta).
    ClaseCampoAbm.medirAnchoCaracter(oContexto);

    final List<String> listGrupos = _getListGrupos();

    if (listGrupos.isEmpty) {
      return SingleChildScrollView(
        padding : const EdgeInsets.all(ClaseGenEspacios.dEspacio16),
        child   : Column(
          crossAxisAlignment : CrossAxisAlignment.start,
          children: _construirCampos(widget.listCampos),
        ),

      );
    }

    final List<ClaseCampoAbm> listComunes =
        widget.listCampos.where((ClaseCampoAbm o) => o.sGrupo == null).toList();

    return Column(
      crossAxisAlignment : CrossAxisAlignment.stretch,
      children: <Widget>[
        if (listComunes.isNotEmpty)
          Padding(
            padding : const EdgeInsets.symmetric(horizontal: ClaseGenEspacios.dEspacio16),
            child   : Column(
              crossAxisAlignment : CrossAxisAlignment.start,
              children: _construirCampos(listComunes),
            ),
          ),
        // Regla UI/UX (fácil visualización): cada pestaña es una ficha visible con fondo y borde propios; la activa se resalta con el color primario y texto en negrita.
        Padding(
          padding : const EdgeInsets.symmetric(
            horizontal : ClaseGenEspacios.dEspacio16,
            vertical   : ClaseGenEspacios.dEspacio04,
          ),
          child : AnimatedBuilder(
            animation : oControladorPestanas,
            builder   : (_, __) => Row(
              children: <Widget>[
                for (int i = 0; i < listGrupos.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: ClaseGenEspacios.dEspacio08),
                  Expanded(
                    child : _construirPestana(
                      oContexto,
                      sTexto  : widget.funcEtiquetaGrupo?.call(listGrupos[i])   // ← CAMBIO etiqueta de grupo
                          ?? ClaseIdiomas.getTexto(listGrupos[i], widget.sIdioma),
                      bActiva : oControladorPestanas.index == i,
                      iIndice : i,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: TabBarView(
            controller : oControladorPestanas,              // ← CAMBIO item 14
            children: <Widget>[
              for (final String sGrupo in listGrupos)
                _construirContenidoPestana(oContexto, sGrupo),
            ],
          ),
        ),
      ],
    );
  }

  // Regla UI/UX: los campos con el mismo iFila (> 0) comparten fila; los demás van uno por fila. Los campos de una fila compartida reparten el ancho disponible en proporción 
  // a su ancho mínimo (bAnchoFlexible).
  List<Widget> _construirCampos(List<ClaseCampoAbm> listCampos) {
    final List<ClaseCampoAbm> listVisibles = listCampos
        .where((ClaseCampoAbm o) => !o.bOculto)
        .toList();
    final Map<int, List<ClaseCampoAbm>> mapFilas = <int, List<ClaseCampoAbm>>{};
    int iFilaPropia = -1;
    for (final ClaseCampoAbm oCampo in listVisibles) {
      final int iFila = (oCampo.iFila > 0) ? oCampo.iFila : iFilaPropia--;
      (mapFilas[iFila] ??= <ClaseCampoAbm>[]).add(oCampo);
    }
    return <Widget>[
      for (final List<ClaseCampoAbm> listFila in mapFilas.values)
        _construirFila(listFila),
    ];
  }

  // Regla UI/UX (spec 00_03_01, ancho mínimo): cada campo de la fila ocupa su ancho natural (etiqueta + control) y nunca se estira más de él. Si la fila no cabe en el ancho 
  // del formulario, los campos se angostan proporcionalmente a su ancho natural (FlexFit.loose + tope máximo). Aplica también a las filas de un solo campo 
  //(ej: "Carpeta para Marangatú", de 100 caracteres): sin este ajuste, las etiquetas anchas más los campos largos desbordaban el ancho del formulario.
  Widget _construirFila(List<ClaseCampoAbm> listFila) {
    return Row(
      crossAxisAlignment : CrossAxisAlignment.start,
      children: <Widget>[
        for (int i = 0; i < listFila.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: ClaseGenEspacios.dEspacio16),
          Flexible(
            fit  : FlexFit.loose,
            flex : math.max(1, _getAnchoFila(listFila[i]).round()),
            child : ConstrainedBox(
              constraints : BoxConstraints(
                maxWidth : _getAnchoFila(listFila[i]),
              ),
              child : _construirCampo(listFila[i], bAnchoFlexible: true),
            ),
          ),
        ],
      ],
    );
  }

  /// Ancho natural de un campo dentro de una fila: con la etiqueta a la izquierda es la etiqueta más el control; con la etiqueta arriba (bEtiquetaArriba) es el MAYOR de los
  /// dos, porque la etiqueta y el control se apilan.
  double _getAnchoFila(ClaseCampoAbm oCampo) {
    final double dCampo    = oCampo.getAnchoCampo();
    final double dEtiqueta = oCampo.getAnchoEtiqueta();
    return oCampo.bEtiquetaArriba ? math.max(dCampo, dEtiqueta) : dCampo + dEtiqueta;
  }

  /// Contenido de una pestaña: los campos del grupo y, si el grupo tiene contenido extra, ese contenido debajo de los campos ocupando el alto que sobra (los campos se 
  /// desplazan solos si no caben).
  Widget _construirContenidoPestana(BuildContext oContexto, String sGrupo) {
    final List<ClaseCampoAbm> listCamposGrupo = widget.listCampos
        .where((ClaseCampoAbm o) => o.sGrupo == sGrupo)
        .toList();
    final Widget? oExtra = widget.funcExtraGrupo?.call(sGrupo);
    if (oExtra == null) {
      return SingleChildScrollView(
        padding : const EdgeInsets.all(ClaseGenEspacios.dEspacio16),
        child   : Column(
          crossAxisAlignment : CrossAxisAlignment.start,
          children: _construirCampos(listCamposGrupo),
        ),
      );
    }
    return Column(
      crossAxisAlignment : CrossAxisAlignment.stretch,
      children: <Widget>[
        Flexible(
          child: SingleChildScrollView(
            padding : const EdgeInsets.all(ClaseGenEspacios.dEspacio16),
            child   : Column(
              crossAxisAlignment : CrossAxisAlignment.start,
              children: _construirCampos(listCamposGrupo),
            ),
          ),
        ),
        Expanded(child: oExtra),
      ],
    );
  }

  // ← CAMBIO item 14: inyectar el nodo de foco del campo.

  Widget _construirCampo(ClaseCampoAbm oCampo, {bool bAnchoFlexible = false}) {
    return ClaseCampoFormulario(
      bAnchoFlexible        : bAnchoFlexible,
      bEtiquetaArriba       : oCampo.bEtiquetaArriba,
      bHabilitado           : widget.funcEsHabilitado(oCampo),
      funcAlCambiar         : (String sValor) => widget.funcAlCambiarCampo(oCampo.sClave, sValor),
      funcAlCambiarConClave : widget.funcAlCambiarCampoConClave,
      funcAlPerderFoco      : widget.funcAlPerderFoco,
      funcAlPerderFocoCampo : widget.funcAlPerderFocoCampo,
      mapValores            : widget.mapValores,
      oCampo                : oCampo,
      oFocoExterno          : mapFocos[oCampo],
      sIdioma               : widget.sIdioma,
      sValor                : widget.mapValores[oCampo.sClave] ?? '',
    );
  }

}


/// Grilla lateral de registros: filtro, orden por columna, paginación, menú contextual por celda y cambio de ancho (mínimo ↔ ancho total del formulario). Lleva su propio estado;
/// solo la selección (iRegistro) y el ancho (bGrillaMaximizada) viven en el padre. El botón para expandir/contraer la grilla y la paginación están en la barra de abajo, que
/// mide siempre el ancho de la grilla MINIMIZADA (dAnchoGrillaMinimo) y va pegada al borde izquierdo, así el botón, los 4 iconos de la paginación y el contador «página /
/// total» quedan siempre en el mismo lugar con los dos anchos de la grilla (regla 31 de 00_03_02_ABMs).
///
/// El foco del teclado vive en la grilla (item 23): al ingresar recibe el foco y las flechas arriba/abajo mueven la selección entre las filas.
class ClaseGrillaRegistros extends StatefulWidget {

  const ClaseGrillaRegistros({
    super.key,
    this.bMaximizada = false,
    this.bModoEdicion = false,
    required this.dAnchoGrillaMinimo,
    required this.funcAlternarAncho,
    required this.funcSeleccionar,
    required this.iRegistro,
    required this.listCampos,
    required this.listRegistros,
    this.oFocoExterno,
    required this.sIdioma,
  });

  /// true si la grilla está en su ancho máximo: tapa el formulario y muestra todas las columnas que van a la grilla.
  final bool                       bMaximizada;

  /// true si el formulario está en modo edición: TODO control de la grilla lateral con el que el usuario no pueda ingresar ni seleccionar un dato queda deshabilitado (campo Buscar,
  /// botón Actualizar, expandir/contraer, los 4 iconos de la paginación, la selección de fila por clic o con las flechas, el orden por columna y el menú contextual de la celda) y el
  /// filtro ya escrito sigue aplicado; al volver al modo consulta se habilitan otra vez (regla 40 de 00_03_01_ABMs y reglas 30 y 31 de 00_03_02_ABMs).
  final bool                       bModoEdicion;

  /// Ancho de la grilla lateral en su ancho mínimo (ClaseGenLayout.getAnchoGrillaMinima): la barra de abajo mide siempre esto, así el botón para expandir/contraer
  /// y la paginación quedan en la misma posición con la grilla minimizada y maximizada (regla 31 de 00_03_02_ABMs).
  final double                     dAnchoGrillaMinimo;

  /// Alterna la grilla entre su ancho mínimo (el actual) y el ancho total del formulario.
  final VoidCallback               funcAlternarAncho;

  /// Selecciona el registro por su índice en listRegistros.
  final void Function(int iIndice) funcSeleccionar;

  /// Índice en listRegistros del registro seleccionado (-1 si ninguno).
  final int                        iRegistro;
  final List<ClaseCampoAbm>        listCampos;
  final List<Map<String, dynamic>> listRegistros;

  /// Nodo de foco externo (opcional): el formulario lo usa para devolverle el foco a la grilla, ej: al cancelar la edición.
  final FocusNode?                 oFocoExterno;
  final String                     sIdioma;

  @override
  State<ClaseGrillaRegistros> createState() => ClaseEstadoGrillaRegistros();

}


class ClaseEstadoGrillaRegistros extends State<ClaseGrillaRegistros> {

  bool   bOrdenDesc  = false;
  int    iPagina     = 0;
  String sClaveOrden = '';
  String sFiltro     = '';

  final TextEditingController oControlFiltro = TextEditingController();

  /// Foco del campo Buscar de la grilla: al tocar su «X» (dejar la búsqueda en blanco) el foco vuelve al campo para escribir la búsqueda nueva.
  final FocusNode _oFocoFiltro = FocusNode();

  /// Nodo de foco interno de la grilla (item 23).
  final FocusNode _oFocoInterno = FocusNode();

  /// Nodo de foco que usa la grilla: el externo si el formulario lo provee, o el propio. Se elige una sola vez en initState.
  late final FocusNode oFocoGrilla = widget.oFocoExterno ?? _oFocoInterno;

  /// true si el formulario está en modo edición (regla 40 de 00_03_01_ABMs y reglas 30 y 31 de 00_03_02_ABMs): ÚNICO punto de la regla. Mientras el usuario edita, todo control de
  /// la grilla lateral con el que no pueda ingresar ni seleccionar un dato queda deshabilitado (campo Buscar, botón Actualizar, expandir/contraer, paginación, selección de fila por
  /// clic o con las flechas, orden por columna y el menú contextual de la celda); al volver al modo consulta se habilitan otra vez.
  bool get _bEditando => widget.bModoEdicion;

  @override
  void initState() {
    super.initState();
    // ← CAMBIO item 23: al ingresar al formulario, el foco del teclado queda
    //   en la grilla (sobre la primera fila seleccionada) si hay registros.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.listRegistros.isNotEmpty) {
        oFocoGrilla.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    oControlFiltro.dispose();
    _oFocoFiltro.dispose();
    _oFocoInterno.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ClaseGrillaRegistros oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Al seleccionar un registro (ej: con Encontrar) se salta a su página.
    if (oldWidget.iRegistro != widget.iRegistro
        && widget.iRegistro >= 0
        && widget.iRegistro < widget.listRegistros.length) {
      final int iPosicion = _listFiltrados().indexOf(widget.listRegistros[widget.iRegistro]);
      if (iPosicion >= 0) iPagina = iPosicion ~/ ClaseGenLayout.iFilasPorPagina;
    }
  }

  /// Alterna la grilla entre su ancho mínimo y el ancho total del formulario y le devuelve el foco: con la grilla maximizada las flechas arriba/abajo siguen moviendo la
  /// selección.
  void _alternarAncho() {
    widget.funcAlternarAncho();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) oFocoGrilla.requestFocus();
    });
  }

  // ── Navegación con el teclado ────────────────────────────────────────────

  /// Flechas arriba/abajo: mueven la selección a la fila anterior o siguiente (item 23). La navegación respeta el filtro y el orden actuales de la grilla.
  KeyEventResult _alPulsarTecla(FocusNode oNodo, KeyEvent oEvento) {
    // Regla 30 de 00_03_02_ABMs: en modo edición las flechas no cambian la fila seleccionada (el usuario está editando el registro seleccionado).
    if (_bEditando) return KeyEventResult.ignored;
    if (oEvento is! KeyDownEvent) return KeyEventResult.ignored;
    if (oEvento.logicalKey != LogicalKeyboardKey.arrowDown
        && oEvento.logicalKey != LogicalKeyboardKey.arrowUp) {
      return KeyEventResult.ignored;
    }
    final List<Map<String, dynamic>> listFiltrados = _listFiltrados();
    if (listFiltrados.isEmpty) return KeyEventResult.ignored;

    int iPosicion = (widget.iRegistro >= 0 && widget.iRegistro < widget.listRegistros.length)
        ? listFiltrados.indexOf(widget.listRegistros[widget.iRegistro])
        : -1;

    final int iNueva = (oEvento.logicalKey == LogicalKeyboardKey.arrowDown)
        ? math.min(iPosicion + 1, listFiltrados.length - 1)
        : math.max(iPosicion - 1, 0);
    if (iNueva < 0 || iNueva == iPosicion) return KeyEventResult.handled;

    final int iIndice = widget.listRegistros.indexOf(listFiltrados[iNueva]);
    if (iIndice >= 0) widget.funcSeleccionar(iIndice);
    return KeyEventResult.handled;
  }

  // ── Registros filtrados, ordenados y paginados ───────────────────────────

  List<Map<String, dynamic>> _listFiltrados() {
    Iterable<Map<String, dynamic>> list = widget.listRegistros;
    final String sTexto = sFiltro.trim().toLowerCase();
    if (sTexto.isNotEmpty) {
      // Busca en todos los valores guardados y también en el texto que muestra cada celda (ej: escribir 'R.U.C.' encuentra las filas de ese tipo de documento).
      list = list.where((Map<String, dynamic> o) =>
          o.entries.any((MapEntry<String, dynamic> e) =>
              e.value is! List && e.value.toString().toLowerCase().contains(sTexto))
          || widget.listCampos.any((ClaseCampoAbm oCampo) => _getTextoValor(oCampo, o).toLowerCase().contains(sTexto)));
    }
    final List<Map<String, dynamic>> listSalida = list.toList();
    if (sClaveOrden.isNotEmpty) {
      // ← CAMBIO: orden real según el tipo de campo (los importes se ordenan
      //   como números y las fechas como fechas, no como texto).
      final ClaseCampoAbm oCampoOrden = widget.listCampos
          .firstWhere((ClaseCampoAbm o) => o.sClave == sClaveOrden,
              orElse: () => widget.listCampos.first);
      final EnumTipoCampoAbm oTipo = oCampoOrden.oTipo;
      listSalida.sort((Map<String, dynamic> a, Map<String, dynamic> b) {
        final String sA = _getTextoValor(oCampoOrden, a);
        final String sB = _getTextoValor(oCampoOrden, b);
        if (oTipo == EnumTipoCampoAbm.numero) {
          return (funcNumeroOrden(sA) ?? 0).compareTo(funcNumeroOrden(sB) ?? 0);
        }
        if (oTipo == EnumTipoCampoAbm.fecha) {
          return (funcFechaOrden(sA) ?? DateTime(0))
              .compareTo(funcFechaOrden(sB) ?? DateTime(0));
        }
        return sA.compareTo(sB);
      });
      if (bOrdenDesc) return listSalida.reversed.toList();
    }
    return listSalida;
  }

  // ── Texto visible de las celdas ──────────────────────────────────────────

  /// Texto que muestra la grilla lateral para el campo de un registro: en los campos asistidos es el NOMBRE de la etiqueta visible, sin el código ni el guion (ej: 'ASU - ASUNCION' →
  /// 'ASUNCION', 'MA0001 - MARIA BENITEZ' → 'MARIA BENITEZ') y, en los campos de lista y de casillas, la opción elegida en lugar del código guardado (ej: 'Sí' en lugar de 'S', el
  /// nombre del tipo de documento en lugar de su ID); en el resto, el valor tal cual. Lo usan las celdas, el menú contextual, el orden y la búsqueda de la grilla (regla 28 de
  /// 00_03_02_ABMs). La regla vive en ClaseCampoAbm.getTextoGrilla (lib/generales/modelos/campo_abm.dart).
  String _getTextoValor(ClaseCampoAbm oCampo, Map<String, dynamic> oRegistro) => oCampo.getTextoGrilla(oRegistro);

  // ── Menú contextual por celda ────────────────────────────────────────────

  Future<void> _mostrarMenuCelda(
    BuildContext         oContexto,
    Map<String, dynamic> oRegistro,
    ClaseCampoAbm        oCampo,
    Offset               oPosicion,
  ) async {
    final String sValor = _getTextoValor(oCampo, oRegistro);
    final String? sAccion = await showMenu<String>(
      context  : oContexto,
      position : RelativeRect.fromLTRB(oPosicion.dx, oPosicion.dy, oPosicion.dx, oPosicion.dy),
      items    : <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          value : 'copiarValor',
          child : Text(ClaseIdiomas.getTexto('menuCopiarValor', widget.sIdioma)),
        ),
        // Regla 30 de 00_03_02_ABMs: en modo edición el menú contextual de la celda ni siquiera se abre (lo impide _construirCelda); la guarda de «Buscar por este valor» queda como refuerzo.
        PopupMenuItem<String>(
          value   : 'buscarValor',
          enabled : !_bEditando,
          child   : Text(ClaseIdiomas.getTexto('menuBuscarValor', widget.sIdioma)),
        ),
        PopupMenuItem<String>(
          value : 'copiarFila',
          child : Text(ClaseIdiomas.getTexto('menuCopiarFila', widget.sIdioma)),
        ),
      ],
    );
    if (!mounted || sAccion == null) return;
    if (sAccion == 'copiarValor' || sAccion == 'copiarFila') {
      final String sTexto = (sAccion == 'copiarValor')
          ? sValor
          : widget.listCampos
                .map((ClaseCampoAbm o) => _getTextoValor(o, oRegistro))
                .join('\t');
      await Clipboard.setData(ClipboardData(text: sTexto));
      if (!mounted) return;
      await funcMostrarInformacion(
        context,
        widget.sIdioma,
        ClaseIdiomas.getTexto('aplicacion', widget.sIdioma),
        ClaseIdiomas.getTexto('copiadoPortapapeles', widget.sIdioma),
      );
    } else {
      setState(() {
        sFiltro            = sValor;
        oControlFiltro.text = sValor;
        iPagina            = 0;
      });
    }
  }

  // ── Construcción de la interfaz ──────────────────────────────────────────

  // ── Alineación y separación de las columnas ─────────────────────────────

  /// Alineación horizontal del contenido de una columna de la grilla.
  Alignment _getAlineacionCelda(ClaseCampoAbm oCampo) {
    switch (oCampo.getAlineacion()) {
      case EnumAlineacion.centro:    return Alignment.center;
      case EnumAlineacion.derecha:   return Alignment.centerRight;
      case EnumAlineacion.izquierda: return Alignment.centerLeft;
    }
  }

  /// Alineación del texto dentro de la celda de la grilla.
  TextAlign _getTextAlignCelda(ClaseCampoAbm oCampo) {
    switch (oCampo.getAlineacion()) {
      case EnumAlineacion.centro:    return TextAlign.center;
      case EnumAlineacion.derecha:   return TextAlign.right;
      case EnumAlineacion.izquierda: return TextAlign.left;
    }
  }

  /// Tamaño del icono de la flechita de orden: lo usa el Icon del encabezado y el cálculo del hueco que se reserva en la columna ordenada.
  static const double _dTamanoFlechaOrden = 14.0;

  /// Ancho de un carácter del texto de la grilla (fuente monoespaciada celdaGrilla) en píxeles ya escalados por ventana y texto grande. Se mide con TextPainter igual que
  /// ClaseCampoAbm.medirAnchoCaracter, y es la unidad de la separación fija entre columnas (2 caracteres) y del tope de ancho de una columna (ClaseGenLayout.iMaxCaracteresColumnaGrilla).
  double _getAnchoCaracterGrilla(BuildContext oContexto) {
    const int iMuestra = 10;
    final TextPainter oMedidor = TextPainter(
      text          : TextSpan(text: '0' * iMuestra, style: ClaseGenEstilosTexto.celdaGrilla(oContexto)),
      textScaler    : MediaQuery.textScalerOf(oContexto),
      textDirection : TextDirection.ltr,
    )..layout();
    final double dAncho = oMedidor.width / iMuestra;
    oMedidor.dispose();
    return dAncho;
  }

  /// Ancho del texto dibujado con el estilo indicado (mismo criterio que ClaseGrillaDetalles._getAnchoTitulo): se mide con el MISMO estilo con que se dibuja y se libera el medidor.
  double _getAnchoTexto(BuildContext oContexto, String sTexto, TextStyle oEstilo) {
    final TextPainter oMedidor = TextPainter(
      text          : TextSpan(text: sTexto, style: oEstilo),
      textScaler    : MediaQuery.textScalerOf(oContexto),
      textDirection : TextDirection.ltr,
    )..layout();
    final double dAncho = oMedidor.width;
    oMedidor.dispose();
    return dAncho;
  }

  /// Separación horizontal fija entre columnas de la grilla: el ancho de 2 caracteres de la fuente monoespaciada (regla 24 de 00_03_02_ABMs). Se dibuja entre columna y
  /// columna (encabezado y filas), así el hueco entre el final de una columna y el comienzo de la siguiente es siempre el mismo.
  double _getSeparacionColumnas(BuildContext oContexto) => _getAnchoCaracterGrilla(oContexto) * 2;

  /// Columnas de la grilla en el orden de los campos: todos los que van a la grilla, salvo Comentarios (regla UI/UX). Las que se ven son las primeras que caben en el ancho
  /// de la grilla (spec 00_03_01 regla 21): con el ancho mínimo, las primeras, más la siguiente recortada al espacio que sobre; maximizada, las que entran en el ancho total. El
  /// corte lo hace _getAnchosColumnas.
  List<ClaseCampoAbm> _getListColumnas() {
    return widget.listCampos
        .where((ClaseCampoAbm o) => o.bEnGrilla && o.oTipo != EnumTipoCampoAbm.comentario)
        .toList();
  }

  /// Ancho natural de una columna: lo que pide su título (encabezado de la grilla) o su dato más largo entre los registros filtrados, lo que sea mayor, acotado al tope de
  /// ClaseGenLayout.iMaxCaracteresColumnaGrilla caracteres (un dato más largo se ve cortado con puntos suspensivos). Si el campo declara iAnchoColumnaGrilla (ancho fijo en
  /// caracteres), ese manda y no se mide nada. La columna de orden activa suma el hueco de su flechita.
  double _getAnchoNaturalColumna(BuildContext oContexto, ClaseCampoAbm oCampo, List<Map<String, dynamic>> listFiltrados, double dAnchoCaracter) {
    // Ancho fijo de la columna (iAnchoColumnaGrilla, en caracteres): manda sobre el título y el dato más largo y no tiene el tope de iMaxCaracteresColumnaGrilla. La columna de
    // orden activa suma igual el hueco de su flechita.
    if (oCampo.iAnchoColumnaGrilla > 0) {
      double dAnchoFijo = oCampo.iAnchoColumnaGrilla * dAnchoCaracter;
      if (sClaveOrden == oCampo.sClave) dAnchoFijo += ClaseGenEspacios.dEspacio04 + _dTamanoFlechaOrden;
      return dAnchoFijo;
    }
    String sLargo = '';
    for (final Map<String, dynamic> oRegistro in listFiltrados) {
      final String sValor = _getTextoValor(oCampo, oRegistro);
      if (sValor.length > sLargo.length) sLargo = sValor;
    }
    double dAncho = math.max(
      _getAnchoTexto(oContexto, oCampo.getEtiquetaGrilla(), ClaseGenEstilosTexto.encabezadoGrilla(oContexto)),
      _getAnchoTexto(oContexto, sLargo, ClaseGenEstilosTexto.celdaGrilla(oContexto)),
    );
    dAncho = math.min(dAncho, ClaseGenLayout.iMaxCaracteresColumnaGrilla * dAnchoCaracter);
    if (sClaveOrden == oCampo.sClave) dAncho += ClaseGenEspacios.dEspacio04 + _dTamanoFlechaOrden;
    return dAncho;
  }

  /// Columnas que se dibujan y el ancho de cada una (en listAnchos, en el mismo orden): se recorren las columnas de la grilla en orden y se toman las primeras que entran en el
  /// ancho disponible, separadas por 2 caracteres (regla 24 de 00_03_02_ABMs). Las que no entran no se muestran (no se achican ni se recorta la separación), salvo la primera de
  /// ellas: si el espacio que sobra (ya descontada su separación) alcanza para ClaseGenLayout.iMinCaracteresColumnaParcial caracteres, se dibuja recortada a ese espacio y su
  /// título y sus datos se ven con puntos suspensivos, así no queda espacio sin usar a la derecha de las columnas. La primera columna se achica al ancho disponible solo si no
  /// entrara, para que la grilla nunca quede sin columnas.
  List<ClaseCampoAbm> _getAnchosColumnas(
    BuildContext                 oContexto,
    List<ClaseCampoAbm>          listColumnas,
    List<Map<String, dynamic>>   listFiltrados,
    double                       dAnchoDisponible,
    List<double>                 listAnchos,
  ) {
    listAnchos.clear();
    final double              dAnchoCaracter = _getAnchoCaracterGrilla(oContexto);
    final double              dSeparacion    = dAnchoCaracter * 2;
    final List<ClaseCampoAbm> listVisibles   = <ClaseCampoAbm>[];
    double                    dUsado         = 0;
    for (final ClaseCampoAbm oCampo in listColumnas) {
      final double dAncho     = _getAnchoNaturalColumna(oContexto, oCampo, listFiltrados, dAnchoCaracter);
      final double dNecesario = (listVisibles.isEmpty ? 0 : dSeparacion) + dAncho;
      if (dUsado + dNecesario > dAnchoDisponible) {
        if (listVisibles.isEmpty) {
          listVisibles.add(oCampo);
          listAnchos.add(math.max(0, dAnchoDisponible));
        } else {
          // Columna parcial: se dibuja en el espacio que sobra si alcanza para los primeros caracteres y los puntos suspensivos. Si es la columna ordenada, el mínimo suma el
          // hueco de la flechita para que el texto conserve sus caracteres visibles.
          final double dResto  = dAnchoDisponible - dUsado - dSeparacion;
          final double dMinimo = ClaseGenLayout.iMinCaracteresColumnaParcial * dAnchoCaracter
              + (sClaveOrden == oCampo.sClave ? ClaseGenEspacios.dEspacio04 + _dTamanoFlechaOrden : 0);
          if (dResto >= dMinimo) {
            listVisibles.add(oCampo);
            listAnchos.add(dResto);
          }
        }
        break;
      }
      listVisibles.add(oCampo);
      listAnchos.add(dAncho);
      dUsado += dNecesario;
    }
    return listVisibles;
  }

  /// La «X» del campo Buscar (dejarlo en blanco) se ve solo con el campo habilitado y con texto escrito: es la misma «X» de los campos de texto de los formularios (regla 3
  /// de 00_03_01_ABMs) y en modo edición no se muestra porque el campo está deshabilitado (regla 30 de 00_03_02_ABMs).
  bool _getMostrarLimpiarFiltro() => !_bEditando && sFiltro.isNotEmpty;

  /// Deja en blanco la búsqueda de la grilla (texto del campo, filtro y página de vuelta a la 1): único punto de la «X» del campo Buscar y del botón Actualizar. Con
  /// bEnfocarCampo el foco vuelve al campo Buscar para escribir la búsqueda nueva sin volver a hacer clic (camino de la «X»).
  void _limpiarFiltro({bool bEnfocarCampo = false}) {
    setState(() {
      sFiltro             = '';
      oControlFiltro.text = '';
      iPagina             = 0;
    });
    if (bEnfocarCampo) _oFocoFiltro.requestFocus();
  }

  Widget _construirBotonLimpiarFiltro() {
    // «X» como GestureDetector + Icon chico (16 px), igual que la de los campos (ClaseCampoFormulario._construirBotonBorrarCampo): el IconButton arrastra un mínimo de
    // 48x48 que haría más alta la fila de la cabecera de la grilla; ExcludeFocus la saca del orden del Tab (no es un campo del formulario).
    return ExcludeFocus(
      excluding : true,
      child     : Tooltip(
        message : ClaseIdiomas.getTexto('borrarCampo', widget.sIdioma),
        child   : GestureDetector(
          onTap    : () => _limpiarFiltro(bEnfocarCampo: true),
          behavior : HitTestBehavior.opaque,
          child    : const Padding(
            padding : EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child   : Icon(Icons.close, size: 16),
          ),
        ),
      ),
    );
  }

  /// Cuadro de búsqueda de la grilla: mismo alto que los campos de los formularios (ClaseGenMedidasCampo). La lupa conserva su hueco horizontal pero con el
  /// alto del campo: el mínimo táctil de 48 px era lo que hacía más alta la fila de la cabecera de la grilla.
  ///
  /// Regla 30 de 00_03_02_ABMs: está habilitado solo fuera del modo edición; deshabilitado usa el relleno, el texto y la lupa de un control deshabilitado, y el filtro ya
  /// escrito sigue aplicado. A la derecha lleva la «X» para dejarlo en blanco (_construirBotonLimpiarFiltro); su hueco se reserva siempre para que el texto no cambie de
  /// ancho cuando la «X» aparece.
  Widget _construirCampoFiltro(BuildContext oContexto) {
    final bool      bHabilitado     = !_bEditando;
    final bool      bMostrarLimpiar = _getMostrarLimpiarFiltro();
    final Color     oColorIcono     = bHabilitado
        ? ClaseGenTemas.colorTextoCampoHabilitado(oContexto)
        : ClaseGenTemas.colorTextoHintCampo(oContexto);
    final TextStyle oEstilo         = bHabilitado
        ? ClaseGenEstilosTexto.celdaGrilla(oContexto).copyWith(color: ClaseGenTemas.colorTextoCampoHabilitado(oContexto))
        : ClaseGenEstilosTexto.celdaGrilla(oContexto);
    return TextField(
      controller : oControlFiltro,
      focusNode  : _oFocoFiltro,
      enabled    : bHabilitado,
      style      : oEstilo,
      decoration : InputDecoration(
        isDense    : true,
        hintText   : ClaseIdiomas.getTexto('abmBuscar', widget.sIdioma),
        prefixIcon : Icon(Icons.search, color: oColorIcono),
        prefixIconConstraints : ClaseGenMedidasCampo.getRestriccionesIconoIzquierdo(oContexto),
        suffixIcon  : bMostrarLimpiar ? _construirBotonLimpiarFiltro() : const SizedBox(width: ClaseGenLayout.dAnchoSuffixBorrar),
        suffixIconConstraints : const BoxConstraints(
          minWidth : ClaseGenLayout.dAnchoSuffixBorrar,
          maxWidth : ClaseGenLayout.dAnchoSuffixBorrar,
        ),
        contentPadding : EdgeInsets.only(
          left   : ClaseGenEspacios.dEspacio08,
          right  : bMostrarLimpiar ? ClaseGenEspacios.dEspacio01 : ClaseGenEspacios.dEspacio08,
          top    : ClaseGenMedidasCampo.getRellenoVerticalEstilo(oContexto, oEstilo),
          bottom : ClaseGenMedidasCampo.getRellenoVerticalEstilo(oContexto, oEstilo),
        ),
        filled     : true,
        fillColor  : bHabilitado
            ? ClaseGenTemas.colorFondoCampoHabilitado(oContexto)
            : ClaseGenTemas.colorFondoCampoDeshabilitado(oContexto),
        border     : OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClaseGenRadios.dPequeno),
        ),
      ),
      onChanged: (String sValor) => setState(() {
        sFiltro = sValor;
        iPagina = 0;
      }),
    );
  }

  /// Encabezado de una columna de la grilla (título con la flechita de orden): se dibuja en el ancho que le calculó _getAnchosColumnas. Un clic ordena por esa columna; si
  /// ya era la columna activa, invierte el sentido (ascendente/descendente).
  Widget _construirEncabezadoColumna(BuildContext oContexto, ClaseCampoAbm oCampo) {
    // Regla UI/UX: la flechita junto al nombre indica la columna activa de orden y su sentido (ascendente/descendente). Solo se muestra en esa columna.
    final Widget oContenido = Align(
      alignment : _getAlineacionCelda(oCampo),
      child     : Row(
        mainAxisSize : MainAxisSize.min,
        children     : <Widget>[
          Flexible(
            child : Text(
              oCampo.getEtiquetaGrilla(),
              style    : ClaseGenEstilosTexto.encabezadoGrilla(oContexto).copyWith(
                           color: ClaseGenTemas.colorTextoEncabezadoGrilla(oContexto)),
              maxLines : 1,
              overflow : TextOverflow.ellipsis,
            ),
          ),
          if (sClaveOrden == oCampo.sClave) ...<Widget>[
            const SizedBox(width: ClaseGenEspacios.dEspacio04),
            Icon(
              bOrdenDesc ? Icons.arrow_downward : Icons.arrow_upward,
              size  : _dTamanoFlechaOrden,
              color : ClaseGenTemas.colorTextoEncabezadoGrilla(oContexto),
            ),
          ],
        ],
      ),
    );
    // Regla 30 de 00_03_02_ABMs: en modo edición el encabezado no ordena la grilla (ni muestra el aviso de orden), igual que el resto de los controles de la grilla lateral.
    return GestureDetector(
      onTap: _bEditando
          ? null
          : () => setState(() {
              if (sClaveOrden == oCampo.sClave) {
                bOrdenDesc = !bOrdenDesc;
              } else {
                sClaveOrden = oCampo.sClave;
                bOrdenDesc  = false;
              }
            }),
      child: _bEditando
          ? oContenido
          : Tooltip(
              message : ClaseIdiomas.getTexto('ordenarPor', widget.sIdioma),
              child   : oContenido,
            ),
    );
  }

  /// Celda de una fila de la grilla: se dibuja en el ancho que le calculó _getAnchosColumnas, con el texto que ve el usuario (regla 28 de 00_03_02_ABMs), y al mantener
  /// presionado abre el menú contextual de la celda (Copiar valor / Copiar fila / Buscar por este valor). En modo edición la celda no abre el menú (regla 30 de 00_03_02_ABMs).
  /// El campo puede pedir una sangría visual (funcSangriaGrilla, ej: el árbol del Plan de Cuentas).
  Widget _construirCelda(BuildContext oContexto, Map<String, dynamic> oRegistro, ClaseCampoAbm oCampo, double dAnchoCaracter) {
    final int iSangria = oCampo.getSangriaGrilla(oRegistro);
    return GestureDetector(
      // Regla 30 de 00_03_02_ABMs: en modo edición la celda no abre el menú contextual (el usuario está editando el registro, no consultando la grilla).
      onLongPressStart: _bEditando
          ? null
          : (oDetalle) => _mostrarMenuCelda(oContexto, oRegistro, oCampo, oDetalle.globalPosition),
      // Sangría del árbol (funcSangriaGrilla): se dibuja como relleno a la izquierda y no como espacios en el texto, así «Copiar valor», «Copiar fila», el orden y la búsqueda
      // siguen trabajando con el texto limpio. Se mide en caracteres de la fuente monoespaciada, igual que la separación entre columnas.
      child: Padding(
        padding : EdgeInsets.only(left: iSangria > 0 ? iSangria * dAnchoCaracter : 0),
        child   : Text(
          // La grilla muestra el texto que ve el usuario: el NOMBRE de la etiqueta del campo asistido, sin el código ni el guion (ej: 'ASUNCION', 'MARIA BENITEZ') o la opción
          // elegida en la lista (ej: 'Sí', 'R.U.C.'), nunca el ID ni el código guardado. Mismo criterio en todos los formularios (regla 28 de 00_03_02_ABMs).
          _getTextoValor(oCampo, oRegistro),
          // Alineación de la celda según la columna.
          textAlign : _getTextAlignCelda(oCampo),
          style    : ClaseGenEstilosTexto.celdaGrilla(oContexto),
          maxLines : 1,
          overflow : TextOverflow.ellipsis,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext oContexto) {
    final List<Map<String, dynamic>> listFiltrados = _listFiltrados();
    final int iTotalPaginas = math.max(1,
        (listFiltrados.length + ClaseGenLayout.iFilasPorPagina - 1) ~/ ClaseGenLayout.iFilasPorPagina);
    final int iPaginaActual = (iPagina < iTotalPaginas) ? iPagina : iTotalPaginas - 1;
    final int iInicio = iPaginaActual * ClaseGenLayout.iFilasPorPagina;
    final int iFin    = math.min(iInicio + ClaseGenLayout.iFilasPorPagina, listFiltrados.length);
    final List<Map<String, dynamic>> listPagina = (iInicio < listFiltrados.length)
        ? listFiltrados.sublist(iInicio, iFin)
        : <Map<String, dynamic>>[];

    // ← CAMBIO item 23: el foco del teclado queda en la grilla y las flechas arriba/abajo mueven la selección.
    return Focus(
      focusNode     : oFocoGrilla,
      onKeyEvent    : _alPulsarTecla,
      onFocusChange : (bool bTieneFoco) {
        if (mounted) setState(() {});
      },
      // El ancho de la grilla lo impone el padre (ClaseAndamiajeAbm): ancho mínimo o ancho total del formulario. La grilla se expande para ocuparlo.
      child: SizedBox.expand(
        // El ancho para las columnas sale de las restricciones reales: el de la grilla menos el margen de las filas (dEspacio02 por lado) y el borde del aro de
        // selección (dAnchoBordeCampo), que va por dentro del borde de la fila seleccionada.
        child: LayoutBuilder(
          builder: (BuildContext oContextoGrilla, BoxConstraints oRestricciones) {
            final double              dAnchoDisponible = math.max(
                0, oRestricciones.maxWidth - ClaseGenEspacios.dEspacio02 * 2 - ClaseGenLayout.dAnchoBordeCampo);
            final List<double>        listAnchos       = <double>[];
            final List<ClaseCampoAbm> listVisibles     = _getAnchosColumnas(
                oContextoGrilla, _getListColumnas(), listFiltrados, dAnchoDisponible, listAnchos);
            final double              dSeparacion      = _getSeparacionColumnas(oContextoGrilla);
            final double              dAnchoCaracter   = _getAnchoCaracterGrilla(oContextoGrilla);
            return Column(
              children: <Widget>[
                Padding(
                  padding : const EdgeInsets.all(ClaseGenEspacios.dEspacio08),
                  child   : Row(
                    children: <Widget>[
                      Expanded(
                        child: _construirCampoFiltro(oContexto),
                      ),
                      IconButton(
                        tooltip   : ClaseIdiomas.getTexto('menuActualizar', widget.sIdioma),
                        icon      : const Icon(Icons.refresh),
                        // Regla 30 de 00_03_02_ABMs: en modo edición el botón Actualizar queda deshabilitado, igual que el campo Buscar. Limpia la búsqueda por el mismo
                        // camino que la «X» del campo (_limpiarFiltro), sin mover el foco.
                        onPressed : _bEditando ? null : () => _limpiarFiltro(),
                      ),
                    ],
                  ),
                ),
                // Regla UI/UX: los nombres de las columnas llevan un fondo distinto al de las celdas de abajo, para distinguirlos. La primera columna va pegada al
                // borde izquierdo (margen dEspacio02) y las columnas se separan siempre 2 caracteres, así los huecos quedan iguales en todas las filas (regla 24 de
                // 00_03_02_ABMs).
                Container(
                  color   : ClaseGenTemas.colorFondoEncabezadoGrilla(oContexto),
                  padding : const EdgeInsets.symmetric(
                    horizontal : ClaseGenEspacios.dEspacio02,
                    vertical   : ClaseGenEspacios.dEspacio04,
                  ),
                  child   : Row(
                    children: <Widget>[
                      for (int i = 0; i < listVisibles.length; i++) ...<Widget>[
                        if (i > 0) SizedBox(width: dSeparacion),
                        SizedBox(
                          width : listAnchos[i],
                          child : _construirEncabezadoColumna(oContexto, listVisibles[i]),
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(height: ClaseGenEspacios.dEspacio01),
                Expanded(
                  child: listPagina.isEmpty ? _construirAvisoSinRegistros(oContexto) : ListView.builder(
                    itemCount : listPagina.length,
                    itemBuilder: (oContextoFila, i) {
                      final Map<String, dynamic> oRegistro = listPagina[i];
                      final int  iIndice      = widget.listRegistros.indexOf(oRegistro);
                      final bool bSeleccionado = (iIndice == widget.iRegistro);
                      return InkWell(
                        canRequestFocus : false,                 // ← CAMBIO item 23
                        // Regla 30 de 00_03_02_ABMs: en modo edición la fila no se puede seleccionar (ni con el clic ni con las flechas): el usuario está editando el registro
                        // seleccionado y no cambia de registro por accidente; se sale de la edición solo con Grabar o Cancelar.
                        onTap : _bEditando
                            ? null
                            : () {                               // ← CAMBIO item 23
                                oFocoGrilla.requestFocus();
                                widget.funcSeleccionar(iIndice);
                              },
                        child : Container(
                          decoration : BoxDecoration(
                            color  : bSeleccionado
                                ? Theme.of(oContexto).colorScheme.primaryContainer
                                : null,
                            // ← CAMBIO item 23: aro visible del foco del teclado
                            //   en la fila seleccionada.
                            border : (bSeleccionado && oFocoGrilla.hasFocus)
                                ? Border.all(
                                    color : Theme.of(oContexto).colorScheme.primary,
                                  )
                                : null,
                          ),
                          padding : const EdgeInsets.symmetric(
                            horizontal : ClaseGenEspacios.dEspacio02,
                            vertical   : ClaseGenEspacios.dEspacio04,
                          ),
                          child: Row(
                            children: <Widget>[
                              for (int j = 0; j < listVisibles.length; j++) ...<Widget>[
                                if (j > 0) SizedBox(width: dSeparacion),
                                SizedBox(
                                  width : listAnchos[j],
                                  child : _construirCelda(oContexto, oRegistro, listVisibles[j], dAnchoCaracter),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const Divider(height: ClaseGenEspacios.dEspacio01),
                // Barra inferior de la grilla: botón para expandir/contraer y paginación (ver _construirBarraInferior).
                _construirBarraInferior(oContexto, iPaginaActual, iTotalPaginas),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Aviso que va en el lugar de las filas cuando no hay nada que mostrar: la lista de registros viene vacía (ej. el ejercicio elegido no tiene datos) o el filtro del
  /// campo Buscar no encuentra nada. La grilla conserva el campo Buscar, el encabezado, el contador «1 / 1» y la barra de abajo, así nunca queda en blanco sin explicación;
  /// vale para todos los ABM y para las pantallas de cabecera y detalle (clave abmNoEncontrado).
  Widget _construirAvisoSinRegistros(BuildContext oContexto) {
    return Center(
      child: Padding(
        padding : const EdgeInsets.all(ClaseGenEspacios.dEspacio16),
        child   : Text(
          ClaseIdiomas.getTexto('abmNoEncontrado', widget.sIdioma),
          style     : ClaseGenEstilosTexto.celdaGrilla(oContexto),
          textAlign : TextAlign.center,
        ),
      ),
    );
  }

  /// Barra de abajo de la grilla: botón para expandir/contraer la grilla y paginación. Mide siempre el ancho de la grilla MINIMIZADA (dAnchoGrillaMinimo) y va pegada al
  /// borde izquierdo, así el botón, los 4 iconos de la paginación y el contador «página / total» quedan en la misma posición con la grilla minimizada y con la maximizada: no
  /// se corren al maximizar la grilla (regla 31 de 00_03_02_ABMs). El icono del botón es propio y se dibuja con CustomPaint (ClaseIconoExpandirGrilla, fuera del font de
  /// iconos, así se ve siempre aunque el font recortado de la compilación venga cacheado). En modo edición quedan deshabilitados el botón de expandir/contraer y los 4 iconos de
  /// la paginación, igual que el campo Buscar y el botón Actualizar (reglas 30 y 31 de 00_03_02_ABMs): no se cambia de página mientras el usuario edita y el contador sigue
  /// mostrando la página en la que está. A su derecha, la paginación de 25 filas por página (ClaseGenLayout.iFilasPorPagina): los 4 iconos se muestran solo cuando hay más de
  /// una página y el contador queda siempre visible y centrado en el espacio que sobra a la derecha del botón de expandir.
  Widget _construirBarraInferior(BuildContext oContexto, int iPaginaActual, int iTotalPaginas) {
    return Align(
      alignment : Alignment.centerLeft,
      child     : SizedBox(
        width : widget.dAnchoGrillaMinimo,
        child : Padding(
          padding : const EdgeInsets.symmetric(horizontal: ClaseGenEspacios.dEspacio04),
          child   : Row(
            children: <Widget>[
              IconButton(
                tooltip   : ClaseIdiomas.getTexto(widget.bMaximizada ? 'contraerGrilla' : 'expandirGrilla', widget.sIdioma),
                icon      : ClaseIconoExpandirGrilla(bExpandida: widget.bMaximizada),
                // Regla 30 de 00_03_02_ABMs: en modo edición el botón para expandir/contraer la grilla queda deshabilitado, igual que el campo Buscar y el botón
                // Actualizar (regla 31 de 00_03_02_ABMs); al volver al modo consulta se habilita otra vez.
                onPressed : _bEditando ? null : _alternarAncho,
              ),
              Expanded(
                child: Row(
                  children: <Widget>[
                    // Reglas 30 y 31 de 00_03_02_ABMs: en modo edición la paginación queda deshabilitada (el usuario está editando y no cambia de página ni de fila);
                    // iPagina no se toca, así la vista no salta y el contador sigue mostrando la página en la que está.
                    if (iTotalPaginas > 1)
                      IconButton(
                        tooltip   : ClaseIdiomas.getTexto('menuPrimeraFila', widget.sIdioma),
                        icon      : const Icon(Icons.first_page),
                        onPressed : (!_bEditando && iPaginaActual > 0) ? () => setState(() => iPagina = 0) : null,
                      ),
                    if (iTotalPaginas > 1)
                      IconButton(
                        tooltip   : ClaseIdiomas.getTexto('paginaAnterior', widget.sIdioma),
                        icon      : const Icon(Icons.chevron_left),
                        onPressed : (!_bEditando && iPaginaActual > 0)
                            ? () => setState(() => iPagina = iPaginaActual - 1)
                            : null,
                      ),
                    Expanded(
                      child: Text(
                        '${iPaginaActual + 1} / $iTotalPaginas',
                        textAlign : TextAlign.center,
                        style     : ClaseGenEstilosTexto.celdaGrilla(oContexto),
                      ),
                    ),
                    if (iTotalPaginas > 1)
                      IconButton(
                        tooltip   : ClaseIdiomas.getTexto('paginaSiguiente', widget.sIdioma),
                        icon      : const Icon(Icons.chevron_right),
                        onPressed : (!_bEditando && iPaginaActual < iTotalPaginas - 1)
                            ? () => setState(() => iPagina = iPaginaActual + 1)
                            : null,
                      ),
                    if (iTotalPaginas > 1)
                      IconButton(
                        tooltip   : ClaseIdiomas.getTexto('menuUltimaFila', widget.sIdioma),
                        icon      : const Icon(Icons.last_page),
                        onPressed : (!_bEditando && iPaginaActual < iTotalPaginas - 1)
                            ? () => setState(() => iPagina = iTotalPaginas - 1)
                            : null,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}


/// Estructura común de un formulario ABM: título, grilla lateral de registros y el área de formulario (pasada como widget) a la derecha. La botonera se ubica al pie del 
/// formulario.
class ClaseAndamiajeAbm extends StatefulWidget {

  const ClaseAndamiajeAbm({
    super.key,
    this.bConCopiar = false,
    this.bModoEdicion = false,
    required this.funcAlClicar,
    required this.funcSeleccionar,
    required this.iRegistro,
    required this.listCampos,
    required this.listRegistros,
    this.oFocoGrilla,
    required this.oFormulario,
    required this.setHabilitados,
    required this.sIdioma,
    required this.sTitulo,
  });

  /// true si la botonera ofrece el botón Copiar (a la izquierda de Agregar): lo declara el formulario que tiene funcCopiar (Plan de Cuentas y Cuentas Asignadas).
  final bool                               bConCopiar;

  /// true si el formulario está en modo edición: la grilla lateral deshabilita el campo Buscar, el botón Actualizar, el botón para expandir/contraer la grilla, la paginación, la
  /// selección de fila (clic y flechas), el orden por columna y el menú contextual de la celda (regla 40 de 00_03_01_ABMs y reglas 30 y 31 de 00_03_02_ABMs).
  final bool                               bModoEdicion;

  final void Function(EnumBotonAbm oBoton) funcAlClicar;
  final void Function(int iIndice)         funcSeleccionar;
  final int                                iRegistro;
  final List<ClaseCampoAbm>                listCampos;
  final List<Map<String, dynamic>>         listRegistros;
  /// Nodo de foco de la grilla lateral (opcional): para devolverle el foco desde el formulario, ej: al cancelar la edición.
  final FocusNode?                         oFocoGrilla;
  
  /// Área derecha: el formulario (campos, o cabecera + detalles).
  final Widget                             oFormulario;

  final Set<EnumBotonAbm>                  setHabilitados;
  final String                             sIdioma;
  final String                             sTitulo;

  @override
  State<ClaseAndamiajeAbm> createState() => ClaseEstadoAndamiajeAbm();

}


/// Estado del andamiaje ABM: recuerda si la grilla lateral está maximizada y la devuelve a su ancho mínimo antes de Agregar, Modificar, Borrar o Encontrar.
class ClaseEstadoAndamiajeAbm extends State<ClaseAndamiajeAbm> {

  bool bGrillaMaximizada = false;

  /// Botones que devuelven la grilla a su ancho mínimo antes de ejecutar su acción, para que el usuario vea todo el formulario.
  static const Set<EnumBotonAbm> _setBotonesRestauranGrilla = <EnumBotonAbm>{
    EnumBotonAbm.agregar,
    EnumBotonAbm.borrar,
    EnumBotonAbm.encontrar,
    EnumBotonAbm.modificar,
  };

  void _alternarAnchoGrilla() => setState(() => bGrillaMaximizada = !bGrillaMaximizada);

  void _alClicarBoton(EnumBotonAbm oBoton) {
    if (bGrillaMaximizada && _setBotonesRestauranGrilla.contains(oBoton)) {
      setState(() => bGrillaMaximizada = false);
    }
    widget.funcAlClicar(oBoton);
  }

  @override
  Widget build(BuildContext oContexto) {
    return Scaffold(
      appBar : AppBar(
        title: funcConstruirTituloAppBar(oContexto, widget.sIdioma, widget.sTitulo),
      ),
      body: Column(
        children: <Widget>[
          // ← CAMBIO item 3: contenido arriba, botonera abajo
          Expanded(
            child: LayoutBuilder(
              builder: (BuildContext oContextoLayout, BoxConstraints oRestricciones) {
                final double dAnchoGrillaMinimo = ClaseGenLayout.getAnchoGrillaMinima();
                final double dAnchoGrilla       = bGrillaMaximizada ? oRestricciones.maxWidth : dAnchoGrillaMinimo;
                return Stack(
                  children: <Widget>[
                    // Capa inferior: el formulario queda en el lugar de siempre (a la derecha de la grilla mínima). Con la grilla maximizada sigue montado debajo, tapado, sin foco y
                    // sin clics (regla UI/UX: al maximizar la grilla los demás controles quedan abajo de ella e invisibles).
                    Positioned.fill(
                      child: Padding(
                        padding : EdgeInsets.only(left: dAnchoGrillaMinimo + ClaseGenEspacios.dEspacio01),
                        child   : IgnorePointer(
                          ignoring : bGrillaMaximizada,
                          child    : ExcludeFocus(
                            excluding: bGrillaMaximizada,
                            child    : widget.oFormulario,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left   : dAnchoGrillaMinimo,
                      top    : 0,
                      bottom : 0,
                      child  : const VerticalDivider(width: ClaseGenEspacios.dEspacio01),
                    ),
                    // Capa superior: la grilla lateral con ancho variable. Lleva el fondo del formulario para tapar lo que queda abajo.
                    Positioned(
                      left   : 0,
                      top    : 0,
                      bottom : 0,
                      width  : dAnchoGrilla,
                      child  : ColoredBox(
                        color : Theme.of(oContextoLayout).scaffoldBackgroundColor,
                        child : ClaseGrillaRegistros(
                          bMaximizada       : bGrillaMaximizada,
                          bModoEdicion      : widget.bModoEdicion,
                          dAnchoGrillaMinimo: dAnchoGrillaMinimo,
                          funcAlternarAncho : _alternarAnchoGrilla,
                          funcSeleccionar   : widget.funcSeleccionar,
                          iRegistro         : widget.iRegistro,
                          listCampos        : widget.listCampos,
                          listRegistros     : widget.listRegistros,
                          oFocoExterno      : widget.oFocoGrilla,
                          sIdioma           : widget.sIdioma,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          // ← CAMBIO items 1,2,3,6: botonera al pie, delegada a ClaseBotoneraAbm
          ClaseBotoneraAbm(
            bConCopiar   : widget.bConCopiar,
            esHabilitado : (EnumBotonAbm oBoton) => widget.setHabilitados.contains(oBoton),
            funcAccion   : _alClicarBoton,
            sIdioma      : widget.sIdioma,
          ),
        ],
      ),
    );
  }

}


/// Barra de botones ABM al pie del formulario.
///
/// Orden visual fijo, tamaño uniforme y colores consistentes: mismo color
/// para todos los habilitados, mismo color para todos los deshabilitados.
/// Los colores provienen de ClaseGenTemas (respetan el modo claro/oscuro).
///
/// Los botones de edición quedan deshabilitados en los países sin permiso
/// de edición (Francia: solo visualización). La confirmación de Borrar
/// vive en el borrar() de cada formulario, no aquí.
class ClaseBotoneraAbm extends StatelessWidget {

  const ClaseBotoneraAbm({
    super.key,
    this.bConCopiar = false,
    required this.esHabilitado,
    required this.funcAccion,
    required this.sIdioma,
  });

  /// true si el formulario ofrece el botón Copiar (copia los datos de un ejercicio y una sucursal a otro): va a la IZQUIERDA de Agregar y solo lo declaran las pantallas
  /// que tienen funcCopiar (Plan de Cuentas y Cuentas Asignadas).
  final bool bConCopiar;

  /// Devuelve true si el botón debe estar habilitado en el estado actual.
  final bool Function(EnumBotonAbm oBoton) esHabilitado;

  /// Acción a ejecutar cuando se presiona un botón.
  final void Function(EnumBotonAbm oBoton) funcAccion;

  final String sIdioma;

  /// Orden visual fijo de los botones (item 1). Es también el orden del recorrido del foco (lectura, de izquierda a derecha): en modo edición los únicos botones habilitados son
  /// Grabar y Cancelar y Grabar va primero, así al salir del último campo con TAB o ENTER el foco cae en Grabar y nunca en Cancelar (regla 29 de 00_03_01_ABMs: en un formulario
  /// con Grabar y Cancelar el botón que queda seleccionado es Grabar). No cambiar el orden de Grabar y Cancelar.
  static const List<EnumBotonAbm> _listOrden = <EnumBotonAbm>[
    EnumBotonAbm.agregar,
    EnumBotonAbm.borrar,
    EnumBotonAbm.modificar,
    EnumBotonAbm.grabar,
    EnumBotonAbm.cancelar,
    EnumBotonAbm.encontrar,
    EnumBotonAbm.fin,
  ];

  /// Botones de edición: no operan en países solo visualización.
  static const Set<EnumBotonAbm> _setBotonesEdicion = <EnumBotonAbm>{
    EnumBotonAbm.agregar,
    EnumBotonAbm.borrar,
    EnumBotonAbm.copiar,
    EnumBotonAbm.modificar,
    EnumBotonAbm.grabar,
    EnumBotonAbm.cancelar,
  };

  /// Devuelve true si el país conectado permite edición.
  bool _puedeOperar(EnumBotonAbm oBoton) =>
      !_setBotonesEdicion.contains(oBoton)
      || ClasePermisos.puedeEditar(ClaseSesion.getPais());

  /// Botones que se dibujan, en el orden del recorrido del foco: el Copiar (cuando el formulario lo declara) va a la IZQUIERDA de Agregar y el resto sigue el orden fijo
  /// de _listOrden (así Grabar sigue antes que Cancelar, regla 29 de 00_03_01_ABMs).
  List<EnumBotonAbm> _getListBotones() => <EnumBotonAbm>[
    if (bConCopiar) EnumBotonAbm.copiar,
    ..._listOrden,
  ];

  String _getEtiqueta(EnumBotonAbm oBoton) {
    switch (oBoton) {
      case EnumBotonAbm.agregar:   return ClaseIdiomas.getTexto('abmAgregar', sIdioma);
      case EnumBotonAbm.borrar:    return ClaseIdiomas.getTexto('abmBorrar', sIdioma);
      case EnumBotonAbm.cancelar:  return ClaseIdiomas.getTexto('abmCancelar', sIdioma);
      case EnumBotonAbm.copiar:    return ClaseIdiomas.getTexto('abmCopiar', sIdioma);
      case EnumBotonAbm.encontrar: return ClaseIdiomas.getTexto('abmEncontrar', sIdioma);
      case EnumBotonAbm.fin:       return ClaseIdiomas.getTexto('abmFin', sIdioma);
      case EnumBotonAbm.grabar:    return ClaseIdiomas.getTexto('abmGrabar', sIdioma);
      case EnumBotonAbm.modificar: return ClaseIdiomas.getTexto('abmModificar', sIdioma);
    }
  }

  /// Icono de cada botón, a la izquierda de la etiqueta (spec 00_00_02: todos los botones llevan icono a la izquierda).
  IconData _getIcono(EnumBotonAbm oBoton) {
    switch (oBoton) {
      case EnumBotonAbm.agregar:   return Icons.add_circle_outline;
      case EnumBotonAbm.borrar:    return Icons.delete_outline;
      case EnumBotonAbm.cancelar:  return Icons.cancel_outlined;
      case EnumBotonAbm.copiar:    return Icons.copy_outlined;
      case EnumBotonAbm.encontrar: return Icons.search;
      case EnumBotonAbm.fin:       return Icons.exit_to_app;
      case EnumBotonAbm.grabar:    return Icons.save_outlined;
      case EnumBotonAbm.modificar: return Icons.edit_outlined;
    }
  }

  @override
  Widget build(BuildContext oContexto) {
    final List<EnumBotonAbm> listBotones = _getListBotones();
    return Padding(
      padding : const EdgeInsets.symmetric(
        horizontal : ClaseGenEspacios.dEspacio16,
        vertical   : ClaseGenEspacios.dEspacio12,
      ),
      child : Row(
        mainAxisAlignment : MainAxisAlignment.center,
        children : <Widget>[
          for (int i = 0; i < listBotones.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: ClaseGenEspacios.dEspacio08),
            _construirBoton(listBotones[i], oContexto),
          ],
        ],
      ),
    );
  }

  Widget _construirBoton(EnumBotonAbm oBoton, BuildContext oContexto) {
    final bool bHabilitado = esHabilitado(oBoton) && _puedeOperar(oBoton);
    // Mismo ancho para todos los botones (item 2), pero el ancho escala también con dFactorTexto: si el texto crece (texto grande o FR), el botón crece en la misma 
    // proporción. Sin este factor, el caption se truncará.
    return SizedBox(
      width  : ClaseGenLayout.dAnchoBotonAbm * ClaseGenLayout.dEscala * ClaseGenEstilosTexto.dFactorTexto,
      height : ClaseGenLayout.dAltoBotonAbm,   // el alto es táctil (48px), no escala
      child  : ElevatedButton(
        onPressed : bHabilitado ? () => funcAccion(oBoton) : null,
        style     : ElevatedButton.styleFrom(
          disabledBackgroundColor : ClaseGenTemas.colorBotonDeshabilitado(oContexto),
          disabledForegroundColor : ClaseGenTemas.colorTextoBotonDeshabilitado(oContexto),
          shape  : RoundedRectangleBorder(
            borderRadius : BorderRadius.circular(ClaseGenRadios.dPequeno),
          ),
          padding : EdgeInsets.zero,
        ).copyWith(
          // Regla UI/UX: el botón con foco de teclado usa un fondo bastante
          // distinto al de los botones sin foco (amarillo de atención).
          backgroundColor : WidgetStateProperty.resolveWith<Color>(
            (Set<WidgetState> setEstados) {
              if (setEstados.contains(WidgetState.focused)) {
                return ClaseGenTemas.colorBotonConFoco(oContexto);
              }
              return bHabilitado
                  ? ClaseGenTemas.colorBotonHabilitado(oContexto)          // item 6
                  : ClaseGenTemas.colorBotonDeshabilitado(oContexto);
            },
          ),
          foregroundColor : WidgetStateProperty.resolveWith<Color>(
            (Set<WidgetState> setEstados) {
              if (setEstados.contains(WidgetState.focused)) {
                return ClaseGenTemas.colorTextoBotonConFoco(oContexto);
              }
              return bHabilitado
                  ? ClaseGenTemas.colorTextoBotonHabilitado(oContexto)
                  : ClaseGenTemas.colorTextoBotonDeshabilitado(oContexto);
            },
          ),
        ),
        child : Row(
          mainAxisAlignment : MainAxisAlignment.center,
          mainAxisSize       : MainAxisSize.min,
          children          : <Widget>[
            Icon(_getIcono(oBoton), size: 20),
            const SizedBox(width: ClaseGenEspacios.dEspacio08),
            Flexible(
              child : Text(
                _getEtiqueta(oBoton),
                // El color del texto lo resuelve el estilo del botón por
                // estados (habilitado / deshabilitado / con foco).
                style    : ClaseGenEstilosTexto.botonGrande(oContexto),
                maxLines : 1,
                overflow : TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

}

