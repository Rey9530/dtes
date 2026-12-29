import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';
import '../errores/datos_errores.dart';
import '../facturas/pantalla_facturas.dart';
import 'datos_inicio.dart';

/// Resumen del negocio. Cada bloque carga y falla por separado.
class PantallaInicio extends ConsumerStatefulWidget {
  const PantallaInicio({super.key});

  @override
  ConsumerState<PantallaInicio> createState() => _PantallaInicioState();
}

class _PantallaInicioState extends ConsumerState<PantallaInicio> {
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(onResume: _refrescar);
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  Future<void> _refrescar() async {
    ref
      ..invalidate(indicadoresProvider)
      ..invalidate(resumenPorCobrarProvider)
      ..invalidate(erroresProvider);
    // Cada bloque muestra su propio error.
    await Future.wait([
      ref.read(indicadoresProvider.future).then((_) {}, onError: (_) {}),
      ref.read(resumenPorCobrarProvider.future).then((_) {}, onError: (_) {}),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final indicadores = ref.watch(indicadoresProvider);
    final porCobrar = ref.watch(resumenPorCobrarProvider);
    final errores = ref.watch(erroresProvider).value?.facturas.length ?? 0;

    return Pantalla(
      barraOscura: true,
      alRefrescar: _refrescar,
      contenido: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
        children: [
          _Encabezado(indicadores, alReintentar: () => ref.invalidate(indicadoresProvider)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                if (errores > 0)
                  _AvisoErrores(
                    errores,
                    alTocar: () {
                      ref.read(pestanaFacturasProvider.notifier).elegir(PestanaFacturas.conErrores);
                      context.go('/facturas');
                    },
                  ),
                if (!indicadores.fallo) _MesEnCurso(indicadores.value),
                _PorCobrar(porCobrar, alReintentar: () => ref.invalidate(resumenPorCobrarProvider)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension<T> on AsyncValue<T> {
  /// Terminó con error y no está reintentando.
  bool get fallo => hasError && !isLoading;
}

/// El logo de la empresa sobre blanco, porque muchos son oscuros. Sin logo, el de HelixSYS.
class _LogoEmpresa extends ConsumerWidget {
  const _LogoEmpresa(this.empresa);

  final String empresa;

  static const _ancho = 96.0;
  static const _alto = 40.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isotipo = Image.asset('assets/marca/helixsys-isotipo.png', width: 44, height: 24, semanticLabel: 'HelixSYS');
    final logo = ref.watch(logoProvider);
    if (logo == null) return isotipo;
    final densidad = MediaQuery.devicePixelRatioOf(context);
    return Image(
      // Algunos logos miden miles de píxeles: se cargan ya reducidos.
      image: ResizeImage(
        MemoryImage(logo),
        width: (_ancho * densidad).round(),
        height: (_alto * densidad).round(),
        policy: ResizeImagePolicy.fit,
      ),
      fit: BoxFit.contain,
      semanticLabel: 'Logo de $empresa',
      errorBuilder: (_, _, _) => isotipo,
      frameBuilder: (_, imagen, cuadro, _) => cuadro == null
          ? const SizedBox.square(dimension: _alto + 8)
          : Container(
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(maxWidth: _ancho + 8),
              height: _alto + 8,
              decoration: BoxDecoration(color: Colores.tarjeta, borderRadius: BorderRadius.circular(8)),
              child: imagen,
            ),
    );
  }
}

class _Encabezado extends ConsumerWidget {
  const _Encabezado(this.indicadores, {required this.alReintentar});

  final AsyncValue<Indicadores> indicadores;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(sesionProvider).usuario;
    return Container(
      decoration: const BoxDecoration(
        color: Colores.tinta,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 4, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          Row(
            spacing: 12,
            children: [
              _LogoEmpresa(usuario?.empresa ?? ''),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    usuario?.empresa ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: titulo(16, color: Colores.sobreOscuro),
                  ),
                ),
              ),
              Semantics(
                container: true,
                button: true,
                label: 'Mi perfil',
                child: InkWell(
                  onTap: () => context.push('/perfil'),
                  customBorder: const CircleBorder(),
                  child: Avatar(usuario?.iniciales ?? '', tamano: 48),
                ),
              ),
            ],
          ),
          if (indicadores.fallo)
            _error()
          else if (indicadores.value case final i?)
            _ventasDeHoy(i.hoy)
          else
            const _CargandoVentas(),
        ],
      ),
    );
  }

  Widget _ventasDeHoy(Ventas v) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Text('Venta bruta hoy', style: texto(14, color: Colores.sobreOscuro2)),
      FittedBox(
        child: Text(dinero(v.bruta), style: importe(40, color: Colores.sobreOscuro)),
      ),
      Text('IVA ${dinero(v.iva)} · neta ${dinero(v.neta)}', style: texto(14, color: Colores.sobreOscuro2)),
      Text(
        '${cuantos(v.transacciones, 'transacción', 'transacciones')} · ticket ${dinero(v.ticket)}',
        style: texto(14, color: Colores.sobreOscuro2),
      ),
    ],
  );

  Widget _error() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 20,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          const Icono('wifi-off-line', tamano: 28, color: Colores.alerta),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  'No se pudieron cargar los indicadores de hoy y del mes.',
                  style: texto(15, color: Colores.sobreOscuro, peso: negrita),
                ),
                Text(_problema(indicadores.error!), style: texto(14, color: Colores.sobreOscuro2)),
              ],
            ),
          ),
        ],
      ),
      Boton('Reintentar', tipo: TipoBoton.sobreOscuro, icono: 'refresh-line', alTocar: alReintentar),
    ],
  );
}

String _problema(Object error) =>
    error is ErrorApi && !error.esDeConexion ? error.mensaje : 'Puede ser un problema de conexión con el servidor.';

