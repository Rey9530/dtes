import 'package:flutter/material.dart';

import 'colores.dart';
import 'superficies.dart';

/// Bloque gris que ocupa el lugar de un dato mientras se carga.
class Esqueleto extends StatelessWidget {
  const Esqueleto(this.ancho, this.alto, {super.key, this.color = Colores.esqueleto, this.redondo = false});

  final double ancho;
  final double alto;
  final Color color;
  final bool redondo;

  @override
  Widget build(BuildContext context) => Container(
    width: ancho,
    height: alto,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(redondo ? 999 : 9)),
  );
}

/// Lista de filas en carga: dos líneas a la izquierda y dos a la derecha.
class EsqueletoLista extends StatelessWidget {
  const EsqueletoLista({super.key, this.filas = 6, this.avatar = false});

  final int filas;
  final bool avatar;

  @override
  Widget build(BuildContext context) => Cargando(
    child: Tarjeta.lista(
      filas: [
        for (var i = 0; i < filas; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            child: Row(
              spacing: 12,
              children: [
                if (avatar) const Esqueleto(44, 44, redondo: true),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [Esqueleto(i.isOdd ? 150 : 180, 16), const Esqueleto(130, 12)],
                  ),
                ),
                if (!avatar)
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 8,
                    children: [Esqueleto(70, 16), Esqueleto(84, 18)],
                  ),
              ],
            ),
          ),
      ],
    ),
  );
}

/// Anuncia «Cargando» al lector de pantalla en lugar de los bloques grises.
class Cargando extends StatelessWidget {
  const Cargando({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(label: 'Cargando', liveRegion: true, excludeSemantics: true, child: child);
}
