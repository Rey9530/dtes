import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import '../vender/datos_venta.dart' show clientesVentaProvider;
import '../vender/venta.dart' show ClienteVenta;
import 'datos_cobros.dart';
import 'hoja_filtros_cobros.dart';

/// Facturas a crédito con saldo, las más antiguas primero.
class PantallaPorCobrar extends ConsumerStatefulWidget {
  const PantallaPorCobrar({super.key});

  @override
  ConsumerState<PantallaPorCobrar> createState() => _PantallaPorCobrarState();
}

class _PantallaPorCobrarState extends ConsumerState<PantallaPorCobrar> {
  static const _minimo = 3;

  final _control = TextEditingController();
  Timer? _espera;

  /// Texto con el que se sugieren clientes; vacío muestra las cuentas.
  String _busqueda = '';

  /// Resultado del último pago.
  (String, String?)? _aviso;

  @override
  void dispose() {
    _espera?.cancel();
    _control.dispose();
    super.dispose();
  }

  void _filtrar(FiltroCobros filtro) {
    _espera?.cancel();
    setState(() {
      _busqueda = '';
      _aviso = null;
      _control.text = filtro.cliente?.$2 ?? '';
    });
    ref.read(filtroCobrosProvider.notifier).aplicar(filtro);
  }

  void _buscar(String texto) {
    _espera?.cancel();
    final limpio = texto.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (limpio.isEmpty) return _filtrar(ref.read(filtroCobrosProvider).deCliente(null));
    setState(() {}); // Muestra la X.
    _espera = Timer(
      const Duration(milliseconds: 500),
      () => setState(() => _busqueda = limpio.length < _minimo ? '' : limpio),
    );
  }

  Future<void> _abrirFiltros() async {
    soltarTeclado();
    final nuevo = await mostrarHoja<FiltroCobros>(
      context,
      contenido: (_) => HojaFiltrosCobros(ref.read(filtroCobrosProvider)),
    );
    if (nuevo != null && mounted) _filtrar(nuevo);
  }

  Future<void> _abrir(CuentaPorCobrar c) async {
    soltarTeclado();
    setState(() => _aviso = null);
    final aviso = await context.push<(String, String?)>('/cuenta', extra: c);
    if (aviso != null && mounted) setState(() => _aviso = aviso);
  }

