import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/configuracion.dart';

/// Fondo oscuro con el logo arriba y una hoja clara debajo. Lo usan el acceso y la cuenta bloqueada.
class MarcoAcceso extends StatelessWidget {
  const MarcoAcceso({
    super.key,
    required this.children,
    this.pie,
    this.alVolver,
    this.altoLogo = 95,
    this.altoCabecera = 168,
  });

  final List<Widget> children;

  /// Se queda abajo cuando sobra espacio.
  final Widget? pie;
  final VoidCallback? alVolver;
  final double altoLogo;
  final double altoCabecera;

  @override
  Widget build(BuildContext context) => Pantalla(
    fondo: Colores.tinta,
    barraOscura: true,
    contenido: CustomScrollView(
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: SizedBox(
              height: altoCabecera,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Image.asset('assets/marca/helixsys-logo-claro.png', height: altoLogo, semanticLabel: 'HelixSYS'),
                  if (alVolver != null)
                    Positioned(
                      left: 4,
                      top: 4,
                      child: BotonIcono('arrow-left-line', 'Atrás', color: Colores.sobreOscuro, alTocar: alVolver),
                    ),
                ],
              ),
            ),
          ),
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Colores.fondo,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 20),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 18,
                  children: [
                    ...children,
                    if (pie != null) ...[const Spacer(), pie!],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Título y explicación al inicio de cada paso.
class TituloAcceso extends StatelessWidget {
  const TituloAcceso(this.nombre, this.detalle, {super.key, this.destacado});

  final String nombre;
  final String detalle;
  final String? destacado;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Semantics(header: true, child: Text(nombre, style: titulo(24))),
      Text(detalle, style: apagado(15)),
      if (destacado != null) Text(destacado!, style: texto(15, peso: negrita)),
    ],
  );
}

/// Icono grande con título, para los finales de proceso.
class ResultadoAcceso extends StatelessWidget {
  const ResultadoAcceso({super.key, required this.icono, required this.nombre, this.detalle, this.exito = false});

  final String icono;
  final String nombre;
  final String? detalle;
  final bool exito;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 32, bottom: 14),
    child: Column(
      spacing: 10,
      children: [
        Container(
          width: 80,
          height: 80,
          margin: const EdgeInsets.only(bottom: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: exito ? Colores.exito : Colores.neutro, shape: BoxShape.circle),
          child: Icono(icono, tamano: 40, color: exito ? Colores.enlace : Colores.texto),
        ),
        Semantics(
          header: true,
          child: Text(nombre, textAlign: TextAlign.center, style: titulo(24)),
        ),
        if (detalle != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(detalle!, textAlign: TextAlign.center, style: apagado(16)),
          ),
      ],
    ),
  );
}

/// Contacto de soporte.
class Soporte extends StatelessWidget {
  const Soporte(this.mensaje, {super.key, this.derechos = false});

  final String mensaje;
  final bool derechos;

  Future<void> _abrir(BuildContext context, String enlace) async {
    final abierto = await launchUrl(Uri.parse(enlace), mode: LaunchMode.externalApplication).onError((_, _) => false);
    if (!abierto && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No hay una aplicación para abrir este contacto.')));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(mensaje, textAlign: TextAlign.center, style: apagado(14)),
      Boton(
        '+503 6000 4443',
        tipo: TipoBoton.texto,
        icono: 'whatsapp-line',
        tamanoTexto: 15,
        alTocar: () => _abrir(context, whatsappSoporte),
      ),
      Boton(
        correoSoporte,
        tipo: TipoBoton.texto,
        icono: 'mail-line',
        tamanoTexto: 15,
        alTocar: () => _abrir(context, 'mailto:$correoSoporte'),
      ),
      if (derechos) Text('© ${DateTime.now().year} HelixSYS. Derechos reservados.', style: apagado(12)),
    ],
  );
}
