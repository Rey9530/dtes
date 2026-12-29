import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import 'contador.dart';
import 'datos_venta.dart';
import 'venta.dart';

/// Elige varios productos a la vez. Devuelve las cantidades al tocar «Agregar».
class SelectorProductos extends ConsumerStatefulWidget {
  const SelectorProductos({super.key});

  static Future<Map<Producto, int>?> abrir(BuildContext context) => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const SelectorProductos()));

  @override
  ConsumerState<SelectorProductos> createState() => _SelectorProductosState();
}

class _SelectorProductosState extends ConsumerState<SelectorProductos> {
  final _busqueda = TextEditingController();
  final _foco = FocusNode();
  final _elegidos = <Producto, int>{};
  int? _categoria;

  @override
  void dispose() {
    _busqueda.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _sumar(Producto p, int n) => setState(() {
    final cantidad = (_elegidos[p] ?? 0) + n;
    cantidad > 0 ? _elegidos[p] = cantidad : _elegidos.remove(p);
  });

  void _limpiar() => setState(_busqueda.clear);

  /// Los lectores de códigos escriben como un teclado y terminan con Intro:
  /// si el código es de un solo producto, se agrega y el campo queda listo para el siguiente.
  void _alEnviar(String texto, Catalogo? catalogo) {
    final codigo = texto.trim();
    if (codigo.isEmpty || catalogo == null) return;
    var hallados = catalogo.productos.where((p) => p.tieneCodigo(codigo)).toList();
    if (hallados.isEmpty) hallados = catalogo.productos.where((p) => p.coincide(codigo)).toList();
    if (hallados.length == 1) {
      _sumar(hallados.single, 1);
      _limpiar();
      _foco.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalogo = ref.watch(catalogoProvider);
    final busqueda = _busqueda.text.trim();
    return Pantalla(
      superior: BarraSuperior('Agregar ítem', cerrar: true, alVolver: () => Navigator.of(context).pop()),
      contenido: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            sliver: SliverToBoxAdapter(
              child: Campo(
                'Buscar por nombre o código',
                etiquetaOculta: true,
                control: _busqueda,
                foco: _foco,
                pista: 'Buscar por nombre o código',
                icono: 'search-line',
                accion: TextInputAction.search,
                alCambiar: (_) => setState(() {}),
                alEnviar: (t) => _alEnviar(t, catalogo.value),
              ),
            ),
          ),
          ...switch (catalogo) {
            AsyncData(:final value) => _productos(value, busqueda),
            AsyncError(:final error, isLoading: false) => [
              SliverToBoxAdapter(
                child: Vacio.error(
                  'No se pudo cargar el catálogo.',
                  detalle: mensajeDe(error),
                  alReintentar: () => ref.invalidate(catalogoProvider),
                ),
              ),
            ],
            _ => const [
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(child: EsqueletoLista(filas: 6)),
              ),
            ],
          },
        ],
      ),
      inferior: _elegidos.isEmpty
          ? null
          : BarraAccion(
              children: [
                Boton(
                  'Agregar ${cuantos(_elegidos.length, 'ítem', 'ítems')}',
                  alto: 52,
                  alTocar: () => Navigator.of(context).pop(_elegidos),
                ),
              ],
            ),
    );
  }

  List<Widget> _productos(Catalogo catalogo, String busqueda) {
    if (catalogo.productos.isEmpty) {
      return const [
        SliverToBoxAdapter(
          child: Vacio(
            icono: 'price-tag-3-line',
            mensaje: 'Sin productos',
            detalle: 'Los productos se crean desde el sistema web.',
          ),
        ),
      ];
    }
    final categoria = _categoria ?? catalogo.categorias.first.$1;
    final visibles = catalogo.productos
        .where((p) => busqueda.isEmpty ? catalogo.categoriaDe(p) == categoria : p.coincide(busqueda))
        .toList();
    return [
      if (busqueda.isEmpty)
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Row(
              spacing: 8,
              children: [
                for (final (id, nombre, cantidad) in catalogo.categorias)
                  OpcionPildora(
                    '$nombre $cantidad',
                    activa: id == categoria,
                    marca: false,
                    alTocar: () => setState(() => _categoria = id),
                  ),
              ],
            ),
          ),
        ),
      if (visibles.isEmpty)
        SliverToBoxAdapter(
          child: Vacio(
            icono: 'search-line',
            mensaje: 'Sin resultados',
            detalle: 'Ningún producto coincide con «$busqueda».',
            accion: Boton('Limpiar búsqueda', tipo: TipoBoton.secundario, alTocar: _limpiar),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverTarjeta(filas: visibles.length, constructor: (i) => _fila(visibles[i])),
        ),
    ];
  }

  Widget _fila(Producto p) {
    final cantidad = _elegidos[p] ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(p.nombre, style: texto(16, peso: negrita)),
                Wrap(
                  spacing: 8,
                  children: [
                    if (p.codigo.isNotEmpty) Text(p.codigo, style: apagado(14)),
                    Text(dinero(p.conIva > 0 ? p.conIva : p.sinIva), style: importe(15)),
                  ],
                ),
              ],
            ),
          ),
          if (cantidad > 0)
            Contador(cantidad, alRestar: () => _sumar(p, -1), alSumar: () => _sumar(p, 1))
          else
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colores.bordeCampo),
              ),
              child: BotonIcono(
                'add-line',
                'Agregar ${p.nombre}',
                color: Colores.enlace,
                tamano: 22,
                alTocar: () => _sumar(p, 1),
              ),
            ),
        ],
      ),
    );
  }
}
