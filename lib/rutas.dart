import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'diseno/diseno.dart';
import 'modulos/acceso/pantalla_bloqueada.dart';
import 'modulos/acceso/pantalla_login.dart';
import 'modulos/acceso/pantalla_recuperar.dart';
import 'modulos/armazon.dart';
import 'modulos/errores/pantalla_contingencia.dart';
import 'modulos/errores/pantalla_error.dart';
import 'modulos/facturas/pantalla_factura.dart';
import 'modulos/facturas/pantalla_facturas.dart';
import 'modulos/inicio/pantalla_inicio.dart';
import 'modulos/vender/pantalla_vender.dart';
import 'nucleo/sesion.dart';

/// Todas las pantallas de la app. La sesión decide a cuáles se puede entrar.
final rutasProvider = Provider<GoRouter>((ref) {
  final cambios = ValueNotifier(0);
  ref
    ..listen(sesionProvider.select((s) => s.fase), (_, _) => cambios.value++)
    ..onDispose(cambios.dispose);

  final rutas = GoRouter(
    initialLocation: '/arranque',
    refreshListenable: cambios,
    redirect: (_, estado) {
      final ruta = estado.matchedLocation;
      final publica = ruta.startsWith('/login') || ruta == '/arranque' || ruta == '/bloqueada';
      return switch (ref.read(sesionProvider).fase) {
        FaseSesion.cargando => '/arranque',
        FaseSesion.cerrada => ruta.startsWith('/login') ? null : '/login',
        FaseSesion.bloqueada => '/bloqueada',
        FaseSesion.abierta => publica ? '/inicio' : null,
      };
    },
    routes: [
      GoRoute(
        path: '/arranque',
        builder: (_, _) => const Pantalla(fondo: Colores.tinta, barraOscura: true),
      ),
      GoRoute(path: '/bloqueada', builder: (_, _) => const PantallaBloqueada()),
      GoRoute(
        path: '/login',
        builder: (_, _) => const PantallaLogin(),
        routes: [
          GoRoute(
            path: 'recuperar',
            builder: (_, estado) => PantallaRecuperar(correo: estado.extra as String?),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, pestanas) => Armazon(pestanas),
        branches: [
          for (final (ruta, pantalla) in const [
            ('/inicio', PantallaInicio()),
            ('/facturas', PantallaFacturas()),
            ('/clientes', Pantalla(superior: BarraSuperior('Clientes'))),
            ('/por-cobrar', Pantalla(superior: BarraSuperior('Por cobrar'))),
          ])
            StatefulShellBranch(
              routes: [GoRoute(path: ruta, builder: (_, _) => pantalla)],
            ),
        ],
      ),
      GoRoute(path: '/vender', builder: (_, _) => const PantallaVender()),
      GoRoute(path: '/error/:id', builder: (_, estado) => PantallaError(int.parse(estado.pathParameters['id']!))),
      GoRoute(path: '/contingencia', builder: (_, _) => const PantallaContingencia()),
      GoRoute(
        path: '/factura/:id',
        builder: (_, estado) =>
            PantallaFactura(int.parse(estado.pathParameters['id']!), encabezado: estado.extra as (String, String)?),
      ),
    ],
  );
  ref.onDispose(rutas.dispose);
  return rutas;
});
