import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../idiomas/idiomas.dart';
import '../temas/espacios.dart';
import '../temas/estilos_textos.dart';
import '../temas/layout.dart';
import '../temas/temas.dart';
import '../utilitarios/formatos.dart';


/// Respuesta de la ventana de confirmación.
enum EnumRespuestaConfirmacion { si, no, cancelar }


/// Ventanas popup de la aplicación (documento 00-00):
///
///   · funcMostrarAdvertencia  — algo puede ser potencialmente peligroso.
///   · funcMostrarConfirmacion — pregunta con los botones Sí, No y Cancelar;
///     cada botón se muestra u oculta según bMostrarSi, bMostrarNo y
///     bMostrarCancelar.
///   · funcMostrarError        — se detectó un error.
///   · funcMostrarInformacion  — informar algo al usuario.
///
/// Todas las ventanas muestran un icono que las identifica. Los colores
/// provienen de temas.dart / Theme.of (regla de colores del proyecto) y los
/// textos de los botones se traducen con ClaseIdiomas.getTexto.
///
/// También viven aquí los selectores de fecha y de hora.

// ── Ventana advertencia ─────────────────────────────────────────────────────

Future<void> funcMostrarAdvertencia(
  BuildContext oContexto,
  String        sIdioma,
  String        sTitulo,
  String        sTexto,
) async {
  await showDialog<void>(
    context            : oContexto,
    barrierDismissible : false,
    builder            : (BuildContext oContextoVentana) {
      return funcConstruirVentana(
        oContexto    : oContextoVentana,
        sIdioma      : sIdioma,
        sTitulo      : sTitulo,
        sTexto       : sTexto,
        oIcono       : Icons.warning_amber_rounded,
        colorIcono   : ClaseGenTemas.colorIconoAdvertencia(oContextoVentana),
        listAcciones : <Widget>[funcConstruirBotonAceptar(oContextoVentana, sIdioma)],
        bTomarFoco   : false,   // el foco lo toma el botón Aceptar (bAutoFoco): la tecla ENTER lo activa
      );
    },
  );
}

// ── Ventana confirmación ────────────────────────────────────────────────────

/// Pregunta de confirmación con los botones Sí, No y Cancelar (el código
/// decide cuáles se muestran). Devuelve la respuesta del usuario; si se
/// cierra sin elegir (botón X, tecla ESC o tecla Atrás) se considera Cancelar.
/// La tecla ENTER elige Sí (si ese botón está visible).
Future<EnumRespuestaConfirmacion> funcMostrarConfirmacion(
  BuildContext oContexto,
  String        sIdioma,
  String        sTitulo,
  String        sTexto, {
  bool bMostrarSi       = true,
  bool bMostrarNo       = true,
  bool bMostrarCancelar = true,
}) async {
  final EnumRespuestaConfirmacion? oRespuesta =
      await showDialog<EnumRespuestaConfirmacion>(
    context            : oContexto,
    barrierDismissible : false,
    builder            : (BuildContext oContextoVentana) {
      return funcConstruirVentana(
        oContexto    : oContextoVentana,
        sIdioma      : sIdioma,
        sTitulo      : sTitulo,
        sTexto       : sTexto,
        oIcono       : Icons.help_outline,
        colorIcono   : Theme.of(oContextoVentana).colorScheme.primary,
        listAcciones : <Widget>[
          if (bMostrarCancelar)
            funcConstruirBoton(
              oContexto : oContextoVentana,
              sTexto    : ClaseIdiomas.getTexto('cancelar', sIdioma),
              oIcono    : Icons.cancel_outlined,
              bRelleno  : false,
              oAlClicar : () => Navigator.of(oContextoVentana)
                  .pop(EnumRespuestaConfirmacion.cancelar),
            ),
          if (bMostrarNo)
            funcConstruirBoton(
              oContexto : oContextoVentana,
              sTexto    : ClaseIdiomas.getTexto('no', sIdioma),
              oIcono    : Icons.close,
              bRelleno  : false,
              oAlClicar : () => Navigator.of(oContextoVentana)
                  .pop(EnumRespuestaConfirmacion.no),
            ),
          if (bMostrarSi)
            funcConstruirBoton(
              oContexto : oContextoVentana,
              sTexto    : ClaseIdiomas.getTexto('si', sIdioma),
              oIcono    : Icons.check,
              oAlClicar : () => Navigator.of(oContextoVentana)
                  .pop(EnumRespuestaConfirmacion.si),
              bAutoFoco : true,   // el foco lo toma el botón Sí: la tecla ENTER elige Sí
            ),
        ],
        // Sin el botón Sí nadie tiene autofoco: el foco lo toma la ventana (ESC cierra; ENTER no elige nada).
        bTomarFoco : !bMostrarSi,
      );
    },
  );
  return oRespuesta ?? EnumRespuestaConfirmacion.cancelar;
}

