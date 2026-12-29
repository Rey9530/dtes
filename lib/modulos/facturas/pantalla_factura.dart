import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/archivos.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';
import 'datos_facturas.dart';
import 'hoja_anular.dart';
import 'hoja_documento.dart';
import 'pantalla_pdf.dart';
import 'ticket.dart';

/// Detalle de una factura emitida.
class PantallaFactura extends ConsumerStatefulWidget {
  const PantallaFactura(this.id, {super.key, this.encabezado});

  final int id;

  /// Tipo y número, si ya se conocen, para no mostrar la barra vacía mientras carga.
  final (String, String)? encabezado;

  @override
  ConsumerState<PantallaFactura> createState() => _PantallaFacturaState();
}

class _PantallaFacturaState extends ConsumerState<PantallaFactura> {
  bool _recienAnulada = false;

  /// Acción de la fila inferior que está en curso: `json` o `evento`.
  String? _descargando;

  ServicioFacturas get _servicio => ref.read(servicioFacturasProvider);
  Archivos get _archivos => ref.read(archivosProvider);

  Future<void> _anular(Factura f) async {
    final anulada = await mostrarHoja<bool>(context, cerrable: false, contenido: (_) => HojaAnular(f));
    if (!mounted) return;
    if (anulada ?? false) {
      setState(() => _recienAnulada = true);
      ref.read(cambiosProvider.notifier).avisar();
    } else {
      // Tras un corte pudo quedar anulada aunque no llegara la respuesta.
      ref.invalidate(facturaProvider(f.id));
    }
  }

  Future<void> _descargar(String accion, Future<void> Function() trabajo) async {
    setState(() => _descargando = accion);
    try {
      await trabajo();
    } on Object catch (e) {
      if (mounted) mostrarAvisoBreve(context, mensajeDe(e), error: true);
    }
    if (mounted) setState(() => _descargando = null);
  }

