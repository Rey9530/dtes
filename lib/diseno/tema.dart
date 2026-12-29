import 'package:flutter/material.dart';

import 'colores.dart';
import 'textos.dart';

/// Tema para lo que dibuja Flutter: calendarios, relojes y avisos del sistema.
final tema = ThemeData(
  fontFamily: 'Inter',
  scaffoldBackgroundColor: Colores.fondo,
  colorScheme: ColorScheme.fromSeed(
    seedColor: Colores.enlace,
    primary: Colores.enlace,
    error: Colores.error,
    surface: Colores.tarjeta,
    onSurface: Colores.texto,
  ),
  textTheme: TextTheme(bodyMedium: texto(16), bodyLarge: texto(16)),
);
