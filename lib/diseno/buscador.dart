import 'package:flutter/material.dart';

import '../nucleo/formatos.dart';
import 'avisos.dart';
import 'campo.dart';
import 'listas.dart';
import 'pantalla.dart';
import 'textos.dart';

/// Opción de una lista larga. [detalle] ayuda a distinguir nombres repetidos.
typedef OpcionBusqueda<T> = ({T valor, String rotulo, String? detalle});

/// Pantalla para elegir de una lista larga con buscador. Devuelve `null` si se cierra sin elegir.
Future<T?> elegirBuscando<T>(
  BuildContext context, {
  required String nombre,
  required String pista,
  required List<OpcionBusqueda<T>> opciones,
}) => Navigator.of(context, rootNavigator: true).push<T>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => _Buscador(nombre: nombre, pista: pista, opciones: opciones),
  ),
);

class _Buscador<T> extends StatefulWidget {
  const _Buscador({required this.nombre, required this.pista, required this.opciones});

  final String nombre;
  final String pista;
  final List<OpcionBusqueda<T>> opciones;

  @override
  State<_Buscador<T>> createState() => _BuscadorState<T>();
}

class _BuscadorState<T> extends State<_Buscador<T>> {
  /// Se simplifican una sola vez: son cientos de opciones.
  late final _claves = [for (final o in widget.opciones) simplificar(o.rotulo)];
  String _busqueda = '';

  @override
  Widget build(BuildContext context) {
    final palabras = simplificar(_busqueda).split(' ');
    final halladas = [
      for (final (i, o) in widget.opciones.indexed)
        if (palabras.every(_claves[i].contains)) o,
    ];
    return Pantalla(
      superior: BarraSuperior(widget.nombre, cerrar: true, alVolver: () => Navigator.of(context).pop()),
      contenido: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Campo(
              widget.pista,
              etiquetaOculta: true,
              pista: widget.pista,
              icono: 'search-line',
              accion: TextInputAction.search,
              alCambiar: (t) => setState(() => _busqueda = t),
            ),
          ),
          Expanded(
            child: halladas.isEmpty
                ? SingleChildScrollView(
                    child: Vacio(
                      icono: 'search-line',
                      mensaje: 'Sin resultados',
                      detalle: 'Nada coincide con «${_busqueda.trim()}».',
                    ),
                  )
                : CustomScrollView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        sliver: SliverTarjeta(
                          filas: halladas.length,
                          constructor: (i) => _fila(context, halladas[i]),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _fila(BuildContext context, OpcionBusqueda<T> o) => Semantics(
    button: true,
    child: InkWell(
      onTap: () => Navigator.of(context).pop(o.valor),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(o.rotulo, style: texto(16)),
            if (o.detalle != null && o.detalle!.isNotEmpty) Text(o.detalle!, style: apagado(14)),
          ],
        ),
      ),
    ),
  );
}
