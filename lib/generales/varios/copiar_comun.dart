import 'package:flutter/material.dart';

import '../idiomas/idiomas.dart';
import '../modelos/campo_abm.dart';
import '../utilitarios/formatos.dart';
import '../validaciones/cap_validar.dart';
import '../widgets/ventana_formulario.dart';

/// Diálogo «Copiar» (botón Copiar de la botonera del Plan de Cuentas y de Cuentas Asignadas): copia los datos de un ejercicio y una sucursal (origen) a otro ejercicio y
/// otra sucursal (destino).
///
/// Es el único punto de cambio del diálogo: los cuatro campos (Sucursal origen, Sucursal destino, Ejercicio origen y Ejercicio destino), la validación y la ventana genérica
/// (funcMostrarVentanaFormulario, regla 26 de 00_03_01_ABMs) viven acá; cada pantalla solo aporta funcCopiar, que llama a su endpoint de la API y recarga su lista. Las dos
/// sucursales son búsquedas asistidas (el código o identificador de la sucursal va en el campo y el texto 'Código - Nombre' en su sClaveEtiqueta) y los dos ejercicios se
/// escriben con la máscara 9.999.
abstract final class ClaseCopiarComun {

  /// Los 4 campos del diálogo, en el orden de lectura que pidió el usuario: Sucursal origen, Sucursal destino, Ejercicio origen y Ejercicio destino (uno por fila).
  static List<ClaseCampoAbm> crearCampos({
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarSucursales,
    required String sIdioma,
  }) {
    final String sSucursalOrigen  = ClaseIdiomas.getTexto('catCopiarSucursalOrigen', sIdioma);
    final String sSucursalDestino = ClaseIdiomas.getTexto('catCopiarSucursalDestino', sIdioma);
    return <ClaseCampoAbm>[
      ClaseCampoAbm(
        bObligatorio       : true,
        funcBuscarAsistida : funcBuscarSucursales,
        iAnchoCaracteres   : 44,
        oTipo              : EnumTipoCampoAbm.texto,
        sClave             : 'sucursalOrigen',
        sClaveEtiqueta     : 'sucursalOrigenEtiqueta',
        sEtiqueta          : sSucursalOrigen,
        sHint              : ClaseIdiomas.getTexto('catCopiarHintSucursal', sIdioma),
        sTituloBuscar      : sSucursalOrigen,
      ),
      ClaseCampoAbm(
        bObligatorio       : true,
        funcBuscarAsistida : funcBuscarSucursales,
        iAnchoCaracteres   : 44,
        oTipo              : EnumTipoCampoAbm.texto,
        sClave             : 'sucursalDestino',
        sClaveEtiqueta     : 'sucursalDestinoEtiqueta',
        sEtiqueta          : sSucursalDestino,
        sHint              : ClaseIdiomas.getTexto('catCopiarHintSucursal', sIdioma),
        sTituloBuscar      : sSucursalDestino,
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarEjercicio(sValor, ClaseIdiomas.getTexto('catCopiarEjercicioOrigen', sIdioma), sIdioma),
        iAnchoCaracteres : 8,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ejercicioOrigen',
        sEtiqueta        : ClaseIdiomas.getTexto('catCopiarEjercicioOrigen', sIdioma),
        sMascara         : '9.999',
      ),
      ClaseCampoAbm(
        bObligatorio     : true,
        funcValidarCampo : (sValor, sIdioma) => ClaseCapValidar.validarEjercicio(sValor, ClaseIdiomas.getTexto('catCopiarEjercicioDestino', sIdioma), sIdioma),
        iAnchoCaracteres : 8,
        oAlineacion      : EnumAlineacion.centro,
        oTipo            : EnumTipoCampoAbm.numero,
        sClave           : 'ejercicioDestino',
        sEtiqueta        : ClaseIdiomas.getTexto('catCopiarEjercicioDestino', sIdioma),
        sMascara         : '9.999',
      ),
    ];
  }

  /// Validación cruzada del diálogo: el destino no puede ser el mismo ejercicio y la misma sucursal que el origen. El resto lo validan los campos (obligatorios y rango de
  /// los ejercicios) y la API (que el origen tenga datos, que el destino esté vacío y que los datos copiados sean válidos en el destino).
  static String? validarRegistro(Map<String, dynamic> oRegistro, String sIdioma) {
    final String sEjercicioOrigen  = funcNormalizarEjercicio((oRegistro['ejercicioOrigen']  ?? '').toString());
    final String sEjercicioDestino = funcNormalizarEjercicio((oRegistro['ejercicioDestino'] ?? '').toString());
    final String sSucursalOrigen   = (oRegistro['sucursalOrigen']  ?? '').toString().trim();
    final String sSucursalDestino  = (oRegistro['sucursalDestino'] ?? '').toString().trim();
    if (sEjercicioOrigen == sEjercicioDestino && sSucursalOrigen == sSucursalDestino) {
      return ClaseIdiomas.getTexto('catCopiarMismoOrigen', sIdioma);
    }
    return null;
  }

  /// Abre el diálogo «Copiar» con el origen prellenado (el ejercicio y la sucursal que está mostrando la pantalla). funcCopiar recibe el origen y el destino ya normalizados
  /// (el ejercicio con sus 4 dígitos y el identificador de la sucursal, que es lo que espera la API) y devuelve el mensaje de error o null si la copia salió bien; si devuelve
  /// un mensaje la ventana queda abierta con los datos escritos. Devuelve true si la copia se hizo (la ventana se cerró) y false si se canceló.
  static Future<bool> funcMostrarCopiar({
    required BuildContext oContexto,
    required Future<String?> Function(Map<String, String> mapOrigen, Map<String, String> mapDestino) funcCopiar,
    required Future<List<Map<String, String>>?> Function(Map<String, String> mapValores) funcBuscarSucursales,
    required String sEjercicio,
    required String sIdioma,
    required String sSucursal,
    String sSucursalEtiqueta = '',
  }) async {
    final Map<String, String>? mapEscrito = await funcMostrarVentanaFormulario(
      oContexto : oContexto,
      funcGrabar: (Map<String, dynamic> oRegistro) => funcCopiar(
        <String, String>{
          'ejercicio' : funcNormalizarEjercicio((oRegistro['ejercicioOrigen'] ?? '').toString()),
          'sucursal'  : (oRegistro['sucursalOrigen'] ?? '').toString().trim(),
        },
        <String, String>{
          'ejercicio' : funcNormalizarEjercicio((oRegistro['ejercicioDestino'] ?? '').toString()),
          'sucursal'  : (oRegistro['sucursalDestino'] ?? '').toString().trim(),
        },
      ),
      funcValidarRegistro : (Map<String, dynamic> oRegistro) async => validarRegistro(oRegistro, sIdioma),
      listCampos          : crearCampos(funcBuscarSucursales: funcBuscarSucursales, sIdioma: sIdioma),
      mapValoresIniciales : <String, String>{
        'ejercicioOrigen'        : funcNormalizarEjercicio(sEjercicio),
        'sucursalOrigen'         : sSucursal,
        'sucursalOrigenEtiqueta' : sSucursalEtiqueta,
      },
      oIcono       : Icons.copy_outlined,
      sFocoInicial : 'sucursalDestino',
      sIdioma      : sIdioma,
      sTitulo      : ClaseIdiomas.getTexto('catCopiarTitulo', sIdioma),
    );
    return mapEscrito != null;
  }

}
