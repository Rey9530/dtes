import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart' hide Linea;
import '../../diseno/superficies.dart' as d show Linea;
import '../../nucleo/formatos.dart';
import 'datos_venta.dart';
import 'paso_productos.dart' show AvisoDatos;
import 'venta.dart';

/// Paso 3: totales y pago.
class PasoCobro extends ConsumerStatefulWidget {
  const PasoCobro(this.cuenta, {super.key, required this.error, required this.alCambiarCliente});

  final Cuenta cuenta;

  /// El servidor no aceptó la venta y la factura no se creó.
  final String? error;
  final VoidCallback alCambiarCliente;

  @override
  ConsumerState<PasoCobro> createState() => _PasoCobroState();
}

class _PasoCobroState extends ConsumerState<PasoCobro> {
  final _desplazamiento = ScrollController();
  late final _notas = TextEditingController(text: widget.cuenta.venta.notas);

  Cuenta get _cuenta => widget.cuenta;
  Pago get _pago => _cuenta.venta.pago;

  void _cambiar(Pago p) => ref.read(ventaProvider.notifier).cambiarPago(p);

  @override
  void didUpdateWidget(PasoCobro anterior) {
    super.didUpdateWidget(anterior);
    // El aviso del fallo está arriba y «Cobrar», abajo.
    if (widget.error != null && anterior.error == null) _desplazamiento.jumpTo(0);
  }

  @override
  void dispose() {
    _desplazamiento.dispose();
    _notas.dispose();
    super.dispose();
  }

  Future<void> _elegirMetodo() async {
    final metodo = await mostrarHoja<int>(context, contenido: (_) => _HojaMetodo(_cuenta));
    if (metodo == null || !mounted) return;
    if (metodo == MetodoPago.credito && _cuenta.motivoSinCredito != null) return _ofrecerCredito();
    _cambiar(_pago.conMetodo(metodo));
  }

  Future<void> _ofrecerCredito() async {
    final cliente = _cuenta.venta.cliente!;
    final ir = await mostrarHoja<bool>(
      context,
      contenido: (context) => Hoja(
        'Cliente sin crédito',
        acciones: [
          Boton('Ir a la ficha del cliente', alTocar: () => Navigator.of(context).pop(true)),
          Boton('Elegir otro método', tipo: TipoBoton.texto, alTocar: () => Navigator.of(context).pop(false)),
        ],
        children: [
          Text.rich(
            TextSpan(
              text: 'Para vender a crédito a ',
              children: [
                TextSpan(
                  text: cliente.nombre,
                  style: const TextStyle(fontWeight: negrita),
                ),
                const TextSpan(text: ', habilita el crédito en su ficha de cliente.'),
              ],
            ),
            style: texto(16),
          ),
        ],
      ),
    );
    if (ir == null || !mounted) return;
    if (!ir) return _elegirMetodo();
    // La ficha devuelve el cliente ya guardado; la venta sigue como estaba.
    final guardado = await context.push<Map<String, dynamic>>('/cliente/${cliente.id}/credito');
    if (guardado == null || !mounted) return;
    final nuevo = ClienteVenta.deJson({...cliente.json, ...guardado});
    ref.read(ventaProvider.notifier).elegirCliente(nuevo);
    // `_pago` aún es el de antes de cambiar el cliente.
    if (nuevo.conCredito) _cambiar(_pago.conMetodo(MetodoPago.credito).conDias(nuevo.dias));
  }

  @override
  Widget build(BuildContext context) => ListView(
    controller: _desplazamiento,
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.all(16),
    children: [
      for (final (i, bloque) in _bloques().indexed)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 16),
          child: bloque,
        ),
    ],
  );

  List<Widget> _bloques() {
    final metodo = _pago.metodo;
    final nombre = _cuenta.datos.metodos.where((m) => m.$1 == metodo).firstOrNull?.$2;
    return [
      if (_cuenta.datos.fallos.isNotEmpty) AvisoDatos(_cuenta.datos.fallos),
      if (widget.error != null) Aviso(TipoAviso.error, 'No se pudo cobrar', detalle: widget.error),
      _cliente(),
      _Totales(_cuenta),
      CampoLista(
        'Método de pago',
        icono: 'wallet-3-line',
        pista: 'Seleccionar método',
        valor: metodo == 0 ? null : nombre ?? 'Método seleccionado',
        alTocar: _elegirMetodo,
      ),
      ...switch (metodo) {
        0 => const [],
        MetodoPago.mixto => [
          _Diferencia(_cuenta),
          _Pares([
            for (final (m, etiqueta) in const [
              (MetodoPago.efectivo, 'Efectivo recibido'),
              (MetodoPago.tarjeta, 'Tarjeta'),
              (MetodoPago.cheque, 'Cheque'),
              (MetodoPago.transferencia, 'Transferencia'),
              (MetodoPago.credito, 'Crédito'),
            ])
              CampoNumero(
                etiqueta,
                valor: _pago.mixto[m],
                pista: '0.00',
                alCambiar: (v) => _cambiar(_pago.conImporte(m, v)),
              ),
            _dias(),
          ]),
        ],
        MetodoPago.credito => [
          _Pares([CampoNumero('Crédito', valor: _cuenta.total, alCambiar: null, bloqueado: true), _dias()]),
        ],
        _ when _pago.esEfectivo => [
          CampoNumero(
            'Efectivo recibido',
            icono: 'money-dollar-circle-line',
            valor: _pago.recibido ?? _cuenta.total,
            alCambiar: (v) => _cambiar(_pago.conRecibido(v)),
          ),
          _Diferencia(_cuenta),
        ],
        _ => [CampoNumero(nombre ?? 'Importe', valor: _cuenta.total, alCambiar: null, bloqueado: true)],
      },
      Campo(
        'Notas de la factura',
        control: _notas,
        variasLineas: true,
        pista: 'Observaciones que se imprimirán en el documento',
        alCambiar: ref.read(ventaProvider.notifier).cambiarNotas,
      ),
    ];
  }

  Widget _dias() => CampoNumero(
    'Días de crédito',
    valor: _pago.dias,
    decimales: 0,
    alCambiar: (v) => _cambiar(_pago.conDias(v.toInt())),
  );

  Widget _cliente() => Tarjeta(
    relleno: const EdgeInsets.fromLTRB(14, 4, 6, 4),
    child: Row(
      spacing: 10,
      children: [
        const Icono('user-line', tamano: 22, color: Colores.texto2),
        Expanded(
          child: Text(_cuenta.venta.cliente?.nombre ?? 'Sin cliente', style: texto(16, peso: media)),
        ),
        Boton(
          _cuenta.venta.cliente == null ? 'Elegir' : 'Cambiar',
          tipo: TipoBoton.texto,
          margen: 8,
          alTocar: widget.alCambiarCliente,
        ),
      ],
    ),
  );
}

