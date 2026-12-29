import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoyo/apoyo.dart';
import 'apoyo/datos_clientes.dart';
import 'apoyo/datos_cobros.dart';
import 'apoyo/datos_venta.dart';

/// Capturas de 1080 × 1920 para Google Play, con datos ficticios:
/// `CAPTURAS=tienda/capturas flutter test test/tienda_test.dart`
void main() {
  testWidgets('capturas para la tienda', (t) async {
    final e = Entorno();
    prepararClientes(e);
    prepararVenta(e);
    responderCobros(e, cuentas);
    Future<void> foto(String nombre) => capturar(t, nombre, escala: 2.5);
    await abrirApp(t, e, tamano: const Size(432, 768));
    await foto('1-inicio');
    await tocar(t, find.text('Facturas'));
    await foto('4-facturas');
    await tocar(t, find.text('Clientes'));
    await foto('5-clientes');
    await tocar(t, find.text('Por cobrar').last);
    await foto('6-por-cobrar');
    await tocar(t, find.text('Vender'));
    await tocar(t, find.text('Agregar ítem'));
    await tocar(t, find.byTooltip('Agregar Café 250 ml'));
    await tocar(t, find.byTooltip('Agregar Jugo natural'));
    await foto('2-productos');
    await tocar(t, find.text('Agregar 2 ítems'));
    await tocar(t, find.text('Continuar'));
    await tocar(t, find.text('Continuar sin cliente'));
    await tocar(t, find.bySemanticsLabel('Método de pago'));
    await tocar(t, find.text('Efectivo').last);
    await foto('3-cobro');
    await tocar(t, find.text('Cobrar'));
    expect(find.text('Factura creada'), findsOneWidget);
  });
}
