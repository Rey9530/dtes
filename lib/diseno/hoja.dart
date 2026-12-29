import 'package:flutter/material.dart';

import 'boton.dart';
import 'colores.dart';
import 'icono.dart';
import 'superficies.dart';
import 'textos.dart';

/// Abre una hoja inferior. El contenido se desplaza si no cabe y sube con el teclado.
Future<T?> mostrarHoja<T>(BuildContext context, {required WidgetBuilder contenido, bool cerrable = true}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      isDismissible: cerrable,
      enableDrag: cerrable,
      backgroundColor: Colores.tarjeta,
      barrierColor: Colores.velo,
      barrierLabel: 'Cerrar',
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: contenido,
    );

/// Contenido de una hoja: asa, título, botón de cerrar, bloques y acciones.
class Hoja extends StatelessWidget {
  const Hoja(this.nombre, {super.key, required this.children, this.acciones = const [], this.ocupada = false});

  /// Hay una operación en curso: no se puede cerrar.
  final bool ocupada;
  final String nombre;
  final List<Widget> children;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !ocupada,
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 8),
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: Colores.bordeBoton, borderRadius: BorderRadius.circular(4)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(header: true, child: Text(nombre, style: titulo(19))),
                  ),
                  BotonIcono('close-line', 'Cerrar', alTocar: ocupada ? null : () => Navigator.of(context).pop()),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 16, children: children),
              ),
            ),
            if (acciones.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: acciones),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Hoja para elegir una opción de una lista corta. Devuelve `null` si se cierra sin elegir.
Future<T?> elegirOpcion<T>(
  BuildContext context, {
  required String nombre,
  required List<(T, String)> opciones,
  T? actual,
}) => mostrarHoja<T>(
  context,
  contenido: (context) => Hoja(
    nombre,
    children: [
      Column(
        children: [
          for (final (i, (valor, rotulo)) in opciones.indexed) ...[
            if (i > 0) const Linea(),
            Semantics(
              button: true,
              selected: valor == actual,
              child: InkWell(
                onTap: () => Navigator.of(context).pop(valor),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      spacing: 12,
                      children: [
                        Expanded(
                          child: Text(
                            rotulo,
                            style: valor == actual ? texto(16, color: Colores.enlace, peso: negrita) : texto(16),
                          ),
                        ),
                        if (valor == actual) const Icono('check-line', color: Colores.enlace),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ],
  ),
);

/// Hoja «¿Está seguro?». Devuelve `true` solo si se confirma.
Future<bool> confirmar(
  BuildContext context, {
  required String nombre,
  required Widget mensaje,
  required String aceptar,
  String cancelar = 'Cancelar',
  String? icono,
  bool peligro = false,
}) async =>
    await mostrarHoja<bool>(
      context,
      contenido: (context) => Hoja(
        nombre,
        acciones: [
          Boton(
            aceptar,
            icono: icono,
            tipo: peligro ? TipoBoton.peligro : TipoBoton.principal,
            alTocar: () => Navigator.of(context).pop(true),
          ),
          Boton(cancelar, tipo: TipoBoton.texto, alTocar: () => Navigator.of(context).pop(false)),
        ],
        children: [mensaje],
      ),
    ) ??
    false;
