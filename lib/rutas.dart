import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'diseno/diseno.dart';
import 'modulos/acceso/pantalla_bloqueada.dart';
import 'modulos/acceso/pantalla_login.dart';
import 'modulos/acceso/pantalla_recuperar.dart';
import 'modulos/armazon.dart';
import 'modulos/clientes/formulario_cliente.dart';
import 'modulos/clientes/pantalla_cliente.dart';
import 'modulos/clientes/pantalla_clientes.dart';
import 'modulos/clientes/pantalla_editar_cliente.dart';
import 'modulos/cobros/datos_cobros.dart' show CuentaPorCobrar;
import 'modulos/cobros/pantalla_cuenta.dart';
import 'modulos/cobros/pantalla_pago.dart';
import 'modulos/cobros/pantalla_por_cobrar.dart';
import 'modulos/errores/pantalla_contingencia.dart';
import 'modulos/errores/pantalla_error.dart';
import 'modulos/facturas/pantalla_factura.dart';
import 'modulos/facturas/pantalla_facturas.dart';
import 'modulos/inicio/pantalla_inicio.dart';
import 'modulos/perfil/datos_perfil.dart' show Perfil;
import 'modulos/perfil/pantalla_clave.dart';
import 'modulos/perfil/pantalla_datos.dart';
import 'modulos/perfil/pantalla_perfil.dart';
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
            ('/clientes', PantallaClientes()),
            ('/por-cobrar', PantallaPorCobrar()),
          ])
            StatefulShellBranch(
              routes: [GoRoute(path: ruta, builder: (_, _) => pantalla)],
            ),
        ],
      ),
      GoRoute(path: '/vender', builder: (_, _) => const PantallaVender()),
      GoRoute(path: '/cliente/nuevo', builder: (_, _) => const PantallaEditarCliente()),
      GoRoute(
        path: '/cliente/:id',
        builder: (_, estado) => PantallaCliente(_id(estado)),
        routes: [
          GoRoute(
            path: 'editar',
            builder: (_, estado) => PantallaEditarCliente(id: _id(estado)),
          ),
        ],
      ),
      // Fuera de la ficha: se abre desde una venta y al guardar vuelve a ella.
      GoRoute(
        path: '/cliente/:id/credito',
        builder: (_, estado) => PantallaEditarCliente(id: _id(estado), inicio: PasoCliente.credito),
      ),
      GoRoute(path: '/cuenta', builder: (_, estado) => PantallaCuenta(estado.extra! as CuentaPorCobrar)),
      GoRoute(path: '/cuenta/pago', builder: (_, estado) => PantallaPago(estado.extra! as CuentaPorCobrar)),
      GoRoute(path: '/perfil', builder: (_, _) => const PantallaPerfil()),
      GoRoute(path: '/perfil/datos', builder: (_, estado) => PantallaDatos(estado.extra! as Perfil)),
      GoRoute(path: '/perfil/clave', builder: (_, _) => const PantallaClave()),
      GoRoute(path: '/error/:id', builder: (_, estado) => PantallaError(_id(estado))),
      GoRoute(path: '/contingencia', builder: (_, _) => const PantallaContingencia()),
      GoRoute(
        path: '/factura/:id',
        builder: (_, estado) => PantallaFactura(_id(estado), encabezado: estado.extra as (String, String)?),
      ),
    ],
  );
  ref.onDispose(rutas.dispose);
  return rutas;
});

int _id(GoRouterState estado) => int.parse(estado.pathParameters['id']!);
