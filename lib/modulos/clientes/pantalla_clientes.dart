import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import 'datos_clientes.dart';

/// Lista de clientes, los más recientes primero.
class PantallaClientes extends ConsumerStatefulWidget {
  const PantallaClientes({super.key});

  @override
  ConsumerState<PantallaClientes> createState() => _PantallaClientesState();
}

class _PantallaClientesState extends ConsumerState<PantallaClientes> {
  final _control = TextEditingController();
  Timer? _espera;

  @override
  void dispose() {
    _espera?.cancel();
    _control.dispose();
    super.dispose();
  }

  void _buscar(String texto, {Duration en = const Duration(milliseconds: 500)}) {
    setState(() {}); // Muestra u oculta la ayuda del mínimo.
    _espera?.cancel();
    _espera = Timer(en, () => ref.read(busquedaClientesProvider.notifier).buscar(texto));
  }

  @override
  Widget build(BuildContext context) {
    final lista = ref.watch(clientesProvider);
    final datos = lista.value;
    final escrito = _control.text.trim().length;
    return Pantalla(
      superior: BarraSuperior(
        'Clientes',
        derecha: Boton(
          'Nuevo cliente',
          tipo: TipoBoton.texto,
          icono: 'add-line',
          tamanoTexto: 15,
          margen: 12,
          alTocar: () => context.push('/cliente/nuevo'),
        ),
      ),
      contenido: RefreshIndicator(
        color: Colores.enlace,
        onRefresh: () => ref.refresh(clientesProvider.future).then((_) {}, onError: (_) {}),
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 400 && datos?.falloAlContinuar == null) {
              ref.read(clientesProvider.notifier).continuar();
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
                  child: Campo(
                    'Buscar',
                    etiquetaOculta: true,
                    control: _control,
                    pista: 'Nombre, correo, teléfono…',
                    icono: 'search-line',
                    accion: TextInputAction.search,
                    ayuda: escrito > 0 && escrito < minimoBusqueda
                        ? 'Escribe al menos $minimoBusqueda caracteres para buscar.'
                        : null,
                    alCambiar: _buscar,
                    alEnviar: (t) => _buscar(t, en: Duration.zero),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: switch (lista) {
                  AsyncError(:final error, isLoading: false) => SliverToBoxAdapter(
                    child: Vacio.error(
                      'No se pudieron cargar los clientes',
                      detalle: mensajeDe(error),
                      alReintentar: () => ref.invalidate(clientesProvider),
                    ),
                  ),
                  _ when datos == null => const SliverToBoxAdapter(child: EsqueletoLista(filas: 8, avatar: true)),
                  _ when datos.filas.isEmpty => const SliverToBoxAdapter(
                    child: Vacio(
                      icono: 'user-search-line',
                      mensaje: 'No se encontraron clientes',
                      detalle: 'Prueba con otro nombre, correo o teléfono.',
                    ),
                  ),
                  _ => SliverOpacity(
                    opacity: lista.isLoading ? 0.5 : 1,
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.only(bottom: 8),
                          sliver: SliverToBoxAdapter(
                            child: EncabezadoLista(
                              cuantos(datos.registros, 'cliente', 'clientes'),
                              'Más recientes primero',
                            ),
                          ),
                        ),
                        SliverTarjeta(filas: datos.filas.length, constructor: (i) => _Fila(datos.filas[i])),
                        SliverToBoxAdapter(
                          child: PieLista(
                            hayMas: datos.hayMas,
                            fallo: datos.falloAlContinuar != null,
                            alReintentar: ref.read(clientesProvider.notifier).continuar,
                          ),
                        ),
                      ],
                    ),
                  ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.cliente);

  final FilaCliente cliente;

  @override
  Widget build(BuildContext context) {
    final c = cliente;
    final contacto = [c.correo, c.telefono].where((t) => t.isNotEmpty).join(' · ');
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => context.push('/cliente/${c.id}'),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              spacing: 12,
              children: [
                Avatar(inicial(c.nombre)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        c.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: texto(16, peso: negrita),
                      ),
                      Text(
                        contacto.isEmpty ? '-' : contacto,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: apagado(14),
                      ),
                    ],
                  ),
                ),
                const Icono('arrow-right-s-line', tamano: 24, color: Colores.texto2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