// ── Ventana error ───────────────────────────────────────────────────────────

/// Ventana de error. sTexto puede ser un texto ya traducido, un mensaje del servidor
/// o una clave de ClaseIdiomas (por ejemplo las de los servicios, idiomas_servicios.dart):
/// getTexto devuelve el mismo sTexto cuando no es una clave.
Future<void> funcMostrarError(
  BuildContext oContexto,
  String        sIdioma,
  String        sTitulo,
  String        sTexto,
) async {
  await showDialog<void>(
    context            : oContexto,
    barrierDismissible : false,
    builder            : (BuildContext oContextoVentana) {
      return funcConstruirVentana(
        oContexto    : oContextoVentana,
        sIdioma      : sIdioma,
        sTitulo      : sTitulo,
        sTexto       : ClaseIdiomas.getTexto(sTexto, sIdioma),
        oIcono       : Icons.error_outline,
        colorIcono   : Theme.of(oContextoVentana).colorScheme.error,
        listAcciones : <Widget>[funcConstruirBotonAceptar(oContextoVentana, sIdioma)],
        bTomarFoco   : false,   // el foco lo toma el botón Aceptar (bAutoFoco): la tecla ENTER lo activa
      );
    },
  );
}

// ── Ventana información ─────────────────────────────────────────────────────

Future<void> funcMostrarInformacion(
  BuildContext oContexto,
  String        sIdioma,
  String        sTitulo,
  String        sTexto, {
  int iSegundosAutoCierre = 0,
}) async {
  // Contexto de la ventana abierta: lo usa el temporizador para cerrarla y
  // para saber si el usuario ya la cerró a mano (mounted == false).
  BuildContext? oContextoVentanaAbierta;
  final Future<void> oVentana = showDialog<void>(
    context            : oContexto,
    barrierDismissible : false,
    builder            : (BuildContext oContextoVentana) {
      oContextoVentanaAbierta = oContextoVentana;
      return funcConstruirVentana(
        oContexto    : oContextoVentana,
        sIdioma      : sIdioma,
        sTitulo      : sTitulo,
        sTexto       : sTexto,
        oIcono       : Icons.info_outline,
        colorIcono   : Theme.of(oContextoVentana).colorScheme.primary,
        listAcciones : <Widget>[funcConstruirBotonAceptar(oContextoVentana, sIdioma)],
        bTomarFoco   : false,   // el foco lo toma el botón Aceptar (bAutoFoco): la tecla ENTER lo activa
      );
    },
  );
  // Regla UI/UX: cierre automático de las ventanas informativas. Si el
  // usuario no la cierra (Aceptar o "X"), se cierra sola luego de
  // iSegundosAutoCierre. Si la cierra antes, se cancela el temporizador.
  Timer? oTemporizador;
  if (iSegundosAutoCierre > 0) {
    oTemporizador = Timer(Duration(seconds: iSegundosAutoCierre), () {
      if (oContextoVentanaAbierta?.mounted == true) {
        Navigator.of(oContextoVentanaAbierta!).pop();
      }
    });
  }
  await oVentana;
  oTemporizador?.cancel();
}

// ── Piezas compartidas (uso interno de este archivo) ────────────────────────

/// Envoltorio de teclado de las ventanas: ESC ejecuta oAlEscape (equivalente al botón X). Con bTomarFoco en true el foco lo toma la ventana al
/// abrirse (ventanas sin campos ni botones con autofoco); con false el foco lo toma el control que tenga autofocus (el campo de texto o el botón
/// por defecto: la tecla ENTER lo activa solo) y desde ahí la tecla sube por la cadena de foco hasta este atajo.
Widget funcConstruirEnvoltorioTeclado({
  required Widget       oVentana,
  required VoidCallback oAlEscape,
  bool                  bTomarFoco = true,
}) {
  return CallbackShortcuts(
    bindings: <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.escape): oAlEscape,
    },
    // Regla de teclado de las ventanas: el Focus que toma el foco va ADENTRO de CallbackShortcuts. Las teclas viajan del nodo con foco hacia sus
    // ANCESTROS y CallbackShortcuts solo escucha lo que sube desde sus descendientes; con el Focus afuera (como estaba antes), el atajo no veía
    // ninguna tecla y ESC/ENTER no hacían nada en las ventanas.
    child: bTomarFoco ? Focus(autofocus: true, child: oVentana) : oVentana,
  );
}

