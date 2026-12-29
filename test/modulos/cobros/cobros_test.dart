import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helixsys_erp/diseno/diseno.dart';

import '../../apoyo/apoyo.dart';
import '../../apoyo/datos_cobros.dart';
import '../../apoyo/datos_venta.dart';

void main() {
  const listar = 'GET /facturacion/cxc/listado-cxc';
  const pagar = 'POST /facturacion/cxc/pagar-cxc-uno';
  const anular = 'POST /facturacion/cxc/anular-abono';
  late Entorno e;
  setUp(() {
    prepararVenta(e = Entorno());
    responderCobros(e, cuentas);
    e.servidor.responder('GET /facturacion/sucursales', {
      'registros': [
        {'id_sucursal': 1, 'nombre': 'Casa Matriz'},
        {'id_sucursal': 2, 'nombre': 'Santa Ana'},
      ],
    });
  });

  Future<void> abrir(WidgetTester t, {double escala = 1, Size tamano = const Size(412, 915)}) async {
    await abrirApp(t, e, escalaTexto: escala, tamano: tamano);
    await tocar(t, find.text('Por cobrar').last);
  }

  Finder boton(String nombre) => find.widgetWithText(Boton, nombre);
  Future<void> abrirRoble(WidgetTester t) async {
    await abrir(t);
    await tocar(t, find.textContaining('Crédito fiscal 280'));
  }

  Future<void> elegirMetodo(WidgetTester t, String metodo) async {
    await tocar(t, find.bySemanticsLabel('Método de pago'));
    await tocar(t, find.text(metodo).last);
  }

  group('lista', () {
    testWidgets('saldo del filtro, vencimientos y abonos parciales', (t) async {
      await abrir(t);
      await capturar(t, '10-lista');
      expect(find.text(r'$1,970.00'), findsOneWidget);
      expect(find.text('5 registros en total'), findsOneWidget);
      expect(find.text('Más antiguas primero'), findsOneWidget);
      expect(find.text('Vencida 38 días'), findsOneWidget);
      expect(find.text('Hoy'), findsOneWidget);
      expect(find.text('2 días'), findsOneWidget);
      expect(find.text('Crédito fiscal 280\nAbono parcial · de \$565.00'), findsOneWidget);
      expect(find.text(r'$365.00'), findsOneWidget);
    });

    testWidgets('busca un cliente desde 3 letras y lo quita', (t) async {
      await abrir(t);
      await escribir(t, 'Buscar cliente', 'di');
      await asentar(t);
      expect(e.servidor.de('POST /facturacion/factura/buscar/clientes'), isEmpty);
      await escribir(t, 'Buscar cliente', 'dis');
      await asentar(t);
      await capturar(t, '10-busqueda');
      expect(find.text('NRC 000000-0'), findsOneWidget);
      await tocar(t, find.text('Distribuidora El Roble').hitTestable());
      await capturar(t, '10-cliente');
      expect(e.servidor.de(listar).last.consulta['id_cliente'], 12);
      expect(find.text('2 registros en total'), findsOneWidget);
      await tocar(t, find.byTooltip('Quitar cliente'));
      expect(find.text('5 registros en total'), findsOneWidget);
    });

    testWidgets('filtra por sucursal, ordena y limpia', (t) async {
      await abrir(t);
      await tocar(t, find.bySemanticsLabel('Filtros'));
      await capturar(t, '10-filtros');
      await tocar(t, find.bySemanticsLabel('Sucursal'));
      await tocar(t, find.text('Santa Ana'));
      await tocar(t, find.bySemanticsLabel('Ordenar por'));
      await tocar(t, find.text('Cliente'));
      await tocar(t, find.text('Descendente'));
      responderCobros(e, []);
      await tocar(t, boton('Filtrar'));
      await capturar(t, '10-sin-resultados');
      final c = e.servidor.de(listar).last.consulta;
      expect([c['id_sucursal'], c['orden_por'], c['orden_dir']], [2, 'cliente', 'desc']);
      responderCobros(e, cuentas);
      await tocar(t, find.text('Limpiar filtros'));
      expect(e.servidor.de(listar).last.consulta['id_sucursal'], 0);
      expect(find.text('5 registros en total'), findsOneWidget);
    });

    testWidgets('cargando', (t) async {
      e.servidor.esperar(listar);
      await abrir(t);
      await capturar(t, '10-cargando');
      expect(find.byType(EsqueletoLista), findsWidgets);
    });

    testWidgets('error y vacío', (t) async {
      e.servidor.fallar(listar, const Corte());
      await abrir(t);
      await capturar(t, '10-error');
      responderCobros(e, []);
      await tocar(t, find.text('Reintentar').hitTestable());
      await capturar(t, '10-vacio');
      expect(find.text('No hay cuentas por cobrar pendientes'), findsOneWidget);
    });
  });

  group('cuenta', () {
    testWidgets('abonos y copiar un código', (t) async {
      String? copiado;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (m) async {
        if (m.method == 'Clipboard.setData') copiado = m.arguments['text'] as String;
        return null;
      });
      await abrirRoble(t);
      await capturar(t, '11-abonos');
      expect(find.text('Comprobante REF-18'), findsOneWidget);
      expect(find.text('Segundo abono'), findsOneWidget);
      expect(find.text('Registró Andrea Molina'), findsNWidgets(2));
      await tocar(t, find.byTooltip('Copiar número de control'));
      await capturar(t, '11-copiado');
      expect(copiado, 'DTE-03-M001P001-000000000000280');
      expect(find.text('Copiado'), findsOneWidget);
    });

    testWidgets('sin abonos', (t) async {
      await abrir(t);
      await tocar(t, find.text('Hotel Brisas del Lago'));
      await capturar(t, '11-sin-abonos');
      expect(find.text('Sin abonos registrados'), findsOneWidget);
      expect(find.text('Pendiente'), findsOneWidget);
    });

    testWidgets('fallan los abonos y se reintenta', (t) async {
      await abrir(t);
      e.servidor.fallar(listar, const Corte());
      await tocar(t, find.textContaining('Crédito fiscal 280'));
      await capturar(t, '11-error');
      expect(find.text('Distribuidora El Roble'), findsOneWidget, reason: 'lo que ya se sabe sigue visible');
      responderCobros(e, cuentas);
      await tocar(t, find.text('Reintentar'));
      expect(find.text('Total abonado'), findsOneWidget);
    });

    testWidgets('alguien más ya la cobró', (t) async {
      await abrir(t);
      responderCobros(e, []);
      await tocar(t, find.textContaining('Crédito fiscal 280'));
      expect(find.text('Esta factura ya no tiene saldo pendiente.'), findsOneWidget);
      expect(boton('Registrar pago'), findsNothing);
    });

    testWidgets('anular un abono', (t) async {
      await abrirRoble(t);
      await tocar(t, find.byTooltip('Anular este abono').first);
      await capturar(t, '11-anular');
      await tocar(t, boton('Sí, anular'));
      await capturar(t, '11-anular-validacion');
      expect(e.servidor.de(anular), isEmpty);
      await escribir(t, 'Motivo', 'Comprobante equivocado');
      e.servidor.fallar(anular, const Falla(400, 'Este abono ya fue anulado previamente.'));
      await tocar(t, boton('Sí, anular'));
      expect(find.text('Este abono ya fue anulado previamente.'), findsOneWidget);
      e.servidor.responder(anular, {'factura_revirtio_pago': false});
      responderCobros(e, [
        roble280([dosAbonos.first]),
      ]);
      await tocar(t, boton('Sí, anular'));
      await capturar(t, '11-anulado');
      expect(e.servidor.de(anular).last.cuerpo, {'id_abono': 18, 'motivo': 'Comprobante equivocado'});
      expect(find.text('Abono anulado correctamente.'), findsOneWidget);
      expect(find.text(r'$445.00'), findsOneWidget);
    });
  });

  group('pago', () {
    testWidgets('total: valida, no ofrece Crédito y vuelve a la lista', (t) async {
      await abrirRoble(t);
      await tocar(t, boton('Registrar pago'));
      await tocar(t, boton('Registrar pago'));
      await capturar(t, '11-pago-validacion');
      expect(find.text('Selecciona un método de pago.'), findsOneWidget);
      expect(find.text('Ingresa el número de comprobante.'), findsOneWidget);
      await tocar(t, find.bySemanticsLabel('Método de pago'));
      await capturar(t, '11-metodos');
      expect(find.text('Credito'), findsNothing);
      await tocar(t, find.text('Transferencia').last);
      await escribir(t, 'Número de comprobante', 'TRF-0003');
      e.servidor.responder(pagar, 'Pago total realizado y la factura ha sido marcada como pagada.');
      responderCobros(e, [...cuentas.where((c) => c['id_factura'] != 280)]);
      await tocar(t, boton('Registrar pago'));
      await capturar(t, '10-pago-total');
      expect(e.servidor.de(pagar).single.cuerpo, {
        'idsFacturas': [280], 'tipo_pago': 1, 'monto_pago': 365, 'metodo_pago': 4, //
        'numero_comprobante': 'TRF-0003', 'nota': '',
      });
      expect(find.text('Pago total realizado'), findsOneWidget);
      expect(find.text('4 registros en total'), findsOneWidget);
    });

    testWidgets('parcial: no supera el saldo y se queda en la factura', (t) async {
      await abrirRoble(t);
      await tocar(t, boton('Registrar pago'));
      await tocar(t, find.text('Parcial'));
      await elegirMetodo(t, 'Efectivo');
      await escribir(t, 'Número de comprobante', 'REC-1');
      await tocar(t, boton('Registrar pago'));
      expect(find.text('Ingresa un monto mayor que cero.'), findsOneWidget);
      await escribir(t, 'Monto a pagar', '999');
      await t.pump();
      await capturar(t, '11-pago-monto');
      expect(find.text(r'El monto supera el saldo pendiente ($365.00).'), findsOneWidget);
      await elegirMetodo(t, 'Tarjeta');
      expect(t.testTextInput.isVisible, isFalse, reason: 'al cerrar la hoja no vuelve el teclado');
      await escribir(t, 'Monto a pagar', '165.50');
      e.servidor.responder(pagar, 'Pago parcial realizado con éxito.');
      responderCobros(e, [
        roble280([...dosAbonos, abono(28, 165.5)]),
      ]);
      await tocar(t, boton('Registrar pago'));
      await capturar(t, '11-pago-parcial');
      expect(
        e.servidor.de(pagar).single.cuerpo,
        allOf(containsPair('tipo_pago', 2), containsPair('monto_pago', 165.5)),
      );
      expect(find.text('Pago parcial realizado con éxito.'), findsOneWidget);
      expect(find.text(r'$199.50'), findsOneWidget);
    });

    testWidgets('sin conexión se puede repetir; sin respuesta, no', (t) async {
      await abrirRoble(t);
      await tocar(t, boton('Registrar pago'));
      await elegirMetodo(t, 'Efectivo');
      await escribir(t, 'Número de comprobante', 'REC-1');
      e.servidor.fallar(pagar, const Corte());
      await tocar(t, boton('Registrar pago'));
      await capturar(t, '11-pago-error');
      expect(find.text('No se pudo registrar el pago. Inténtalo de nuevo.'), findsOneWidget);
      e.servidor.fallar(pagar, const Corte(enviada: true));
      await tocar(t, boton('Registrar pago'));
      await capturar(t, '11-pago-sin-respuesta');
      expect(boton('Registrar pago').hitTestable(), findsNothing);
      final antes = e.servidor.de(listar).length;
      await tocar(t, boton('Revisar abonos'));
      expect(find.text('Total abonado'), findsOneWidget);
      expect(e.servidor.de(listar).length, greaterThan(antes), reason: 'trae los abonos al día');
    });

    testWidgets('letra grande en pantalla pequeña', (t) async {
      await abrir(t, escala: 2, tamano: const Size(320, 640));
      await capturar(t, '10-grande');
      await t.dragUntilVisible(
        find.textContaining('Crédito fiscal 280'),
        find.byType(CustomScrollView).hitTestable(),
        const Offset(0, -200),
      );
      await tocar(t, find.textContaining('Crédito fiscal 280'));
      await capturar(t, '11-grande');
      await tocar(t, boton('Registrar pago'));
      expect(t.takeException(), isNull);
    });
  });
}
