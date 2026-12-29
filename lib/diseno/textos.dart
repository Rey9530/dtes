import 'package:flutter/material.dart';

import 'colores.dart';

const negrita = FontWeight.w600;
const media = FontWeight.w500;

/// Texto normal (Inter).
TextStyle texto(double tamano, {Color color = Colores.texto, FontWeight peso = FontWeight.w400}) => TextStyle(
  fontFamily: 'Inter',
  fontSize: tamano,
  height: 1.4,
  leadingDistribution: TextLeadingDistribution.even,
  letterSpacing: 0,
  color: color,
  fontWeight: peso,
);

/// Texto secundario, en gris.
TextStyle apagado(double tamano, {FontWeight peso = FontWeight.w400}) =>
    texto(tamano, color: Colores.texto2, peso: peso);

/// Títulos (Sora).
TextStyle titulo(double tamano, {Color color = Colores.texto}) => TextStyle(
  fontFamily: 'Sora',
  fontSize: tamano,
  height: 1.25,
  leadingDistribution: TextLeadingDistribution.even,
  letterSpacing: -0.01 * tamano,
  color: color,
  fontWeight: negrita,
);

/// Importes: Sora con cifras de ancho fijo. `tachado` se usa en documentos anulados.
TextStyle importe(double tamano, {Color color = Colores.texto, bool tachado = false}) => titulo(tamano).copyWith(
  height: 1.2,
  color: tachado ? Colores.texto2 : color,
  decoration: tachado ? TextDecoration.lineThrough : null,
  fontFeatures: const [FontFeature.tabularFigures()],
);
