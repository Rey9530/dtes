import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../diseno/diseno.dart';
import '../errores/datos_errores.dart';
import '../errores/lista_errores.dart';
import 'lista_emitidas.dart';

enum PestanaFacturas { emitidas, conErrores }

final pestanaFacturasProvider = NotifierProvider<ControlPestana, PestanaFacturas>(ControlPestana.new);

class ControlPestana extends Notifier<PestanaFacturas> {
  @override
  PestanaFacturas build() => PestanaFacturas.emitidas;

  void elegir(PestanaFacturas pestana) => state = pestana;
}

/// Facturas: «Emitidas» y «Con errores». Cambiar de pestaña conserva la otra.
class PantallaFacturas extends ConsumerWidget {
  const PantallaFacturas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actual = ref.watch(pestanaFacturasProvider);
    final errores = ref.watch(erroresProvider).value?.documentos.length ?? 0;
    return Pantalla(
      superior: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const BarraSuperior('Facturas'),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: Colores.tarjeta,
              border: Border(bottom: BorderSide(color: Colores.linea)),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (pestana, nombre, cantidad) in [
                    (PestanaFacturas.emitidas, 'Emitidas', 0),
                    (PestanaFacturas.conErrores, 'Con errores', errores),
                  ])
                    Expanded(
                      child: _Pestana(
                        nombre,
                        cantidad: cantidad,
                        activa: pestana == actual,
                        alTocar: () => ref.read(pestanaFacturasProvider.notifier).elegir(pestana),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      contenido: IndexedStack(index: actual.index, children: const [ListaEmitidas(), ListaErrores()]),
    );
  }
}

class _Pestana extends StatelessWidget {
  const _Pestana(this.nombre, {required this.cantidad, required this.activa, required this.alTocar});

  final String nombre;
  final int cantidad;
  final bool activa;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: activa,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: alTocar,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: activa ? Colores.enlace : Colors.transparent, width: 3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 6,
            children: [
              Flexible(
                child: Text(
                  nombre,
                  style: texto(15, color: activa ? Colores.enlace : Colores.texto2, peso: activa ? negrita : media),
                ),
              ),
              if (cantidad > 0)
                Container(
                  constraints: const BoxConstraints(minWidth: 22),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: Colores.alerta, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    '$cantidad',
                    textAlign: TextAlign.center,
                    style: texto(13, color: Colores.tinta, peso: negrita),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
