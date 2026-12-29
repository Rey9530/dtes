import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../diseno/diseno.dart';

/// Las cuatro pestañas principales con la barra de abajo. Cada una conserva su estado.
class Armazon extends StatelessWidget {
  const Armazon(this.pestanas, {super.key});

  final StatefulNavigationShell pestanas;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: pestanas.currentIndex == 0,
    // «Atrás» en otra pestaña vuelve a Inicio antes de salir de la app.
    onPopInvokedWithResult: (salio, _) => salio ? null : pestanas.goBranch(0),
    child: Scaffold(
      backgroundColor: Colores.fondo,
      body: pestanas,
      bottomNavigationBar: BarraNavegacion(
        actual: pestanas.currentIndex,
        alElegir: (i) => pestanas.goBranch(i, initialLocation: i == pestanas.currentIndex),
        alVender: () => context.push('/vender'),
      ),
    ),
  );
}
