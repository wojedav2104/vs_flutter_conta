import '../utilitarios/formatos.dart';

/// Desglose del I.V.A. incluido en un importe (regla 31 de 00_03_01_ABMs): lo que el usuario escribe en "Gravadas 10%" o "Gravadas 5%" de Compras y Ventas trae el I.V.A.
/// adentro, así que al salir del campo se separa en la base gravada y el I.V.A. Punto único de la aritmética (los factores 11 y 21) y de los nombres de las claves.
abstract final class ClaseIvaDesglose {

  /// Desglose de "Gravadas 10%": el importe escrito es la base más el I.V.A. al 10 % → Gravadas 10% = importe / 11 * 10 e I.V.A. 10% = importe / 11 (550.000 → 500.000 y 50.000).
  static Map<String, String>? desglosarGravadas10(String sValor) => _desglosar(sValor, 'gravadas10', 'iva10', 11, 10);

  /// Desglose de "Gravadas 5%": el importe escrito es la base más el I.V.A. al 5 % → Gravadas 5% = importe / 21 * 20 e I.V.A. 5% = importe / 21 (210.000 → 200.000 y 10.000).
  static Map<String, String>? desglosarGravadas5(String sValor) => _desglosar(sValor, 'gravadas5', 'iva5', 21, 20);

  /// Separa el importe escrito (con el I.V.A. incluido) en la base y el I.V.A., con redondeo normal a entero: los campos no admiten decimales y con los denominadores 11 y 21
  /// nunca hay empates en ,5, así que la base más el I.V.A. suman siempre el importe escrito. Devuelve null si el campo está vacío, no es un número o es 0: en ese caso no se
  /// toca el I.V.A. que el usuario haya escrito. El mapa lleva las dos claves listas para devolverlas desde ClaseCampoAbm.funcAlPerderFocoCampos.
  static Map<String, String>? _desglosar(String sValor, String sClaveBase, String sClaveIva, int iDenominador, int iFactorBase) {
    final double? dImporte = funcParsearNumero(sValor);
    if (dImporte == null || dImporte <= 0) return null;
    final String sBase = funcFormatearNumeroPlano((dImporte / iDenominador * iFactorBase).roundToDouble());
    final String sIva  = funcFormatearNumeroPlano((dImporte / iDenominador).roundToDouble());
    return <String, String>{
      sClaveBase : sBase,
      sClaveIva  : sIva,
    };
  }

}
