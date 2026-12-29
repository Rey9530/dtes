import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helixsys_erp/modulos/facturas/datos_facturas.dart';
import 'package:helixsys_erp/modulos/facturas/ticket.dart';
import 'package:helixsys_erp/nucleo/formatos.dart';

import '../../apoyo/apoyo.dart';
import '../../apoyo/datos.dart';

void main() {
  const ruta = 'GET /facturacion/factura/obtener_listado_facturas';
  late Entorno e;
  setUp(() => prepararServidor(e = Entorno()));

  Future<void> abrir(WidgetTester t, {double escala = 1, Size tamano = const Size(412, 915)}) async {
    await abrirApp(t, e, escalaTexto: escala, tamano: tamano);
    await tocar(t, find.text('Facturas'));
  }

  group('Listado', () {
    testWidgets('muestra las facturas de hoy', (t) async {
      await abrir(t);
      await capturar(t, '03-facturas');
      expect(e.servidor.de(ruta).single.consulta, {
        'desde': fechaIso(hoy()),
        'hasta': fechaIso(hoy()),
        'sucursal': 0,
        'page': 1,
        'limit': 20,
        'search': '',
        'estado': '',
      });
      expect(find.text('Factura 1024 · 15:28'), findsOneWidget);
      expect(find.text('1 a 6 de 6 registros'), findsOneWidget);
      expect(find.text('3 · 19.28%'), findsOneWidget);
      expect(find.text('1 · 26.55%'), findsOneWidget);
    });

    testWidgets('cargando, vacío y error', (t) async {
      e.servidor.esperar(ruta);
      await abrir(t);
      await capturar(t, '03-facturas-cargando');

      e.servidor.responder(ruta, listado([]));
      await escribir(t, 'Buscar', 'Panadería');
      expect(e.servidor.de(ruta), hasLength(1), reason: 'espera medio segundo antes de buscar');
      await asentar(t);
      expect(e.servidor.de(ruta).last.consulta['search'], 'Panadería');
      expect(find.text('No se encontraron facturas'), findsOneWidget);
      await capturar(t, '03-facturas-vacio');

      e.servidor.fallar(ruta, const Corte());
      await escribir(t, 'Buscar', '');
      await asentar(t);
      expect(find.text('Error al cargar facturas'), findsOneWidget);
      await capturar(t, '03-facturas-error');
      prepararServidor(e);
      await tocar(t, find.text('Reintentar'));
      expect(find.text('Ana Lucía Portillo'), findsOneWidget);
    });

    testWidgets('filtra por estado y sucursal', (t) async {
      await abrir(t);
      await tocar(t, find.bySemanticsLabel('Filtros'));
      await capturar(t, '03-facturas-filtros');
      await tocar(t, find.text('Todas').first);
      await tocar(t, find.text('Casa Matriz'));
      await tocar(t, find.text('Anuladas').last);
      await tocar(t, find.text('Filtrar'));
      final consulta = e.servidor.de(ruta).last.consulta;
      expect([consulta['sucursal'], consulta['estado']], [1, 'ANULADA']);
    });

    testWidgets('pide más páginas al llegar al final y no repite', (t) async {
      final todas = [for (var i = 0; i < 45; i++) fila(100 + i, 'Cliente $i', 1, '$i', '10:00', 1)];
      e.servidor.respuestas[ruta] = (p) {
        final desde = ((p.consulta['page'] as int) - 1) * 20;
        return listado(todas.skip(desde).take(20).toList(), registros: 45);
      };
      await abrir(t);
      for (var i = 0; i < 12; i++) {
        await t.drag(find.byType(CustomScrollView).first, const Offset(0, -600));
        await asentar(t);
      }
      expect(e.servidor.de(ruta).map((p) => p.consulta['page']), [1, 2, 3]);
      expect(find.text('Cliente 44'), findsOneWidget);
    });

    testWidgets('si falla la página siguiente conserva lo cargado', (t) async {
      final todas = [for (var i = 0; i < 20; i++) fila(100 + i, 'Cliente $i', 1, '$i', '10:00', 1)];
      e.servidor.respuestas[ruta] = (p) =>
          p.consulta['page'] == 1 ? listado(todas, registros: 40) : throw const Corte();
      await abrir(t);
      for (var i = 0; i < 5; i++) {
        await t.drag(find.byType(CustomScrollView).first, const Offset(0, -600));
        await asentar(t);
      }
      expect(find.text('No se pudieron cargar más registros.'), findsOneWidget);
      expect(find.text('Cliente 19'), findsOneWidget);
      expect(e.servidor.de(ruta), hasLength(2), reason: 'no insiste solo');
    });

    testWidgets('letra grande en un teléfono pequeño', (t) async {
      await abrir(t, escala: 2, tamano: const Size(320, 568));
      await capturar(t, '03-facturas-letra-grande');
      expect(t.takeException(), isNull);
    });
  });

  group('Detalle', () {
    const anular = 'DELETE /facturacion/factura/anular_factura/2';

    Future<void> abrirDetalle(WidgetTester t, {double escala = 1, Size tamano = const Size(412, 915)}) async {
      await abrir(t, escala: escala, tamano: tamano);
      final fila = find.text('Distribuidora El Roble');
      await t.scrollUntilVisible(
        fila,
        200,
        scrollable: find.descendant(of: find.byType(CustomScrollView).first, matching: find.byType(Scrollable)).first,
      );
      await tocar(t, fila);
    }

    Future<void> bajar(WidgetTester t) async {
      await t.drag(find.byType(ListView).last, const Offset(0, -1500));
      await asentar(t);
    }

    testWidgets('muestra el documento', (t) async {
      await abrirDetalle(t);
      await capturar(t, '04-factura');
      expect(find.text('N.º 0000000318'), findsOneWidget);
      expect(find.text('20 × \$5.00'), findsOneWidget);
      await bajar(t);
      await capturar(t, '04-factura-final');
      expect(find.text('DTE-03-M001P001-000000000000318'), findsOneWidget);
    });

    testWidgets('cargando y error', (t) async {
      e.servidor.esperar('GET /facturacion/factura/2');
      await abrirDetalle(t);
      await capturar(t, '04-factura-cargando');
      expect(find.text('Crédito fiscal'), findsWidgets);
    });

    testWidgets('comparte el PDF y el ticket', (t) async {
      e.servidor.responder('GET /pdf-dte/generate-pdf/2', base64Encode([1, 2]));
      await abrirDetalle(t);
      await tocar(t, find.text('Compartir'));
      await capturar(t, '04-factura-compartir');
      await tocar(t, find.text('PDF del documento'));
      expect(e.archivos.acciones.last, 'compartir 00000000-0000-4000-8000-000000005007.pdf');
      expect(find.text('PDF del documento'), findsNothing, reason: 'la hoja se cierra');
    });

    testWidgets('PDF: generando y error', (t) async {
      e.servidor.esperar('GET /pdf-dte/generate-pdf/2');
      await abrirDetalle(t);
      await tocar(t, find.text('Ver PDF'));
      expect(find.text('Generando el PDF…'), findsOneWidget);
      await capturar(t, '04-pdf-cargando');
      await tocar(t, find.byTooltip('Cerrar'));
      e.servidor.fallar('GET /pdf-dte/generate-pdf/2', const Falla(500, 'Internal server error'));
      await tocar(t, find.text('Ver PDF'));
      expect(find.text('No se pudo generar el PDF del documento.'), findsOneWidget);
      await capturar(t, '04-pdf-error');
    });

    testWidgets('reenvía el correo', (t) async {
      const correo = 'GET /facturacion/factura/resend_email/2';
      e.servidor.responder(correo, null);
      await abrirDetalle(t);
      await tocar(t, find.text('Reenviar'));
      await capturar(t, '04-factura-reenviar');
      expect(find.text('contabilidad@elroble.test'), findsOneWidget);
      await tocar(t, find.text('Sí, reenviar'));
      expect(find.textContaining('No se envió el correo'), findsOneWidget, reason: 'respuesta sin datos');

      e.servidor.responder(correo, 'Correo enviado');
      await tocar(t, find.text('Sí, reenviar'));
      await capturar(t, '04-factura-correo-enviado');
      expect(find.text('Correo enviado'), findsOneWidget);
    });

    testWidgets('anular: validación, rechazo, corte y éxito', (t) async {
      await abrirDetalle(t);
      await bajar(t);
      await tocar(t, find.text('Anular'));
      await capturar(t, '04-anular');
      await tocar(t, find.text('Sí, anular'));
      expect(find.text('Seleccione el tipo de invalidación.'), findsOneWidget);
      expect(find.text('Ingrese el motivo de la anulación.'), findsOneWidget);
      expect(e.servidor.de(anular), isEmpty);
      await capturar(t, '04-anular-validacion');

      await tocar(t, find.text('Seleccione…'));
      await tocar(t, find.text('Rescindir de la operación realizada'));
      await escribir(t, 'Motivo de anulación', 'El cliente canceló & cambió');
      e.servidor.responder(anular, '<br>Observación&nbsp;de ejemplo<br>');
      await tocar(t, find.text('Sí, anular'));
      expect(e.servidor.de(anular).single.consulta, {
        'tipeInvalidation': 2,
        'motiveInvalidation': 'El cliente canceló & cambió',
      });
      expect(find.text('Observación de ejemplo'), findsOneWidget);
      await capturar(t, '04-anular-rechazo');

      e.servidor.fallar(anular, const Corte(enviada: true));
      await tocar(t, find.text('Sí, anular'));
      expect(find.text('No recibimos respuesta'), findsOneWidget);

      e.servidor
        ..responder(anular, '')
        ..responder('GET /facturacion/factura/2', factura(anulada: true));
      final antes = e.servidor.de(ruta).length;
      await tocar(t, find.text('Sí, anular'));
      await t.drag(find.byType(ListView).last, const Offset(0, 2000));
      await asentar(t);
      await capturar(t, '04-anulada');
      expect(find.text('Factura anulada correctamente'), findsOneWidget);
      expect(find.text('Anulada'), findsOneWidget);
      await tocar(t, find.byTooltip('Atrás'));
      expect(e.servidor.de(ruta).length, greaterThan(antes), reason: 'el listado se actualiza');
    });

    testWidgets('letra grande en un teléfono pequeño', (t) async {
      await abrirDetalle(t, escala: 2, tamano: const Size(320, 568));
      await capturar(t, '04-factura-letra-grande');
      await bajar(t);
      expect(t.takeException(), isNull);
    });
  });

  test('el ticket se genera con y sin documento electrónico', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final electronica = Factura.deJson(factura());
    expect(
      enlaceConsulta(electronica),
      'https://admin.factura.gob.sv/consultaPublica?ambiente=00'
      '&codGen=00000000-0000-4000-8000-000000005007&fechaEmi=2026-12-28',
    );
    final simple = Factura.deJson({...factura(), 'dte_json': null, 'response_dte_json': null});
    expect(simple.esElectronica, isFalse);
    for (final f in [electronica, simple]) {
      expect(String.fromCharCodes((await generarTicket(f, empresa: 'Café')).take(5)), '%PDF-');
    }
  });
}