  Future<void> _elegirDocumento(String nombre, Factura f, Future<void> Function(Archivos, dynamic, String) usar) {
    final empresa = ref.read(sesionProvider).usuario?.empresa ?? '';
    return mostrarHoja(
      context,
      contenido: (_) => HojaDocumento(
        nombre,
        alElegirPdf: () async => usar(_archivos, await _servicio.pdf(f.id), '${f.nombreArchivo}.pdf'),
        alElegirTicket: () async =>
            usar(_archivos, await generarTicket(f, empresa: empresa), 'ticket-${f.nombreArchivo}.pdf'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(facturaProvider(widget.id));
    final f = estado.value;
    final (tipo, numero) = f == null ? widget.encabezado ?? ('Factura', '') : (f.tipo, f.numero);
    return Pantalla(
      superior: BarraSuperior(tipo, detalle: numero.isEmpty ? null : 'N.º $numero', alVolver: context.pop),
      children: [
        if (f != null)
          ..._contenido(f)
        else if (estado.hasError && !estado.isLoading)
          Vacio.error(
            'Error al cargar la factura',
            detalle: mensajeDe(estado.error!),
            alReintentar: () => ref.invalidate(facturaProvider(widget.id)),
          )
        else
          const _CargandoFactura(),
      ],
    );
  }

  List<Widget> _contenido(Factura f) => [
    if (_recienAnulada) const Aviso(TipoAviso.exito, 'Factura anulada correctamente'),
    _Principal(
      f,
      acciones: [
        (
          'file-pdf-2-line',
          'Ver PDF',
          () =>
              PantallaPdf.abrir(context, nombre: f.tipo, detalle: 'N.º ${f.numero}', cargar: () => _servicio.pdf(f.id)),
        ),
        (
          'share-forward-line',
          'Compartir',
          () => _elegirDocumento('Compartir', f, (a, bytes, nombre) => a.compartir(bytes, nombre)),
        ),
        if (f.esElectronica)
          ('mail-send-line', 'Reenviar', () => mostrarHoja<void>(context, contenido: (_) => _HojaReenviar(f))),
        (
          'printer-line',
          'Imprimir',
          () => _elegirDocumento('Imprimir', f, (a, bytes, nombre) => a.imprimir(bytes, nombre)),
        ),
      ],
    ),
    if (f.anulada && f.esElectronica)
      Tarjeta(
        relleno: const EdgeInsets.all(4),
        child: Boton(
          'Descargar evento de invalidación (PDF)',
          tipo: TipoBoton.texto,
          icono: 'file-pdf-2-line',
          tamanoTexto: 15,
          margen: 8,
          ocupado: _descargando == 'evento',
          alTocar: () => _descargar(
            'evento',
            () async =>
                _archivos.compartir(await _servicio.pdfInvalidacion(f.id), 'INVALIDACION-${f.nombreArchivo}.pdf'),
          ),
        ),
      ),
    Tarjeta.columna(
      children: [
        const _Titulo('Cliente'),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(f.cliente, style: texto(16, peso: negrita)),
            if (f.nit.isNotEmpty || f.nrc.isNotEmpty)
              Text(
                [if (f.nit.isNotEmpty) 'NIT ${f.nit}', if (f.nrc.isNotEmpty) 'NRC ${f.nrc}'].join(' · '),
                style: apagado(14),
              ),
            if (f.correo.isNotEmpty) Text(f.correo, style: apagado(14)),
          ],
        ),
      ],
    ),
    Tarjeta.columna(
      children: [
        const _Titulo('Productos'),
        for (final l in f.lineas)
          MergeSemantics(
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(l.nombre, style: texto(15, peso: media)),
                      Text('${cantidadLegible(l.cantidad)} × ${dinero(l.precio)}', style: apagado(14)),
                      if (l.nota.isNotEmpty) Text(l.nota, style: apagado(14)),
                    ],
                  ),
                ),
                Text(dinero(l.total), style: importe(15)),
              ],
            ),
          ),
        const Linea(),
        Column(
          spacing: 6,
          children: [
            ParValor('Subtotal', dinero(f.subtotal)),
            if (f.descuento > 0) ParValor('Descuento', dinero(-f.descuento)),
            if (f.iva > 0) ParValor(f.ivaIncluido ? 'IVA incluido' : 'IVA', dinero(f.iva)),
            if (f.percepcion > 0) ParValor('IVA percibido', dinero(f.percepcion)),
            if (f.retencion > 0) ParValor('IVA retenido', dinero(-f.retencion)),
            if (f.renta > 0) ParValor('Renta retenida', dinero(-f.renta)),
            FilaTotal(dinero(f.total)),
          ],
        ),
      ],
    ),
    if (f.pagos.isNotEmpty)
      Tarjeta.columna(
        children: [
          const _Titulo('Pago'),
          for (final MapEntry(key: metodo, value: monto) in f.pagos.entries)
            ParValor(
              metodo == 'Crédito' && f.diasCredito > 0 ? 'Crédito · ${cuantos(f.diasCredito, 'día', 'días')}' : metodo,
              dinero(monto),
            ),
        ],
      ),
    if (f.dte != null)
      Tarjeta.columna(
        children: [
          const _Titulo('Datos de Hacienda'),
          for (final (nombre, valor) in [
            ('Número de control', f.numeroControl),
            ('Código de generación', f.codigoGeneracion),
            ('Sello de recepción', f.sello),
          ])
            if (valor.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(nombre, style: apagado(13)),
                  SelectableText(valor, style: texto(14, peso: media)),
                ],
              ),
        ],
      ),
    if (f.esElectronica)
      Tarjeta(
        relleno: const EdgeInsets.all(4),
        child: Boton(
          'Descargar JSON',
          tipo: TipoBoton.texto,
          icono: 'code-s-slash-line',
          ocupado: _descargando == 'json',
          alTocar: () => _descargar(
            'json',
            () async => _archivos.compartir(await _servicio.json(f.id), '${f.nombreArchivo}.json'),
          ),
        ),
      ),
    if (!f.anulada)
      Tarjeta(
        relleno: const EdgeInsets.all(4),
        child: Boton('Anular', tipo: TipoBoton.textoPeligro, icono: 'delete-bin-line', alTocar: () => _anular(f)),
      ),
  ];
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.nombre);

  final String nombre;

  @override
  Widget build(BuildContext context) => Semantics(header: true, child: Text(nombre, style: titulo(16)));
}

/// Estado, total, fecha y acciones frecuentes.
class _Principal extends StatelessWidget {
  const _Principal(this.f, {required this.acciones});

  final Factura f;
  final List<(String, String, VoidCallback)> acciones;

