import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Icono de `assets/iconos`. Es decorativo: el nombre accesible lo da el botón o texto que lo acompaña.
class Icono extends StatelessWidget {
  const Icono(this.nombre, {super.key, this.tamano = 22, this.color});

  final String nombre;
  final double tamano;

  /// Sin color, toma el del texto que lo rodea.
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/iconos/$nombre.svg',
    width: tamano,
    height: tamano,
    excludeFromSemantics: true,
    colorFilter: ColorFilter.mode(color ?? DefaultTextStyle.of(context).style.color!, BlendMode.srcIn),
  );
}

/// Círculo que gira mientras algo se carga.
class Girador extends StatelessWidget {
  const Girador({super.key, this.tamano = 20, required this.color});

  final double tamano;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: tamano,
    child: CircularProgressIndicator(
      strokeWidth: tamano / 9,
      color: color,
      backgroundColor: color.withValues(alpha: 0.25),
      strokeCap: StrokeCap.round,
    ),
  );
}