/// Cuerpo común de las ventanas: icono identificatorio, título, botón X para
/// cerrar y el texto del mensaje.
/// La tecla ESC cierra igual que la X; la tecla ENTER activa el botón que tenga el foco (el botón por defecto de la ventana se abre con el foco:
/// bAutoFoco en funcConstruirBoton).
Widget funcConstruirVentana({
  required BuildContext oContexto,
  required String       sIdioma,
  required String       sTitulo,
  required String       sTexto,
  required IconData     oIcono,
  required Color        colorIcono,
  required List<Widget> listAcciones,
  bool                  bTomarFoco = true,
}) {
  return funcConstruirEnvoltorioTeclado(
    oAlEscape  : () => Navigator.of(oContexto).pop(),
    bTomarFoco : bTomarFoco,
    oVentana   : AlertDialog(
      title: Row(
        children: <Widget>[
          Icon(oIcono, color: colorIcono, size: ClaseGenLayout.dTamanoIconoVentana),
          const SizedBox(width: ClaseGenEspacios.dEspacio08),
          Expanded(
            child: Text(sTitulo, style: ClaseGenEstilosTexto.subtituloMediano(oContexto)),
          ),
          IconButton(
            tooltip   : ClaseIdiomas.getTexto('cerrar', sIdioma),
            icon      : const Icon(Icons.close),
            onPressed : () => Navigator.of(oContexto).pop(),
          ),
        ],
      ),
      content: SizedBox(
        width : ClaseGenLayout.iAnchoColumnasMensaje * ClaseGenLayout.dAnchoCaracter,
        child : Text(sTexto, style: ClaseGenEstilosTexto.normalMediano(oContexto)),
      ),
      actions: listAcciones,
    ),
  );
}

/// Botón con icono a la izquierda (regla 00-00). bRelleno=false para los
/// botones secundarios (No, Cancelar).
/// Regla UI/UX: el botón con foco de teclado se pinta con el amarillo de atención (mismo par fondo/texto que la botonera ABM y la grilla de
/// detalles). Con bAutoFoco el botón toma el foco al abrirse la ventana: el usuario ve qué botón responde a la tecla ENTER.
/// Con bHabilitado=false el botón queda deshabilitado (no responde al clic ni al ENTER) y con bCargando=true queda deshabilitado y su icono se cambia
/// por un indicador de progreso circular: el usuario ve que la ventana está trabajando y no puede repetir la acción (ver ClaseVentanaFormulario, que
/// bloquea la ventana mientras espera al backend). Los dos interruptores tienen por defecto el comportamiento de siempre.
Widget funcConstruirBoton({
  required BuildContext oContexto,
  required String       sTexto,
  required IconData     oIcono,
  required VoidCallback oAlClicar,
  bool                  bRelleno    = true,
  bool                  bAutoFoco   = false,
  bool                  bCargando   = false,
  bool                  bHabilitado = true,
}) {
  final bool bActivo = bHabilitado && !bCargando;
  final Widget oIconoBoton = bCargando
      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
      : Icon(oIcono);
  final TextStyle oEstilo = ClaseGenEstilosTexto.normalMediano(oContexto);
  // resolveWith devuelve null en los estados sin foco: el botón conserva su color normal (el del tema).
  final ButtonStyle oEstiloBoton = ButtonStyle(
    backgroundColor : WidgetStateProperty.resolveWith<Color?>(
      (Set<WidgetState> setEstados) =>
          setEstados.contains(WidgetState.focused) ? ClaseGenTemas.colorBotonConFoco(oContexto) : null,
    ),
    foregroundColor : WidgetStateProperty.resolveWith<Color?>(
      (Set<WidgetState> setEstados) =>
          setEstados.contains(WidgetState.focused) ? ClaseGenTemas.colorTextoBotonConFoco(oContexto) : null,
    ),
    // La etiqueta va sin estilo propio (Text(sTexto)): hereda este textStyle, que el botón pasa a su Material con el color del estado. Sin foco
    // conserva el color de siempre (oEstilo) y con foco pasa al texto del botón enfocado (negro sobre el amarillo), igual que el icono.
    textStyle : WidgetStateProperty.resolveWith<TextStyle?>(
      (Set<WidgetState> setEstados) => setEstados.contains(WidgetState.focused)
          ? oEstilo.copyWith(color: ClaseGenTemas.colorTextoBotonConFoco(oContexto))
          : oEstilo,
    ),
  );
  return bRelleno
      ? FilledButton.icon(
          onPressed : bActivo ? oAlClicar : null,
          autofocus : bAutoFoco && bActivo,
          style     : oEstiloBoton,
          icon      : oIconoBoton,
          label     : Text(sTexto),
        )
      : OutlinedButton.icon(
          onPressed : bActivo ? oAlClicar : null,
          autofocus : bAutoFoco && bActivo,
          style     : oEstiloBoton,
          icon      : oIconoBoton,
          label     : Text(sTexto),
        );
}

