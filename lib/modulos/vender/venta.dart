import 'dart:math';

import '../../nucleo/formatos.dart';
import 'calculo.dart';

/// Métodos de pago, con el id que usa el servidor.
abstract final class MetodoPago {
  static const efectivo = 1;
  static const tarjeta = 2;
  static const cheque = 3;
  static const transferencia = 4;
  static const mixto = 5;
  static const credito = 6;
  static const puntos = 7;

  static String icono(int id) => switch (id) {
    efectivo => 'money-dollar-circle-line',
    tarjeta => 'bank-card-line',
    cheque => 'file-list-3-line',
    transferencia => 'bank-line',
    mixto => 'shuffle-line',
    credito => 'time-line',
    puntos => 'coupon-3-line',
    _ => 'wallet-3-line',
  };
}

class Producto {
  Producto.deJson(this._json)
    : id = aEntero(_json['id_catalogo']),
      idCategoria = _json['id_categoria'] as int?,
      codigo = aTexto(_json['codigo']),
      nombre = aTexto(_json['nombre_producto']).isEmpty ? aTexto(_json['nombre']) : aTexto(_json['nombre_producto']),
      nombreCompleto = aTexto(_json['nombre']),
      conIva = redondear(aNumero(_json['precio_con_iva']), 2),
      sinIva = aNumero(_json['precio_sin_iva']),
      exento = _json['exento_iva'] == true || _json['exento_iva'] == 1,
      _busqueda = simplificar('${_json['nombre_producto']} ${_json['codigo']} ${_json['codigo_barra']}'),
      codigoBarra = aTexto(_json['codigo_barra']);

  final Map<String, dynamic> _json;
  final int id;
  final int? idCategoria;
  final String codigo;
  final String codigoBarra;
  final String nombre;

  /// Con el código delante, como lo guarda la factura.
  final String nombreCompleto;
  final double conIva;
  final double sinIva;
  final bool exento;
  final String _busqueda;

  /// Coinciden todas las palabras, sin importar tildes, mayúsculas ni orden.
  bool coincide(String busqueda) => simplificar(busqueda).split(' ').every(_busqueda.contains);

  bool tieneCodigo(String c) => c.isNotEmpty && (codigoBarra == c || codigo.toLowerCase() == c.toLowerCase());

  Map<String, dynamic> aJson() => {
    for (final c in const [
      'id_catalogo',
      'id_categoria',
      'codigo',
      'codigo_barra',
      'nombre',
      'nombre_producto',
      'exento_iva',
      'precio_con_iva',
      'precio_sin_iva',
    ])
      c: _json[c],
  };
}

class Descuento {
  Descuento.deJson(Map<String, dynamic> j)
    : id = aEntero(j['id_descuento']),
      nombre = aTexto(j['nombre']),
      porcentaje = aNumero(j['porcentaje']);

  final int id;
  final String nombre;
  final double porcentaje;

  String get rotulo => '$nombre (${cantidadLegible(porcentaje)}%)';

  Map<String, dynamic> aJson() => {'id_descuento': id, 'nombre': nombre, 'porcentaje': porcentaje};
}

/// Cliente tal como lo necesita la factura.
class ClienteVenta {
  ClienteVenta.deJson(this.json)
    : id = aEntero(json['id_cliente']),
      nombre = aTexto(json['nombre']),
      nit = aTexto(json['nit']),
      dui = aTexto(json['dui']),
      conCredito = aNumero(json['credito']) > 0,
      dias = aEntero(json['dias_credito']) > 0 ? aEntero(json['dias_credito']) : 30,
      retiene = json['retencion'] == true || json['retencion'] == 1,
      idTipo = json['id_tipo_cliente'] as int?;

  final Map<String, dynamic> json;
  final int id;
  final String nombre;
  final String nit;
  final String dui;
  final bool conCredito;

  /// Días que se proponen al venderle a crédito.
  final int dias;

  /// Es agente de retención de IVA (1 %).
  final bool retiene;
  final int? idTipo;

  String get documento => nit.isNotEmpty
      ? 'NIT $nit'
      : dui.isNotEmpty
      ? 'DUI $dui'
      : '';
}

