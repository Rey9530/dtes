import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../diseno/diseno.dart' hide Linea;
import '../../nucleo/formatos.dart';
import 'calculo.dart';
import 'contador.dart';
import 'datos_venta.dart';
import 'selector_productos.dart';
import 'venta.dart';

/// Datos de la venta que no cargaron, con «Reintentar».
class AvisoDatos extends ConsumerWidget {
  const AvisoDatos(this.fallos, {super.key});

  final List<String> fallos;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Aviso(
    TipoAviso.error,
    'No se pudo cargar: ${fallos.join(', ')}.',
    acciones: [
      Boton(
        'Reintentar',
        tipo: TipoBoton.secundario,
        icono: 'refresh-line',
        alTocar: () => ref.invalidate(datosVentaProvider),
      ),
    ],
  );
}

/// Paso 1: documento y carrito.
class PasoProductos extends ConsumerWidget {
  const PasoProductos(this.cuenta, {super.key});

  final Cuenta cuenta;

  Future<void> _agregar(BuildContext context, WidgetRef ref) async {
    final elegidos = await SelectorProductos.abrir(context);
    if (elegidos != null) ref.read(ventaProvider.notifier).agregar(elegidos);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final venta = cuenta.venta;
    final control = ref.read(ventaProvider.notifier);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (cuenta.datos.fallos.isNotEmpty) ...[AvisoDatos(cuenta.datos.fallos), const SizedBox(height: 14)],
        Semantics(
          label: 'Tipo de documento',
          child: GrupoOpciones(
            opciones: const [(TipoDocumento.factura, 'Factura'), (TipoDocumento.creditoFiscal, 'Crédito fiscal')],
            actual: venta.documento,
            alElegir: control.cambiarDocumento,
          ),
        ),
        const SizedBox(height: 14),
        Boton(
          'Agregar ítem',
          tipo: TipoBoton.secundario,
          icono: 'add-line',
          alto: 52,
          alTocar: () => _agregar(context, ref),
        ),
        const SizedBox(height: 14),
        if (venta.lineas.isEmpty)
          const Vacio(
            icono: 'shopping-cart-2-line',
            mensaje: 'Carrito vacío',
            detalle: 'Agrega un producto o escanea su código para empezar la venta.',
          )
        else ...[
          EncabezadoLista('Carrito', cuantos(venta.lineas.length, 'ítem', 'ítems')),
          const SizedBox(height: 8),
          Tarjeta.lista(filas: [for (var i = 0; i < venta.lineas.length; i++) _FilaCarrito(cuenta, i)]),
        ],
      ],
    );
  }
}

class _FilaCarrito extends ConsumerWidget {
  const _FilaCarrito(this.cuenta, this.i);

  final Cuenta cuenta;
  final int i;

  Future<void> _quitar(BuildContext context, WidgetRef ref, Linea linea) async {
    final quitar = await confirmar(
      context,
      nombre: '¿Quitar producto?',
      mensaje: Text('Se quitará «${linea.producto.nombre}» del carrito.', style: texto(16)),
      aceptar: 'Sí, quitar',
      icono: 'delete-bin-line',
      peligro: true,
    );
    if (quitar) ref.read(ventaProvider.notifier).quitar(i);
  }

