import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/archivos.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';
import '../errores/datos_errores.dart';
import '../facturas/datos_facturas.dart';
import '../facturas/hoja_documento.dart';
import '../facturas/pantalla_facturas.dart';
import '../facturas/ticket.dart';
import 'calculo.dart';
import 'datos_venta.dart';
import 'venta.dart';

/// Pantalla completa con el resultado de la venta.
class _Final extends StatelessWidget {
  const _Final({
    required this.exito,
    required this.nombre,
    required this.detalle,
    required this.alSalir,
    required this.children,
    required this.acciones,
  });

  final bool exito;
  final String nombre;
  final String detalle;
  final VoidCallback alSalir;
  final List<Widget> children;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (salio, _) => salio ? null : alSalir(),
    child: Pantalla(
      fondo: exito ? Colores.tinta : Colores.fondo,
      barraOscura: exito,
      contenido: LayoutBuilder(
        builder: (context, limites) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: limites.maxHeight),
            child: IntrinsicHeight(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 44, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 20,
                    children: [
                      Center(
                        child: Container(
                          width: 88,
                          height: 88,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: exito ? Colores.oscuro2 : Colores.errorFondo,
                          ),
                          child: Icono(
                            exito ? 'check-line' : 'error-warning-line',
                            tamano: 46,
                            color: exito ? Colores.lima : Colores.error,
                          ),
                        ),
                      ),
                      Semantics(
                        liveRegion: true,
                        container: true,
                        child: Column(
                          spacing: 6,
                          children: [
                            Text(
                              nombre,
                              textAlign: TextAlign.center,
                              style: titulo(26, color: exito ? Colores.sobreOscuro : Colores.texto),
                            ),
                            if (detalle.isNotEmpty)
                              Text(
                                detalle,
                                textAlign: TextAlign.center,
                                style: texto(16, color: exito ? Colores.sobreOscuro2 : Colores.texto2),
                              ),
                          ],
                        ),
                      ),
                      ...children,
                      const Spacer(),
                      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: acciones),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

String _nombreDocumento(int documento) => desglosaIva(documento) ? 'Crédito fiscal' : 'Factura';

/// La factura se emitió.
class VentaEmitida extends ConsumerStatefulWidget {
  const VentaEmitida(this.resultado, {super.key, required this.alSalir, required this.alVender});

  final Emitida resultado;
  final VoidCallback alSalir;
  final VoidCallback alVender;

  @override
  ConsumerState<VentaEmitida> createState() => _VentaEmitidaState();
}

class _VentaEmitidaState extends ConsumerState<VentaEmitida> {
  bool _imprimiendo = false;

  Future<Factura> _factura() => ref.read(facturaProvider(widget.resultado.idFactura!).future);

  Future<void> _usarTicket(Future<void> Function(Archivos, dynamic, String) usar) async {
    final empresa = ref.read(sesionProvider).usuario?.empresa ?? '';
    final f = await _factura();
    await usar(ref.read(archivosProvider), await generarTicket(f, empresa: empresa), 'ticket-${f.nombreArchivo}.pdf');
  }

  Future<void> _usarPdf(Future<void> Function(Archivos, dynamic, String) usar) async {
    final f = await _factura();
    final pdf = await ref.read(servicioFacturasProvider).pdf(f.id);
    await usar(ref.read(archivosProvider), pdf, '${f.nombreArchivo}.pdf');
  }

  Future<void> _imprimir({required bool ticket}) async {
    setState(() => _imprimiendo = true);
    try {
      await (ticket ? _usarTicket : _usarPdf)((a, bytes, nombre) => a.imprimir(bytes, nombre));
    } on Object catch (e) {
      if (mounted) mostrarAvisoBreve(context, mensajeDe(e), error: true);
    }
    if (mounted) setState(() => _imprimiendo = false);
  }

  Future<void> _compartir() => mostrarHoja<void>(
    context,
    contenido: (_) => HojaDocumento(
      'Compartir',
      alElegirPdf: () => _usarPdf((a, bytes, nombre) => a.compartir(bytes, nombre)),
      alElegirTicket: () => _usarTicket((a, bytes, nombre) => a.compartir(bytes, nombre)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final id = widget.resultado.idFactura;
    final cuenta = widget.resultado.cuenta;
    final numero = id == null ? null : ref.watch(facturaProvider(id)).value?.numero;
    final ticket = ref.watch(sesionProvider.select((s) => s.usuario?.imprimeTicket ?? false));
    final recibido = cuenta.importe(MetodoPago.efectivo);
    return _Final(
      exito: true,
      nombre: cuenta.venta.esCreditoFiscal ? 'Crédito fiscal creado' : 'Factura creada',
      detalle: numero == null ? '' : 'N.º $numero',
      alSalir: widget.alSalir,
      acciones: [
        if (id != null)
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Boton(
                  ticket ? 'Imprimir ticket' : 'Imprimir',
                  tipo: TipoBoton.sobreOscuro,
                  icono: 'printer-line',
                  alto: 52,
                  margen: 8,
                  ocupado: _imprimiendo,
                  alTocar: () => _imprimir(ticket: ticket),
                ),
              ),
              Expanded(
                child: Boton(
                  'Compartir',
                  tipo: TipoBoton.sobreOscuro,
                  icono: 'share-forward-line',
                  alto: 52,
                  margen: 8,
                  alTocar: _compartir,
                ),
              ),
            ],
          ),
        Boton('Nueva venta', alto: 52, alTocar: widget.alVender),
      ],
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colores.oscuro1,
            border: Border.all(color: Colores.oscuro2),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            spacing: 12,
            children: [
              _dato('Total', cuenta.total, tamano: 24),
              if (recibido > 0) ...[_dato('Efectivo recibido', recibido), _dato('Cambio', cuenta.cambio)],
            ],
          ),
        ),
      ],
    );
  }

  Widget _dato(String nombre, double valor, {double tamano = 16}) => MergeSemantics(
    child: Row(
      spacing: 12,
      children: [
        Expanded(
          child: Text(nombre, style: texto(15, color: Colores.sobreOscuro2)),
        ),
        Text(dinero(valor), style: importe(tamano, color: Colores.sobreOscuro)),
      ],
    ),
  );
}

