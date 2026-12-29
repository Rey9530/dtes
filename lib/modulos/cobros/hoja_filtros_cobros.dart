import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../facturas/datos_facturas.dart' show sucursalesProvider;
import 'datos_cobros.dart';

/// Sucursal y orden de las cuentas. Devuelve el filtro nuevo.
class HojaFiltrosCobros extends ConsumerStatefulWidget {
  const HojaFiltrosCobros(this.actual, {super.key});

  final FiltroCobros actual;

  @override
  ConsumerState<HojaFiltrosCobros> createState() => _HojaFiltrosCobrosState();
}

class _HojaFiltrosCobrosState extends ConsumerState<HojaFiltrosCobros> {
  late (int, String)? _sucursal = widget.actual.sucursal;
  late OrdenCobros _orden = widget.actual.orden;
  late bool _ascendente = widget.actual.ascendente;

  Future<void> _elegirSucursal(List<(int, String)> sucursales) async {
    final id = await elegirOpcion<int>(
      context,
      nombre: 'Sucursal',
      opciones: [(0, 'Todas'), ...sucursales],
      actual: _sucursal?.$1 ?? 0,
    );
    if (id != null) setState(() => _sucursal = sucursales.where((s) => s.$1 == id).firstOrNull);
  }

  Future<void> _elegirOrden() async {
    final orden = await elegirOpcion(
      context,
      nombre: 'Ordenar por',
      opciones: [for (final o in OrdenCobros.values) (o, o.nombre)],
      actual: _orden,
    );
    if (orden != null) setState(() => _orden = orden);
  }

  @override
  Widget build(BuildContext context) {
    final sucursales = ref.watch(sucursalesProvider);
    void devolver(FiltroCobros f) => Navigator.of(context).pop(f);
    return Hoja(
      'Filtros',
      acciones: [
        Boton(
          'Filtrar',
          alTocar: () => devolver(
            FiltroCobros(cliente: widget.actual.cliente, sucursal: _sucursal, orden: _orden, ascendente: _ascendente),
          ),
        ),
        Boton('Limpiar', tipo: TipoBoton.texto, alTocar: () => devolver(const FiltroCobros())),
      ],
      children: [
        CampoLista(
          'Sucursal',
          valor: sucursales.isLoading ? 'Cargando…' : _sucursal?.$2 ?? 'Todas',
          error: sucursales.hasError ? mensajeDe(sucursales.error!) : null,
          alTocar: switch (sucursales) {
            AsyncData(:final value) => () => _elegirSucursal(value),
            AsyncError() => () => ref.invalidate(sucursalesProvider),
            _ => null,
          },
        ),
        CampoLista('Ordenar por', valor: _orden.nombre, alTocar: _elegirOrden),
        GrupoOpciones(
          etiqueta: 'Orden',
          opciones: const [(true, 'Ascendente'), (false, 'Descendente')],
          actual: _ascendente,
          alElegir: (v) => setState(() => _ascendente = v),
        ),
      ],
    );
  }
}
