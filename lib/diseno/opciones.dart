import 'package:flutter/material.dart';

import 'colores.dart';
import 'icono.dart';
import 'textos.dart';

/// Opción en forma de píldora; la elegida lleva marca, borde y fondo verdes.
class OpcionPildora extends StatelessWidget {
  const OpcionPildora(this.rotulo, {super.key, required this.activa, required this.alTocar, this.marca = true});

  final String rotulo;
  final bool activa;
  final VoidCallback? alTocar;

  /// Dibuja la marca de verificación en la opción elegida.
  final bool marca;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: activa,
    child: Material(
      color: activa ? Colores.exito : Colores.tarjeta,
      shape: StadiumBorder(
        side: activa ? const BorderSide(color: Colores.enlace, width: 2) : const BorderSide(color: Colores.bordeCampo),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: alTocar,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 4,
              children: [
                if (activa && marca) const Icono('check-line', tamano: 18, color: Colores.enlace),
                Flexible(
                  child: Text(
                    rotulo,
                    textAlign: TextAlign.center,
                    style: texto(15, color: activa ? Colores.enlace : Colores.texto, peso: activa ? negrita : media),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Varias píldoras del mismo ancho; se elige una.
class GrupoOpciones<T> extends StatelessWidget {
  const GrupoOpciones({super.key, this.etiqueta, required this.opciones, required this.actual, required this.alElegir});

  final String? etiqueta;
  final List<(T, String)> opciones;
  final T actual;
  final ValueChanged<T>? alElegir;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      if (etiqueta != null) Text(etiqueta!, style: texto(14, peso: negrita)),
      Row(
        spacing: 8,
        children: [
          for (final (valor, rotulo) in opciones)
            Expanded(
              child: OpcionPildora(
                rotulo,
                activa: valor == actual,
                alTocar: alElegir == null ? null : () => alElegir!(valor),
              ),
            ),
        ],
      ),
    ],
  );
}

/// Barra de avance con «Paso n de m».
class Pasos extends StatelessWidget {
  const Pasos({super.key, required this.nombres, required this.actual});

  final List<String> nombres;

  /// Empieza en 0.
  final int actual;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
    decoration: const BoxDecoration(
      color: Colores.tarjeta,
      border: Border(bottom: BorderSide(color: Colores.linea)),
    ),
    child: Column(
      spacing: 8,
      children: [
        Row(
          spacing: 6,
          children: [for (var i = 0; i < nombres.length; i++) Expanded(child: _Tramo(activo: i <= actual))],
        ),
        Row(
          children: [
            Expanded(
              child: Text(nombres[actual], style: texto(15, peso: negrita)),
            ),
            Text('Paso ${actual + 1} de ${nombres.length}', style: apagado(14)),
          ],
        ),
      ],
    ),
  );
}

/// Avance de la venta: cada paso con su nombre.
class PasosVenta extends StatelessWidget {
  const PasosVenta({super.key, required this.actual});

  /// Empieza en 0.
  final int actual;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
    decoration: const BoxDecoration(
      color: Colores.tarjeta,
      border: Border(bottom: BorderSide(color: Colores.linea)),
    ),
    child: Row(
      spacing: 8,
      children: [
        for (final (i, nombre) in const ['Productos', 'Cliente', 'Cobro'].indexed)
          Expanded(
            child: Semantics(
              selected: i == actual,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  _Tramo(activo: i <= actual),
                  Row(
                    spacing: 4,
                    children: [
                      if (i < actual) const Icono('check-line', tamano: 16, color: Colores.enlace),
                      Flexible(
                        child: Text(
                          i < actual ? nombre : '${i + 1}. $nombre',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: i == actual ? texto(14, peso: negrita) : apagado(14, peso: media),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

class _Tramo extends StatelessWidget {
  const _Tramo({required this.activo});

  final bool activo;

  @override
  Widget build(BuildContext context) => Container(
    height: 4,
    decoration: BoxDecoration(color: activo ? Colores.enlace : Colores.linea, borderRadius: BorderRadius.circular(2)),
  );
}
