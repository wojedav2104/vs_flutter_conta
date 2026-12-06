import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../idiomas/idiomas.dart';
import '../modelos/sesion.dart';
import '../preferencias/preferencias.dart';
import '../servicios/auth_service.dart';
import '../temas/espacios.dart';
import '../temas/estilos_textos.dart';
import '../temas/layout.dart';
import '../temas/radios.dart';
import '../temas/temas.dart';
import '../validaciones/cap_validar.dart';
import '../widgets/controles_preferencias.dart';
import '../widgets/ventana_mensaje.dart';

import 'pantalla_principal.dart';


/// Pantalla de login de VS_CONTA.
class ClaseLogin extends StatefulWidget {

  const ClaseLogin({
    super.key,
    required this.funcAlCambiar,
    required this.oPreferencias,
  });

  final VoidCallback      funcAlCambiar;
  final ClasePreferencias oPreferencias;

  @override
  State<ClaseLogin> createState() => _ClaseEstadoLogin();

}


class _ClaseEstadoLogin extends State<ClaseLogin> {

  bool bMostrarContrasena = false;
  bool bCargando          = false;

  final AuthService _oAuthService = AuthService();

  final TextEditingController oControlContrasena = TextEditingController();
  final TextEditingController oControlEmpresa    = TextEditingController();
  final TextEditingController oControlNombre     = TextEditingController();

  @override
  void initState() {

    super.initState();

    final String sTenantRecordado = widget.oPreferencias.getTenant();

    oControlContrasena.text = ClaseCapValidar.sContrasenaInicial;
    oControlEmpresa.text    = sTenantRecordado.isNotEmpty ? sTenantRecordado : ClaseCapValidar.sEmpresaInicial;
    oControlNombre.text     = ClaseCapValidar.sNombreInicial;

  }

  @override
  void dispose() {

    oControlContrasena.dispose();
    oControlEmpresa.dispose();
    oControlNombre.dispose();

    super.dispose();

  }

  // ── Acciones ────────────────────────────────────────────────────────────

  /// Sale de la aplicación, previa confirmación para evitar salidas accidentales.
  Future<void> cancelar() async {

    final String sIdioma = widget.oPreferencias.getIdioma();

    if (!mounted) return;

    final EnumRespuestaConfirmacion oRespuesta = await funcMostrarConfirmacion(
      context,
      sIdioma,
      ClaseIdiomas.getTexto('aplicacion'    , sIdioma),
      ClaseIdiomas.getTexto('confirmarSalir', sIdioma),
      bMostrarCancelar : false,
    );

    if (oRespuesta == EnumRespuestaConfirmacion.si && mounted) {
      SystemNavigator.pop();
    }

  }

  Future<void> ingresar() async {

    if (bCargando) return;

    final String sIdioma     = widget.oPreferencias.getIdioma();
    final String sContrasena = oControlContrasena.text;
    final String sEmpresa    = oControlEmpresa.text.trim();
    final String sNombre     = oControlNombre.text.trim();

    if (sEmpresa.isEmpty || sNombre.isEmpty || sContrasena.isEmpty) {
      if (!mounted) return;
      await funcMostrarError(
        context,
        sIdioma,
        ClaseIdiomas.getTexto('aplicacion', sIdioma),
        ClaseIdiomas.getTexto('campoObligatorio', sIdioma),
      );
      return;
    }

    setState(() => bCargando = true);

    final ResultadoLogin oResultado = await _oAuthService.iniciarSesion(
      sTenant   : sEmpresa,
      sUsername : sNombre,
      sPassword : sContrasena,
    );

    if (!mounted) return;

    setState(() => bCargando = false);

    if (!oResultado.bExito) {
      await funcMostrarError(
        context,
        sIdioma,
        ClaseIdiomas.getTexto('aplicacion', sIdioma),
        oResultado.sMensajeError,
      );
      return;
    }

    await widget.oPreferencias.setTenant(sEmpresa);

    // TAREAS 2b/2f: la sesión toma la BD real que el backend resolvió para este usuario (USR_NOMBDD de V_SEGURIDAD_ABM_USUARIOS). Sin BD registrada: aviso y sesión en vacío 
    // (el AppBar y el drawer muestran "Sin conexión").
    ClaseSesion.setBaseDatos(oResultado.sBdInicial);

    // País de la BD inicial (lo envía el backend desde PAISES vía
    // BASES_DATOS.BDD_IDEPAI). Si aún no llega, ClaseSesion conserva su
    // valor por defecto; no rompemos la UI mientras se migra el esquema.
    if (oResultado.sPaisInicial.isNotEmpty) {
      ClaseSesion.setPais(oResultado.sPaisInicial);
    }
    if (oResultado.sBdInicial.isEmpty) {
      if (!mounted) return;
      await funcMostrarInformacion(
        context,
        sIdioma,
        ClaseIdiomas.getTexto('aplicacion', sIdioma),
        ClaseIdiomas.getTexto('mensajeSinConexionBd', sIdioma),
      );
    }

    Navigator.of(context).pushReplacement(

      MaterialPageRoute<void>(
        builder: (oContexto) => ClasePantallaPrincipal(
          funcAlCambiar : widget.funcAlCambiar,
          oPreferencias : widget.oPreferencias,
        ),
      ),
    );

  }


