import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import 'datos_facturas.dart';

/// Pide tipo y motivo, y anula. Devuelve `true` si quedó anulada.
class HojaAnular extends ConsumerStatefulWidget {
  const HojaAnular(this.factura, {super.key});

  final Factura factura;

  @override
  ConsumerState<HojaAnular> createState() => _HojaAnularState();
}

class _HojaAnularState extends ConsumerState<HojaAnular> {
  final _motivo = TextEditingController();
  (int, String)? _tipo;
  String? _errorTipo;
  String? _errorMotivo;

  /// Título y detalle del último fallo.
  (String, String?)? _fallo;
  bool _ocupada = false;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  Future<void> _anular() async {
    final motivo = _motivo.text.trim();
    setState(() {
      _errorTipo = _tipo == null ? 'Seleccione el tipo de invalidación.' : null;
      _errorMotivo = motivo.isEmpty ? 'Ingrese el motivo de la anulación.' : null;
    });
    if (_errorTipo != null || _errorMotivo != null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _ocupada = true;
      _fallo = null;
    });
    (String, String?) fallo;
    try {
      final observaciones = await ref
          .read(servicioFacturasProvider)
          .anular(widget.factura.id, tipo: _tipo!.$1, motivo: motivo);
      if (observaciones.isEmpty) {
        if (mounted) Navigator.of(context).pop(true);
        return;
      }
      fallo = ('Hacienda rechazó la anulación', observaciones);
    } on ErrorApi catch (e) {
      fallo = e.esDeConexion && e.dudoso
          ? ('No recibimos respuesta', 'Cierra y revisa si la factura ya aparece anulada antes de repetir.')
          : (e.mensaje, null);
    }
    if (mounted) {
      setState(() {
        _ocupada = false;
        _fallo = fallo;
      });
    }
  }

  Future<void> _elegirTipo(List<(int, String)> tipos) async {
    final id = await elegirOpcion(context, nombre: 'Tipo de invalidación', opciones: tipos, actual: _tipo?.$1);
    if (id != null) {
      setState(() {
        _tipo = tipos.firstWhere((t) => t.$1 == id);
        _errorTipo = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tipos = ref.watch(tiposInvalidacionProvider);
    final f = widget.factura;
    return Hoja(
      'Anular ${f.tipo.toLowerCase()}',
      ocupada: _ocupada,
      acciones: [
        Boton(
          _ocupada ? 'Anulando…' : 'Sí, anular',
          tipo: TipoBoton.peligro,
          icono: 'delete-bin-line',
          ocupado: _ocupada,
          alTocar: _anular,
        ),
        Boton('Cancelar', tipo: TipoBoton.texto, alTocar: _ocupada ? null : () => Navigator.of(context).pop()),
      ],
      children: [
        if (_fallo case (final titulo, final detalle))
          Aviso(TipoAviso.error, titulo, detalle: detalle)
        else
          Text(
            f.esElectronica
                ? 'Se enviará el evento de invalidación a Hacienda. Esta acción no se puede deshacer.'
                : 'Esta acción no se puede deshacer.',
            style: apagado(15),
          ),
        CampoLista(
          'Tipo de invalidación',
          valor: tipos.isLoading ? 'Cargando…' : _tipo?.$2,
          error: tipos.hasError ? mensajeDe(tipos.error!) : _errorTipo,
          alTocar: switch (tipos) {
            _ when _ocupada => null,
            AsyncData(:final value) => () => _elegirTipo(value),
            AsyncError() => () => ref.invalidate(tiposInvalidacionProvider),
            _ => null,
          },
        ),
        Campo(
          'Motivo de anulación',
          control: _motivo,
          pista: 'Ingrese el motivo…',
          variasLineas: true,
          maximo: 250,
          bloqueado: _ocupada,
          ayuda: 'Máximo 250 caracteres',
          error: _errorMotivo,
        ),
      ],
    );
  }
}
