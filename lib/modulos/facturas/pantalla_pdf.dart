import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';

/// Muestra un PDF que genera el servidor. Dos toques sobre una página la amplían.
class PantallaPdf extends StatefulWidget {
  const PantallaPdf({super.key, required this.nombre, required this.detalle, required this.cargar});

  final String nombre;
  final String detalle;
  final Future<Uint8List> Function() cargar;

  static Future<void> abrir(
    BuildContext context, {
    required String nombre,
    required String detalle,
    required Future<Uint8List> Function() cargar,
  }) => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => PantallaPdf(nombre: nombre, detalle: detalle, cargar: cargar),
    ),
  );

  @override
  State<PantallaPdf> createState() => _PantallaPdfState();
}

class _PantallaPdfState extends State<PantallaPdf> {
  late Future<Uint8List> _pdf = widget.cargar();

  @override
  Widget build(BuildContext context) => Pantalla(
    fondo: Colores.neutro,
    superior: BarraSuperior(
      widget.nombre,
      detalle: widget.detalle,
      cerrar: true,
      alVolver: () => Navigator.of(context).pop(),
    ),
    contenido: FutureBuilder(
      future: _pdf,
      builder: (context, estado) {
        if (estado.connectionState != ConnectionState.done) return const _Generando();
        if (estado.hasError) return _error(estado.error!);
        return PdfPreview(
          build: (_) => estado.requireData,
          useActions: false,
          canChangePageFormat: false,
          canChangeOrientation: false,
          canDebug: false,
          maxPageWidth: 700,
          scrollViewDecoration: const BoxDecoration(color: Colores.neutro),
          loadingWidget: const _Generando(),
          onError: (_, e) => _error(e),
        );
      },
    ),
  );

  Widget _error(Object e) => Center(
    child: SingleChildScrollView(
      child: Vacio.error(
        'No se pudo generar el PDF del documento.',
        icono: 'file-warning-line',
        detalle: e is ErrorApi ? e.mensaje : null,
        alReintentar: () => setState(() => _pdf = widget.cargar()),
      ),
    ),
  );
}

class _Generando extends StatelessWidget {
  const _Generando();

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 14,
        children: [
          const Girador(tamano: 40, color: Colores.enlace),
          Text('Generando el PDF…', style: texto(16, peso: media)),
        ],
      ),
    ),
  );
}
