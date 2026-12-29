import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import 'datos_venta.dart';
import 'finales.dart';
import 'paso_cliente.dart';
import 'paso_cobro.dart';
import 'paso_productos.dart';
import 'venta.dart';

/// Venta en tres pasos: Productos, Cliente y Cobro.
class PantallaVender extends ConsumerStatefulWidget {
  const PantallaVender({super.key});

  @override
  ConsumerState<PantallaVender> createState() => _PantallaVenderState();
}

class _PantallaVenderState extends ConsumerState<PantallaVender> {
  int _paso = 0;
  bool _cobrando = false;
  String? _error;
  Resultado? _resultado;

  ControlVenta get _control => ref.read(ventaProvider.notifier);

  void _ir(int paso) {
    soltarTeclado();
    setState(() {
      _paso = paso;
      _error = null;
    });
  }

  Future<void> _atras() async {
    if (_cobrando) return;
    if (_paso > 0) return _ir(_paso - 1);
    final hayProductos = ref.read(ventaProvider).value?.lineas.isNotEmpty ?? false;
    if (hayProductos) {
      final salir = await confirmar(
        context,
        nombre: '¿Salir sin guardar?',
        mensaje: Text('Tienes productos en el carrito.', style: texto(16)),
        aceptar: 'Salir',
        cancelar: 'Seguir',
        peligro: true,
      );
      if (!salir || !mounted) return;
      _control.vaciar();
    }
    if (mounted) _salir();
  }

  void _salir() => context.canPop() ? context.pop() : context.go('/inicio');

  Future<void> _cobrar(Cuenta cuenta) async {
    soltarTeclado();
    setState(() {
      _cobrando = true;
      _error = null;
    });
    Resultado? resultado;
    String? error;
    try {
      resultado = await _control.cobrar(cuenta);
    } on Object catch (e) {
      error = mensajeDe(e);
    }
    if (!mounted) return;
    setState(() {
      _cobrando = false;
      _error = error;
      _resultado = resultado is SinRespuesta ? null : resultado;
    });
  }

  void _nuevaVenta() {
    _control.vaciar();
    setState(() {
      _resultado = null;
      _paso = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final venta = ref.watch(ventaProvider).value;
    final datos = ref.watch(datosVentaProvider).value;
    // Se adelanta la carga para que el selector abra con los productos listos.
    ref.watch(catalogoProvider);

    final resultado = _resultado;
    if (resultado is Emitida) return VentaEmitida(resultado, alSalir: _salir, alVender: _nuevaVenta);
    if (resultado is Rechazada) return VentaRechazada(resultado, alSalir: _salir, alVender: _nuevaVenta);
    if (venta != null && venta.enviada) {
      return VentaSinRespuesta(
        venta,
        alSalir: _salir,
        alConfirmarExiste: _nuevaVenta,
        alConfirmarNoExiste: () {
          _control.permitirCobrar();
          // El número siguiente pudo cambiar, o los datos no cargaron por el corte.
          ref.invalidate(datosVentaProvider);
          _ir(2);
        },
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (salio, _) => salio ? null : _atras(),
      child: venta == null || datos == null ? _Preparando(alSalir: _salir) : _pasos(Cuenta(venta, datos)),
    );
  }

  Widget _pasos(Cuenta cuenta) {
    final numero = cuenta.datos.correlativos?[cuenta.venta.documento];
    final falta = [cuenta.faltaEnProductos, cuenta.faltaEnCliente, cuenta.faltaEnCobro][_paso];
    return Pantalla(
      superior: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BarraSuperior(
            cuenta.venta.esCreditoFiscal ? 'Crédito fiscal' : 'Factura',
            detalle: numero == null ? null : 'N.º $numero',
            cerrar: _paso == 0,
            rotuloVolver: _paso == 0 ? 'Salir de la venta' : 'Atrás',
            alVolver: _atras,
          ),
          PasosVenta(actual: _paso),
        ],
      ),
      contenido: AbsorbPointer(
        absorbing: _cobrando,
        child: AnimatedOpacity(
          opacity: _cobrando ? 0.55 : 1,
          duration: const Duration(milliseconds: 150),
          child: switch (_paso) {
            0 => PasoProductos(cuenta),
            1 => PasoCliente(cuenta, alContinuar: () => _ir(2)),
            _ => PasoCobro(cuenta, error: _error, alCambiarCliente: () => _ir(1)),
          },
        ),
      ),
      inferior: BarraAccion(
        children: [
          Row(
            spacing: 16,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: 104, maxWidth: MediaQuery.sizeOf(context).width * 0.42),
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total', style: apagado(13)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(dinero(cuenta.total), style: importe(24)),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Boton(
                  _cobrando
                      ? 'Guardando…'
                      : _paso == 2
                      ? 'Cobrar'
                      : 'Continuar',
                  alto: 52,
                  ocupado: _cobrando,
                  alTocar: falta != null
                      ? null
                      : _paso == 2
                      ? () => _cobrar(cuenta)
                      : () => _ir(_paso + 1),
                ),
              ),
            ],
          ),
          if (falta != null) MotivoBloqueo(falta),
        ],
      ),
    );
  }
}

class _Preparando extends StatelessWidget {
  const _Preparando({required this.alSalir});

  final VoidCallback alSalir;

  @override
  Widget build(BuildContext context) => Pantalla(
    superior: BarraSuperior('Vender', cerrar: true, rotuloVolver: 'Salir de la venta', alVolver: alSalir),
    contenido: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 14,
        children: [
          const Girador(tamano: 40, color: Colores.enlace),
          Text('Preparando la venta…', style: texto(16, peso: media)),
        ],
      ),
    ),
  );
}