  /// Recuperación de contraseña: pide el e-mail y muestra el aviso estándar.
  /// TODO: cuando exista conexión con la BD, verificar que el e-mail esté registrado y enviar el mensaje para crear la nueva contraseña.
  Future<void> recuperarContrasena() async {

    final String sIdioma = widget.oPreferencias.getIdioma();

    if (!mounted) return;

    final String? sCorreo = await funcMostrarPedirTexto(
      context,
      sIdioma,
      ClaseIdiomas.getTexto('olvidasteContrasena', sIdioma),
      ClaseIdiomas.getTexto('olvidasteMensaje'   , sIdioma),
      ClaseIdiomas.getTexto('correoElectronico'  , sIdioma),
    );

    if (sCorreo == null || !mounted) return;

    if (!ClaseCapValidar.esCorreoValido(sCorreo)) {
      await funcMostrarError(
        context,
        sIdioma,
        ClaseIdiomas.getTexto('aplicacion', sIdioma),
        ClaseIdiomas.getTexto('correoInvalido', sIdioma),
      );
      return;
    }

    await funcMostrarInformacion(
      context,
      sIdioma,
      ClaseIdiomas.getTexto('aplicacion', sIdioma),
      ClaseIdiomas.getTexto('olvidasteConfirmacion', sIdioma),
    );

  }

  // ── Construcción de la interfaz ─────────────────────────────────────────

  @override
  Widget build(BuildContext oContexto) {
    return Scaffold(
      backgroundColor : Theme.of(oContexto).colorScheme.surface,
      body: Stack(
        children: <Widget>[
          Center(
            child: SingleChildScrollView(
              padding : const EdgeInsets.all(ClaseGenEspacios.dEspacio24),
              child   : construirTarjeta(oContexto),
            ),
          ),
          Positioned(
            top   : ClaseGenEspacios.dEspacio16,
            right : ClaseGenEspacios.dEspacio16,
            child : ClaseControlesPreferencias(
              funcAlCambiar : widget.funcAlCambiar,
              oPreferencias : widget.oPreferencias,
            ),
          ),
        ],
      ),
    );
  }