class Linea implements LineaCalculable {
  const Linea({
    required this.producto,
    required this.tipo,
    required this.precio,
    this.cantidad = 1,
    this.descuento,
    this.nota = '',
  });

  /// Tipo y precio que le tocan al producto en ese documento.
  factory Linea.de(Producto p, int documento, {int cantidad = 1}) {
    final tipo = p.exento ? TipoItem.exento : TipoItem.gravado;
    return Linea(producto: p, tipo: tipo, precio: _precio(p, tipo, documento), cantidad: cantidad);
  }

  Linea.deJson(Map<String, dynamic> j)
    : producto = Producto.deJson((j['producto'] as Map).cast()),
      tipo = j['tipo'] as String,
      precio = aNumero(j['precio']),
      cantidad = aEntero(j['cantidad']),
      descuento = j['descuento'] == null ? null : Descuento.deJson((j['descuento'] as Map).cast()),
      nota = aTexto(j['nota']);

  final Producto producto;
  @override
  final String tipo;
  @override
  final int cantidad;
  @override
  final double precio;
  final Descuento? descuento;
  final String nota;

  @override
  double get porcentajeDescuento => descuento?.porcentaje ?? 0;

  static double _precio(Producto p, String tipo, int documento) =>
      precioUnitario(conIva: p.conIva, sinIva: p.sinIva, tipoItem: tipo, documento: documento);

  Linea conCantidad(int c) =>
      Linea(producto: producto, tipo: tipo, precio: precio, cantidad: max(1, c), descuento: descuento, nota: nota);

  /// Cambiar el tipo vuelve al precio del catálogo.
  Linea conTipo(String t, int documento) => Linea(
    producto: producto,
    tipo: t,
    precio: _precio(producto, t, documento),
    cantidad: cantidad,
    descuento: descuento,
    nota: nota,
  );

  /// Cambiar de documento también: un crédito fiscal no puede llevar precios que ya traían IVA.
  Linea paraDocumento(int documento) {
    final base = Linea.de(producto, documento, cantidad: cantidad);
    return Linea(
      producto: producto,
      tipo: base.tipo,
      precio: base.precio,
      cantidad: cantidad,
      descuento: descuento,
      nota: nota,
    );
  }

  Linea conAjustes({required double precio, required Descuento? descuento, required String nota}) =>
      Linea(producto: producto, tipo: tipo, precio: precio, cantidad: cantidad, descuento: descuento, nota: nota);

  Map<String, dynamic> aJson() => {
    'producto': producto.aJson(),
    'tipo': tipo,
    'precio': precio,
    'cantidad': cantidad,
    'descuento': descuento?.aJson(),
    'nota': nota,
  };
}

/// Cómo se paga. Con un solo método el importe es el total; solo en Mixto se escribe cada uno.
class Pago {
  const Pago({this.metodo = 0, this.recibido, this.mixto = const {}, this.dias = 30});

  Pago.deJson(Map<String, dynamic> j)
    : metodo = aEntero(j['metodo']),
      recibido = j['recibido'] == null ? null : aNumero(j['recibido']),
      mixto = {for (final e in (j['mixto'] as Map).entries) int.parse('${e.key}'): aNumero(e.value)},
      dias = aEntero(j['dias']);

  /// 0 si aún no se elige.
  final int metodo;

  /// Efectivo que entregó el cliente; `null` mientras no se escriba, y entonces vale el total.
  final double? recibido;

  /// Importe de cada método en Mixto.
  final Map<int, double> mixto;
  final int dias;

  bool get esMixto => metodo == MetodoPago.mixto;

  /// «Puntos» se registra como efectivo.
  bool get esEfectivo => metodo == MetodoPago.efectivo || metodo == MetodoPago.puntos;

  Pago conMetodo(int m) => Pago(metodo: m, dias: dias);
  Pago conRecibido(double? r) => Pago(metodo: metodo, recibido: r, mixto: mixto, dias: dias);
  Pago conImporte(int m, double v) => Pago(metodo: metodo, mixto: {...mixto, m: v}, dias: dias);
  Pago conDias(int d) => Pago(metodo: metodo, recibido: recibido, mixto: mixto, dias: d);

  Map<String, dynamic> aJson() => {
    'metodo': metodo,
    'recibido': recibido,
    'mixto': {for (final e in mixto.entries) '${e.key}': e.value},
    'dias': dias,
  };
}

