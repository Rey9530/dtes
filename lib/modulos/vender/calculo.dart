import 'dart:math';

/// Cálculo fiscal de una venta. Es el mismo de la web (`calculo-factura.service.ts`), con los mismos redondeos.

/// Documentos que se pueden emitir desde la app, con el id que usa el servidor.
abstract final class TipoDocumento {
  static const factura = 1;
  static const creditoFiscal = 2;
}

/// Clasificación de cada línea, tal como la escribe el servidor.
abstract final class TipoItem {
  static const gravado = 'GRABADO';
  static const exento = 'EXENTA';
  static const noSujeto = 'NOSUJETO';
  static const noGravado = 'NOGRABADO';

  static const nombres = [(gravado, 'Gravado'), (exento, 'Exento'), (noSujeto, 'No sujeto'), (noGravado, 'No gravado')];
}

/// Lo que el cálculo necesita de cada línea.
abstract interface class LineaCalculable {
  String get tipo;
  num get cantidad;
  double get precio;

  /// Porcentaje de descuento; 0 si no tiene.
  double get porcentajeDescuento;
}

class ImporteLinea {
  const ImporteLinea({required this.subtotal, required this.descuento, required this.total, required this.iva});

  /// Cantidad × precio, sin redondear.
  final double subtotal;
  final double descuento;

  /// Con el descuento restado. En crédito fiscal va sin IVA.
  final double total;
  final double iva;
}

class Totales {
  const Totales({
    required this.lineas,
    required this.subtotal,
    required this.iva,
    required this.descuento,
    required this.retencion,
    required this.renta,
    required this.percepcion,
    required this.total,
  });

  final List<ImporteLinea> lineas;

  /// Ya tiene restados los descuentos de línea.
  final double subtotal;
  final double iva;
  final double descuento;
  final double retencion;
  final double renta;
  final double percepcion;

  /// Lo que se cobra, con 2 decimales.
  final double total;
}

double redondear(double n, int decimales) => double.parse(n.toStringAsFixed(decimales));

double _r4(double n) => redondear(n, 4);

/// Factura lleva el IVA dentro del precio; Crédito fiscal lo suma aparte.
bool desglosaIva(int documento) => documento == TipoDocumento.creditoFiscal;

/// Solo la línea gravada de una Factura usa el precio con IVA.
double precioUnitario({
  required double conIva,
  required double sinIva,
  required String tipoItem,
  required int documento,
}) => redondear(tipoItem == TipoItem.gravado && !desglosaIva(documento) ? conIva : sinIva, 5);

/// El emisor es gran contribuyente (1) y el cliente, mediano (2).
bool aplicaPercepcion({required int? tipoCliente, required int? tipoEmisor}) => tipoCliente == 2 && tipoEmisor == 1;

Totales calcular({
  required List<LineaCalculable> lineas,
  required double impuesto,
  required int documento,
  double porcentajeGlobal = 0,
  bool conRetencion = false,
  bool conRenta = false,
  bool conPercepcion = false,
}) {
  final factor = 1 + impuesto;
  final desglosa = desglosaIva(documento);
  final importes = <ImporteLinea>[];
  var subtotal = 0.0, iva = 0.0, total = 0.0, descuentoLineas = 0.0, noGravado = 0.0;

  for (final l in lineas) {
    final bruto = l.cantidad * l.precio;
    final descuento = _r4(l.porcentajeDescuento / 100 * bruto);
    final neto = bruto - descuento;
    final gravada = l.tipo == TipoItem.gravado;
    final conIva = desglosa && gravada ? neto * factor : neto;
    final ivaLinea = gravada ? _r4(conIva - conIva / factor) : 0.0;

    importes.add(ImporteLinea(subtotal: bruto, descuento: descuento, total: _r4(neto), iva: ivaLinea));
    descuentoLineas += descuento;
    subtotal += _r4(neto);
    total += _r4(conIva);
    iva += ivaLinea;
    if (l.tipo == TipoItem.noGravado) noGravado += bruto;
  }
  iva = _r4(iva);

  var descuentoGlobal = 0.0;
  if (porcentajeGlobal > 0) {
    descuentoGlobal = porcentajeGlobal / 100 * (desglosa ? subtotal : total);
    if (desglosa) {
      final neto = subtotal - descuentoGlobal;
      iva = _r4(neto * factor - neto);
    }
    total -= descuentoGlobal;
  }

  // Solo se aplica una de las tres, en este orden.
  var retencion = 0.0, renta = 0.0, percepcion = 0.0;
  if (conRetencion) {
    retencion = _r4(((desglosa ? subtotal : subtotal / factor) - noGravado) * 0.01);
  } else if (conRenta) {
    renta = _r4(subtotal * 0.1);
  } else if (conPercepcion) {
    percepcion = _r4(subtotal * 0.01);
  }
  total += percepcion - retencion - renta;

  return Totales(
    lineas: importes,
    subtotal: subtotal,
    iva: iva,
    descuento: _r4(descuentoLineas + descuentoGlobal),
    retencion: retencion,
    renta: renta,
    percepcion: percepcion,
    total: max(0, redondear(total, 2)),
  );
}