  Future<void> _recargar() {
    setState(() => _aviso = null);
    return ref.refresh(cobrosProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final lista = ref.watch(cobrosProvider);
    final datos = lista.value;
    return Pantalla(
      superior: BarraSuperior(
        'Por cobrar',
        derecha: BotonIcono(
          'refresh-line',
          'Recargar',
          color: Colores.enlace,
          alTocar: lista.isLoading ? null : () => _recargar().then((_) {}, onError: (_) {}),
        ),
      ),
      contenido: ListaDesplazable(
        alRefrescar: _recargar,
        alContinuar: _busqueda.isEmpty && datos?.falloAlContinuar == null
            ? ref.read(cobrosProvider.notifier).continuar
            : null,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            sliver: SliverToBoxAdapter(
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Campo(
                      'Buscar cliente',
                      etiquetaOculta: true,
                      control: _control,
                      pista: 'Buscar cliente (mín. $_minimo letras)',
                      icono: 'search-line',
                      accion: TextInputAction.search,
                      derecha: _control.text.isEmpty
                          ? null
                          : BotonIcono(
                              'close-line',
                              'Quitar cliente',
                              color: Colores.texto2,
                              tamano: 22,
                              alTocar: () => _filtrar(ref.read(filtroCobrosProvider).deCliente(null)),
                            ),
                      alCambiar: _buscar,
                    ),
                  ),
                  BotonFiltros(alTocar: _abrirFiltros),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: _busqueda.isEmpty ? _cuentas(lista) : SliverToBoxAdapter(child: _sugerencias()),
          ),
        ],
      ),
    );
  }

  Widget _sugerencias() => switch (ref.watch(clientesVentaProvider(_busqueda))) {
    AsyncData(value: []) => Vacio(
      icono: 'user-search-line',
      mensaje: 'Sin resultados',
      detalle: 'Ningún cliente coincide con «$_busqueda».',
    ),
    AsyncData(:final value) => Tarjeta.lista(filas: [for (final c in value) _sugerencia(c)]),
    AsyncError(:final error, isLoading: false) => Vacio.error(
      'No se pudieron cargar los clientes',
      detalle: mensajeDe(error),
      alReintentar: () => ref.invalidate(clientesVentaProvider(_busqueda)),
    ),
    _ => const EsqueletoLista(filas: 4),
  };

  Widget _sugerencia(ClienteVenta c) {
    final nrc = aTexto(c.json['registro_nrc']);
    final detalle = nrc.isEmpty ? c.documento : 'NRC $nrc';
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () {
          soltarTeclado();
          _filtrar(ref.read(filtroCobrosProvider).deCliente((c.id, c.nombre)));
        },
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.nombre, style: texto(16, peso: negrita)),
              if (detalle.isNotEmpty) Text(detalle, style: apagado(14)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cuentas(AsyncValue<ListaCobros> lista) {
    final datos = lista.value;
    final filtro = ref.watch(filtroCobrosProvider);
    final aviso = _aviso == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Aviso(TipoAviso.exito, _aviso!.$1, detalle: _aviso!.$2),
          );
    if (lista.hasError && !lista.isLoading) {
      return SliverList.list(
        children: [
          ?aviso,
          Vacio.error(
            'No se pudieron cargar las cuentas por cobrar',
            detalle: mensajeDe(lista.error!),
            alReintentar: () => ref.invalidate(cobrosProvider),
          ),
        ],
      );
    }
    if (datos == null) return const SliverToBoxAdapter(child: _Cargando());
    if (datos.filas.isEmpty) {
      return SliverList.list(
        children: [
          ?aviso,
          filtro.limita
              ? Vacio(
                  icono: 'file-search-line',
                  mensaje: 'Sin resultados para estos filtros',
                  detalle: 'Prueba con otro cliente o sucursal.',
                  accion: Boton(
                    'Limpiar filtros',
                    tipo: TipoBoton.secundario,
                    alTocar: () => _filtrar(const FiltroCobros()),
                  ),
                )
              : const Vacio(
                  icono: 'checkbox-circle-fill',
                  mensaje: 'No hay cuentas por cobrar pendientes',
                  detalle: 'Las facturas a crédito con saldo pendiente aparecerán aquí.',
                ),
        ],
      );
    }
    return SliverOpacity(
      opacity: lista.isLoading ? 0.5 : 1,
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(child: aviso),
          SliverToBoxAdapter(child: _saldo(datos)),
          SliverPadding(
            padding: const EdgeInsets.only(top: 14, bottom: 8),
            sliver: SliverToBoxAdapter(
              child: EncabezadoLista(
                '${cuantos(datos.registros, 'registro', 'registros')} en total',
                filtro.descripcion,
              ),
            ),
          ),
          SliverTarjeta(
            filas: datos.filas.length,
            constructor: (i) => _Fila(datos.filas[i], alTocar: () => _abrir(datos.filas[i])),
          ),
          SliverToBoxAdapter(
            child: PieLista(
              hayMas: datos.hayMas,
              fallo: datos.falloAlContinuar != null,
              alReintentar: ref.read(cobrosProvider.notifier).continuar,
            ),
          ),
        ],
      ),
    );
  }

  Widget _saldo(ListaCobros datos) => Tarjeta(
    relleno: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: [
        Text('Saldo pendiente', style: apagado(14)),
        Wrap(
          spacing: 10,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(dinero(datos.resumen), style: importe(28)),
            ),
            Text(cuantos(datos.registros, 'factura', 'facturas'), style: apagado(14)),
          ],
        ),
      ],
    ),
  );
}

class _Fila extends StatelessWidget {
  const _Fila(this.cuenta, {required this.alTocar});

  final CuentaPorCobrar cuenta;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final c = cuenta;
    final dias = c.diasParaVencer;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: alTocar,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        c.cliente,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: texto(16, peso: negrita),
                      ),
                      Text(
                        [
                          '${c.tipo} ${sinCeros(c.numero)}',
                          if (c.abonado > 0) 'Abono parcial · de ${dinero(c.total)}',
                        ].join('\n'),
                        style: apagado(14),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 5,
                  children: [
                    Text(dinero(c.saldo), style: importe(16)),
                    if (dias != null) Etiqueta.vencimiento(dias),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 14,
    children: [
      Cargando(
        child: Tarjeta(
          relleno: EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [Esqueleto(110, 14), Esqueleto(170, 30)],
          ),
        ),
      ),
      EsqueletoLista(filas: 6),
    ],
  );
}
