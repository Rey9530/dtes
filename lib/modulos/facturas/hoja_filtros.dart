import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import 'datos_facturas.dart';

/// Filtros del listado. Devuelve el filtro nuevo al tocar «Filtrar».
class HojaFiltros extends ConsumerStatefulWidget {
  const HojaFiltros(this.actual, {super.key});

  final FiltroFacturas actual;

  @override
  ConsumerState<HojaFiltros> createState() => _HojaFiltrosState();
}

class _HojaFiltrosState extends ConsumerState<HojaFiltros> {
  late DateTime _desde = widget.actual.desde;
  late DateTime _hasta = widget.actual.hasta;
  late (int, String)? _sucursal = widget.actual.sucursal;
  late String _estado = widget.actual.estado;

  bool get _rangoValido => !_hasta.isBefore(_desde);

  Future<void> _elegirFecha(DateTime actual, ValueChanged<DateTime> alElegir) async {
    final elegida = await elegirFecha(context, actual);
    if (elegida != null) setState(() => alElegir(elegida));
  }

  Future<void> _elegirSucursal(List<(int, String)> sucursales) async {
    final id = await elegirOpcion<int>(
      context,
      nombre: 'Sucursal',
      opciones: [(0, 'Todas'), ...sucursales],
      actual: _sucursal?.$1 ?? 0,
    );
    if (id != null) setState(() => _sucursal = sucursales.where((s) => s.$1 == id).firstOrNull);
  }

  @override
  Widget build(BuildContext context) {
    final sucursales = ref.watch(sucursalesProvider);
    return Hoja(
      'Filtros',
      acciones: [
        Boton(
          'Filtrar',
          alTocar: _rangoValido
              ? () => Navigator.of(
                  context,
                ).pop(FiltroFacturas(desde: _desde, hasta: _hasta, sucursal: _sucursal, estado: _estado))
              : null,
        ),
      ],
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            Text('Rango de fechas', style: texto(14, peso: negrita)),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: CampoLista(
                    'Desde',
                    valor: fecha(_desde),
                    icono: 'calendar-line',
                    flecha: null,
                    alTocar: () => _elegirFecha(_desde, (f) => _desde = f),
                  ),
                ),
                Expanded(
                  child: CampoLista(
                    'Hasta',
                    valor: fecha(_hasta),
                    icono: 'calendar-line',
                    flecha: null,
                    alTocar: () => _elegirFecha(_hasta, (f) => _hasta = f),
                  ),
                ),
              ],
            ),
            if (!_rangoValido) const MensajeError('Ingrese un rango de fecha válido'),
          ],
        ),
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
        GrupoOpciones(
          etiqueta: 'Estado',
          opciones: const [('', 'Todas'), ('ACTIVO', 'Activas'), ('ANULADA', 'Anuladas')],
          actual: _estado,
          alElegir: (e) => setState(() => _estado = e),
        ),
      ],
    );
  }
}
