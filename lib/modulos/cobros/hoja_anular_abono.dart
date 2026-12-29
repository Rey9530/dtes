import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import 'datos_cobros.dart';

/// Pide el motivo y anula un abono. Devuelve `true` si se anuló y `false` si no se sabe.
class HojaAnularAbono extends ConsumerStatefulWidget {
  const HojaAnularAbono(this.cuenta, this.abono, {super.key});

  final CuentaPorCobrar cuenta;
  final Abono abono;

  @override
  ConsumerState<HojaAnularAbono> createState() => _HojaAnularAbonoState();
}

class _HojaAnularAbonoState extends ConsumerState<HojaAnularAbono> {
  final _motivo = TextEditingController();
  String? _errorMotivo;
  String? _fallo;
  bool _ocupada = false;
  bool _sinRespuesta = false;

  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  Future<void> _anular() async {
    final motivo = _motivo.text.trim();
    if (motivo.length < 5) {
      return setState(() => _errorMotivo = 'El motivo es obligatorio (mínimo 5 caracteres).');
    }
    soltarTeclado();
    setState(() {
      _ocupada = true;
      _errorMotivo = null;
      _fallo = null;
    });
    try {
      await ref.read(servicioCobrosProvider).anularAbono(widget.abono.id, motivo);
      if (mounted) Navigator.of(context).pop(true);
    } on ErrorApi catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupada = false;
        _sinRespuesta = e.dudoso;
        _fallo = e.mensaje;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.abono;
    return Hoja(
      'Anular abono',
      ocupada: _ocupada,
      acciones: _sinRespuesta
          ? [Boton('Revisar abonos', alTocar: () => Navigator.of(context).pop(false))]
          : [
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
        if (_sinRespuesta)
          const Aviso(TipoAviso.error, 'No recibimos respuesta', detalle: 'Revisa si el abono ya no aparece.')
        else if (_fallo != null)
          Aviso(TipoAviso.error, _fallo!),
        Text('¿Está seguro de anular este abono?', style: texto(16)),
        Column(
          spacing: 6,
          children: [
            ParValor('Factura', widget.cuenta.numero),
            ParValor('Monto', dinero(a.monto)),
            if (a.fecha != null) ParValor('Fecha', fechaHora(a.fecha!)),
          ],
        ),
        const Aviso(
          TipoAviso.alerta,
          'Esta acción no se puede deshacer',
          detalle: 'El saldo pendiente de la factura se recalculará automáticamente.',
        ),
        Campo(
          'Motivo',
          control: _motivo,
          pista: 'Motivo de la anulación (mínimo 5 caracteres)...',
          variasLineas: true,
          maximo: 500,
          bloqueado: _ocupada || _sinRespuesta,
          error: _errorMotivo,
        ),
      ],
    );
  }
}