/// Datos del servidor que hacen falta para vender.
class DatosVenta {
  const DatosVenta({
    this.impuesto,
    this.tipoEmisor,
    this.correlativos,
    this.metodos = const [],
    this.descuentos = const [],
    this.fallos = const [],
  });

  /// Fracción (0.13); `null` si no cargó.
  final double? impuesto;
  final int? tipoEmisor;

  /// Número siguiente de cada documento con bloque activo; `null` si no cargó.
  final Map<int, int>? correlativos;
  final List<(int, String)> metodos;
  final List<Descuento> descuentos;

  /// Lo que no se pudo cargar.
  final List<String> fallos;
}

/// La venta en curso.
class Venta {
  const Venta({
    this.documento = TipoDocumento.factura,
    this.lineas = const [],
    this.cliente,
    this.pago = const Pago(),
    this.notas = '',
    this.enviada = false,
  });

  Venta.deJson(Map<String, dynamic> j)
    : documento = aEntero(j['documento']),
      lineas = [for (final l in j['lineas'] as List) Linea.deJson((l as Map).cast())],
      cliente = j['cliente'] == null ? null : ClienteVenta.deJson((j['cliente'] as Map).cast()),
      pago = Pago.deJson((j['pago'] as Map).cast()),
      notas = aTexto(j['notas']),
      enviada = j['enviada'] == true;

  final int documento;
  final List<Linea> lineas;
  final ClienteVenta? cliente;
  final Pago pago;
  final String notas;

  /// Se envió al servidor y no se supo la respuesta: la factura puede existir.
  final bool enviada;

  bool get esCreditoFiscal => documento == TipoDocumento.creditoFiscal;

  Venta con({
    int? documento,
    List<Linea>? lineas,
    ClienteVenta? Function()? cliente,
    Pago? pago,
    String? notas,
    bool? enviada,
  }) => Venta(
    documento: documento ?? this.documento,
    lineas: lineas ?? this.lineas,
    cliente: cliente == null ? this.cliente : cliente(),
    pago: pago ?? this.pago,
    notas: notas ?? this.notas,
    enviada: enviada ?? this.enviada,
  );

  Map<String, dynamic> aJson() => {
    'documento': documento,
    'lineas': [for (final l in lineas) l.aJson()],
    'cliente': cliente?.json,
    'pago': pago.aJson(),
    'notas': notas,
    'enviada': enviada,
  };
}

/// La venta con sus importes: totales, cambio, qué falta para cobrar y lo que se envía.
class Cuenta {
  Cuenta(this.venta, this.datos)
    : totales = calcular(
        lineas: venta.lineas,
        impuesto: datos.impuesto ?? 0,
        documento: venta.documento,
        conRetencion: venta.cliente?.retiene ?? false,
        conPercepcion: aplicaPercepcion(tipoCliente: venta.cliente?.idTipo, tipoEmisor: datos.tipoEmisor),
      );

  static const creditoSinCliente = 'Para vender a crédito debe seleccionar un cliente.';
  static const creditoNoHabilitado = 'Este cliente no tiene crédito habilitado';

  final Venta venta;
  final DatosVenta datos;
  final Totales totales;

  double get total => totales.total;

  /// Importe que corresponde a cada método.
  double importe(int metodo) {
    final p = venta.pago;
    if (p.esMixto) return p.mixto[metodo] ?? 0;
    if (metodo == MetodoPago.efectivo) return p.esEfectivo ? p.recibido ?? total : 0;
    return p.metodo == metodo ? total : 0;
  }

  double get _sinEfectivo =>
      importe(MetodoPago.tarjeta) +
      importe(MetodoPago.cheque) +
      importe(MetodoPago.transferencia) +
      importe(MetodoPago.credito);

  /// Lo que falta por cubrir; negativo si sobra.
  double get faltante => redondear(total - _sinEfectivo - importe(MetodoPago.efectivo), 2);

  /// El vuelto sale solo del efectivo.
  double get cambio => max(0, min(importe(MetodoPago.efectivo), redondear(-faltante, 2)));

