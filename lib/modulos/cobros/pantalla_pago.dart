import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';
import '../vender/venta.dart' show MetodoPago;
import 'datos_cobros.dart';
import 'pantalla_cuenta.dart' show CifrasCuenta;

/// Pago total o parcial de una factura. Devuelve el aviso; con detalle si la factura quedó pagada.
class PantallaPago extends ConsumerStatefulWidget {
  const PantallaPago(this.cuenta, {super.key});

  final CuentaPorCobrar cuenta;

  @override
  ConsumerState<PantallaPago> createState() => _PantallaPagoState();
}

class _PantallaPagoState extends ConsumerState<PantallaPago> {
  final _comprobante = TextEditingController();
  final _nota = TextEditingController();
  bool _total = true;
  double? _parcial;
  int? _metodo;

  /// Ya se intentó registrar: se marcan los errores.
  bool _validado = false;
  bool _ocupado = false;

  /// Título y detalle del último fallo.
  (String, String?)? _fallo;

  /// El pago pudo quedar registrado: repetirlo lo cobraría dos veces.
  bool _sinRespuesta = false;

  CuentaPorCobrar get _c => widget.cuenta;
  double get _monto => _total ? _c.saldo : _parcial ?? 0;

  String? get _errorMonto => _monto <= 0
      ? 'Ingresa un monto mayor que cero.'
      : _monto > _c.saldo
      ? 'El monto supera el saldo pendiente (${dinero(_c.saldo)}).'
      : null;
  String? get _errorMetodo => _metodo == null ? 'Selecciona un método de pago.' : null;
  String? get _errorComprobante => _comprobante.text.trim().isEmpty ? 'Ingresa el número de comprobante.' : null;

  @override
  void dispose() {
    _comprobante.dispose();
    _nota.dispose();
    super.dispose();
  }

  Future<void> _elegirMetodo(List<(int, String)> metodos) async {
    soltarTeclado();
    final id = await elegirOpcion(
      context,
      nombre: 'Método de pago',
      opciones: metodos,
      actual: _metodo,
      icono: MetodoPago.icono,
    );
    if (id != null) setState(() => _metodo = id);
  }

  Future<void> _registrar() async {
    soltarTeclado();
    if (_errorMonto != null || _errorMetodo != null || _errorComprobante != null) {
      return setState(() => _validado = true);
    }
    setState(() {
      _ocupado = true;
      _fallo = null;
    });
    try {
      final pagada = await ref
          .read(servicioCobrosProvider)
          .pagar(
            _c.id,
            total: _total,
            monto: _monto,
            metodo: _metodo!,
            comprobante: _comprobante.text.trim(),
            nota: _nota.text.trim(),
          );
      if (!mounted) return;
      context.pop(
        pagada
            ? ('Pago ${_total ? 'total' : 'parcial'} realizado', 'La factura ha sido marcada como pagada.')
            : ('Pago parcial realizado con éxito.', null),
      );
    } on ErrorApi catch (e) {
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _sinRespuesta = e.dudoso;
        _fallo = e.dudoso
            ? ('No recibimos respuesta', 'El pago pudo quedar registrado. Revisa los abonos antes de repetirlo.')
            : e.esDeConexion
            ? ('No se pudo registrar el pago. Inténtalo de nuevo.', null)
            : (e.mensaje, null);
      });
    }
  }

  void _revisar() {
    ref.read(cambiosProvider.notifier).avisar();
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final metodos = ref.watch(metodosCobroProvider);
    final bloqueado = _ocupado || _sinRespuesta;
    return PopScope(
      canPop: !_ocupado,
      child: Pantalla(
        separacion: 14,
        superior: BarraSuperior(
          'Registrar pago',
          detalle: '${_c.tipo} ${sinCeros(_c.numero)} · ${_c.cliente}',
          cerrar: true,
          rotuloVolver: 'Cancelar',
          alVolver: () {
            if (_ocupado) return;
            _sinRespuesta ? _revisar() : context.pop();
          },
        ),
        inferior: BarraAccion(
          children: [
            if (_sinRespuesta)
              Boton('Revisar abonos', alto: 52, alTocar: _revisar)
            else
              Boton(_ocupado ? 'Registrando…' : 'Registrar pago', alto: 52, ocupado: _ocupado, alTocar: _registrar),
          ],
        ),
        children: [
          if (_fallo case (final mensaje, final detalle)) Aviso(TipoAviso.error, mensaje, detalle: detalle),
          Tarjeta(relleno: const EdgeInsets.all(14), child: CifrasCuenta(_c)),
          GrupoOpciones<bool>(
            etiqueta: 'Tipo de pago',
            opciones: const [(true, 'Total'), (false, 'Parcial')],
            actual: _total,
            alElegir: bloqueado ? null : (v) => setState(() => _total = v),
          ),
          CampoNumero(
            'Monto a pagar',
            valor: _total ? _c.saldo : _parcial,
            icono: 'money-dollar-circle-line',
            pista: '0.00',
            bloqueado: _total || bloqueado,
            ayuda: _total ? 'El pago total cubre el saldo pendiente de la factura.' : null,
            error: _validado ? _errorMonto : null,
            alCambiar: (v) => setState(() => _parcial = v),
          ),
          CampoLista(
            'Método de pago',
            icono: 'wallet-3-line',
            pista: 'Seleccione',
            valor: metodos.isLoading ? 'Cargando…' : metodos.value?.where((m) => m.$1 == _metodo).firstOrNull?.$2,
            error: metodos.hasError && !metodos.isLoading
                ? '${mensajeDe(metodos.error!)} Toca para reintentar.'
                : _validado
                ? _errorMetodo
                : null,
            alTocar: switch (metodos) {
              _ when bloqueado => null,
              AsyncData(:final value) => () => _elegirMetodo(value),
              AsyncError() => () => ref.invalidate(metodosCobroProvider),
              _ => null,
            },
          ),
          Campo(
            'Número de comprobante',
            control: _comprobante,
            pista: 'Ej. transferencia o recibo',
            maximo: 100,
            bloqueado: bloqueado,
            accion: TextInputAction.next,
            error: _validado ? _errorComprobante : null,
            alCambiar: _validado ? (_) => setState(() {}) : null,
          ),
          Campo(
            'Nota',
            control: _nota,
            pista: 'Información adicional del pago',
            variasLineas: true,
            maximo: 500,
            bloqueado: bloqueado,
          ),
        ],
      ),
    );
  }
}
