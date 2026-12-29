import 'package:flutter/material.dart';

import 'colores.dart';
import 'icono.dart';
import 'textos.dart';

/// Tarjeta blanca con borde.
class Tarjeta extends StatelessWidget {
  const Tarjeta({super.key, required this.child, this.relleno = const EdgeInsets.all(16)});

  /// Tarjeta con sus elementos en columna, estirados al ancho.
  Tarjeta.columna({
    super.key,
    required List<Widget> children,
    double separacion = 10,
    this.relleno = const EdgeInsets.all(16),
  }) : child = Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: separacion, children: children);

  /// Tarjeta con una lista de filas separadas por líneas.
  Tarjeta.lista({super.key, required List<Widget> filas})
    : relleno = EdgeInsets.zero,
      child = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, fila) in filas.indexed) ...[if (i > 0) const Linea(), fila],
        ],
      );

  final Widget child;
  final EdgeInsets relleno;

  @override
  Widget build(BuildContext context) => Material(
    color: Colores.tarjeta,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Colores.linea),
    ),
    child: Padding(padding: relleno, child: child),
  );
}

/// Línea separadora de 1 px.
class Linea extends StatelessWidget {
  const Linea({super.key});

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Colores.linea,
    child: SizedBox(width: double.infinity, height: 1),
  );
}

/// Fila que se toca y lleva a otra pantalla: icono, texto y flecha.
class FilaEnlace extends StatelessWidget {
  const FilaEnlace(this.rotulo, {super.key, required this.icono, required this.alTocar, this.alto = 60});

  final String rotulo;
  final String icono;
  final VoidCallback alTocar;
  final double alto;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: alTocar,
    child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: alto),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        child: Row(
          spacing: 14,
          children: [
            Icono(icono, color: Colores.enlace),
            Expanded(
              child: Text(rotulo, style: texto(16, peso: negrita)),
            ),
            const Icono('arrow-right-s-line', tamano: 24, color: Colores.texto2),
          ],
        ),
      ),
    ),
  );
}

/// Dato a la izquierda y valor a la derecha.
class ParValor extends StatelessWidget {
  const ParValor(this.nombre, this.valor, {super.key});

  final String nombre;
  final String valor;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      spacing: 12,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(nombre, style: apagado(15)),
        Flexible(
          child: Text(valor, textAlign: TextAlign.right, style: texto(15)),
        ),
      ],
    ),
  );
}

/// Total destacado de un documento.
class FilaTotal extends StatelessWidget {
  const FilaTotal(this.valor, {super.key, this.nombre = 'Total', this.tamano = 19});

  final String nombre;
  final String valor;
  final double tamano;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      spacing: 12,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(nombre, style: texto(16, peso: negrita)),
        ),
        Text(valor, style: importe(tamano)),
      ],
    ),
  );
}

/// Encabezado de una lista: título a la izquierda y detalle a la derecha.
class EncabezadoLista extends StatelessWidget {
  const EncabezadoLista(this.nombre, this.detalle, {super.key});

  final String nombre;
  final String detalle;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(child: Text(nombre, style: titulo(15))),
      Flexible(
        child: Text(detalle, textAlign: TextAlign.right, style: apagado(13)),
      ),
    ],
  );
}

/// Círculo con iniciales.
class Avatar extends StatelessWidget {
  const Avatar(this.iniciales, {super.key, this.tamano = 44});

  final String iniciales;
  final double tamano;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: tamano,
      height: tamano,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: Colores.oscuro2, shape: BoxShape.circle),
      child: Text(
        iniciales,
        textScaler: TextScaler.noScaling,
        style: titulo(tamano > 50 ? 22 : 17, color: Colores.sobreOscuro),
      ),
    ),
  );
}
