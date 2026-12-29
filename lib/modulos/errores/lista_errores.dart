import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import 'datos_errores.dart';

/// Pestaña «Con errores»: facturas que Hacienda no ha aceptado.
class ListaErrores extends ConsumerWidget {
  const ListaErrores({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(erroresProvider);
    final resultado = ref.watch(resultadoErroresProvider);
    final facturas = estado.value?.facturas;
    final fallo = estado.hasError && !estado.isLoading;

    return RefreshIndicator(
      color: Colores.enlace,
      onRefresh: () {
        ref.read(resultadoErroresProvider.notifier).quitar();
        return ref.refresh(erroresProvider.future).then((_) {}, onError: (_) {});
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverMainAxisGroup(
              slivers: [
                if (resultado case (final titulo, final detalle))
                  _bloque(Aviso(TipoAviso.exito, titulo, detalle: detalle)),
                if (fallo)
                  _bloque(
                    Vacio.error(
                      'No se pudieron cargar las facturas',
                      detalle: mensajeDe(estado.error!),
                      alReintentar: () => ref.invalidate(erroresProvider),
                    ),
                  )
                else if (facturas == null)
                  _bloque(const _Cargando())
                else if (facturas.isEmpty)
                  _bloque(
                    const Vacio(
                      icono: 'checkbox-circle-fill',
                      mensaje: 'No hay facturas con errores',
                      detalle: 'Hacienda aceptó todos tus documentos.',
                    ),
                  )
                else ...[
                  if (resultado == null)
                    _bloque(
                      Text(
                        'Estas facturas dieron algún error al enviarlas al Ministerio de Hacienda. '
                        'Verifica las observaciones y soluciónalas.',
                        style: apagado(15),
                      ),
                    ),
                  SliverTarjeta(
                    filas: facturas.length,
                    constructor: (i) => FilaConError(
                      facturas[i],
                      alTocar: facturas[i].procesando
                          ? null
                          : () {
                              ref.read(resultadoErroresProvider.notifier).quitar();
                              context.push('/error/${facturas[i].id}');
                            },
                    ),
                  ),
                  if (facturas.any((f) => f.admiteContingencia))
                    SliverPadding(
                      padding: const EdgeInsets.only(top: 14),
                      sliver: SliverToBoxAdapter(
                        child: Boton(
                          'Crear contingencia',
                          tipo: TipoBoton.secundario,
                          icono: 'file-list-3-line',
                          alTocar: () {
                            ref.read(resultadoErroresProvider.notifier).quitar();
                            context.push('/contingencia');
                          },
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _bloque(Widget hijo) => SliverPadding(
    padding: const EdgeInsets.only(bottom: 14),
    sliver: SliverToBoxAdapter(child: hijo),
  );
}

/// Una factura con error. Con [elegida] lleva casilla o queda apagada si no se puede elegir.
class FilaConError extends StatelessWidget {
  const FilaConError(this.factura, {super.key, required this.alTocar, this.seleccion = false, this.elegida = false});

  final FacturaConError factura;
  final VoidCallback? alTocar;

  /// Se está eligiendo para una contingencia: oculta las observaciones.
  final bool seleccion;
  final bool elegida;

  @override
  Widget build(BuildContext context) {
    final f = factura;
    final dia = f.fecha == null ? '' : ' · ${fecha(f.fecha!).substring(0, 5)}';
    final elegible = seleccion && alTocar != null;
    return Semantics(
      button: alTocar != null && !seleccion,
      checked: elegible ? elegida : null,
      child: Material(
        color: elegida
            ? Colores.exito
            : seleccion && !elegible
            ? Colores.campoBloqueado
            : Colors.transparent,
        child: InkWell(
          onTap: alTocar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              spacing: 12,
              children: [
                if (elegible) _Casilla(marcada: elegida),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 6,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          Expanded(
                            child: Text(f.cliente, style: texto(16, peso: negrita)),
                          ),
                          Text(dinero(f.total), style: importe(16)),
                        ],
                      ),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text('${f.nombre}$dia', style: apagado(14)),
                          if (f.procesando)
                            const Etiqueta.procesando()
                          else if (f.anexada)
                            const Etiqueta.enContingencia()
                          else
                            const Etiqueta.errorDte(),
                        ],
                      ),
                      if (!seleccion)
                        Text(
                          f.procesando ? 'Ya anexada a una contingencia' : f.observaciones,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: texto(14, color: f.anexada ? Colores.texto2 : Colores.error),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Casilla extends StatelessWidget {
  const _Casilla({required this.marcada});

  final bool marcada;

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: marcada ? Colores.enlace : Colores.tarjeta,
      border: Border.all(color: marcada ? Colores.enlace : Colores.bordeCampo, width: 2),
      borderRadius: BorderRadius.circular(7),
    ),
    child: marcada ? const Icono('check-line', tamano: 18, color: Colors.white) : null,
  );
}

class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) => Cargando(
    child: Tarjeta.lista(
      filas: [
        for (var i = 0; i < 4; i++)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [Esqueleto(170, 16), Esqueleto(70, 16)],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [Esqueleto(130, 12), Esqueleto(100, 20)],
                ),
                Esqueleto(double.infinity, 12),
              ],
            ),
          ),
      ],
    ),
  );
}
