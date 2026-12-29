import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../apoyo/apoyo.dart';
import '../../apoyo/datos.dart';

void main() {
  const kpis = 'GET /facturacion/graficas/dashboard-kpis';
  const cxc = 'GET /facturacion/graficas/cuentas-por-cobrar';
  late Entorno e;
  setUp(() => prepararServidor(e = Entorno()));

  testWidgets('muestra ventas, crecimiento, cobros y aviso de errores', (t) async {
    await abrirApp(t, e);
    await capturar(t, '02-inicio');
    for (final texto in [r'$937.90', r'$14,385.36', '+8.40%', '26.3% del pendiente', '4 DTE con errores']) {
      expect(find.text(texto), findsOneWidget);
    }
  });

  testWidgets('cargando', (t) async {
    e.servidor
      ..esperar(kpis)
      ..esperar(cxc);
    await abrirApp(t, e);
    await capturar(t, '02-inicio-cargando');
    expect(find.text('Venta bruta hoy'), findsNothing);
  });

  testWidgets('sin ventas', (t) async {
    prepararServidor(e, errores: 0);
    e.servidor
      ..responder(kpis, {'ventaBrutaHoy': 0})
      ..responder(cxc, {'totalPendiente': 0});
    await abrirApp(t, e);
    await capturar(t, '02-inicio-sin-ventas');
    expect(find.text('Sin cambio o sin ventas el mes anterior'), findsOneWidget);
    expect(find.text('No hay facturas pendientes de cobro.'), findsOneWidget);
    expect(find.textContaining('DTE con errores'), findsNothing);
  });

  testWidgets('un bloque con error no impide ver los demás, y se puede reintentar', (t) async {
    e.servidor.fallar(kpis, const Corte());
    await abrirApp(t, e);
    await capturar(t, '02-inicio-error');
    expect(find.text(r'$4,820.50'), findsOneWidget);
    prepararServidor(e);
    await tocar(t, find.text('Reintentar'));
    expect(find.text(r'$937.90'), findsOneWidget);
  });

  testWidgets('si falla Cuentas por cobrar, las ventas se ven', (t) async {
    e.servidor.fallar(cxc, const Falla(500, 'Internal server error'));
    await abrirApp(t, e);
    expect(find.text('No se pudo cargar el estado de cuentas por cobrar.'), findsOneWidget);
    expect(find.text(r'$937.90'), findsOneWidget);
  });

  testWidgets('el aviso abre Con errores y «Atrás» vuelve a Inicio', (t) async {
    await abrirApp(t, e);
    await tocar(t, find.text('4 DTE con errores'));
    expect(find.text('Emitidas'), findsOneWidget);
    await t.binding.handlePopRoute();
    await asentar(t);
    expect(find.text('Venta bruta hoy'), findsOneWidget);
  });

  group('logo de la empresa', () {
    Finder logo() => find.bySemanticsLabel('Logo de Café Ejemplo');
    Finder isotipo() => find.bySemanticsLabel('HelixSYS');

    testWidgets('sin logo se ve el de HelixSYS', (t) async {
      await abrirApp(t, e);
      expect(isotipo(), findsOneWidget);
      expect(logo(), findsNothing);
    });

    for (final (nombre, ancho, alto) in const [('cuadrado', 300, 300), ('muy-ancho', 4000, 280), ('alto', 200, 900)]) {
      testWidgets('$nombre: entra completo y sin deformar', (t) async {
        e.archivos.logo = await logoPrueba(t, ancho, alto);
        await abrirApp(t, e);
        await esperarImagenes(t);
        await capturar(t, '02-inicio-logo-$nombre');
        expect(logo(), findsOneWidget);
        expect(isotipo(), findsNothing);
        final placa = t.getSize(find.ancestor(of: find.byType(RawImage), matching: find.byType(Container)).first);
        expect(placa.height, 48);
        expect(placa.width, lessThanOrEqualTo(104));
        expect(find.text('Café Ejemplo'), findsOneWidget);
      });
    }

    testWidgets('imagen dañada: se ve el de HelixSYS', (t) async {
      e.archivos.logo = Uint8List.fromList([1, 2, 3]);
      await abrirApp(t, e);
      await esperarImagenes(t);
      expect(isotipo(), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('con letra grande en un teléfono pequeño', (t) async {
      e.archivos.logo = await logoPrueba(t, 4000, 280);
      await abrirApp(t, e, escalaTexto: 2, tamano: const Size(320, 568));
      await esperarImagenes(t);
      await capturar(t, '02-inicio-logo-letra-grande');
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('letra grande en un teléfono pequeño', (t) async {
    await abrirApp(t, e, escalaTexto: 2, tamano: const Size(320, 568));
    await capturar(t, '02-inicio-letra-grande');
    expect(t.takeException(), isNull);
  });
}
