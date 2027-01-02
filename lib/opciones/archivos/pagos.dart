import 'package:flutter/material.dart';

import '../../generales/idiomas/idiomas.dart';
import '../../generales/preferencias/preferencias.dart';
import '../../generales/varios/pantalla_proximamente.dart';

/// Pantalla de Pagos (Archivos, 1.5 del menú lateral).
///
/// Módulo todavía sin especificaciones ni backend: la pantalla muestra el cartel provisorio «En preparación» y, cuando existan las specs, se arma acá con el mismo patrón de
/// Compras y Ventas (pagos + pagos_campos + pagos_logica + pagos_datos). La ruta ya está registrada en funcGenerarRuta y la opción en el menú lateral, así que el alta del módulo
/// no toca ni el drawer ni ClaseRutas.
class ClasePagos extends StatelessWidget {

  const ClasePagos({
    super.key,
    required this.oPreferencias,
  });

  final ClasePreferencias oPreferencias;

  @override
  Widget build(BuildContext oContexto) {
    return ClasePantallaProximamente(
      oPreferencias : oPreferencias,
      sTitulo       : ClaseIdiomas.getTexto('menuPagos', oPreferencias.getIdioma()),
    );
  }

}
