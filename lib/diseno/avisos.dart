import 'package:flutter/material.dart';

import 'boton.dart';
import 'colores.dart';
import 'icono.dart';
import 'textos.dart';

enum TipoAviso { error, alerta, exito }

/// Aviso dentro de la pantalla.
class Aviso extends StatelessWidget {
  const Aviso(this.tipo, this.mensaje, {super.key, this.detalle, this.acciones = const []});

  final TipoAviso tipo;
  final String mensaje;
  final String? detalle;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final (icono, color, fondo, borde) = switch (tipo) {
      TipoAviso.error => ('error-warning-fill', Colores.error, Colores.errorFondo, const Color(0xFFEEC4C0)),
      TipoAviso.alerta => ('error-warning-fill', Colores.alertaTexto, Colores.alertaFondo, const Color(0xFFF3D596)),
      TipoAviso.exito => ('checkbox-circle-fill', Colores.enlace, Colores.exito, const Color(0xFFB5E2C8)),
    };
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: fondo,
          border: Border.all(color: borde),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Icono(icono, color: color),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(mensaje, style: texto(15, peso: negrita)),
                  if (detalle != null && detalle!.isNotEmpty) Text(detalle!, style: apagado(14)),
                  ...acciones,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso breve que aparece abajo y se quita solo.
void mostrarAvisoBreve(BuildContext context, String mensaje, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        elevation: 0,
        backgroundColor: Colores.tinta,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          spacing: 10,
          children: [
            error
                ? const Icono('error-warning-fill', color: Colores.alerta)
                : const Icono('checkbox-circle-fill', color: Colores.lima),
            Expanded(
              child: Text(
                mensaje,
                style: texto(15, color: Colores.sobreOscuro, peso: media),
              ),
            ),
          ],
        ),
      ),
    );
}

/// Bloque centrado para «no hay nada» o «falló la carga».
class Vacio extends StatelessWidget {
  const Vacio({super.key, required this.icono, required this.mensaje, this.detalle, this.accion, this.esError = false});

  /// Error de carga con botón «Reintentar».
  Vacio.error(this.mensaje, {super.key, this.detalle, required VoidCallback alReintentar, this.icono = 'wifi-off-line'})
    : esError = true,
      accion = Boton('Reintentar', tipo: TipoBoton.secundario, icono: 'refresh-line', alTocar: alReintentar);

  final String icono;
  final String mensaje;
  final String? detalle;
  final Widget? accion;
  final bool esError;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    container: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Container(
            width: 64,
            height: 64,
            margin: const EdgeInsets.only(bottom: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: esError ? Colores.errorFondo : Colores.neutro, shape: BoxShape.circle),
            child: Icono(icono, tamano: 30, color: esError ? Colores.error : Colores.texto2),
          ),
          Text(mensaje, textAlign: TextAlign.center, style: titulo(19)),
          if (detalle != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 290),
              child: Text(detalle!, textAlign: TextAlign.center, style: apagado(15)),
            ),
          if (accion != null) Padding(padding: const EdgeInsets.only(top: 12), child: accion),
        ],
      ),
    ),
  );
}
