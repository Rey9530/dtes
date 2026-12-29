import 'package:flutter/material.dart';

import 'colores.dart';
import 'icono.dart';
import 'textos.dart';

/// Etiqueta de estado. Siempre lleva icono y texto, no solo color.
class Etiqueta extends StatelessWidget {
  const Etiqueta._(this.icono, this.rotulo, this.color, this.fondo);

  const Etiqueta.procesada() : this._('checkbox-circle-fill', 'Procesada', Colores.enlace, Colores.exito);
  const Etiqueta.pagado() : this._('checkbox-circle-fill', 'Pagado', Colores.enlace, Colores.exito);
  const Etiqueta.anulada() : this._('close-circle-fill', 'Anulada', Colores.error, Colores.errorFondo);
  const Etiqueta.pendiente() : this._('time-line', 'Pendiente', Colores.alertaTexto, Colores.alertaFondo);
  const Etiqueta.errorDte() : this._('error-warning-fill', 'Error en DTE', Colores.alertaTexto, Colores.alertaFondo);
  const Etiqueta.procesando() : this._('time-line', 'Procesando', Colores.texto2, Colores.neutro);
  const Etiqueta.abonoParcial() : this._('pie-chart-2-line', 'Abono parcial', Colores.texto2, Colores.neutro);
  const Etiqueta.enContingencia() : this._('file-list-3-line', 'En contingencia', Colores.texto2, Colores.neutro);

  /// Días que faltan para el vencimiento; negativo si ya venció.
  factory Etiqueta.vencimiento(int dias) => switch (dias) {
    < 0 => Etiqueta._('error-warning-fill', 'Vencida ${_dias(-dias)}', Colores.error, Colores.errorFondo),
    0 => const Etiqueta._('time-line', 'Hoy', Colores.alertaTexto, Colores.alertaFondo),
    <= 7 => Etiqueta._('time-line', _dias(dias), Colores.alertaTexto, Colores.alertaFondo),
    _ => Etiqueta._('calendar-line', _dias(dias), Colores.enlace, Colores.exito),
  };

  static String _dias(int n) => n == 1 ? '1 día' : '$n días';

  final String icono;
  final String rotulo;
  final Color color;
  final Color fondo;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(6, 3, 9, 3),
    decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(999)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icono(icono, tamano: 15, color: color),
        Flexible(
          child: Text(
            rotulo,
            style: texto(13, color: color, peso: negrita),
          ),
        ),
      ],
    ),
  );
}
