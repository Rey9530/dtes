import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import 'datos_venta.dart';
import 'venta.dart';

/// Paso 2: cliente. Opcional en Factura y obligatorio en Crédito fiscal.
class PasoCliente extends ConsumerStatefulWidget {
  const PasoCliente(this.cuenta, {super.key, required this.alContinuar});

  final Cuenta cuenta;
  final VoidCallback alContinuar;

  @override
  ConsumerState<PasoCliente> createState() => _PasoClienteState();
}

class _PasoClienteState extends ConsumerState<PasoCliente> {
  final _control = TextEditingController();
  Timer? _espera;
  String _busqueda = '';

  @override
  void dispose() {
    _espera?.cancel();
    _control.dispose();
    super.dispose();
  }

  void _buscar(String texto) {
    _espera?.cancel();
    final limpio = texto.trim().replaceAll(RegExp(r'\s+'), ' ');
    // Borrar todo responde al instante; escribir espera 0.4 s.
    if (limpio.isEmpty) return setState(() => _busqueda = '');
    _espera = Timer(const Duration(milliseconds: 400), () => setState(() => _busqueda = limpio));
  }

  void _elegir(ClienteVenta? c) {
    ref.read(ventaProvider.notifier).elegirCliente(c);
    widget.alContinuar();
  }

  @override
  Widget build(BuildContext context) {
    final elegido = widget.cuenta.venta.cliente;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.all(16),
      children: [
        Campo(
          'Buscar cliente',
          control: _control,
          pista: 'Buscar por nombre',
          icono: 'search-line',
          accion: TextInputAction.search,
          alCambiar: _buscar,
        ),
        const SizedBox(height: 16),
        if (_busqueda.isNotEmpty)
          _resultados(elegido)
        else if (elegido != null)
          _lista([elegido], elegido)
        else
          const Vacio(icono: 'user-search-line', mensaje: 'Selecciona un cliente', detalle: 'Escribe para buscar'),
        if (!widget.cuenta.venta.esCreditoFiscal) ...[
          const SizedBox(height: 16),
          Boton('Continuar sin cliente', tipo: TipoBoton.texto, alTocar: () => _elegir(null)),
        ],
      ],
    );
  }

  Widget _resultados(ClienteVenta? elegido) => switch (ref.watch(clientesVentaProvider(_busqueda))) {
    AsyncData(value: []) => Vacio(
      icono: 'user-search-line',
      mensaje: 'Sin resultados',
      detalle: 'Ningún cliente coincide con «$_busqueda».',
    ),
    AsyncData(:final value) => _lista(value, elegido),
    AsyncError(:final error, isLoading: false) => Vacio.error(
      'No se pudieron cargar los clientes',
      detalle: mensajeDe(error),
      alReintentar: () => ref.invalidate(clientesVentaProvider(_busqueda)),
    ),
    _ => const EsqueletoLista(filas: 4),
  };

  Widget _lista(List<ClienteVenta> clientes, ClienteVenta? elegido) => Tarjeta.lista(
    filas: [
      for (final c in clientes)
        Semantics(
          button: true,
          selected: c.id == elegido?.id,
          child: Material(
            color: c.id == elegido?.id ? Colores.exito : Colors.transparent,
            child: InkWell(
              onTap: () => _elegir(c),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            Text(c.nombre, style: texto(16, peso: negrita)),
                            if (c.documento.isNotEmpty) Text(c.documento, style: apagado(14)),
                          ],
                        ),
                      ),
                      c.id == elegido?.id
                          ? const Icono('checkbox-circle-fill', tamano: 24, color: Colores.enlace)
                          : const Icono('arrow-right-s-line', tamano: 24, color: Colores.texto2),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