  Widget construirTarjeta(BuildContext oContexto) {
    return SizedBox(
      width : ClaseGenLayout.dAnchoTarjetaLogin,
      child : Card(
        elevation : ClaseGenLayout.dElevacionTarjeta,
        shape     : RoundedRectangleBorder(borderRadius: BorderRadius.circular(ClaseGenRadios.dGrande),),
        child: Padding(
          padding : const EdgeInsets.all(ClaseGenEspacios.dEspacio32),
          child   : Column(
            mainAxisSize        : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                ClaseIdiomas.getTexto('aplicacion', widget.oPreferencias.getIdioma()),
                style : ClaseGenEstilosTexto.tituloGrande(oContexto),
              ),
              Container(
                margin     : const EdgeInsets.only(
                  top    : ClaseGenEspacios.dEspacio08,
                  bottom : ClaseGenEspacios.dEspacio32,
                ),
                decoration : BoxDecoration(
                  color        : ClaseGenTemas.colorAcento(oContexto),
                  borderRadius : BorderRadius.circular(ClaseGenRadios.dCompleto),
                ),
                height     : ClaseGenEspacios.dEspacio04,
                width      : ClaseGenEspacios.dEspacio64,
              ),
              construirCampoEmpresa(oContexto),
              const SizedBox(height: ClaseGenEspacios.dEspacio20),
              construirCampoNombre(oContexto),
              const SizedBox(height: ClaseGenEspacios.dEspacio20),
              construirCampoContrasena(oContexto),
              const SizedBox(height: ClaseGenEspacios.dEspacio08),
              Align(
                alignment : Alignment.centerRight,
                child     : TextButton(
                  onPressed : recuperarContrasena,
                  child     : Text(
                    ClaseIdiomas.getTexto('olvidasteContrasena', widget.oPreferencias.getIdioma()),
                    style : ClaseGenEstilosTexto.normalChico(oContexto),
                  ),
                ),
              ),
              const SizedBox(height: ClaseGenEspacios.dEspacio16),
              construirBotones(oContexto),
            ],
          ),
        ),
      ),
    );
  }

  Widget construirCampoEmpresa(BuildContext oContexto) {
    final String sIdioma = widget.oPreferencias.getIdioma();
    return TextField(
      controller      : oControlEmpresa,
      autofocus       : true,                       // ← foco inicial (decisión 3)
      style           : ClaseGenEstilosTexto.textoCampo(oContexto),
      textInputAction : TextInputAction.next,
      decoration      : InputDecoration(
        label : Row(
          mainAxisSize : MainAxisSize.min,
          children     : <Widget>[
            Text(ClaseIdiomas.getTexto('empresaOrganizacion', sIdioma), style: ClaseGenEstilosTexto.etiquetaCampo(oContexto)),
            Text(' *', style: ClaseGenEstilosTexto.etiquetaCampo(oContexto).copyWith(color: Theme.of(oContexto).colorScheme.error)),
          ],
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClaseGenRadios.dPequeno),
        ),
      ),
    );
  }

  Widget construirCampoNombre(BuildContext oContexto) {
    final String sIdioma = widget.oPreferencias.getIdioma();
    return TextField(
      controller      : oControlNombre,
      style           : ClaseGenEstilosTexto.textoCampo(oContexto),
      textInputAction : TextInputAction.next,
      decoration      : InputDecoration(
        label : Row(
          mainAxisSize : MainAxisSize.min,
          children     : <Widget>[
            Text(ClaseIdiomas.getTexto('nombre', sIdioma), style: ClaseGenEstilosTexto.etiquetaCampo(oContexto)),
            Text(' *', style: ClaseGenEstilosTexto.etiquetaCampo(oContexto).copyWith(color: Theme.of(oContexto).colorScheme.error)),
          ],
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClaseGenRadios.dPequeno),
        ),
      ),
    );
  }

  Widget construirCampoContrasena(BuildContext oContexto) {
    final String sIdioma = widget.oPreferencias.getIdioma();
    return TextField(
      controller        : oControlContrasena,
      obscureText       : !bMostrarContrasena,
      autocorrect       : false,
      enableSuggestions : false,
      style             : ClaseGenEstilosTexto.textoCampo(oContexto),
      textInputAction   : TextInputAction.done,
      onSubmitted       : (sValor) => ingresar(),
      decoration        : InputDecoration(
        label : Row(
          mainAxisSize : MainAxisSize.min,
          children     : <Widget>[
            Text(ClaseIdiomas.getTexto('contrasena', sIdioma), style: ClaseGenEstilosTexto.etiquetaCampo(oContexto)),
            Text(' *', style: ClaseGenEstilosTexto.etiquetaCampo(oContexto).copyWith(color: Theme.of(oContexto).colorScheme.error)),
          ],
        ),
        suffixIcon: IconButton(
          icon      : Icon(bMostrarContrasena ? Icons.visibility_off : Icons.visibility),
          tooltip   : ClaseIdiomas.getTexto('verContrasena', sIdioma),
          onPressed : () => setState(() => bMostrarContrasena = !bMostrarContrasena),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ClaseGenRadios.dPequeno),
        ),
      ),
    );
  }

  Widget construirBotones(BuildContext oContexto) {
    final String sIdioma   = widget.oPreferencias.getIdioma();
    final String sCancelar = ClaseIdiomas.getTexto('cancelar', sIdioma);
    final String sIngresar = ClaseIdiomas.getTexto('ingresar', sIdioma);
    return Row(
      children: <Widget>[
        Expanded(
          child: FilledButton.icon(
            onPressed : bCargando ? null : ingresar,
            style     : FilledButton.styleFrom(
              minimumSize: const Size(0, ClaseGenLayout.dAltoBoton),
            ),
            icon      : bCargando
                ? const SizedBox(
                    width  : 18,
                    height : 18,
                    child  : CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.login),
            label     : Text(sIngresar,
                        style: ClaseGenEstilosTexto.botonGrande(oContexto)),
          ),
        ),
        const SizedBox(width: ClaseGenEspacios.dEspacio16),
        Expanded(
          child: OutlinedButton.icon(
            onPressed : bCargando ? null : cancelar,
            style     : OutlinedButton.styleFrom(
              minimumSize: const Size(0, ClaseGenLayout.dAltoBoton),
            ),
            icon      : const Icon(Icons.cancel_outlined),
            label     : Text(sCancelar,
                        style: ClaseGenEstilosTexto.botonGrande(oContexto)),
          ),
        ),
      ],
    );
  }

}
