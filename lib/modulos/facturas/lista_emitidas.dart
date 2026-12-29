import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import 'datos_facturas.dart';
import 'hoja_filtros.dart';

/// Facturas emitidas del rango elegido; hoy por defecto.
class ListaEmitidas extends ConsumerStatefulWidget {
  const ListaEmitidas({super.key});

  @override
  ConsumerState<ListaEmitidas> createState() => _ListaEmitidasState();
}

class _ListaEmitidasState extends ConsumerState<ListaEmitidas> {
  final _busqueda = TextEditingController();
  Timer? _espera;

  @override
  void dispose() {
    _espera?.cancel();
    _busqueda.dispose();
    super.dispose();
  }

  ControlFiltro get _filtro => ref.read(filtroFacturasProvider.notifier);

  void _buscar(String texto, {Duration en = const Duration(milliseconds: 500)}) {
    _espera?.cancel();
    _espera = Timer(en, () {
      final actual = ref.read(filtroFacturasProvider);
      if (texto.trim() != actual.busqueda) _filtro.aplicar(actual.buscando(texto.trim()));
    });
  }

  Future<void> _filtrar() async {
    FocusScope.of(context).unfocus();
    final nuevo = await mostrarHoja<FiltroFacturas>(
      context,
      contenido: (_) => HojaFiltros(ref.read(filtroFacturasProvider)),
    );
    if (nuevo != null && mounted) _filtro.aplicar(nuevo.buscando(_busqueda.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final filtro = ref.watch(filtroFacturasProvider);
    final lista = ref.watch(facturasProvider);
    final datos = lista.value;
    final fallo = lista.hasError && !lista.isLoading;

    return RefreshIndicator(
      color: Colores.enlace,
      onRefresh: () => ref.refresh(facturasProvider.future).then((_) {}, onError: (_) {}),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 400 && datos?.falloAlContinuar == null) {
            ref.read(facturasProvider.notifier).continuar();
          }
          return false;
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              sliver: SliverToBoxAdapter(
                child: Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Campo(
                        'Buscar',
                        etiquetaOculta: true,
                        control: _busqueda,
                        pista: 'Cliente o número de factura…',
                        icono: 'search-line',
                        accion: TextInputAction.search,
                        alCambiar: _buscar,
                        alEnviar: (t) => _buscar(t, en: Duration.zero),
                      ),
                    ),
                    _BotonFiltros(alTocar: _filtrar),
                  ],
                ),
              ),
            ),
            if (fallo)
              SliverToBoxAdapter(
                child: Vacio.error(
                  'Error al cargar facturas',
                  detalle: mensajeDe(lista.error!),
                  alReintentar: () => ref.invalidate(facturasProvider),
                ),
              )
            else if (datos == null)
              const SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: Column(spacing: 14, children: [_CargandoResumen(), EsqueletoLista(filas: 7)]),
                ),
              )
            else if (datos.filas.isEmpty)
              const SliverToBoxAdapter(
                child: Vacio(
                  icono: 'file-search-line',
                  mensaje: 'No se encontraron facturas',
                  detalle: 'Intenta ajustar los filtros o seleccionar otro rango de fechas',
                ),
              )
            else
              SliverOpacity(
                opacity: lista.isLoading ? 0.5 : 1,
                sliver: SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(child: _Resumen(datos.resumen)),
                      SliverPadding(
                        padding: const EdgeInsets.only(top: 14, bottom: 8),
                        sliver: SliverToBoxAdapter(
                          child: EncabezadoLista(
                            _rango(filtro),
                            '1 a ${datos.filas.length} de ${cuantos(datos.registros, 'registro', 'registros')}',
                          ),
                        ),
                      ),
                      SliverTarjeta(
                        filas: datos.filas.length,
                        constructor: (i) => FilaDocumento(datos.filas[i], conFecha: filtro.desde != filtro.hasta),
                      ),
                      SliverToBoxAdapter(
                        child: PieLista(
                          hayMas: datos.hayMas,
                          fallo: datos.falloAlContinuar != null,
                          alReintentar: ref.read(facturasProvider.notifier).continuar,
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 16)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _rango(FiltroFacturas f) {
    if (f.esDeHoy) return 'Hoy, ${fechaLarga(f.desde)}';
    if (f.desde == f.hasta) return fechaLarga(f.desde);
    return '${fechaLarga(f.desde)} – ${fechaLarga(f.hasta)}';
  }
}

class _BotonFiltros extends StatelessWidget {
  const _BotonFiltros({required this.alTocar});

  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Filtros',
    child: Material(
      color: Colores.tarjeta,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: const BorderSide(color: Colores.bordeCampo),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: const SizedBox.square(
          dimension: 52,
          child: Center(child: Icono('equalizer-line', color: Colores.texto)),
        ),
      ),
    ),
  );
}

/// Fila de un documento. También se usa en el detalle del cliente.
class FilaDocumento extends StatelessWidget {
  const FilaDocumento(this.factura, {super.key, this.conFecha = false});

  final FilaFactura factura;

  /// Muestra también el día, cuando la lista abarca varios.
  final bool conFecha;

  @override
  Widget build(BuildContext context) {
    final f = factura;
    final momento = f.fecha == null ? '' : ' · ${conFecha ? fechaHora(f.fecha!) : hora(f.fecha!)}';
    return InkWell(
      onTap: () => context.push('/factura/${f.id}', extra: (f.tipo, f.numero)),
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
                    f.cliente,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: texto(16, peso: negrita),
                  ),
                  Text('${f.tipo} ${sinCeros(f.numero)}$momento', style: apagado(14)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 5,
              children: [
                Text(dinero(f.total), style: importe(16, tachado: f.anulada)),
                f.anulada ? const Etiqueta.anulada() : const Etiqueta.procesada(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Resumen extends StatelessWidget {
  const _Resumen(this.r);

  final ResumenFacturas r;

  @override
  Widget build(BuildContext context) {
    double parte(double monto, double total) => total > 0 ? monto / total * 100 : 0;
    final total = r.total.monto;
    return Tarjeta(
      relleno: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text('Total facturado', style: apagado(14)),
                Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: [
                    Text(dinero(total), style: importe(26)),
                    Text(cuantos(r.total.cantidad, 'factura', 'facturas'), style: apagado(14)),
                  ],
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, (nombre, p, base)) in [
                    ('Consumidor final', r.consumidorFinal, total),
                    ('Crédito fiscal', r.creditoFiscal, total),
                    ('Otras ventas', r.otras, total),
                    ('Anuladas', r.anuladas, total + r.anuladas.monto),
                  ].indexed)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: i == 0
                          ? null
                          : const BoxDecoration(
                              border: Border(left: BorderSide(color: Colores.linea)),
                            ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(nombre, style: apagado(13)),
                          Text(dinero(p.monto), style: importe(16)),
                          Text('${p.cantidad} · ${porcentaje(parte(p.monto, base))}', style: apagado(13)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CargandoResumen extends StatelessWidget {
  const _CargandoResumen();

  @override
  Widget build(BuildContext context) => const Cargando(
    child: Tarjeta(
      relleno: EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [Esqueleto(110, 14), Esqueleto(150, 28), Esqueleto(double.infinity, 40)],
      ),
    ),
  );
}