  Future<void> _escribirCantidad(BuildContext context, WidgetRef ref, Linea linea) async {
    var cantidad = linea.cantidad;
    final lista = await mostrarHoja<bool>(
      context,
      contenido: (context) => Hoja(
        linea.producto.nombre,
        acciones: [Boton('Listo', alTocar: () => Navigator.of(context).pop(true))],
        children: [
          CampoNumero('Cantidad', valor: linea.cantidad, decimales: 0, alCambiar: (c) => cantidad = c.toInt()),
        ],
      ),
    );
    if (lista ?? false) ref.read(ventaProvider.notifier).cambiarLinea(i, linea.conCantidad(cantidad));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final linea = cuenta.venta.lineas[i];
    final importes = cuenta.totales.lineas[i];
    final control = ref.read(ventaProvider.notifier);
    final codigo = linea.producto.codigo;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(linea.producto.nombre, style: texto(16, peso: negrita)),
                      Text(
                        '${codigo.isEmpty ? '' : '$codigo · '}${linea.cantidad} × ${dinero(linea.precio)}',
                        style: apagado(14),
                      ),
                      if (importes.descuento > 0)
                        Text(
                          'Descuento aplicado ${dinero(-importes.descuento)}',
                          style: texto(14, color: Colores.enlace, peso: media),
                        ),
                      if (importes.total <= 0) const MensajeError('El total debe ser mayor a 0'),
                    ],
                  ),
                ),
                Text(dinero(importes.total), style: importe(16)),
              ],
            ),
          ),
          Row(
            children: [
              Contador(
                linea.cantidad,
                alRestar: linea.cantidad > 1
                    ? () => control.cambiarLinea(i, linea.conCantidad(linea.cantidad - 1))
                    : null,
                alSumar: () => control.cambiarLinea(i, linea.conCantidad(linea.cantidad + 1)),
                alEscribir: () => _escribirCantidad(context, ref, linea),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Boton(
                      'Ajustar',
                      tipo: TipoBoton.texto,
                      icono: 'pencil-line',
                      tamanoTexto: 15,
                      margen: 14,
                      alTocar: () async {
                        final ajustada = await mostrarHoja<Linea>(
                          context,
                          contenido: (_) => _HojaAjustar(linea, cuenta),
                        );
                        if (ajustada != null) control.cambiarLinea(i, ajustada);
                      },
                    ),
                  ),
                ),
              ),
              BotonIcono(
                'delete-bin-line',
                'Quitar ${linea.producto.nombre}',
                color: Colores.error,
                tamano: 20,
                alTocar: () => _quitar(context, ref, linea),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tipo, descuento, precio y nota de una línea. Devuelve la línea al tocar «Listo».
class _HojaAjustar extends StatefulWidget {
  const _HojaAjustar(this.linea, this.cuenta);

  final Linea linea;
  final Cuenta cuenta;

  @override
  State<_HojaAjustar> createState() => _HojaAjustarState();
}

class _HojaAjustarState extends State<_HojaAjustar> {
  late Linea _linea = widget.linea;
  late final _nota = TextEditingController(text: widget.linea.nota);

  @override
  void dispose() {
    _nota.dispose();
    super.dispose();
  }

  void _ajustar({double? precio, Descuento? Function()? descuento}) => setState(
    () => _linea = _linea.conAjustes(
      precio: precio ?? _linea.precio,
      descuento: descuento == null ? _linea.descuento : descuento(),
      nota: '',
    ),
  );

  Future<void> _elegirTipo() async {
    final tipo = await elegirOpcion(context, nombre: 'Tipo de ítem', opciones: TipoItem.nombres, actual: _linea.tipo);
    if (tipo != null) setState(() => _linea = _linea.conTipo(tipo, widget.cuenta.venta.documento));
  }

  Future<void> _elegirDescuento() async {
    final descuentos = widget.cuenta.datos.descuentos;
    final id = await elegirOpcion(
      context,
      nombre: 'Descuento',
      opciones: [(0, 'Sin descuento'), for (final d in descuentos) (d.id, d.rotulo)],
      actual: _linea.descuento?.id ?? 0,
    );
    if (id != null) _ajustar(descuento: () => descuentos.where((d) => d.id == id).firstOrNull);
  }

  @override
  Widget build(BuildContext context) {
    final importes = calcular(
      lineas: [_linea],
      impuesto: widget.cuenta.datos.impuesto ?? 0,
      documento: widget.cuenta.venta.documento,
    ).lineas.single;
    return Hoja(
      _linea.producto.nombre,
      acciones: [
        Boton(
          'Listo',
          alTocar: () => Navigator.of(
            context,
          ).pop(_linea.conAjustes(precio: _linea.precio, descuento: _linea.descuento, nota: _nota.text.trim())),
        ),
      ],
      children: [
        CampoLista(
          'Tipo de ítem',
          icono: 'price-tag-3-line',
          valor: TipoItem.nombres.firstWhere((t) => t.$1 == _linea.tipo).$2,
          alTocar: _elegirTipo,
        ),
        CampoLista(
          'Descuento',
          icono: 'percent-line',
          valor: _linea.descuento?.rotulo ?? 'Sin descuento',
          ayuda: importes.descuento > 0 ? 'Descuento aplicado ${dinero(-importes.descuento)}' : null,
          alTocar: _elegirDescuento,
        ),
        CampoNumero(
          'Precio unitario',
          icono: 'money-dollar-circle-line',
          valor: _linea.precio,
          decimales: 5,
          alCambiar: (p) => _ajustar(precio: p),
        ),
        Campo('Nota', control: _nota, variasLineas: true, pista: 'Indicaciones para cocina o despacho'),
      ],
    );
  }
}
