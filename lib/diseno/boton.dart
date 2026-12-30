import 'package:flutter/material.dart';

import 'colores.dart';
import 'icono.dart';
import 'textos.dart';

enum TipoBoton { principal, secundario, peligro, texto, textoPeligro, sobreOscuro }

/// Botón del diseño. Sin `alTocar` queda desactivado; `ocupado` muestra el girador y no deja tocar.
class Boton extends StatelessWidget {
  const Boton(
    this.rotulo, {
    super.key,
    required this.alTocar,
    this.tipo = TipoBoton.principal,
    this.icono,
    this.ocupado = false,
    this.alto = 48,
    this.tamanoTexto = 16,
    this.margen = 20,
    this.identificador,
  });

  final String rotulo;
  final VoidCallback? alTocar;
  final TipoBoton tipo;
  final String? icono;
  final bool ocupado;
  final double alto;
  final double tamanoTexto;
  final double margen;

  /// Nombre fijo para las pruebas con Maestro. No se lee en voz alta.
  final String? identificador;

  @override
  Widget build(BuildContext context) {
    final activo = alTocar != null && !ocupado;
    final conDegradado = activo && tipo == TipoBoton.principal;
    final (Color fondo, Color frente, Color? borde) = switch (tipo) {
      TipoBoton.texto || TipoBoton.textoPeligro when !activo => (Colors.transparent, Colores.texto2, null),
      _ when !activo => (Colores.desactivado, Colores.texto2, null),
      TipoBoton.principal => (Colors.transparent, Colores.tinta, null),
      TipoBoton.secundario => (Colores.tarjeta, Colores.texto, Colores.bordeBoton),
      TipoBoton.peligro => (Colores.error, Colors.white, null),
      TipoBoton.texto => (Colors.transparent, Colores.enlace, null),
      TipoBoton.textoPeligro => (Colors.transparent, Colores.error, null),
      TipoBoton.sobreOscuro => (Colors.transparent, Colores.sobreOscuro, Colores.sobreOscuro2),
    };

    return Semantics(
      container: true,
      identifier: identificador,
      button: true,
      enabled: activo,
      liveRegion: ocupado,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            // Un color transparente junto al degradado lo haría invisible.
            color: conDegradado ? null : fondo,
            gradient: conDegradado ? Colores.degradado : null,
            border: borde == null ? null : Border.all(color: borde),
            borderRadius: BorderRadius.circular(999),
          ),
          child: InkWell(
            onTap: activo ? alTocar : null,
            borderRadius: BorderRadius.circular(999),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: alto, minWidth: 48),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: margen, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 8,
                  children: [
                    if (ocupado)
                      Girador(color: frente)
                    else if (icono != null)
                      Icono(icono!, tamano: 20, color: frente),
                    Flexible(
                      child: Text(
                        rotulo,
                        textAlign: TextAlign.center,
                        style: texto(tamanoTexto, color: frente, peso: negrita),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón que solo lleva un icono. `nombre` es lo que lee el lector de pantalla.
class BotonIcono extends StatelessWidget {
  const BotonIcono(
    this.icono,
    this.nombre, {
    super.key,
    required this.alTocar,
    this.color = Colores.texto,
    this.tamano = 24,
  });

  final String icono;
  final String nombre;
  final VoidCallback? alTocar;
  final Color color;
  final double tamano;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: alTocar,
    tooltip: nombre,
    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
    padding: EdgeInsets.zero,
    icon: Icono(icono, tamano: tamano, color: alTocar == null ? Colores.bordeCampo : color),
  );
}

/// Botón cuadrado de filtros, junto a un buscador.
class BotonFiltros extends StatelessWidget {
  const BotonFiltros({super.key, required this.alTocar});

  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Filtros',
    child: Material(
      color: Colores.tarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: const BorderSide(color: Colores.bordeCampo),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: const SizedBox.square(
          dimension: 52,
          child: Center(child: Icono('equalizer-line', color: Colores.texto)),
        ),
      ),
    ),
  );
}
