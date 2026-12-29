import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../nucleo/api.dart';
import '../../nucleo/errores.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';
import 'venta.dart';

/// Impuesto, correlativos, métodos y descuentos. Cada uno puede fallar sin impedir ver los demás.
final datosVentaProvider = FutureProvider.autoDispose<DatosVenta>((ref) async {
  ref.watch(cambiosProvider);
  final api = ref.read(apiProvider);
  final fallos = <String>[];
  Future<dynamic> pedir(String nombre, String ruta) async {
    try {
      return await api.get(ruta);
    } on ErrorApi {
      fallos.add(nombre);
      return null;
    }
  }

  final [sistema, tipos, metodos, descuentos] = await Future.wait([
    pedir('datos del sistema', '/facturacion/sistema_data'),
    pedir('tipos de documento', '/facturacion/bloques/factura/tipos'),
    pedir('métodos de pago', '/facturacion/factura/obtener_metodos_pago'),
    pedir('descuentos', '/facturacion/descuentos/listar/activos'),
  ]);
  return DatosVenta(
    impuesto: sistema == null ? null : aNumero(sistema['impuesto']),
    tipoEmisor: sistema?['id_tipo_contribuyente'] as int?,
    correlativos: tipos == null
        ? null
        : {
            for (final t in tipos as List)
              if ((t['Bloques'] as List).isNotEmpty)
                aEntero(t['id_tipo_factura']): aEntero((t['Bloques'] as List).first['actual']),
          },
    metodos: [
      for (final m in metodos as List? ?? const [])
        (aEntero(m['id_metodo_pago']), m['id_metodo_pago'] == MetodoPago.credito ? 'Crédito' : aTexto(m['nombre'])),
    ],
    descuentos: [for (final d in descuentos?['data'] as List? ?? const []) Descuento.deJson((d as Map).cast())],
    fallos: fallos,
  );
});

class Catalogo {
  Catalogo.deJson(Map<String, dynamic> j)
    : productos = [for (final p in j['items'] as List) Producto.deJson((p as Map).cast())],
      _nombres = {for (final c in j['categorias'] as List) aEntero(c['id_categoria']): aTexto(c['nombre'])};

  static const otros = -1;

  final List<Producto> productos;
  final Map<int, String> _nombres;

  int categoriaDe(Producto p) => _nombres.containsKey(p.idCategoria) ? p.idCategoria! : otros;

  /// Categorías que tienen productos, con su cantidad: `(id, nombre, cantidad)`.
  late final List<(int, String, int)> categorias = () {
    final cuenta = <int, int>{};
    for (final p in productos) {
      cuenta.update(categoriaDe(p), (n) => n + 1, ifAbsent: () => 1);
    }
    return [
      for (final MapEntry(key: id, value: nombre) in {..._nombres, otros: 'Otros'}.entries)
        if (cuenta[id] != null) (id, nombre, cuenta[id]!),
    ];
  }();
}

/// Se carga al abrir la venta y sirve para todas las veces que se abra el selector.
final catalogoProvider = FutureProvider.autoDispose<Catalogo>(
  (ref) async => Catalogo.deJson(await ref.read(apiProvider).get('/facturacion/factura/catalogo-pos')),
);

/// Hasta 20 clientes cuyo nombre contiene todas las palabras.
final clientesVentaProvider = FutureProvider.autoDispose.family<List<ClienteVenta>, String>((ref, busqueda) async {
  final datos = await ref.read(apiProvider).post('/facturacion/factura/buscar/clientes', {'query': busqueda});
  return [for (final c in datos as List) ClienteVenta.deJson((c as Map).cast())];
});

/// Resultado de cobrar.
sealed class Resultado {}

class Emitida extends Resultado {
  Emitida(this.idFactura, this.cuenta);

  /// `null` en empresas sin facturación electrónica: el servidor no lo devuelve.
  final int? idFactura;
  final Cuenta cuenta;
}

/// Hacienda la rechazó, pero la factura ya existe.
class Rechazada extends Resultado {
  Rechazada(this.observaciones, this.documento);

  final String observaciones;
  final int documento;
}

/// No hubo una respuesta clara: la factura puede existir o no.
class SinRespuesta extends Resultado {}

/// La venta en curso. Se guarda en el teléfono con cada cambio, por si Android cierra la app.
final ventaProvider = AsyncNotifierProvider<ControlVenta, Venta>(ControlVenta.new);

