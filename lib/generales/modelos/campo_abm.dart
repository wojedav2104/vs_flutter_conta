import 'package:flutter/material.dart';

import '../temas/espacios.dart';
import '../temas/estilos_textos.dart';
import '../temas/layout.dart';
import 'resolucion_asistida.dart';


/// Alineación del contenido de la columna de un campo en la grilla lateral de registros de los formularios ABM.
enum EnumAlineacion { centro, derecha, izquierda }

/// Tipo de dato de un campo de un formulario ABM.
enum EnumTipoCampoAbm { casillas, comentario, fecha, hora, lista, logico, numero, texto }

/// Especificación de un campo de un formulario ABM.
class ClaseCampoAbm {

  ClaseCampoAbm({
    required this.oTipo,
    required this.sClave,
    required this.sEtiqueta,
    this.bAsistidaEscribible    = false,
    this.bColumnaExpansible     = false,
    this.bCompletarCeros        = false,
    this.bEnGrilla              = true,
    this.bEsTotal               = false,
    this.bEtiquetaArriba        = false,
    this.bMayusculas            = false,
    this.bObligatorio           = false,
    this.bOculto                = false,
    this.bSiempreDeshabilitado  = false,
    this.bSoloDigitos           = false,
    this.bSoloLecturaPorRol     = false,
    this.bTieneDecimales        = false,    
    this.bVigencia              = false,
    this.iAnchoCaracteres       = 10,
    this.iAnchoColumnaGrilla    = 0,
    this.iAnchoEtiqueta         = 0,
    this.iAnchoVisible          = 0,
    this.iFila                  = 0,
    this.iMaxComentario         = 500,
    this.listClavesLimpieza     = const <String>[],
    this.listOpciones,
    this.listValores,
    this.oAlineacion,
    this.sGrupo,
    this.sHint,
    this.sMascara,
    this.sValorDefecto,
    this.sClaveEtiqueta,
    this.sEtiquetaGrilla,
    this.sEtiquetaAgregar,
    this.sMensajeSinOpciones,
    this.sTituloBuscar,
    this.funcActualizarEstado,
    this.funcAgregarAsistida,
    this.funcAlElegirLista,
    this.funcAlPerderFocoCampos,
    this.funcBuscarAsistida,
    this.funcMascara,
    this.funcMensajeSinOpciones,
    this.funcResolverAsistida,
    this.funcSangriaGrilla,
    this.funcValidarAlPerderFoco,
    this.funcValidarCampo,
  });

  // ── Propiedades ─────────────────────────────────────────────────────────

  /// true para dibujar el campo asistido (funcBuscarAsistida) como campo de texto ESCRIBIBLE en la cabecera del formulario en lugar de solo lectura con etiqueta (ej: el Timbrado N°
  /// de Compras). El usuario escribe el valor (con su máscara, largo y filtros) y, con el campo VACÍO y habilitado, ENTER abre la búsqueda asistida; con texto escrito o con el campo
  /// deshabilitado, ENTER avanza al campo siguiente igual que TAB (misma regla que el campo asistido de solo lectura, que solo busca cuando está vacío). Al elegir una opción se guarda
  /// su id en sClave (la etiqueta solo se ve en la lista: no se copia al campo).
  bool              bAsistidaEscribible;

  /// Al grabar, el valor se completa con ceros a la izquierda hasta
  /// iAnchoCaracteres (ej: códigos de cliente: '123' → '000123').
  bool              bColumnaExpansible;
  bool              bCompletarCeros;
  bool              bEnGrilla;
  bool              bEsTotal;

  /// true para mostrar la etiqueta arriba del control en lugar de a su izquierda (campos que comparten fila, ej: la fila 1 de la cabecera de Asientos y las filas de Compras).
  /// Con la etiqueta arriba, el ancho natural del campo es el MAYOR entre el del control y el de la etiqueta (se apilan), la etiqueta se alinea a la derecha en los campos
  /// numéricos (regla 20 de 00_03_01) y a la izquierda en el resto, y el control conserva su ancho natural centrado bajo la etiqueta cuando es más angosto que ella.
  bool              bEtiquetaArriba;
  bool              bMayusculas;
  bool              bObligatorio;
  bool              bOculto;
  bool              bSiempreDeshabilitado;

