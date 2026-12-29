import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';
import 'datos_cobros.dart';
import 'hoja_anular_abono.dart';

/// Total, abonado y saldo de una factura.
class CifrasCuenta extends StatelessWidget {
  const CifrasCuenta(this.cuenta, {super.key});

  final CuentaPorCobrar cuenta;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      for (final (nombre, valor, color) in [
        ('Total factura', cuenta.total, Colores.texto),
        ('Abonado', cuenta.abonado, Colores.texto),
        ('Saldo', cuenta.saldo, Colores.enlace),
      ])
        Expanded(
          child: MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                // «Abonado» no se debe partir con la letra grande.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(nombre, style: apagado(13)),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(dinero(valor), style: importe(17, color: color)),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// Factura a crédito con sus abonos. Al quedar pagada se cierra y devuelve el aviso para la lista.
class PantallaCuenta extends ConsumerStatefulWidget {
  const PantallaCuenta(this.inicial, {super.key});

  /// La fila de la lista: se muestra mientras llegan los abonos al día.
  final CuentaPorCobrar inicial;

  @override
  ConsumerState<PantallaCuenta> createState() => _PantallaCuentaState();
}

class _PantallaCuentaState extends ConsumerState<PantallaCuenta> {
  late final _cuenta = cuentaProvider((id: widget.inicial.id, cliente: widget.inicial.idCliente));
  (String, String?)? _aviso;

  Future<void> _pagar(CuentaPorCobrar c) async {
    setState(() => _aviso = null);
    final aviso = await context.push<(String, String?)>('/cuenta/pago', extra: c);
    if (!mounted || aviso == null) return;
    // Con detalle, la factura quedó pagada y ya no está por cobrar.
    aviso.$2 != null ? context.pop(aviso) : setState(() => _aviso = aviso);
    ref.read(cambiosProvider.notifier).avisar();
  }

  Future<void> _anular(CuentaPorCobrar c, Abono a) async {
    setState(() => _aviso = null);
    final anulado = await mostrarHoja<bool>(context, contenido: (_) => HojaAnularAbono(c, a));
    if (!mounted || anulado == null) return;
    if (anulado) {
      setState(
        () => _aviso = ('Abono anulado correctamente.', c.abonos.length == 1 ? 'La factura volvió a Pendiente.' : null),
      );
    }
    ref.read(cambiosProvider.notifier).avisar();
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(_cuenta);
    final yaPagada = estado.hasValue && estado.value == null;
    final c = estado.value ?? widget.inicial;
    final dias = c.diasParaVencer;
    return Pantalla(
      superior: BarraSuperior(c.tipo, detalle: 'N.º ${c.numero}', alVolver: context.pop),
      inferior: yaPagada
          ? null
          : BarraAccion(
              children: [
                Boton('Registrar pago', icono: 'money-dollar-circle-line', alto: 52, alTocar: () => _pagar(c)),
              ],
            ),
      alRefrescar: () => ref.refresh(_cuenta.future).then((_) {}, onError: (_) {}),
      children: [
        if (_aviso case (final mensaje, final detalle)) Aviso(TipoAviso.exito, mensaje, detalle: detalle),
        if (yaPagada) const Aviso(TipoAviso.alerta, 'Esta factura ya no tiene saldo pendiente.'),
        Tarjeta.columna(
          separacion: 12,
          children: [
            if (!yaPagada)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  c.abonado > 0 ? const Etiqueta.abonoParcial() : const Etiqueta.pendiente(),
                  if (dias != null) Etiqueta.vencimiento(dias),
                ],
              ),
            Text(c.cliente, style: texto(17, peso: negrita)),
            if (!yaPagada) ...[const Linea(), CifrasCuenta(c)],
            Column(
              spacing: 6,
              children: [
                if (c.emision != null) ParValor('Emisión', fecha(c.emision!)),
                if (c.vence != null && !yaPagada) ParValor('Vencimiento', fecha(c.vence!)),
              ],
            ),
          ],
        ),
        if (!yaPagada) _abonos(estado),
        if (c.control.isNotEmpty || c.codigo.isNotEmpty)
          Tarjeta.columna(
            separacion: 4,
            children: [
              const _Titulo('Datos de Hacienda'),
              Column(
                children: [
                  for (final (i, (nombre, valor)) in [
                    ('Número de control', c.control),
                    ('Código de generación', c.codigo),
                    ('Sello de recepción', c.sello),
                  ].where((d) => d.$2.isNotEmpty).indexed) ...[if (i > 0) const Linea(), _Codigo(nombre, valor)],
                ],
              ),
            ],
          ),
      ],
    );
  }