class ControlVenta extends AsyncNotifier<Venta> {
  Future<void> _escrituras = Future.value();

  @override
  Future<Venta> build() async {
    final usuario = ref.watch(sesionProvider.select((s) => s.usuario?.id));
    if (usuario == null) return const Venta();
    try {
      final guardada = await ref.read(almacenProvider).leer(claveVenta);
      if (guardada != null) {
        final j = jsonDecode(guardada) as Map<String, dynamic>;
        if (j['usuario'] == usuario) return Venta.deJson(j);
      }
    } on Object {
      // Datos ilegibles: se empieza una venta nueva.
    }
    return const Venta();
  }

  Venta get _venta => state.requireValue;

  void _cambiar(Venta v) {
    state = AsyncData(v);
    unawaited(_guardar(v, ref.read(sesionProvider).usuario?.id));
  }

  /// Las escrituras van en fila para que la última siempre gane.
  Future<void> _guardar(Venta v, int? usuario) => _escrituras = _escrituras.then((_) async {
    final vacia = v.lineas.isEmpty && v.cliente == null;
    try {
      await ref
          .read(almacenProvider)
          .guardar(claveVenta, vacia || usuario == null ? null : jsonEncode({...v.aJson(), 'usuario': usuario}));
    } on Object {
      // Sin espacio o almacén dañado: la venta sigue en memoria.
    }
  });

  /// Al cambiar los productos cambia el total, y lo recibido vuelve a ser el total.
  void _conLineas(List<Linea> lineas) => _cambiar(_venta.con(lineas: lineas, pago: _venta.pago.conRecibido(null)));

  void cambiarDocumento(int documento) {
    if (documento == _venta.documento) return;
    _cambiar(_venta.con(documento: documento));
    _conLineas([for (final l in _venta.lineas) l.paraDocumento(documento)]);
  }

  /// Un producto que ya está en el carrito suma a su línea.
  void agregar(Map<Producto, int> elegidos) {
    final lineas = [..._venta.lineas];
    for (final MapEntry(key: p, value: cantidad) in elegidos.entries) {
      final i = lineas.indexWhere((l) => l.producto.id == p.id);
      if (i < 0) {
        lineas.add(Linea.de(p, _venta.documento, cantidad: cantidad));
      } else {
        lineas[i] = lineas[i].conCantidad(lineas[i].cantidad + cantidad);
      }
    }
    _conLineas(lineas);
  }

  void cambiarLinea(int i, Linea linea) => _conLineas([..._venta.lineas]..[i] = linea);

  void quitar(int i) => _conLineas([..._venta.lineas]..removeAt(i));

  void elegirCliente(ClienteVenta? c) =>
      _cambiar(_venta.con(cliente: () => c, pago: _venta.pago.conRecibido(null).conDias(c?.dias ?? 30)));

  void cambiarPago(Pago pago) => _cambiar(_venta.con(pago: pago));

  void cambiarNotas(String notas) => _cambiar(_venta.con(notas: notas));

  void vaciar() => _cambiar(const Venta());

  /// El usuario comprobó que la factura no se creó.
  void permitirCobrar() => _cambiar(_venta.con(enviada: false));

  /// Emite la factura. Lanza [ErrorApi] si el servidor la rechazó sin crearla; la venta se conserva para corregirla.
  Future<Resultado> cobrar(Cuenta cuenta) async {
    final venta = cuenta.venta;
    final usuario = ref.read(sesionProvider).usuario?.id;
    // Se marca antes de enviar: si la app se cierra a medias, al volver se sabrá que pudo emitirse.
    await _guardar(venta.con(enviada: true), usuario);
    final dynamic datos;
    try {
      datos = await ref.read(apiProvider).post('/facturacion/factura', cuenta.paraEnviar(), Api.esperaHacienda);
    } on ErrorApi catch (e) {
      if (e.dudoso) {
        state = AsyncData(venta.con(enviada: true));
        ref.read(cambiosProvider.notifier).avisar();
        return SinRespuesta();
      }
      await _guardar(venta, usuario);
      rethrow;
    }
    state = const AsyncData(Venta());
    await _guardar(const Venta(), usuario);
    ref.read(cambiosProvider.notifier).avisar();
    return datos is String
        ? Rechazada(sinHtml(datos), venta.documento)
        : Emitida((datos as Map?)?['id_factura'] as int?, cuenta);
  }
}