  /// true si el campo acepta solo dígitos entre "0" y "9" aunque sea de tipo texto (ej: Subc./número de subcuenta: carácter, 5 posiciones, solo dígitos y ceros a la
  /// izquierda al salir del campo o al grabar). Para el número de subcuenta usar ClaseCampoSubcuenta.crear, que aplica la regla completa (vacío o entre 00001 y 99999).
  bool              bSoloDigitos;

  bool              bSoloLecturaPorRol;
  bool              bTieneDecimales;
  bool              bVigencia;
  int               iAnchoCaracteres;

  /// Ancho FIJO de esta columna en la grilla lateral de registros, en caracteres (sin el tope de ClaseGenLayout.iMaxCaracteresColumnaGrilla ni el ancho del título/dato más
  /// largo). 0 = ancho natural (el de siempre). Uso: las dos columnas «Nombre» del Plan de Cuentas, fijas en 48 caracteres = 40 del nombre + 8 de la sangría máxima (nivel 5).
  int               iAnchoColumnaGrilla;

  int               iAnchoEtiqueta;
  int               iAnchoVisible;
  int               iFila;
  int               iMaxComentario;

  /// Claves de la fila (además de sClave y de sClaveEtiqueta) que la celda asistida limpia con la "X" (ej: al limpiar la cuenta se limpian la subcuenta, el nombre de la cuenta y el
  /// ID). Solo aplica a las celdas asistidas de la grilla editable de detalles.
  List<String>      listClavesLimpieza;

  List<String>?     listOpciones;
  List<String>?     listValores;

  EnumAlineacion?   oAlineacion;
  EnumTipoCampoAbm  oTipo;

  String            sClave;
  String            sEtiqueta;

  /// Título de la columna de este campo en la grilla lateral de registros, cuando debe ser distinto de la etiqueta del formulario (ej: formulario "Ejercicio contable" → grilla
  /// "Ejercicio"). Reglas: sin signos de pregunta y los números de documento no se abrevian ("Factura N°", "Timbrado N°"). Si es null se usa sEtiqueta (ver getEtiquetaGrilla()).
  String?           sEtiquetaGrilla;
  String?           sGrupo;
  String?           sHint;

  /// Máscara de entrada estática del campo (ej: '999-999-9999999'). En los campos de texto con una máscara de 2 o más grupos (separadores), al salir del campo o al grabar el
  /// último grupo se completa con ceros a la izquierda ('001-002-3' → '001-002-0000003', ver funcCompletarUltimoGrupoMascara en formatos.dart). La máscara dinámica de funcMascara
  /// manda sobre esta (ver getMascara()).
  String?           sMascara;

  /// Clave adicional donde se guarda la etiqueta visible del campo asistido (ej: 'paisEtiqueta' para 'PRY - Paraguay'). El ID del registro elegido va en sClave. Si es null, el campo 
  /// no es asistido.
  String?           sClaveEtiqueta;

  /// Título del diálogo de búsqueda asistida. Default: sEtiqueta.
  String?           sTituloBuscar;

  /// Texto del botón Agregar de la búsqueda asistida (lo usa funcAgregarAsistida). null = el texto traducido de la clave 'abmAgregar' ('Agregar' / 'Ajouter').
  String?           sEtiquetaAgregar;

  /// Texto del aviso que se muestra cuando la búsqueda asistida (funcBuscarAsistida) devuelve null (no hay nada que buscar) o una lista vacía de un campo sin alta rápida. null =
  /// el texto traducido de la clave 'abmNoEncontrado' ('No se encontró ningún registro'). Ej: el Timbrado N° de Compras avisa que falta el Proveedor o la Fecha de la compra.
  String?           sMensajeSinOpciones;

  /// Valor con el que se inicializa el campo al agregar un registro (ej: 'S' para los campos que se crean con "Sí").
  String?           sValorDefecto;

  // ── Funciones de comportamiento ──────────────────────────────────────────

  /// Habilitación dinámica: devuelve true si el campo debe estar habilitado, según los valores actuales de todos los campos del formulario.
  final bool Function(Map<String, String> mapValores)? funcActualizarEstado;

  /// Máscara de entrada dinámica, según los valores actuales del formulario (ej: el número de documento según el tipo de documento elegido). Si devuelve null, se usa sMascara.
  final String? Function(Map<String, String> mapValores)? funcMascara;

  /// Validación específica del campo. Recibe el valor y el idioma actual.
  final String? Function(String sValor, String sIdioma)? funcValidarCampo;

