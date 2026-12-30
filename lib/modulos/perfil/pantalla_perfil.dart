import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/configuracion.dart';
import '../../nucleo/enlaces.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/sesion.dart';
import '../vender/datos_venta.dart' show ventaProvider;
import 'datos_perfil.dart';

/// Datos de quien inició sesión, accesos para cambiarlos y cierre de sesión.
class PantallaPerfil extends ConsumerStatefulWidget {
  const PantallaPerfil({super.key});

  @override
  ConsumerState<PantallaPerfil> createState() => _PantallaPerfilState();
}

class _PantallaPerfilState extends ConsumerState<PantallaPerfil> {
  /// Lo que se acaba de guardar.
  String? _aviso;

  Future<void> _abrir(String ruta, {Object? datos}) async {
    setState(() => _aviso = null);
    final aviso = await context.push<String>(ruta, extra: datos);
    if (mounted && aviso != null) setState(() => _aviso = aviso);
  }

  /// Solo pregunta si hay una venta a medias, porque al salir se borra.
  Future<void> _cerrarSesion() async {
    final venta = await ref.read(ventaProvider.future);
    if (!mounted) return;
    if (venta.lineas.isNotEmpty) {
      final salir = await confirmar(
        context,
        nombre: '¿Cerrar sesión?',
        mensaje: Text('Tienes una venta sin terminar. Si cierras sesión, se borrará.', style: texto(16)),
        aceptar: 'Cerrar sesión',
        peligro: true,
      );
      if (!salir || !mounted) return;
    }
    await ref.read(sesionProvider.notifier).salir();
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(perfilProvider);
    final usuario = ref.watch(sesionProvider).usuario;
    final p = estado.value;
    return Pantalla(
      superior: BarraSuperior('Mi perfil', alVolver: context.pop),
      children: [
        if (p == null && estado.hasError && !estado.isLoading)
          Vacio.error(
            'No se pudo cargar tu perfil',
            detalle: mensajeDe(estado.error!),
            alReintentar: () => ref.invalidate(perfilProvider),
          )
        else if (p == null)
          const _Cargando()
        else ...[
          if (_aviso != null) Aviso(TipoAviso.exito, _aviso!),
          _Identidad(p, iniciales: usuario?.iniciales ?? ''),
          Tarjeta.lista(
            filas: [
              FilaEnlace(
                'Información personal',
                icono: 'user-line',
                alTocar: () => _abrir('/perfil/datos', datos: p),
              ),
              FilaEnlace('Actualizar contraseña', icono: 'lock-line', alTocar: () => _abrir('/perfil/clave')),
              FilaEnlace(
                'Política de privacidad',
                icono: 'file-list-3-line',
                alTocar: () => abrirEnlace(context, politicaPrivacidad),
              ),
            ],
          ),
        ],
        // Con el perfil caído también se debe poder salir.
        if (p != null || estado.hasError)
          Tarjeta(
            relleno: const EdgeInsets.all(2),
            child: Boton(
              'Cerrar sesión',
              tipo: TipoBoton.textoPeligro,
              icono: 'logout-box-r-line',
              alTocar: _cerrarSesion,
            ),
          ),
      ],
    );
  }
}

class _Identidad extends StatelessWidget {
  const _Identidad(this.perfil, {required this.iniciales});

  final Perfil perfil;
  final String iniciales;

  @override
  Widget build(BuildContext context) => Tarjeta(
    child: Row(
      spacing: 14,
      children: [
        Avatar(iniciales, tamano: 64),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text('${perfil.nombres} ${perfil.apellidos}'.trim(), style: titulo(19)),
              Text(perfil.usuario, style: apagado(14)),
              Text([perfil.sucursal, perfil.rol].where((t) => t.isNotEmpty).join(' · '), style: apagado(14)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) => Cargando(
    child: Column(
      spacing: 16,
      children: [
        const Tarjeta(
          child: Row(
            spacing: 14,
            children: [
              Esqueleto(64, 64, redondo: true),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [Esqueleto(150, 20), Esqueleto(190, 14), Esqueleto(140, 14)],
                ),
              ),
            ],
          ),
        ),
        Tarjeta.lista(
          filas: [
            for (var i = 0; i < 3; i++)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                child: Row(spacing: 14, children: [Esqueleto(22, 22), Esqueleto(180, 16)]),
              ),
          ],
        ),
      ],
    ),
  );
}
