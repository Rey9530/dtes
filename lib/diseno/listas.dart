import 'package:flutter/material.dart';

import 'boton.dart';
import 'colores.dart';
import 'icono.dart';
import 'superficies.dart';
import 'textos.dart';

/// Tarjeta con muchas filas: solo dibuja las que se ven. Va dentro de un `CustomScrollView`.
class SliverTarjeta extends StatelessWidget {
  const SliverTarjeta({super.key, required this.filas, required this.constructor});

  final int filas;
  final Widget Function(int) constructor;

  @override
  Widget build(BuildContext context) => DecoratedSliver(
    decoration: ShapeDecoration(
      color: Colores.tarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Colores.linea),
      ),
    ),
    sliver: SliverList.separated(
      itemCount: filas,
      // El fondo de color de una fila no debe salirse de las esquinas.
      itemBuilder: (_, i) => Material(
        color: Colors.transparent,
        clipBehavior: i == 0 || i == filas - 1 ? Clip.antiAlias : Clip.none,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(i == 0 ? 14 : 0),
          bottom: Radius.circular(i == filas - 1 ? 14 : 0),
        ),
        child: constructor(i),
      ),
      separatorBuilder: (_, _) => const Linea(),
    ),
  );
}

/// Final de una lista por páginas: girador mientras llega la siguiente o «Reintentar» si falló.
class PieLista extends StatelessWidget {
  const PieLista({super.key, required this.hayMas, required this.fallo, required this.alReintentar});

  final bool hayMas;
  final bool fallo;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) {
    if (!hayMas) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: fallo
            ? Column(
                children: [
                  Text('No se pudieron cargar más registros.', style: apagado(15)),
                  Boton('Reintentar', tipo: TipoBoton.texto, icono: 'refresh-line', alTocar: alReintentar),
                ],
              )
            : const Girador(color: Colores.enlace),
      ),
    );
  }
}

/// Lista que se actualiza al tirar hacia abajo y pide más filas al acercarse al final.
class ListaDesplazable extends StatelessWidget {
  const ListaDesplazable({super.key, required this.alRefrescar, required this.alContinuar, required this.slivers});

  final Future<void> Function() alRefrescar;

  /// `null` si la última petición falló: se reintenta desde el pie.
  final VoidCallback? alContinuar;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: Colores.enlace,
    onRefresh: () => alRefrescar().then((_) {}, onError: (_) {}),
    child: NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < 400) alContinuar?.call();
        return false;
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: slivers,
      ),
    ),
  );
}