  /// Validación al perder el foco (opcional). Recibe el valor, el idioma actual y los valores actuales del formulario (mapValores, para las validaciones cruzadas que dependen de
  /// otros campos, como «la Factura N° es de otro cliente»). Si devuelve un mensaje, se muestra y el foco vuelve al campo. Se usa para validaciones que conviene avisar apenas el
  /// usuario sale del campo.
  final String? Function(String sValor, String sIdioma, Map<String, String> mapValores)? funcValidarAlPerderFoco;

  /// Búsqueda asistida (ENTER sobre campo vacío → lista). Recibe los valores actuales del formulario (mapValores) para filtrar las opciones (ej: las cuentas del ejercicio y la
  /// sucursal elegidos). Devuelve [{id, etiqueta}, ...], una lista vacía o null: null = no hay nada que buscar (se muestra el aviso "No se encontró ningún registro"); lista vacía =
  /// la celda no tiene opciones en este contexto (ej: la Subc. de una cuenta asentable, que nunca tiene subcuentas: no se muestra aviso y ENTER avanza como TAB). Al elegir, el
  /// widget guarda el id en sClave y la etiqueta en sClaveEtiqueta; en la grilla editable de detalles, además, cada clave adicional de la opción elegida (ej: subcuenta,
  /// nombreCuenta) se guarda en la fila con ese mismo nombre. Si es null, el campo se comporta como texto normal.
  final Future<List<Map<String, String>>?> Function(Map<String, String> mapValores)? funcBuscarAsistida;

  /// Alta rápida desde la búsqueda asistida (botón Agregar del diálogo). Recibe los valores actuales del formulario (mapValores) para prellenar el registro nuevo (ej: el
  /// proveedor de la compra) y devuelve la opción del registro grabado ({id, etiqueta}, con la misma forma que las de funcBuscarAsistida) para que el diálogo la elija, o null
  /// si se canceló el alta. La ventana de alta la abre esta función (ver funcMostrarVentanaFormulario). Si es null, la búsqueda no muestra el botón Agregar.
  final Future<Map<String, String>?> Function(Map<String, String> mapValores)? funcAgregarAsistida;

  /// Aviso del campo cuando la búsqueda asistida (funcBuscarAsistida) no tiene nada que listar, calculado con los valores actuales del formulario (mapValores): se consulta antes de
  /// sMensajeSinOpciones y del texto traducido de 'abmNoEncontrado' ('No se encontró ningún registro'). Uso: la Factura N° de Retenciones a Clientes (falta el Cliente o el
  /// Ejercicio, o el cliente no tiene ninguna Factura en ese Ejercicio). Si es null se usa sMensajeSinOpciones.
  final String? Function(Map<String, String> mapValores)? funcMensajeSinOpciones;

  /// Aviso al elegir una opción de un campo de lista (opcional): lo llama ClaseCampoFormulario._elegirDeLista cuando ELIGE EL USUARIO (clic o ENTER dentro del menú desplegable, o la
  /// letra pulsada de ClaseComboPorLetra) con el valor que mostraba el campo, el valor elegido y los valores actuales del formulario. No cambia nada por sí mismo (el valor lo aplica
  /// funcAlCambiar como siempre) y nunca se llama al cargar un registro ni al mover el foco. Uso: el recordatorio de verificar "Enviar a Marangatú" al pasar Factura electrónica de Sí a
  /// No en Compras (regla 38 de 00_03_01_ABMs). Si es null, el campo no avisa nada al elegir.
  final void Function(String sValorAnterior, String sValorNuevo, Map<String, String> mapValores)? funcAlElegirLista;

  /// Desglose al salir del campo (opcional): devuelve VARIAS claves del formulario para aplicar de una vez. La clave propia de este campo sigue el mismo camino que
  /// funcAlPerderFoco (texto del control, formato con máscara, aviso al formulario y valor a validar al salir) y las demás se avisan con funcAlCambiarConClave, que recalcula
  /// los totales y los espejos con funcActualizarCampos. Solo se llama si el usuario cambió el valor del campo mientras tenía el foco (no al teclear y no al pasar por el
  /// campo sin editarlo). Uso: el desglose del I.V.A. incluido en "Gravadas 10%" y "Gravadas 5%" de Compras y Ventas (ClaseIvaDesglose, lib/generales/varios/iva_desglose.dart;
  /// regla 31 de 00_03_01_ABMs). Si es null, el campo no desglosa nada.
  final Map<String, String>? Function(String sValor, Map<String, String> mapValores)? funcAlPerderFocoCampos;

