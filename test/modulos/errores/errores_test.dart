import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helixsys_erp/diseno/diseno.dart';
import 'package:helixsys_erp/modulos/errores/lista_errores.dart';

import '../../apoyo/apoyo.dart';
import '../../apoyo/datos.dart';
import '../../apoyo/datos_errores.dart';

void main() {
  const listar = 'GET /facturacion/factura/listado_error_dte';
  const crear = 'POST /facturacion/factura/crear/contingencia';
  late Entorno e;
  setUp(() {
    prepararServidor(e = Entorno());
    e.servidor.responder(listar, listadoErrores([roble, marta, carlos, hotel]));
  });

  Future<void> abrir(WidgetTester t, {double escala = 1, Size tamano = const Size(412, 915)}) async {
    await abrirApp(t, e, escalaTexto: escala, tamano: tamano);
    await tocar(t, find.text('Facturas'));
    await tocar(t, find.text('Con errores'));
  }

  testWidgets('lista: distingue error, contingencia y procesando', (t) async {
    await abrir(t);
    await capturar(t, '08-lista');
    expect(find.text('Observación de ejemplo: el campo receptor/nrc no es válido'), findsOneWidget);
    expect(find.byType(FilaConError), findsNWidgets(4));
    expect(find.text('En contingencia'), findsOneWidget);
    expect(find.text('Procesando'), findsOneWidget);
    await tocar(t, find.text('Hotel Brisas del Lago'));
    expect(find.text('Reenviar'), findsNothing, reason: 'el lote está en proceso');
  });

  testWidgets('estados: cargando, vacío y error', (t) async {
    e.servidor.esperar(listar);
    await abrir(t);
    await capturar(t, '08-cargando');
    expect(find.byType(Cargando), findsWidgets);
  });

  testWidgets('estados: error y vacío', (t) async {
    e.servidor.fallar(listar, const Corte());
    await abrir(t);
    await capturar(t, '08-error');
    e.servidor.responder(listar, listadoErrores([]));
    await tocar(t, find.text('Reintentar').hitTestable());
    await capturar(t, '08-vacio');
    expect(find.text('No hay facturas con errores'), findsOneWidget);
    expect(find.text('Crear contingencia'), findsNothing);
  });

  testWidgets('reenviar: primero rechazado y después aceptado', (t) async {
    const reenviar = 'GET /facturacion/factura/resend_dte/30';
    await abrir(t);
    await tocar(t, find.text('Distribuidora El Roble'));
    await capturar(t, '08-detalle');
    expect(find.text('Corregir datos del cliente'), findsOneWidget);
    await tocar(t, find.text('Reenviar'));
    await capturar(t, '08-reenviar');
    await tocar(t, find.text('Cancelar'));
    expect(e.servidor.de(reenviar), isEmpty);

    e.servidor
      ..responder(reenviar, 'Otro campo no es válido<br>')
      ..responder(
        listar,
        listadoErrores([
          {...roble, 'dte_errores': 'Otro campo no es válido<br>'},
        ]),
      );
    await tocar(t, find.text('Reenviar'));
    await tocar(t, find.text('Sí, reenviar'));
    await capturar(t, '08-rechazado');
    expect(find.text('Hacienda volvió a rechazar el documento'), findsOneWidget);
    expect(find.text('Otro campo no es válido'), findsOneWidget, reason: 'trae las observaciones nuevas');

    e.servidor
      ..responder(reenviar, {'estado': 'PROCESADO'})
      ..responder(listar, listadoErrores([marta, carlos, hotel]));
    await tocar(t, find.text('Reenviar'));
    await tocar(t, find.text('Sí, reenviar'));
    await capturar(t, '08-reenviado');
    expect(find.text('DTE procesado correctamente'), findsOneWidget);
    expect(find.text('El crédito fiscal 319 ya está en Emitidas.'), findsOneWidget);
    await tocar(t, find.text('Marta Quintanilla'));
    await tocar(t, find.byTooltip('Atrás'));
    expect(find.text('DTE procesado correctamente'), findsNothing, reason: 'el aviso no se queda para siempre');
  });

  testWidgets('error de conexión y factura anexada', (t) async {
    await abrir(t);
    await tocar(t, find.text('Marta Quintanilla'));
    await capturar(t, '08-conexion');
    expect(find.text('No se pudo enviar'), findsOneWidget);
    expect(find.text('Corregir datos del cliente'), findsNothing);
    await tocar(t, find.byTooltip('Atrás'));
    await tocar(t, find.text('Carlos Menjívar'));
    await capturar(t, '08-anexada');
    expect(find.text('Anular'), findsNothing);
    expect(find.text('Reenviar'), findsOneWidget);
  });

  testWidgets('reenviar con corte: no lo repite solo y pide comprobar', (t) async {
    const reenviar = 'GET /facturacion/factura/resend_dte/29';
    await abrir(t);
    await tocar(t, find.text('Marta Quintanilla'));
    e.servidor.esperar(reenviar);
    await tocar(t, find.text('Reenviar'));
    await tocar(t, find.text('Sí, reenviar'));
    await capturar(t, '08-reenviando');
    await t.binding.handlePopRoute();
    await asentar(t);
    expect(find.text('Enviando…'), findsOneWidget, reason: '«Atrás» no lo interrumpe');
  });

  testWidgets('anular: pide confirmar y vuelve a la lista', (t) async {
    const anular = 'DELETE /facturacion/factura/anular_factura_sin_dte/30';
    await abrir(t);
    await tocar(t, find.text('Distribuidora El Roble'));
    await tocar(t, find.text('Anular'));
    await capturar(t, '08-anular');
    expect(find.textContaining('Estás por anular el crédito fiscal 0000000319', findRichText: true), findsOneWidget);
    e.servidor.fallar(anular, const Corte(enviada: true));
    await tocar(t, find.text('Sí, anular'));
    expect(find.text('No recibimos respuesta'), findsOneWidget);
    e.servidor
      ..responder(anular, <String, dynamic>{})
      ..responder(listar, listadoErrores([marta, carlos, hotel]));
    await tocar(t, find.text('Anular'));
    await tocar(t, find.text('Sí, anular'));
    await capturar(t, '08-anulado');
    expect(find.text('Factura anulada correctamente'), findsOneWidget);
    expect(find.text('Distribuidora El Roble'), findsNothing);
  });

  /// Elige las dos primeras y llega a la revisión.
  Future<void> hastaRevision(WidgetTester t) async {
    await tocar(t, find.text('Crear contingencia'));
    await capturar(t, '09-seleccion-vacia');
    expect(find.text('Selecciona una o más facturas'), findsOneWidget);
    await tocar(t, find.text('Carlos Menjívar').last);
    expect(find.text('1 seleccionada'), findsNothing, reason: 'ya está anexada');
    await tocar(t, find.text('Distribuidora El Roble').last);
    await tocar(t, find.text('Marta Quintanilla').last);
    await capturar(t, '09-seleccion');
    expect(find.text('2 seleccionadas'), findsOneWidget);
    await tocar(t, find.text('Crear contingencia').last);

    await tocar(t, find.text('Continuar'));
    await capturar(t, '09-periodo-validacion');
    expect(find.text('Campo requerido'), findsNWidgets(2), reason: 'las fechas vienen puestas; las horas no');
    for (final campo in ['Hora inicio', 'Hora fin']) {
      await tocar(t, find.bySemanticsLabel(campo));
      if (campo == 'Hora inicio') await capturar(t, '09-reloj');
      await tocar(t, find.text('ACEPTAR'));
    }
    await capturar(t, '09-periodo');
    await tocar(t, find.text('Continuar'));
    await tocar(t, find.text('Continuar'));
    await capturar(t, '09-motivo-validacion');
    expect(find.text('Ingrese el motivo.'), findsOneWidget);
    await tocar(t, find.bySemanticsLabel('Tipo'));
    await capturar(t, '09-tipo');
    await tocar(t, find.textContaining('servicio de Internet'));
    await escribir(t, 'Motivo', 'Corte de Internet de ejemplo');
    await tocar(t, find.text('Continuar'));
    await capturar(t, '09-revision');
  }

  testWidgets('contingencia enviada', (t) async {
    await abrir(t);
    await hastaRevision(t);
    e.servidor
      ..responder(crear, {'estado': 'RECIBIDO'})
      ..responder(listar, listadoErrores([hotel]));
    await tocar(t, find.text('Crear contingencia').last);
    await capturar(t, '09-enviada');
    expect(find.text('Contingencia enviada'), findsOneWidget);
    final c = e.servidor.de(crear).single.cuerpo as Map;
    expect(c['facturas'], [30, 29]);
    expect(c['tipo'], 3);
    expect(c['fecha_inicio'], matches(r'^\d{4}-\d\d-\d\d$'));
    expect(c['hora_inicio'], matches(r'^\d\d:\d\d$'), reason: 'el servidor agrega los segundos');
  });

  testWidgets('contingencia rechazada: las facturas ya quedaron anexadas', (t) async {
    await abrir(t);
    await hastaRevision(t);
    e.servidor.responder(crear, 'Observación de ejemplo devuelta por Hacienda<br>');
    await tocar(t, find.text('Crear contingencia').last);
    await capturar(t, '09-rechazada');
    expect(find.text('Estas facturas ya quedaron anexadas'), findsOneWidget);
    await tocar(t, find.text('Ver facturas con errores'));
    expect(find.byType(FilaConError), findsNWidgets(4));
  });

  testWidgets('contingencia: sin conexión se puede repetir; con error del servidor, no', (t) async {
    await abrir(t);
    await hastaRevision(t);
    e.servidor.fallar(crear, const Corte());
    await tocar(t, find.text('Crear contingencia').last);
    expect(find.text('No se pudo crear la contingencia'), findsOneWidget);
    e.servidor.fallar(crear, const Falla(500, 'Error inesperado, revisar log'));
    await tocar(t, find.text('Crear contingencia').last);
    expect(find.text('Estas facturas pudieron quedar anexadas'), findsOneWidget);
    expect(find.text('Crear contingencia').hitTestable(), findsNothing);
  });

  testWidgets('las notas no entran en una contingencia', (t) async {
    e.servidor.responder(listar, listadoErrores([roble, conError(40, 'Con nota', 5, 7, 28, 3)]));
    await abrir(t);
    await tocar(t, find.text('Crear contingencia'));
    await tocar(t, find.text('Con nota').last);
    expect(find.text('1 seleccionada'), findsNothing);
    expect(find.textContaining('Solo se admiten facturas y créditos fiscales'), findsOneWidget);
  });

  testWidgets('letra grande en un teléfono pequeño', (t) async {
    await abrir(t, escala: 1.6, tamano: const Size(360, 640));
    await capturar(t, '08-letra-grande');
    expect(t.takeException(), isNull);
  });
}
