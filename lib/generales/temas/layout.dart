/// Constantes de layout generales: anchos de referencia, factores de escala, elevaciones y grosores.
/// Complementa a `ClaseGenEspacios` (que solo maneja margins/paddings) y a `ClaseGenRadios` (que solo maneja radios).
abstract final class ClaseGenLayout {

  static const double dAltoBoton                      =   52.0;
  static const double dAltoBotonAbm                   =   48.0;
  static const double dAltoEncabezadoDetalleCompacto  =   36.0;
  static const double dAltoFilaDetalleCompacta        =   48.0;
  static const double dAltoFilaGrillaAbm              =   26.0;
  static const double dAltoReservaVentanaFormulario   =  200.0;   // alto que se descuenta a la ventana del sistema: título, botonera y márgenes del diálogo
  static const double dAltoVentanaFormulario          =  560.0;   // alto por defecto del contenido de la ventana de alta genérica (ClaseVentanaFormulario)
  static const double dAnchoAccionesFila              =  144.0;
  static const double dAnchoBordeCampo                =    2.0;   // borde total de un campo (1 px por lado)
  static const double dAnchoBotonAbm                  =  180.0;
  static const double dAnchoBotonAccionFila           =   40.0;   // botón de acción de una fila de la grilla de detalles (borrar, subir, bajar)
  static const double dAnchoBotonBorrarCampo          =   34.0;   // botón "X" a la derecha de los campos de fecha/hora: icono 18 + 8 px de padding por lado
  static const double dAnchoBotonCalendario           =   48.0;   // botón del selector de fecha/hora: IconButton con ancho mínimo de 48 px
  static const double dAnchoCampoComentario           =  400.0;
  static const double dAnchoCampoFecha                =  180.0;
  static const double dAnchoCampoHora                 =  120.0;
  static const double dAnchoCaracter                  =    8.6;   // ancho de 1 carácter en Roboto Mono
  static const double dAnchoDialogoBuscarAsistido     =  640.0;   // búsqueda asistida: deja lugar al código de cuenta y al árbol de nombres (antes 450)
  static const double dAnchoEtiquetaCampo             =  240.0;   // etiqueta de un campo (antes 220: las etiquetas largas se partían en dos líneas)
  static const double dAnchoExtraLista                =   58.0;   // flecha (32 px) + padding interno (24 px) + borde (2 px) de una lista: sin margen (ancho mínimo, spec 00_03_01 regla 6)
  static const double dAnchoGrillaAbm                 =  280.0;
  static const double dAnchoGrillaRegistros           =  500.0;
  static const double dAnchoIconoBorrar               =   48.0;   // espacio que ocupa el icono "X" de borrado
  static const double dAnchoIconoFlecha               =   32.0;   // espacio que ocupa la flecha de una lista
  static const double dAnchoMaximoColumnaCompacta     =  165.0;
  static const double dAnchoMinimoColumnaCompacta     =   80.0;
  static const double dAnchoMinimoGrillaDetalles      =  700.0;
  static const double dAnchoPaddingCeldaCompacta      =    4.0;
  static const double dAnchoReferencia                = 1366.0;
  static const double dAnchoReservaVentanaFormulario  =  120.0;   // ancho que se descuenta a la ventana del sistema: márgenes del diálogo
  static const double dAnchoSuffixBorrar              =   24.0;   // hueco de la "X" de borrado dentro del campo (icono 18 + 3 px por lado)
  static const double dMargenTextoCampo               =   24.0;   // margen de seguridad del área de texto de los campos (el decorador de Material y el dibujo del texto en web superan la cuenta exacta)
  static const double dAnchoTarjetaLogin              =  420.0;
  static const double dAnchoVentanaFormulario         =  760.0;   // ancho por defecto del contenido de la ventana de alta genérica (ClaseVentanaFormulario)
  static const double dElevacionTarjeta               =    4.0;
  static       double dEscala                         =    1.0;
  static const double dEscalaMinima                   =    0.55;
  static const double dFactorEscalaMax                =    1.3;
  static const double dFactorEscalaMin                =    0.8;
  static const double dGrosorSpinner                  =    2.0;
  static const double dSeparacionCampo                =    8.0;
  static const double dTamanoIconoVentana             =   28.0;

  static const int    iAnchoColumnasMensaje     =   40;
  static const int    iCaracteresGrillaAbierta  =   75;
  static const int    iCaracteresGrillaCerrada  =   25;
  static const int    iFilasPorPagina           =   25;

  static const int    iMaxCaracteresColumnaGrilla  =   25;   // tope de caracteres de una columna de la grilla lateral: un dato más largo se ve cortado con puntos suspensivos
  static const int    iMinCaracteresColumnaParcial =    4;   // mínimo de la columna recortada al espacio que sobra en la grilla lateral: 3 caracteres visibles + los puntos suspensivos

  /// Ancho mínimo de la grilla lateral de los ABM (lo que ocupa minimizada). Es también el ancho de su barra de abajo en los dos estados de la grilla, así el
  /// botón para expandir/contraer y la paginación (los 4 iconos y el contador «página / total») quedan siempre en la misma posición (regla 31 de 00_03_02_ABMs).
  static double getAnchoGrillaMinima() => dAnchoGrillaRegistros * dEscala;

  /// Recalcula dEscala para una ventana de dAncho x dAlto píxeles lógicos. Toma la menor de las dos proporciones frente al diseño de referencia (1920x1080), nunca agranda por 
  /// encima de 1.0 y usa dEscalaMinima como piso. La llama main.dart al abrir y al redimensionar la ventana.
  static void calcularEscala(double dAncho) {
    double dFactor = dAncho / 1920.0;
    if (dFactor > 1.0)           dFactor = 1.0;
    if (dFactor < dEscalaMinima) dFactor = dEscalaMinima;
    dEscala = dFactor;
  }

}