  /// Resolución silenciosa del texto escrito en la celda asistida escribible de la grilla editable de detalles, al salir de la celda (sin ventana). Recibe los valores del formulario
  /// (cabecera + fila) y el texto escrito; devuelve el resultado de la resolución (ClaseResolucionAsistida): las claves de la fila a actualizar (ej: {cuenta: '1.01', subcuenta:
  /// '00001', nombreCuenta: 'Caja'}) o null si no hubo cambios, y bError = true cuando la resolución detectó un error (la pantalla muestra su ventana de aviso y,
  /// al cerrarla, la celda recupera el foco: el foco permanece en el campo donde ocurrió el error y no se avanza a la celda siguiente). Si está definida, la celda se dibuja
  /// escribible (el usuario escribe el código) en lugar de solo lectura con búsqueda.
  final Future<ClaseResolucionAsistida?> Function(Map<String, String> mapValores, String sTexto)? funcResolverAsistida;

  /// Sangría visual de esta columna en la grilla lateral de registros: espacios en blanco que se dibujan ANTES del texto de la celda (ej: el nombre de la cuenta del Plan de
  /// Cuentas, sangrado por nivel: (nivel - 1) * 2). Es solo visual: el texto que la grilla usa para ordenar, buscar y copiar no cambia (ver getSangriaGrilla). Si es null, la
  /// celda no lleva sangría.
  final int Function(Map<String, dynamic> oRegistro)? funcSangriaGrilla;

  // ── Título en la grilla lateral ──────────────────────────────────────────

  /// Título de la columna de este campo en la grilla lateral de registros de los formularios ABM. Default: sEtiqueta (el texto del formulario).
  String getEtiquetaGrilla() => sEtiquetaGrilla ?? sEtiqueta;

  // ── Texto visible del valor en la grilla lateral ─────────────────────────

  /// Texto que muestra la grilla lateral para el valor guardado de este campo (ver getTextoGrilla, que es el punto de entrada de la grilla). En los campos de lista y de casillas
  /// traduce el código guardado con la MISMA correspondencia del combo (listValores → listOpciones; ej: 'S' → 'Sí', 'L' → 'Local', el ID del tipo de documento → 'R.U.C.'); en
  /// el resto devuelve el valor tal cual. Regla 28 de 00_03_02_ABMs: la grilla nunca muestra un código interno ni un _IDENTI, siempre el texto que ve el usuario.
  String getTextoValor(String sValor) {
    final List<String> listOp = listOpciones ?? const <String>[];
    final List<String> listVa = listValores  ?? listOp;
    if (sValor.isEmpty || listOp.isEmpty || listVa.isEmpty) return sValor;
    if (oTipo == EnumTipoCampoAbm.casillas) {
      // En las casillas el valor guardado son los códigos marcados separados por coma (ej: 'FAC,NCR' → 'Factura, Nota de crédito').
      return sValor
          .split(',')
          .map((String s) {
            final int i = listVa.indexOf(s.trim());
            return (i >= 0 && i < listOp.length) ? listOp[i] : s;
          })
          .join(', ');
    }
    if (oTipo != EnumTipoCampoAbm.lista) return sValor;
    final int i = listVa.indexOf(sValor);
    return (i >= 0 && i < listOp.length) ? listOp[i] : sValor;
  }

  /// Texto que muestra la grilla lateral para este campo en el registro indicado (regla 28 de 00_03_02_ABMs). En los campos asistidos (con sClaveEtiqueta) es el NOMBRE de la
  /// etiqueta visible, sin el código ni el guion ('ASU - ASUNCION' → 'ASUNCION', 'MA0001 - MARIA BENITEZ' → 'MARIA BENITEZ': ver getNombreDeEtiqueta); en los demás, el valor
  /// guardado pasado por getTextoValor (listas y casillas traducidas, el resto tal cual). Lo usan las celdas, el menú contextual, el orden y la búsqueda de la grilla.
  String getTextoGrilla(Map<String, dynamic> oRegistro) {
    if (sClaveEtiqueta != null) return getNombreDeEtiqueta((oRegistro[sClaveEtiqueta] ?? '').toString());
    return getTextoValor((oRegistro[sClave] ?? '').toString());
  }