class _Totales extends StatelessWidget {
  const _Totales(this.cuenta);

  final Cuenta cuenta;

  @override
  Widget build(BuildContext context) {
    final t = cuenta.totales;
    return Tarjeta.columna(
      children: [
        ParValor('Subtotal', dinero(t.subtotal)),
        if (t.descuento > 0) Text('Ya incluye un descuento de ${dinero(t.descuento)}', style: apagado(14)),
        if (cuenta.venta.esCreditoFiscal) ParValor('IVA', dinero(t.iva)),
        if (t.retencion > 0) ParValor('IVA retenido', dinero(-t.retencion)),
        if (t.percepcion > 0) ParValor('IVA percibido', dinero(t.percepcion)),
        const d.Linea(),
        FilaTotal(dinero(t.total)),
      ],
    );
  }
}

/// Cambio en verde o faltante en rojo.
class _Diferencia extends StatelessWidget {
  const _Diferencia(this.cuenta);

  final Cuenta cuenta;

  @override
  Widget build(BuildContext context) {
    final falta = cuenta.faltante > 0;
    final color = falta ? Colores.error : Colores.enlace;
    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: falta ? Colores.errorFondo : Colores.exito,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          spacing: 6,
          children: [
            Icono(falta ? 'error-warning-fill' : 'checkbox-circle-fill', tamano: 20, color: color),
            Expanded(
              child: Text(
                falta ? 'Falta por cubrir' : 'Cambio',
                style: texto(16, color: color, peso: negrita),
              ),
            ),
            Text(dinero(falta ? cuenta.faltante : cuenta.cambio), style: importe(24, color: color)),
          ],
        ),
      ),
    );
  }
}

/// Campos de dos en dos.
class _Pares extends StatelessWidget {
  const _Pares(this.campos);

  final List<Widget> campos;

  @override
  Widget build(BuildContext context) => Column(
    spacing: 12,
    children: [
      for (var i = 0; i < campos.length; i += 2)
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 12,
          children: [
            Expanded(child: campos[i]),
            Expanded(child: campos[i + 1]),
          ],
        ),
    ],
  );
}

class _HojaMetodo extends StatelessWidget {
  const _HojaMetodo(this.cuenta);

  final Cuenta cuenta;

  @override
  Widget build(BuildContext context) => Hoja(
    'Método de pago',
    children: [
      Column(
        children: [
          for (final (i, (id, nombre)) in cuenta.datos.metodos.indexed) ...[
            if (i > 0) const d.Linea(),
            _fila(context, id, nombre),
          ],
        ],
      ),
    ],
  );

  Widget _fila(BuildContext context, int id, String nombre) {
    final motivo = id == MetodoPago.credito ? cuenta.motivoSinCredito : null;
    final sinCliente = cuenta.venta.cliente == null;
    void elegir() => Navigator.of(context).pop(id);
    return Semantics(
      button: motivo == null,
      selected: id == cuenta.venta.pago.metodo,
      child: InkWell(
        onTap: motivo == null ? elegir : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Row(
            spacing: 14,
            children: [
              Icono(MetodoPago.icono(id), tamano: 22, color: Colores.texto2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nombre,
                      style: texto(16, peso: media, color: motivo == null ? Colores.texto : Colores.texto2),
                    ),
                    if (motivo != null) Text(motivo, style: apagado(13)),
                  ],
                ),
              ),
              if (motivo != null && !sinCliente)
                Boton('Habilitar', tipo: TipoBoton.texto, tamanoTexto: 15, margen: 8, alTocar: elegir)
              else if (id == cuenta.venta.pago.metodo)
                const Icono('check-line', color: Colores.enlace),
            ],
          ),
        ),
      ),
    );
  }
}