  @override
  Widget build(BuildContext context) => Tarjeta(
    relleno: const EdgeInsets.fromLTRB(16, 16, 16, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: f.anulada
              ? const [Etiqueta.anulada()]
              : [const Etiqueta.procesada(), f.pagada ? const Etiqueta.pagado() : const Etiqueta.pendiente()],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(dinero(f.total), style: importe(34, tachado: f.anulada)),
            ),
            if (f.fecha != null) Text(fechaHora(f.fecha!), style: apagado(14)),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Linea(),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (icono, nombre, alTocar) in acciones)
                  Expanded(
                    child: Semantics(
                      button: true,
                      child: InkWell(
                        onTap: alTocar,
                        borderRadius: BorderRadius.circular(9),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 68),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            spacing: 6,
                            children: [
                              Icono(icono, tamano: 24, color: Colores.enlace),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  nombre,
                                  style: texto(14, color: Colores.enlace, peso: negrita),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
}

class _HojaReenviar extends ConsumerStatefulWidget {
  const _HojaReenviar(this.factura);

  final Factura factura;

  @override
  ConsumerState<_HojaReenviar> createState() => _HojaReenviarState();
}

class _HojaReenviarState extends ConsumerState<_HojaReenviar> {
  static const _sinCorreo = 'No se envió el correo. Verifique el correo del cliente e intente nuevamente.';

  late String? _error = widget.factura.correo.isEmpty ? _sinCorreo : null;
  bool _ocupada = false;

  Future<void> _enviar() async {
    setState(() {
      _ocupada = true;
      _error = null;
    });
    try {
      if (await ref.read(servicioFacturasProvider).reenviarCorreo(widget.factura.id)) {
        if (!mounted) return;
        mostrarAvisoBreve(context, 'Correo enviado');
        Navigator.of(context).pop();
        return;
      }
      _error = _sinCorreo;
    } on ErrorApi catch (e) {
      _error = e.mensaje;
    }
    if (mounted) setState(() => _ocupada = false);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.factura;
    return Hoja(
      'Reenviar correo',
      ocupada: _ocupada,
      acciones: [
        if (f.correo.isNotEmpty)
          Boton(_ocupada ? 'Enviando…' : 'Sí, reenviar', icono: 'mail-send-line', ocupado: _ocupada, alTocar: _enviar),
        Boton('Cancelar', tipo: TipoBoton.texto, alTocar: _ocupada ? null : () => Navigator.of(context).pop()),
      ],
      children: [
        if (_error != null) Aviso(TipoAviso.error, _error!),
        if (f.correo.isNotEmpty)
          Text.rich(
            TextSpan(
              text: 'Se reenviará la factura #${f.numero} al correo ',
              children: [
                TextSpan(
                  text: f.correo,
                  style: const TextStyle(fontWeight: negrita),
                ),
                const TextSpan(text: '.'),
              ],
            ),
            style: texto(16),
          ),
        if (f.correo.isNotEmpty && f.correosExtras.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text('También se enviará (CC) a:', style: apagado(14)),
              Text(f.correosExtras.join('\n'), style: texto(16, peso: media)),
            ],
          ),
      ],
    );
  }
}

class _CargandoFactura extends StatelessWidget {
  const _CargandoFactura();

  @override
  Widget build(BuildContext context) => Cargando(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Tarjeta.columna(children: const [_Bloque(180, 24), _Bloque(170, 38), _Bloque(140, 14), Esqueleto(1, 56)]),
        Tarjeta.columna(children: const [_Bloque(80, 18), _Bloque(200, 18), Esqueleto(1, 14)]),
        Tarjeta.columna(
          children: [
            const _Bloque(90, 18),
            for (var i = 0; i < 3; i++)
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [Esqueleto(150, 16), Esqueleto(80, 12)],
                  ),
                  Esqueleto(70, 16),
                ],
              ),
          ],
        ),
      ],
    ),
  );
}

/// Bloque gris con su propio ancho dentro de una columna estirada.
class _Bloque extends StatelessWidget {
  const _Bloque(this.ancho, this.alto);

  final double ancho;
  final double alto;

  @override
  Widget build(BuildContext context) => Align(alignment: Alignment.centerLeft, child: Esqueleto(ancho, alto));
}
