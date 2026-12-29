import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'boton.dart';
import 'colores.dart';
import 'icono.dart';
import 'textos.dart';

/// Estructura común: barra superior, contenido con desplazamiento y barra de acción fija.
class Pantalla extends StatelessWidget {
  const Pantalla({
    super.key,
    this.superior,
    this.children = const [],
    this.alFondo,
    this.contenido,
    this.inferior,
    this.separacion = 16,
    this.fondo = Colores.fondo,
    this.barraOscura = false,
    this.alRefrescar,
    this.desplazamiento,
  });

  final Widget? superior;

  /// Bloques en columna, con margen de 16 y desplazamiento.
  final List<Widget> children;

  /// Último bloque, pegado abajo cuando sobra espacio.
  final Widget? alFondo;

  /// Sustituye a [children] cuando la pantalla necesita otra disposición.
  final Widget? contenido;
  final Widget? inferior;
  final double separacion;
  final Color fondo;

  /// Iconos claros en la barra de estado del teléfono.
  final bool barraOscura;
  final Future<void> Function()? alRefrescar;
  final ScrollController? desplazamiento;

  @override
  Widget build(BuildContext context) {
    Widget cuerpo = contenido ?? (alFondo == null ? _lista() : _listaConFondo());
    if (alRefrescar != null) {
      cuerpo = RefreshIndicator(color: Colores.enlace, onRefresh: alRefrescar!, child: cuerpo);
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (barraOscura ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: fondo,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?superior,
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: superior != null,
                removeBottom: inferior != null,
                child: cuerpo,
              ),
            ),
            ?inferior,
          ],
        ),
      ),
    );
  }

  Widget _lista() => ListView.separated(
    controller: desplazamiento,
    physics: const AlwaysScrollableScrollPhysics(),
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.all(16),
    itemCount: children.length,
    separatorBuilder: (_, _) => SizedBox(height: separacion),
    itemBuilder: (_, i) => children[i],
  );

  Widget _listaConFondo() => CustomScrollView(
    controller: desplazamiento,
    physics: const AlwaysScrollableScrollPhysics(),
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.all(16),
        sliver: SliverList.separated(
          itemCount: children.length,
          separatorBuilder: (_, _) => SizedBox(height: separacion),
          itemBuilder: (_, i) => children[i],
        ),
      ),
      SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Align(alignment: Alignment.bottomCenter, child: alFondo),
        ),
      ),
    ],
  );
}

/// Barra superior blanca con título.
class BarraSuperior extends StatelessWidget {
  const BarraSuperior(
    this.nombre, {
    super.key,
    this.detalle,
    this.alVolver,
    this.cerrar = false,
    this.rotuloVolver,
    this.derecha,
  });

  final String nombre;
  final String? detalle;

  /// Sin esto no hay botón a la izquierda.
  final VoidCallback? alVolver;

  /// Muestra una X en lugar de la flecha.
  final bool cerrar;
  final String? rotuloVolver;
  final Widget? derecha;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colores.tarjeta,
      border: Border(bottom: BorderSide(color: Colores.linea)),
    ),
    child: SafeArea(
      bottom: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: EdgeInsets.only(left: alVolver == null ? 16 : 4, right: 4),
          child: Row(
            spacing: 4,
            children: [
              if (alVolver != null)
                BotonIcono(
                  cerrar ? 'close-line' : 'arrow-left-line',
                  rotuloVolver ?? (cerrar ? 'Cerrar' : 'Atrás'),
                  alTocar: alVolver,
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(header: true, child: Text(nombre, style: titulo(19))),
                    if (detalle != null && detalle!.isNotEmpty)
                      Text(detalle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: apagado(13)),
                  ],
                ),
              ),
              ?derecha,
            ],
          ),
        ),
      ),
    ),
  );
}

/// Barra fija de abajo con la acción principal.
class BarraAccion extends StatelessWidget {
  const BarraAccion({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colores.tarjeta,
      border: Border(top: BorderSide(color: Colores.linea)),
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: children,
        ),
      ),
    ),
  );
}

/// Explica bajo el botón por qué está desactivado.
class MotivoBloqueo extends StatelessWidget {
  const MotivoBloqueo(this.motivo, {super.key});

  final String motivo;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 6,
    children: [
      const Icono('error-warning-line', tamano: 16, color: Colores.texto2),
      Flexible(child: Text(motivo, style: apagado(14))),
    ],
  );
}

/// Barra de navegación principal. «Vender» va en el centro y no es una pestaña: abre la venta.
class BarraNavegacion extends StatelessWidget {
  const BarraNavegacion({super.key, required this.actual, required this.alElegir, required this.alVender});

  /// 0 Inicio, 1 Facturas, 2 Clientes, 3 Por cobrar.
  final int actual;
  final ValueChanged<int> alElegir;
  final VoidCallback alVender;

  static const _pestanas = [
    ('Inicio', 'home-5'),
    ('Facturas', 'file-list-3'),
    ('Clientes', 'group'),
    ('Por cobrar', 'wallet-3'),
  ];

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colores.tarjeta,
      border: Border(top: BorderSide(color: Colores.linea)),
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Row(
            children: [
              for (var i = 0; i < 2; i++) Expanded(child: _pestana(i)),
              Expanded(child: _vender()),
              for (var i = 2; i < 4; i++) Expanded(child: _pestana(i)),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _pestana(int i) {
    final (nombre, icono) = _pestanas[i];
    final activa = i == actual;
    final color = activa ? Colores.enlace : Colores.texto2;
    return Semantics(
      button: true,
      selected: activa,
      child: InkResponse(
        onTap: () => alElegir(i),
        radius: 36,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 4,
            children: [
              Icono('$icono-${activa ? 'fill' : 'line'}', tamano: 24, color: color),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  nombre,
                  maxLines: 1,
                  style: texto(12, color: color, peso: activa ? negrita : media),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _vender() => Semantics(
    button: true,
    child: InkResponse(
      onTap: alVender,
      radius: 36,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          Container(
            width: 56,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(gradient: Colores.degradado, borderRadius: BorderRadius.circular(999)),
            child: const Icono('add-line', tamano: 26, color: Colores.tinta),
          ),
          Text('Vender', maxLines: 1, style: texto(12, peso: negrita)),
        ],
      ),
    ),
  );
}