  /// Motivos que impiden pasar del paso Productos, Cliente o Cobro. Se muestra solo el primero.
  String? get faltaEnProductos {
    if (datos.impuesto == null) return 'Faltan los datos del sistema';
    if (datos.correlativos != null && !datos.correlativos!.containsKey(venta.documento)) {
      return 'No existe un bloque de facturas configurado para este tipo de factura';
    }
    if (venta.lineas.isEmpty) return 'Agrega al menos un producto';
    if (totales.lineas.any((l) => l.total <= 0)) return 'Hay líneas con total 0';
    if (total <= 0) return 'El total debe ser mayor a 0';
    return null;
  }

  String? get faltaEnCliente =>
      faltaEnProductos ?? (venta.esCreditoFiscal && venta.cliente == null ? 'Selecciona un cliente' : null);

  String? get faltaEnCobro {
    final previo = faltaEnCliente;
    if (previo != null) return previo;
    if (venta.pago.metodo == 0) return 'Elige el método de pago';
    if (faltante > 0) return 'El pago no cubre el total';
    if (importe(MetodoPago.credito) > 0) {
      if (venta.pago.dias <= 0) return 'Indica los días de crédito';
      return motivoSinCredito;
    }
    // Solo el efectivo da vuelto: lo demás no puede pasar del total.
    if (redondear(_sinEfectivo - total, 2) > 0) return 'El pago supera el total';
    return null;
  }

  /// Por qué no se le puede vender a crédito, o `null` si se puede. El servidor aplica la misma regla.
  String? get motivoSinCredito {
    if (venta.cliente == null) return creditoSinCliente;
    return venta.cliente!.conCredito ? null : creditoNoHabilitado;
  }

  /// Cuerpo de `POST /facturacion/factura`.
  Map<String, dynamic> paraEnviar() {
    final c = venta.cliente?.json ?? const {};
    final credito = importe(MetodoPago.credito);
    return {
      'fecha_creacion': fechaIso(hoy()),
      'id_tipo_factura': venta.documento,
      'tipo_venta': venta.esCreditoFiscal ? 2 : 1,
      'id_cliente': venta.cliente?.id ?? 0,
      'cliente': venta.cliente?.nombre ?? '',
      'direccion': aTexto(c['direccion']),
      'giro': aTexto((c['DTEActividadEconomica'] as Map?)?['nombre'] ?? c['giro']),
      'nit': aTexto(c['nit']),
      'no_registro': aTexto(c['registro_nrc']),
      'id_municipio': aEntero((c['Municipio'] as Map?)?['id_municipio']),
      'subtotal': totales.subtotal,
      'descuento': totales.descuento,
      'iva': totales.iva,
      'iva_retenido': totales.retencion,
      'iva_percivido': totales.percepcion,
      'renta_retenido': totales.renta,
      'total': total,
      'id_metodo_pago': venta.pago.metodo,
      // Se guarda lo que queda en caja, sin el vuelto.
      'efectivo': redondear(importe(MetodoPago.efectivo) - cambio, 2),
      'tarjeta': importe(MetodoPago.tarjeta),
      'cheque': importe(MetodoPago.cheque),
      'transferencia': importe(MetodoPago.transferencia),
      'credito': credito,
      'dias_credito': credito > 0 ? venta.pago.dias : 0,
      'flete': 0,
      'seguro': 0,
      'id_factura': 0,
      'observaciones': venta.notas.trim(),
      'detalle_factura': [
        for (final (i, l) in venta.lineas.indexed)
          {
            'id_catalogo': l.producto.id,
            'tipo': l.tipo,
            'codigo': l.producto.codigo,
            'nota': l.nota,
            'nombre': l.producto.nombreCompleto,
            'precio_unitario': l.precio,
            'precio_sin_iva': l.producto.sinIva,
            'precio_con_iva': l.producto.conIva,
            'cantidad': l.cantidad,
            'subtotal': totales.lineas[i].subtotal,
            'descuento': totales.lineas[i].descuento,
            'id_descuento': l.descuento?.id ?? 0,
            'iva': totales.lineas[i].iva,
            'total': totales.lineas[i].total,
            // El servidor toma de aquí el nombre que imprime.
            'item': {'nombre_producto': l.producto.nombre},
          },
      ],
    };
  }
}
