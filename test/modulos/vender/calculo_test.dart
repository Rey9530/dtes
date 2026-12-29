import 'package:flutter_test/flutter_test.dart';
import 'package:helixsys_erp/modulos/vender/calculo.dart';

/// Los mismos casos y resultados que `calculo-factura.service.spec.ts` de la web.
class L implements LineaCalculable {
  const L(this.cantidad, this.precio, {this.tipo = TipoItem.gravado, this.porcentajeDescuento = 0});
  @override
  final num cantidad;
  @override
  final double precio;
  @override
  final String tipo;
  @override
  final double porcentajeDescuento;
}

void main() {
  const factura = TipoDocumento.factura, ccf = TipoDocumento.creditoFiscal;

  test('factura: el IVA va incluido en el precio', () {
    final r = calcular(lineas: [const L(2, 10)], impuesto: 0.13, documento: factura);
    expect([r.subtotal, r.total, r.lineas[0].total], [20, 20, 20]);
    expect(r.iva, closeTo(2.3009, 0.0005));
  });

  test('crédito fiscal: el IVA se suma aparte', () {
    final r = calcular(lineas: [const L(1, 10)], impuesto: 0.13, documento: ccf);
    expect(r.subtotal, 10);
    expect(r.iva, closeTo(1.3, 0.00005));
    expect(r.total, 11.3);
  });

  test('las líneas exentas no generan IVA en crédito fiscal', () {
    final r = calcular(
      lineas: [const L(1, 10, tipo: TipoItem.exento)],
      impuesto: 0.13,
      documento: ccf,
    );
    expect([r.iva, r.total], [0, 10]);
  });

  test('acumula los descuentos de línea', () {
    final r = calcular(
      lineas: [const L(1, 100, porcentajeDescuento: 10), const L(1, 50)],
      impuesto: 0.13,
      documento: factura,
    );
    expect([r.lineas[0].descuento, r.lineas[0].total], [10, 90]);
    expect([r.descuento, r.subtotal, r.total], [10, 140, 140]);
  });

  test('descuento global sin IVA desglosado: sobre el total', () {
    final r = calcular(lineas: [const L(1, 100)], impuesto: 0.13, documento: factura, porcentajeGlobal: 10);
    expect([r.descuento, r.total], [10, 90]);
  });

  test('descuento global con IVA desglosado: recalcula el IVA sobre el neto', () {
    final r = calcular(lineas: [const L(1, 100)], impuesto: 0.13, documento: ccf, porcentajeGlobal: 10);
    expect(r.descuento, 10);
    expect(r.iva, closeTo(11.7, 0.00005));
    expect(r.total, 103);
  });

  test('retención del 1 % sobre la base sin IVA, sin contar lo no gravado', () {
    final r = calcular(
      lineas: [
        const L(1, 113),
        const L(1, 50, tipo: TipoItem.noGravado),
      ],
      impuesto: 0.13,
      documento: factura,
      conRetencion: true,
    );
    expect(r.retencion, closeTo(0.9425, 0.00005));
    expect(r.total, 162.06);
  });

  test('la retención usa la tasa configurada', () {
    final r = calcular(lineas: [const L(1, 115)], impuesto: 0.15, documento: factura, conRetencion: true);
    expect(r.retencion, closeTo(1, 0.00005));
  });

  test('retención de renta del 10 % cuando no hay retención de IVA', () {
    final r = calcular(lineas: [const L(1, 100)], impuesto: 0.13, documento: factura, conRenta: true);
    expect([r.renta, r.total], [10, 90]);
  });

  test('la percepción del 1 % se suma', () {
    final r = calcular(lineas: [const L(1, 100)], impuesto: 0.13, documento: factura, conPercepcion: true);
    expect([r.percepcion, r.total], [1, 101]);
  });

  test('sin condiciones no hay retenciones ni percepción', () {
    final r = calcular(lineas: [const L(1, 100)], impuesto: 0.13, documento: factura);
    expect([r.retencion, r.renta, r.percepcion], [0, 0, 0]);
  });

  test('una línea sin cantidad vale 0', () {
    final r = calcular(lineas: [const L(0, 10)], impuesto: 0.13, documento: factura);
    expect(r.lineas[0].total, 0);
  });

  test('precio unitario según documento y tipo de ítem', () {
    double precio(String tipo, int documento) =>
        precioUnitario(conIva: 11.3, sinIva: 10, tipoItem: tipo, documento: documento);
    expect(precio(TipoItem.gravado, factura), 11.3);
    expect(precio(TipoItem.gravado, ccf), 10);
    expect(precio(TipoItem.exento, factura), 10);
  });

  test('percepción: solo un emisor grande que vende a uno mediano', () {
    expect(aplicaPercepcion(tipoCliente: 2, tipoEmisor: 1), isTrue);
    expect(aplicaPercepcion(tipoCliente: 1, tipoEmisor: 1), isFalse);
    expect(aplicaPercepcion(tipoCliente: 2, tipoEmisor: 2), isFalse);
    expect(aplicaPercepcion(tipoCliente: null, tipoEmisor: 1), isFalse);
  });
}