  /// Nombre de la etiqueta visible de un campo asistido: las vistas *_CN* de Firebird arman la etiqueta como "Código - Nombre" (ej: 'ASU - ASUNCION', 'MA0001 - MARIA
  /// BENITEZ') y en la grilla lateral el código y el guion son innecesarios, así que se muestra solo el nombre. Se corta en el primer ' - ' (un nombre con guion se conserva
  /// completo); si la etiqueta no trae el separador o no queda nombre, se devuelve la etiqueta tal cual (así la celda nunca queda vacía si había algo que mostrar).
  static String getNombreDeEtiqueta(String sEtiqueta) {
    final int iSeparador = sEtiqueta.indexOf(_sSeparadorEtiqueta);
    if (iSeparador < 0) return sEtiqueta;
    final String sNombre = sEtiqueta.substring(iSeparador + _sSeparadorEtiqueta.length).trim();
    return sNombre.isEmpty ? sEtiqueta : sNombre;
  }

  /// Separador de la etiqueta visible de los campos asistidos ("Código - Nombre" en las vistas *_CN* de Firebird).
  static const String _sSeparadorEtiqueta = ' - ';

  /// Espacios en blanco que la grilla lateral dibuja antes del texto de esta celda (ver funcSangriaGrilla). 0 si el campo no define sangría o si el registro no aplica.
  int getSangriaGrilla(Map<String, dynamic> oRegistro) => funcSangriaGrilla?.call(oRegistro) ?? 0;

  // ── Máscara efectiva ─────────────────────────────────────────────────────

  /// Máscara de entrada que realmente se aplica al campo: la dinámica de funcMascara (según los valores actuales del formulario, ej: el número de documento según el tipo de
  /// documento elegido) manda sobre sMascara; si no hay, es sMascara y, si tampoco hay, null. Único punto de cambio: lo usan el campo de formulario (para dibujar, enmascarar al
  /// teclear y completar el último grupo al salir) y el grabado de los formularios (para completar el último grupo antes de validar).
  String? getMascara(Map<String, String> mapValores) {
    return funcMascara?.call(mapValores) ?? sMascara;
  }

  // ── Anchos ────────────────────────────────────────────────────────────────

  /// Ancho real de un carácter del texto de los campos, en píxeles ya escalados. Lo fija medirAnchoCaracter() al empezar cada dibujado: se mide con TextPainter y el MISMO estilo con 
  /// el que se dibuja el texto, así que contempla la fuente real, las escalas y el entorno. Si vale 0 (antes de la primera medición) los anchos usan la estimación de ClaseGenLayout.
  static double dAnchoCaracterReal = 0;

  /// Mide dAnchoCaracterReal con el estilo del campo (textoCampo) y la escala de texto del entorno (MediaQuery). La llama ClaseFormularioCampos.build antes de calcular los anchos de
  ///  los campos (regla UI/UX: el valor del campo nunca se corta, en ningún entorno).
  static void medirAnchoCaracter(BuildContext oContexto) {
    const int    iMuestra = 10;
    final TextPainter oMedidor = TextPainter(
      text          : TextSpan(text: '0' * iMuestra, style: ClaseGenEstilosTexto.textoCampo(oContexto)),
      textScaler    : MediaQuery.textScalerOf(oContexto),
      textDirection : TextDirection.ltr,
    )..layout();
    dAnchoCaracterReal = oMedidor.width / iMuestra;
    oMedidor.dispose();
  }

  /// Ancho de la etiqueta del campo dentro de un formulario (incluye el asterisco de los obligatorios y el padding derecho). Si iAnchoEtiqueta es 0 usa el ancho general (ClaseGenLayout.dAnchoEtiquetaCampo);
  double getAnchoEtiqueta() {
    final double dBase = (iAnchoEtiqueta <= 0) ? ClaseGenLayout.dAnchoEtiquetaCampo : iAnchoEtiqueta * ClaseGenLayout.dAnchoCaracter;
    return dBase * ClaseGenEstilosTexto.dFactorTexto * ClaseGenLayout.dEscala;
  }

