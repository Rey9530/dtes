import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../diseno/diseno.dart';
import '../../nucleo/archivos.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import 'datos_clientes.dart';

/// Ficha del cliente, saldo e historial de documentos.
class PantallaCliente extends ConsumerStatefulWidget {
  const PantallaCliente(this.id, {super.key});

  final int id;

  @override
  ConsumerState<PantallaCliente> createState() => _PantallaClienteState();
}

class _PantallaClienteState extends ConsumerState<PantallaCliente> {
  bool _generando = false;

  /// Motivo por el que falló el estado de cuenta.
  String? _fallo;

  Future<void> _estadoCuenta(Cliente c) async {
    setState(() {
      _generando = true;
      _fallo = null;
    });
    try {
      final pdf = await ref.read(servicioClientesProvider).estadoCuenta(c.id);
      final nombre = simplificar(c.nombre).replaceAll(RegExp('[^a-z0-9]+'), '-');
      await ref.read(archivosProvider).compartir(pdf, 'estado-cuenta-$nombre-${fechaIso(hoy())}.pdf');
    } on Object catch (e) {
      _fallo = mensajeDe(e);
    }
    if (mounted) setState(() => _generando = false);
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(clienteProvider(widget.id));
    final documentos = ref.watch(documentosClienteProvider(widget.id));
    final c = estado.value;
    final lista = documentos.value;
    return Pantalla(
      separacion: 14,
      superior: BarraSuperior(
        'Cliente',
        alVolver: context.pop,
        derecha: Boton(
          'Editar',
          tipo: TipoBoton.texto,
          icono: 'pencil-line',
          tamanoTexto: 15,
          margen: 12,
          alTocar: c == null ? null : () => context.push('/cliente/${widget.id}/editar'),
        ),
      ),
      children: [
        if (c == null && estado.hasError && !estado.isLoading)
          Vacio.error(
            'No se pudo cargar el cliente',
            detalle: mensajeDe(estado.error!),
            alReintentar: () => ref
              ..invalidate(clienteProvider(widget.id))
              ..invalidate(documentosClienteProvider(widget.id))
              ..invalidate(saldoClienteProvider(widget.id)),
          )
        else if (c == null)
          const _Cargando()
        else ...[
          if (_fallo != null)
            Aviso(TipoAviso.error, 'No se pudo generar el estado de cuenta.', detalle: _fallo),
          _Ficha(c),
          if (documentos.hasError && !documentos.isLoading)
            Vacio.error(
              'No se pudieron cargar los documentos',
              detalle: mensajeDe(documentos.error!),
              alReintentar: () => ref
                ..invalidate(documentosClienteProvider(widget.id))
                ..invalidate(saldoClienteProvider(widget.id)),
            )
          else if (lista == null)
            const EsqueletoLista(filas: 3)
          else ...[
            _saldo(c, lista),
            if (lista.isEmpty)
              const Vacio(
                icono: 'file-list-3-line',
                mensaje: 'No hay documentos',
                detalle: 'Cuando registres una factura, aparecerá aquí.',
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Semantics(header: true, child: Text('Historial de documentos', style: titulo(16))),
                  Tarjeta.lista(filas: [for (final d in lista) _FilaDocumento(d)]),
                ],
              ),
          ],
        ],
      ],
    );
  }

  Widget _saldo(Cliente c, List<DocumentoCliente> documentos) {
    final saldo = ref.watch(saldoClienteProvider(c.id));
    Widget dato(String nombre, String valor) => Expanded(
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(nombre, style: apagado(13)),
            Text(valor, style: importe(17)),
          ],
        ),
      ),
    );
    return Tarjeta.columna(
      separacion: 14,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text('Saldo pendiente', style: apagado(14)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(saldo.hasValue ? dinero(saldo.requireValue) : '—', style: importe(32)),
              ),
            ],
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            dato('Documentos', '${documentos.length}'),
            dato('Total acumulado', dinero(documentos.fold<double>(0, (s, d) => s + d.total))),
          ],
        ),
        Boton(
          _generando ? 'Generando…' : 'Estado de cuenta',
          tipo: TipoBoton.secundario,
          icono: 'file-pdf-2-line',
          ocupado: _generando,
          alTocar: () => _estadoCuenta(c),
        ),
      ],
    );
  }
}

/// Datos fiscales y de contacto.
class _Ficha extends ConsumerWidget {
  const _Ficha(this.cliente);

  final Cliente cliente;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = cliente;
    final actividades = ref.watch(catalogosClienteProvider).value?.actividades ?? const [];
    final actividad = actividades.where((a) => a.$1 == c.idActividad).firstOrNull?.$2 ?? aTexto(c.json['giro']);
    final datos = [
      actividad,
      c.direccion,
      c.correo,
      c.telefono,
    ].where((t) => t.isNotEmpty).toList();
    return Tarjeta.columna(
      separacion: 12,
      children: [
        Row(
          spacing: 12,
          children: [
            Avatar(inicial(c.nombre), tamano: 56),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Semantics(header: true, child: Text(c.nombre, style: titulo(19))),
                  if (c.documento.isNotEmpty) Text(c.documento, style: apagado(14)),
                  if (c.nrc.isNotEmpty) Text('NRC ${c.nrc}', style: apagado(14)),
                ],
              ),
            ),
          ],
        ),
        if (datos.isNotEmpty) ...[
          const Linea(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [for (final d in datos) Text(d, style: apagado(14))],
          ),
        ],
      ],
    );
  }
}

class _FilaDocumento extends StatelessWidget {
  const _FilaDocumento(this.documento);

  final DocumentoCliente documento;

  @override
  Widget build(BuildContext context) {
    final d = documento;
    final pendiente = !d.anulada && !d.pagado;
    final cuando = [
      if (d.fecha != null) fecha(d.fecha!),
      if (pendiente && d.vence != null)
        'Vence ${fecha(d.vence!)}'
      else if (d.fecha != null)
        hora(d.fecha!),
    ].join(' · ');
    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => context.push('/factura/${d.id}', extra: (d.tipo, d.numero)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text('${d.tipo} ${sinCeros(d.numero)}', style: texto(16, peso: negrita)),
                      Text(cuando, style: apagado(14)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 5,
                  children: [
                    Text(dinero(d.total), style: importe(16, tachado: d.anulada)),
                    if (d.anulada)
                      const Etiqueta.anulada()
                    else if (d.pagado)
                      const Etiqueta.pagado()
                    else
                      const Etiqueta.pendiente(),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) => Cargando(
    child: Column(
      spacing: 14,
      children: [
        Tarjeta.columna(
          children: const [
            Row(
              spacing: 12,
              children: [
                Esqueleto(56, 56, redondo: true),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [Esqueleto(200, 20), Esqueleto(230, 14)],
                  ),
                ),
              ],
            ),
            Esqueleto(double.infinity, 50),
          ],
        ),
        const Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Esqueleto(120, 14),
              Esqueleto(170, 34),
              Esqueleto(double.infinity, 44),
              Esqueleto(double.infinity, 48),
            ],
          ),
        ),
        const EsqueletoLista(filas: 3),
      ],
    ),
  );
}