  Widget _abonos(AsyncValue<CuentaPorCobrar?> estado) {
    final c = estado.value;
    if (estado.hasError && !estado.isLoading) {
      return Tarjeta.columna(
        children: [
          const _Titulo('Abonos'),
          Text('No se pudieron cargar los abonos. Revisa tu conexión e inténtalo de nuevo.', style: apagado(15)),
          Boton(
            'Reintentar',
            tipo: TipoBoton.secundario,
            icono: 'refresh-line',
            alTocar: () => ref.invalidate(_cuenta),
          ),
        ],
      );
    }
    if (c == null) return const _CargandoAbonos();
    return Tarjeta.columna(
      separacion: 4,
      children: [
        const _Titulo('Abonos'),
        if (c.abonos.isEmpty) ...[
          Text('Sin abonos registrados', style: texto(15, peso: negrita)),
          Text('Los pagos parciales de esta factura aparecerán aquí.', style: apagado(14)),
        ] else ...[
          for (final (i, a) in c.abonos.indexed) ...[
            if (i > 0) const Linea(),
            _FilaAbono(a, alAnular: () => _anular(c, a)),
          ],
          const Linea(),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FilaTotal(dinero(c.abonado), nombre: 'Total abonado', tamano: 16),
          ),
        ],
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.nombre);

  final String nombre;

  @override
  Widget build(BuildContext context) => Semantics(header: true, child: Text(nombre, style: titulo(16)));
}

class _FilaAbono extends StatelessWidget {
  const _FilaAbono(this.abono, {required this.alAnular});

  final Abono abono;
  final VoidCallback alAnular;

  @override
  Widget build(BuildContext context) {
    final a = abono;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 2,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Text(a.metodo, style: texto(15, peso: negrita)),
                      ),
                      Text(dinero(a.monto), style: importe(16)),
                    ],
                  ),
                  if (a.fecha != null) Text(fechaHora(a.fecha!), style: apagado(14)),
                  if (a.comprobante.isNotEmpty) Text('Comprobante ${a.comprobante}', style: apagado(14)),
                  if (a.nota.isNotEmpty) Text(a.nota, style: apagado(14)),
                  if (a.usuario.isNotEmpty) Text('Registró ${a.usuario}', style: apagado(14)),
                ],
              ),
            ),
          ),
          BotonIcono('delete-bin-line', 'Anular este abono', color: Colores.error, tamano: 21, alTocar: alAnular),
        ],
      ),
    );
  }
}

class _Codigo extends StatelessWidget {
  const _Codigo(this.nombre, this.valor);

  final String nombre;
  final String valor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      spacing: 4,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(nombre, style: apagado(13)),
              Text(valor, style: texto(14)),
            ],
          ),
        ),
        BotonIcono(
          'file-copy-line',
          'Copiar ${nombre.toLowerCase()}',
          color: Colores.enlace,
          tamano: 20,
          alTocar: () async {
            await Clipboard.setData(ClipboardData(text: valor));
            if (context.mounted) mostrarAvisoBreve(context, 'Copiado');
          },
        ),
      ],
    ),
  );
}

class _CargandoAbonos extends StatelessWidget {
  const _CargandoAbonos();

  @override
  Widget build(BuildContext context) => Tarjeta.columna(
    separacion: 18,
    children: [
      const _Titulo('Abonos'),
      Cargando(
        child: Column(
          spacing: 18,
          children: [
            for (var i = 0; i < 2; i++)
              const Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [Esqueleto(120, 16), Esqueleto(150, 12), Esqueleto(130, 12)],
                    ),
                  ),
                  Esqueleto(70, 16),
                ],
              ),
          ],
        ),
      ),
    ],
  );
}