/// Botón Aceptar estándar de las ventanas advertencia, error e información. Se abre con el foco (bAutoFoco): la tecla ENTER lo activa.
Widget funcConstruirBotonAceptar(BuildContext oContexto, String sIdioma) {
  return funcConstruirBoton(
    oContexto : oContexto,
    sTexto    : ClaseIdiomas.getTexto('aceptar', sIdioma),
    oIcono    : Icons.check,
    oAlClicar : () => Navigator.of(oContexto).pop(),
    bAutoFoco : true,
  );
}

// ── Selectores de fecha y de hora (sin cambios) ─────────────────────────────

/// Muestra el selector de fecha y devuelve la fecha elegida (o null si se
/// cancela). La fecha inicial se formatea como dd/mm/aaaa.
/// Si la fecha inicial está fuera del rango, se ofrece el extremo más cercano.
Future<DateTime?> funcMostrarSelectorFecha(
  BuildContext oContexto,
  String        sIdioma,
  DateTime      fFecha,
  DateTime      fPrimeraFecha,
  DateTime      fUltimaFecha,
) async {
  DateTime fInicial = fFecha;
  if (fInicial.isBefore(fPrimeraFecha)) fInicial = fPrimeraFecha;
  if (fInicial.isAfter(fUltimaFecha))   fInicial = fUltimaFecha;
  return showDatePicker(
    context      : oContexto,
    locale       : Locale(sIdioma),
    initialDate  : fInicial,
    firstDate    : fPrimeraFecha,
    lastDate     : fUltimaFecha,
  );
}

/// Muestra el selector de hora (formato 24 horas) y devuelve los minutos
/// contados desde las 00:00 (o null si se cancela).
/// Si la hora actual no es válida, se ofrece la hora del sistema.
Future<int?> funcMostrarSelectorHora(
  BuildContext oContexto,
  String        sIdioma,
  String        sHora,
) async {
  final int? iMinutos = funcParsearHora(sHora);
  final TimeOfDay fInicial = (iMinutos != null)
      ? TimeOfDay(hour: iMinutos ~/ 60, minute: iMinutos % 60)
      : TimeOfDay.now();
  final TimeOfDay? fElegida = await showTimePicker(
    context     : oContexto,
    initialTime : fInicial,
    builder     : (oContextoDialogo, oHijo) => MediaQuery(
      data: MediaQuery.of(oContextoDialogo)
              .copyWith(alwaysUse24HourFormat: true),
      child: oHijo!,
    ),
  );
  return (fElegida == null) ? null : fElegida.hour * 60 + fElegida.minute;
}

// ── Ventana de entrada de texto (ej: e-mail de recuperación) ────────────────