/// Hacienda la rechazó. Ya existe: se corrige, no se vuelve a cobrar.
class VentaRechazada extends ConsumerWidget {
  const VentaRechazada(this.resultado, {super.key, required this.alSalir, required this.alVender});

  final Rechazada resultado;
  final VoidCallback alSalir;
  final VoidCallback alVender;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // El servidor no dice cuál es: es la más reciente de las que tienen errores.
    final reciente = ref.watch(erroresProvider).value?.masReciente;
    return _Final(
      exito: false,
      nombre: 'Error al procesar',
      detalle: [
        _nombreDocumento(resultado.documento),
        if (reciente != null) 'N.º ${aTexto(reciente['numero_factura'])}',
      ].join(' '),
      alSalir: alSalir,
      acciones: [
        Boton(
          'Corregir',
          alto: 52,
          alTocar: () {
            ref.read(pestanaFacturasProvider.notifier).elegir(PestanaFacturas.conErrores);
            context.go('/facturas');
            if (reciente != null) context.push('/error/${reciente['id_factura']}');
          },
        ),
        Boton('Nueva venta', tipo: TipoBoton.texto, alTocar: alVender),
      ],
      children: [
        Tarjeta.columna(
          children: [
            Text('Observaciones de Hacienda', style: titulo(16)),
            Text(resultado.observaciones, style: texto(15)),
          ],
        ),
        const Aviso(
          TipoAviso.alerta,
          'La factura ya existe. No la cobres otra vez.',
          detalle: 'Corrige los datos y reenvíala desde DTE con errores.',
        ),
      ],
    );
  }
}

/// Se cortó la conexión al cobrar. No se puede cobrar otra vez hasta comprobar si la factura existe.
class VentaSinRespuesta extends ConsumerWidget {
  const VentaSinRespuesta(
    this.venta, {
    super.key,
    required this.alSalir,
    required this.alConfirmarExiste,
    required this.alConfirmarNoExiste,
  });

  final Venta venta;
  final VoidCallback alSalir;
  final VoidCallback alConfirmarExiste;
  final VoidCallback alConfirmarNoExiste;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosVentaProvider).value;
    return _Final(
      exito: false,
      nombre: 'No recibimos respuesta',
      detalle: 'La factura pudo haberse emitido.',
      alSalir: alSalir,
      acciones: [
        Boton(
          'Revisar Facturas',
          alto: 52,
          alTocar: () {
            ref.read(pestanaFacturasProvider.notifier).elegir(PestanaFacturas.emitidas);
            context.go('/facturas');
          },
        ),
        Boton('Ya existe', tipo: TipoBoton.secundario, alTocar: alConfirmarExiste),
        Boton('No existe, volver al cobro', tipo: TipoBoton.texto, alTocar: alConfirmarNoExiste),
      ],
      children: [
        Tarjeta.columna(
          children: [
            ParValor('Documento', _nombreDocumento(venta.documento)),
            ParValor('Cliente', venta.cliente?.nombre ?? 'Sin cliente'),
            if (datos?.impuesto != null) FilaTotal(dinero(Cuenta(venta, datos!).total)),
          ],
        ),
        const Aviso(
          TipoAviso.alerta,
          'Revisa antes de cobrar otra vez.',
          detalle: 'Búscala en Facturas, en «Emitidas» y en «Con errores». Después vuelve a Vender y dinos si existe.',
        ),
      ],
    );
  }
}