class _CargandoVentas extends StatelessWidget {
  const _CargandoVentas();

  @override
  Widget build(BuildContext context) => const Cargando(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Esqueleto(120, 16, color: Colores.oscuro2),
        Esqueleto(210, 42, color: Colores.oscuro2),
        Esqueleto(180, 14, color: Colores.oscuro2),
        Esqueleto(200, 14, color: Colores.oscuro2),
      ],
    ),
  );
}

class _AvisoErrores extends StatelessWidget {
  const _AvisoErrores(this.cantidad, {required this.alTocar});

  final int cantidad;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: Colores.alertaFondo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFF3D596)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
            child: Row(
              spacing: 10,
              children: [
                const Icono('error-warning-fill', color: Colores.alertaTexto),
                Expanded(
                  child: Text(
                    '$cantidad DTE con errores',
                    style: texto(15, color: Colores.alertaTexto, peso: negrita),
                  ),
                ),
                const Icono('arrow-right-s-line', tamano: 24, color: Colores.alertaTexto),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _MesEnCurso extends StatelessWidget {
  const _MesEnCurso(this.indicadores);

  final Indicadores? indicadores;

  @override
  Widget build(BuildContext context) {
    final i = indicadores;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Semantics(header: true, child: Text('Mes en curso', style: titulo(16))),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: i == null
                ? [for (var n = 0; n < 2; n++) const Expanded(child: _CargandoDato())]
                : [
                    Expanded(
                      child: _Dato(
                        'Venta bruta del mes',
                        Text(dinero(i.mes.bruta), style: importe(20)),
                        'IVA ${dinero(i.mes.iva)}\nNeta ${dinero(i.mes.neta)}\n'
                            '${cuantos(i.mes.transacciones, 'transacción', 'transacciones')}',
                      ),
                    ),
                    Expanded(child: _crecimiento(i.crecimiento)),
                  ],
          ),
        ),
      ],
    );
  }

  Widget _crecimiento(double valor) {
    if (valor == 0) {
      return _Dato('Crecimiento mensual', Text('—', style: importe(20)), 'Sin cambio o sin ventas el mes anterior');
    }
    final sube = valor > 0;
    final color = sube ? Colores.enlace : Colores.error;
    return _Dato(
      'Crecimiento mensual',
      Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Transform.flip(
            flipY: !sube,
            child: Icono('arrow-up-line', tamano: 20, color: color),
          ),
          Text('${sube ? '+' : '−'}${porcentaje(valor.abs())}', style: importe(20, color: color)),
        ],
      ),
      'Venta bruta del mes vs. mes anterior',
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.nombre, this.valor, this.detalle);

  final String nombre;
  final Widget valor;
  final String detalle;

  @override
  Widget build(BuildContext context) => Tarjeta(
    relleno: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(nombre, style: apagado(14)),
        FittedBox(fit: BoxFit.scaleDown, child: valor),
        Text(detalle, style: apagado(13)),
      ],
    ),
  );
}

class _CargandoDato extends StatelessWidget {
  const _CargandoDato();

  @override
  Widget build(BuildContext context) => const Cargando(
    child: Tarjeta(
      relleno: EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [Esqueleto(90, 14), Esqueleto(120, 24), Esqueleto(double.infinity, 12)],
      ),
    ),
  );
}

class _PorCobrar extends StatelessWidget {
  const _PorCobrar(this.resumen, {required this.alReintentar});

  final AsyncValue<ResumenPorCobrar> resumen;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) {
    final r = resumen.value;
    if (r == null && !resumen.fallo) {
      return const Cargando(
        child: Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [Esqueleto(150, 16), Esqueleto(170, 28), Esqueleto(double.infinity, 44)],
          ),
        ),
      );
    }
    return Tarjeta.columna(
      separacion: 0,
      // El botón «Ver» mide 48 de alto; se descuenta del margen para que el título quede donde va.
      relleno: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(header: true, child: Text('Cuentas por cobrar', style: titulo(16))),
            ),
            Boton('Ver', tipo: TipoBoton.texto, margen: 12, alTocar: () => context.go('/por-cobrar')),
          ],
        ),
        if (resumen.fallo) ...[
          Aviso(
            TipoAviso.error,
            'No se pudo cargar el estado de cuentas por cobrar.',
            detalle: _problema(resumen.error!),
          ),
          const SizedBox(height: 12),
          Boton('Reintentar', tipo: TipoBoton.secundario, icono: 'refresh-line', alTocar: alReintentar),
        ] else if (r!.facturas == 0 && r.pendiente == 0)
          Text('No hay facturas pendientes de cobro.', style: apagado(15))
        else ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(dinero(r.pendiente), style: importe(24)),
              Text('Total pendiente · ${cuantos(r.facturas, 'factura', 'facturas')}', style: apagado(14)),
            ],
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Linea()),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(
                child: _parte(
                  'error-warning-fill',
                  'Vencido',
                  Colores.error,
                  r.vencido,
                  '${porcentaje(r.pendiente > 0 ? r.vencido / r.pendiente * 100 : 0, decimales: 1)} del pendiente',
                ),
              ),
              Expanded(child: _parte('time-line', 'Vence en 7 días', Colores.alertaTexto, r.proximo, null)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _parte(String icono, String nombre, Color color, double valor, String? detalle) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 2,
    children: [
      Row(
        spacing: 5,
        children: [
          Icono(icono, tamano: 16, color: color),
          Flexible(
            child: Text(
              nombre,
              style: texto(14, color: color, peso: negrita),
            ),
          ),
        ],
      ),
      Text(dinero(valor), style: importe(17)),
      if (detalle != null) Text(detalle, style: apagado(13)),
    ],
  );
}