/// Pide un texto al usuario (campo único). Devuelve el texto escrito
/// (recortado) o null si se cancela o se cierra la ventana.
Future<String?> funcMostrarPedirTexto(
  BuildContext oContexto,
  String        sIdioma,
  String        sTitulo,
  String        sTexto,
  String        sEtiquetaCampo, {
  bool bMostrarCancelar = true,
}) async {
  final TextEditingController oControl = TextEditingController();
  final String? sAccion = await showDialog<String>(
    context            : oContexto,
    barrierDismissible : false,
    builder            : (BuildContext oContextoVentana) {
      return funcConstruirEnvoltorioTeclado(
        oAlEscape  : () => Navigator.of(oContextoVentana).pop(),
        bTomarFoco : false,
        oVentana   : AlertDialog(
          title: Row(
            children: <Widget>[
              Icon(Icons.edit_outlined,
                   color: Theme.of(oContextoVentana).colorScheme.primary,
                   size : ClaseGenLayout.dTamanoIconoVentana),
              const SizedBox(width: ClaseGenEspacios.dEspacio08),
              Expanded(
                child: Text(sTitulo,
                    style: ClaseGenEstilosTexto.subtituloMediano(oContextoVentana)),
              ),
              IconButton(
                tooltip   : ClaseIdiomas.getTexto('cerrar', sIdioma),
                icon      : const Icon(Icons.close),
                onPressed : () => Navigator.of(oContextoVentana).pop(),
              ),
            ],
          ),
          content: SizedBox(
            width : ClaseGenLayout.iAnchoColumnasMensaje * ClaseGenLayout.dAnchoCaracter,
            child : Column(
              mainAxisSize : MainAxisSize.min,
              crossAxisAlignment : CrossAxisAlignment.start,
              children: <Widget>[
                Text(sTexto,
                    style: ClaseGenEstilosTexto.normalMediano(oContextoVentana)),
                const SizedBox(height: ClaseGenEspacios.dEspacio16),
                ClaseCampoTextoVentana(
                  oControlador : oControl,
                  sEtiqueta    : sEtiquetaCampo,
                  bEsCorreo    : true,
                  oAlEnviar    : (String sValor) => Navigator.of(oContextoVentana).pop('aceptar'),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            if (bMostrarCancelar)
              funcConstruirBoton(
                oContexto : oContextoVentana,
                sTexto    : ClaseIdiomas.getTexto('cancelar', sIdioma),
                oIcono    : Icons.cancel_outlined,
                bRelleno  : false,
                oAlClicar : () => Navigator.of(oContextoVentana).pop(),
              ),
            funcConstruirBoton(
              oContexto : oContextoVentana,
              sTexto    : ClaseIdiomas.getTexto('aceptar', sIdioma),
              oIcono    : Icons.check,
              oAlClicar : () => Navigator.of(oContextoVentana).pop('aceptar'),
            ),
          ],
        ),
      );
    },
  );
  final String sTextoIngresado = oControl.text.trim();
  // oControl lo libera ClaseCampoTextoVentana cuando la ventana terminó de cerrarse (no aquí: el TextField se reconstruye durante la animación de
  // cierre y usaría un controlador ya liberado).
  return (sAccion == null) ? null : sTextoIngresado;
}

/// Campo de texto de las ventanas de entrada (pedir texto y encontrar). El controlador se recibe ya creado (la ventana lo lee al cerrarse) y se
/// libera en el dispose del State, cuando la animación de cierre terminó: liberarlo al volver showDialog rompe el cierre con
/// "A TextEditingController was used after being disposed".
class ClaseCampoTextoVentana extends StatefulWidget {

  const ClaseCampoTextoVentana({
    super.key,
    required this.oAlEnviar,
    required this.oControlador,
    required this.sEtiqueta,
    this.bEsCorreo = false,
    this.sHint,
  });

  final bool                   bEsCorreo;
  final ValueChanged<String>   oAlEnviar;
  final TextEditingController  oControlador;
  final String                 sEtiqueta;
  final String?                sHint;

  @override
  State<ClaseCampoTextoVentana> createState() => ClaseEstadoCampoTextoVentana();

}

class ClaseEstadoCampoTextoVentana extends State<ClaseCampoTextoVentana> {

  @override
  void dispose() {
    widget.oControlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext oContexto) {
    final TextStyle oEstiloTexto = ClaseGenEstilosTexto.textoCampo(oContexto);
    return TextField(
      controller   : widget.oControlador,
      autofocus    : true,
      keyboardType : widget.bEsCorreo ? TextInputType.emailAddress : TextInputType.text,
      style        : oEstiloTexto,
      decoration   : InputDecoration(
        isDense   : true,   // misma densidad que los campos de los formularios (ClaseGenMedidasCampo)
        labelText : widget.sEtiqueta,
        hintText  : widget.sHint,
        hintStyle : widget.sHint == null ? null : oEstiloTexto.copyWith(color: ClaseGenTemas.colorTextoHintCampo(oContexto)),
        border    : const OutlineInputBorder(),
      ),
      onSubmitted : widget.oAlEnviar,
    );
  }

}