  /// Ancho del campo dentro de un formulario (incluye los iconos laterales). sMascaraEfectiva es la máscara que realmente se muestra (la dinámica de funcMascara manda sobre sMascara);
  /// si es null se usa la del campo. Es la única fuente del ancho de los campos: lo usan los formularios y la grilla editable de detalles.
  double getAnchoCampo({String? sMascaraEfectiva}) {
    final int iCaracteres =
        (sMascaraEfectiva ?? sMascara)?.length ?? iAnchoCaracteres;
    // El ancho por carácter sale de la medición real (dAnchoCaracterReal, ya escalada): solo si aún no se midió se usa la estimación de ClaseGenLayout.dAnchoCaracter escalada con 
    // texto grande y ventana.
    final double dAnchoTexto = iCaracteres *
        ((dAnchoCaracterReal > 0)
            ? dAnchoCaracterReal
            : ClaseGenLayout.dAnchoCaracter * ClaseGenEstilosTexto.dFactorTexto * ClaseGenLayout.dEscala);
    switch (oTipo) {
      case EnumTipoCampoAbm.comentario:
        return ClaseGenLayout.dAnchoCampoComentario;
      case EnumTipoCampoAbm.casillas:
      case EnumTipoCampoAbm.lista:
        // dAnchoExtraLista cubre la flecha (32 px), el padding interno (24 px) y el borde (2 px): sin margen extra (ancho mínimo, spec 00_03_01 regla 6).
        return dAnchoTexto + ClaseGenLayout.dAnchoExtraLista;
      case EnumTipoCampoAbm.fecha:
      case EnumTipoCampoAbm.hora:
        // Fila: texto + padding + borde, botón del calendario/reloj (dAnchoBotonCalendario) y botón "X" (dAnchoBotonBorrarCampo), separados por 4 px. Antes se reservaban 48 px para 
        // ambos botones y el campo sobraba unos 2 caracteres (ancho mínimo, spec 00_03_01 regla 6).
        return dAnchoTexto
               + ClaseGenEspacios.dEspacio24 + ClaseGenLayout.dAnchoBordeCampo
               + ClaseGenLayout.dAnchoBotonCalendario
               + ClaseGenLayout.dAnchoBotonBorrarCampo
               + ClaseGenEspacios.dEspacio04;
      case EnumTipoCampoAbm.logico:
      case EnumTipoCampoAbm.numero:
        // Los números conservan el margen de seguridad de 24 px: el área de texto real del control queda unos píxeles más corta que esta cuenta (el hueco de la "X" y el padding que 
        // dibuja el decorador de Material), y en web el valor formateado (ej: "2.026") se dibuja más ancho de lo que mide TextPainter.
        return dAnchoTexto + ClaseGenLayout.dMargenTextoCampo
               + ClaseGenEspacios.dEspacio12 + ClaseGenEspacios.dEspacio01
               + ClaseGenLayout.dAnchoSuffixBorrar
               + ClaseGenLayout.dAnchoBordeCampo;
      case EnumTipoCampoAbm.texto:
        // Regla UI/UX (ancho mínimo, spec 00_03_01 regla 6): el campo de texto ocupa exactamente sus caracteres más el hueco de la "X" (18 + 3 px por lado), los paddings 
        // (12 px izquierda, 1 px derecha) y el borde, más solo 8 px de margen por el desfase de dibujo en web (antes 24 px: sobraban ~2 caracteres).
        return dAnchoTexto + ClaseGenEspacios.dEspacio08
               + ClaseGenEspacios.dEspacio12 + ClaseGenEspacios.dEspacio01
               + ClaseGenLayout.dAnchoSuffixBorrar
               + ClaseGenLayout.dAnchoBordeCampo;
    }
  }

  /// Ancho de la columna de este campo dentro de la grilla editable de detalles (sin iconos: el borrado es por fila completa). La columna es de ancho fijo, por eso usa la máscara 
  /// estática del campo.
  double getAnchoColumna() {
    final int iCaracteres = sMascara?.length
        ?? (iAnchoVisible > 0 ? iAnchoVisible : iAnchoCaracteres);
    // Mismo escalamiento que getAnchoCampo: el texto de las celdas también
    // crece con el modo texto grande.
    return iCaracteres * ClaseGenLayout.dAnchoCaracter
           * ClaseGenEstilosTexto.dFactorTexto
           * ClaseGenLayout.dEscala
           + ClaseGenEspacios.dEspacio48;
  }

  // ── Alineación ───────────────────────────────────────────────────────────

  /// Alineación de la columna de este campo en la grilla lateral de registros. Si no se indicó oAlineacion se usa la alineación por tipo de dato: números a la derecha y el resto a la 
  /// izquierda (regla 00_03_01).
  EnumAlineacion getAlineacion() {
    return oAlineacion
        ?? ((oTipo == EnumTipoCampoAbm.numero)
            ? EnumAlineacion.derecha
            : EnumAlineacion.izquierda);
  }

}
