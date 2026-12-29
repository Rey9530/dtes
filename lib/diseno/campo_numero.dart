import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'campo.dart';

/// Campo para importes y cantidades. Al tocarlo selecciona todo: es más rápido que borrar.
class CampoNumero extends StatefulWidget {
  const CampoNumero(
    this.etiqueta, {
    super.key,
    required this.valor,
    required this.alCambiar,
    this.decimales = 2,
    this.pista,
    this.icono,
    this.error,
    this.ayuda,
    this.bloqueado = false,
  });

  final String etiqueta;

  /// `null` se muestra vacío.
  final num? valor;
  final ValueChanged<double>? alCambiar;

  /// Decimales que se pueden escribir. Los importes se muestran con 2 o más.
  final int decimales;
  final String? pista;
  final String? icono;
  final String? error;
  final String? ayuda;
  final bool bloqueado;

  @override
  State<CampoNumero> createState() => _CampoNumeroState();
}

class _CampoNumeroState extends State<CampoNumero> {
  late final _control = TextEditingController(text: _escrito(widget.valor));
  final _foco = FocusNode();

  @override
  void initState() {
    super.initState();
    _foco.addListener(() {
      if (_foco.hasFocus) _control.selection = TextSelection(baseOffset: 0, extentOffset: _control.text.length);
    });
  }

  @override
  void didUpdateWidget(CampoNumero anterior) {
    super.didUpdateWidget(anterior);
    // Solo se reescribe si el valor cambió por fuera, para no mover el cursor al teclear.
    if ((widget.valor ?? 0) != _leer(_control.text)) _control.text = _escrito(widget.valor);
  }

  @override
  void dispose() {
    _control.dispose();
    _foco.dispose();
    super.dispose();
  }

  String _escrito(num? v) {
    if (v == null) return '';
    if (widget.decimales == 0) return v.toStringAsFixed(0);
    final completo = v.toStringAsFixed(widget.decimales);
    return completo.replaceFirst(RegExp(r'(?<=\.\d{2}\d*?)0+$'), '');
  }

  static double _leer(String t) => double.tryParse(t) ?? 0;

  @override
  Widget build(BuildContext context) => Campo(
    widget.etiqueta,
    control: _control,
    foco: _foco,
    pista: widget.pista,
    icono: widget.icono,
    error: widget.error,
    ayuda: widget.ayuda,
    bloqueado: widget.bloqueado,
    teclado: TextInputType.numberWithOptions(decimal: widget.decimales > 0),
    formatos: [
      if (widget.decimales == 0)
        FilteringTextInputFormatter.digitsOnly
      else ...[
        FilteringTextInputFormatter.deny(',', replacementString: '.'),
        TextInputFormatter.withFunction(
          (antes, ahora) => RegExp('^\\d*\\.?\\d{0,${widget.decimales}}\$').hasMatch(ahora.text) ? ahora : antes,
        ),
      ],
      LengthLimitingTextInputFormatter(12),
    ],
    alCambiar: widget.alCambiar == null ? null : (t) => widget.alCambiar!(_leer(t)),
  );
}
