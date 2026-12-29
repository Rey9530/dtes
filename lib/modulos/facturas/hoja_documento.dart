import 'package:flutter/material.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';

/// Hoja para elegir «PDF del documento» o «Ticket». Mientras se prepara, la fila elegida muestra un girador.
class HojaDocumento extends StatefulWidget {
  const HojaDocumento(this.nombre, {super.key, required this.alElegirPdf, required this.alElegirTicket});

  final String nombre;
  final Future<void> Function() alElegirPdf;
  final Future<void> Function() alElegirTicket;

  @override
  State<HojaDocumento> createState() => _HojaDocumentoState();
}

class _HojaDocumentoState extends State<HojaDocumento> {
  int? _elegida;
  String? _error;

  Future<void> _elegir(int i, Future<void> Function() accion) async {
    setState(() {
      _elegida = i;
      _error = null;
    });
    try {
      await accion();
      if (mounted) Navigator.of(context).pop();
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _elegida = null;
          _error = mensajeDe(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Hoja(
    widget.nombre,
    children: [
      if (_error != null) Aviso(TipoAviso.error, 'No se pudo generar el documento.', detalle: _error),
      Column(
        children: [
          for (final (i, (icono, nombre, accion)) in [
            ('file-pdf-2-line', 'PDF del documento', widget.alElegirPdf),
            ('coupon-3-line', 'Ticket', widget.alElegirTicket),
          ].indexed) ...[
            if (i > 0) const Linea(),
            InkWell(
              onTap: _elegida == null ? () => _elegir(i, accion) : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 60),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    spacing: 14,
                    children: [
                      Icono(icono, tamano: 24, color: Colores.enlace),
                      Expanded(
                        child: Text(nombre, style: texto(16, peso: media)),
                      ),
                      _elegida == i
                          ? const Girador(color: Colores.enlace)
                          : const Icono('arrow-right-s-line', tamano: 24, color: Colores.texto2),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ],
  );
}
