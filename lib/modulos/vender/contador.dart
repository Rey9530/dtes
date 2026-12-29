import 'package:flutter/material.dart';

import '../../diseno/diseno.dart';

/// Cantidad con botones − y +.
class Contador extends StatelessWidget {
  const Contador(this.cantidad, {super.key, required this.alRestar, required this.alSumar, this.alEscribir});

  final int cantidad;

  /// `null` desactiva el botón.
  final VoidCallback? alRestar;
  final VoidCallback alSumar;

  /// Tocar el número permite escribir la cantidad.
  final VoidCallback? alEscribir;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(
      color: Colores.tarjeta,
      shape: const StadiumBorder(side: BorderSide(color: Colores.bordeCampo)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BotonIcono(
          'subtract-line',
          'Restar',
          tamano: 20,
          color: alRestar == null ? Colores.bordeCampo : Colores.texto,
          alTocar: alRestar,
        ),
        Semantics(
          button: alEscribir != null,
          label: 'Cantidad',
          child: InkWell(
            onTap: alEscribir,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 24, minHeight: 48),
              child: Center(
                widthFactor: 1,
                child: Text('$cantidad', style: texto(16, peso: negrita)),
              ),
            ),
          ),
        ),
        BotonIcono('add-line', 'Sumar', tamano: 20, alTocar: alSumar),
      ],
    ),
  );
}
