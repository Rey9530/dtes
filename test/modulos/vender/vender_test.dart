import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helixsys_erp/nucleo/sesion.dart';

import '../../apoyo/apoyo.dart';
import '../../apoyo/datos_clientes.dart' show ana, prepararClientes;
import '../../apoyo/datos_venta.dart';

void main() {
  const emitir = 'POST /facturacion/factura';
  late Entorno e;
  setUp(() => prepararVenta(e = Entorno()));

  Finder boton(String t) => find.widgetWithText(InkWell, t).last;

  Future<void> abrir(WidgetTester t, {double escala = 1, Size tamano = const Size(412, 915)}) async {
    await abrirApp(t, e, escalaTexto: escala, tamano: tamano);
    await tocar(t, find.text('Vender'));
  }

  /// Dos cafés, dos jugos y un almuerzo con descuento: $13.04, como en los lienzos.
  Future<void> llenar(WidgetTester t, {bool capturas = false}) async {
    await tocar(t, find.text('Agregar ítem'));
    await tocar(t, find.byTooltip('Agregar Café 250 ml'));
    await tocar(t, find.byTooltip('Sumar'));
    await tocar(t, find.byTooltip('Agregar Jugo natural'));
    await tocar(t, find.byTooltip('Sumar').last);
    if (capturas) await capturar(t, '05-selector');
    await tocar(t, find.text('Comidas 1'));
    await tocar(t, find.byTooltip('Agregar Almuerzo ejecutivo'));
    await tocar(t, find.text('Agregar 3 ítems'));
    await tocar(t, find.text('Ajustar').last);
    await tocar(t, find.text('Sin descuento'));
    await tocar(t, find.text('Cliente frecuente (10%)'));
    if (capturas) await capturar(t, '05-ajustar');
    await tocar(t, find.text('Listo'));
  }

  Future<void> elegirCliente(WidgetTester t, String nombre) async {
    await escribir(t, 'Buscar cliente', 'ana');
    await asentar(t);
    await tocar(t, find.text(nombre));
  }

  Future<void> elegirMetodo(WidgetTester t, String metodo) async {
    await tocar(t, find.text('Método de pago'));
    if (find.byTooltip('Cerrar').evaluate().isEmpty) await tocar(t, find.bySemanticsLabel('Método de pago'));
    await tocar(t, find.text(metodo).last);
  }

  Future<void> hastaElCobro(WidgetTester t) async {
    await llenar(t);
    await tocar(t, boton('Continuar'));
    await tocar(t, find.text('Continuar sin cliente'));
    await elegirMetodo(t, 'Efectivo');
  }

  testWidgets('venta completa en efectivo', (t) async {
    await abrir(t);
    await capturar(t, '05-vacio');
    expect(find.text('N.º 1024'), findsOneWidget);
    expect(find.text('Agrega al menos un producto'), findsOneWidget);

    await llenar(t, capturas: true);
    await capturar(t, '05-productos');
    expect(find.text('3 ítems'), findsOneWidget);
    expect(find.text('Descuento aplicado −\$0.56'), findsOneWidget);
    expect(find.text(r'$13.04'), findsOneWidget);

    await tocar(t, boton('Continuar'));
    await capturar(t, '05-cliente-vacio');
    await escribir(t, 'Buscar cliente', 'ana');
    await asentar(t);
    await capturar(t, '05-cliente');
    await tocar(t, find.text('Ana Lucía Portillo'));
    expect(find.text('Elige el método de pago'), findsOneWidget);
    await tocar(t, find.bySemanticsLabel('Método de pago'));
    await capturar(t, '05-metodo');
    await tocar(t, find.text('Efectivo'));
    await escribir(t, 'Efectivo recibido', '10');
    expect(find.text('El pago no cubre el total'), findsOneWidget);
    await escribir(t, 'Efectivo recibido', '20,00');
    await capturar(t, '05-cobro');
    expect(find.text(r'$6.96'), findsOneWidget);

    await tocar(t, boton('Cobrar'));
    await capturar(t, '05-exito');
    final cuerpo = e.servidor.de(emitir).single.cuerpo as Map;
    expect(cuerpo, containsPair('total', 13.04));
    expect(cuerpo, containsPair('efectivo', 13.04));
    expect(cuerpo, containsPair('descuento', 0.56));
    expect(cuerpo, containsPair('id_cliente', 11));
    expect(cuerpo, containsPair('dias_credito', 0));
    final linea = (cuerpo['detalle_factura'] as List).last as Map;
    expect(linea, containsPair('nombre', 'COM-001 - Almuerzo ejecutivo'));
    expect(linea, containsPair('total', 5.04));
    expect(linea, containsPair('id_descuento', 7));
    expect(linea['item'], {'nombre_producto': 'Almuerzo ejecutivo'});

    expect(find.text('Factura creada'), findsOneWidget);
    expect(find.text('N.º 0000000318'), findsOneWidget, reason: 'número definitivo, no el previsto');
    expect(e.almacen.datos[claveVenta], isNull);
    await tocar(t, find.text('Compartir'));
    await tocar(t, find.text('Ticket'));
    expect(e.archivos.acciones.last, startsWith('compartir ticket-'));
    await tocar(t, find.text('Nueva venta'));
    expect(find.text('Carrito vacío'), findsOneWidget);
  });

  testWidgets('crédito fiscal: exige cliente, separa el IVA y admite crédito', (t) async {
    await abrir(t);
    await llenar(t);
    await tocar(t, find.text('Crédito fiscal'));
    expect(find.text('N.º 319'), findsOneWidget);
    await tocar(t, boton('Continuar'));
    await capturar(t, '05-cliente-obligatorio');
    expect(find.text('Continuar sin cliente'), findsNothing);
    await tocar(t, boton('Continuar'));
    expect(campo('Buscar cliente'), findsOneWidget, reason: 'sin cliente no avanza');

    await elegirCliente(t, 'Distribuidora El Roble');
    expect(find.text('IVA retenido'), findsOneWidget);
    await elegirMetodo(t, 'Mixto');
    await escribir(t, 'Efectivo recibido', '5');
    await escribir(t, 'Tarjeta', '5');
    await t.pump();
    await capturar(t, '05-mixto');
    expect(find.text('Falta por cubrir'), findsOneWidget);
    await escribir(t, 'Tarjeta', '50');
    await t.pump();
    expect(find.text('El pago supera el total'), findsOneWidget);

    await elegirMetodo(t, 'Crédito');
    await capturar(t, '05-credito');
    await escribir(t, 'Días de crédito', '0');
    await t.pump();
    expect(find.text('Indica los días de crédito'), findsOneWidget);
    await escribir(t, 'Días de crédito', '15');
    await t.pump();
    await tocar(t, boton('Cobrar'));
    final c = e.servidor.de(emitir).single.cuerpo as Map;
    expect([c['id_tipo_factura'], c['tipo_venta'], c['dias_credito'], c['efectivo']], [2, 2, 15, 0]);
    expect([c['credito'], c['total']], [c['total'], closeTo(12.92, 0.005)]);
    expect([c['no_registro'], c['giro'], c['id_municipio']], ['000000-0', 'Venta al por mayor', 21]);
  });

  testWidgets('crédito sin cliente o sin habilitar', (t) async {
    await abrir(t);
    await llenar(t);
    await tocar(t, boton('Continuar'));
    await tocar(t, find.text('Continuar sin cliente'));
    await tocar(t, find.bySemanticsLabel('Método de pago'));
    expect(find.text('Para vender a crédito debe seleccionar un cliente.'), findsOneWidget);
    expect(find.text('Habilitar'), findsNothing);
    await tocar(t, find.byTooltip('Cerrar'));
    await tocar(t, find.text('Elegir'));
    await elegirCliente(t, 'Ana Lucía Portillo');
    await tocar(t, find.bySemanticsLabel('Método de pago'));
    await tocar(t, find.text('Habilitar'));
    await capturar(t, '05-credito-no-habilitado');
    expect(find.text('Ir a la ficha del cliente'), findsOneWidget);
    await tocar(t, find.text('Elegir otro método'));
    expect(find.text('Transferencia'), findsOneWidget);

    prepararClientes(e);
    e.servidor.responder('PUT /facturacion/cliente/11', ana);
    await tocar(t, find.text('Habilitar'));
    await tocar(t, find.text('Ir a la ficha del cliente'));
    expect(find.text('Paso 5 de 5'), findsOneWidget);
    await tocar(t, find.text('Sí'));
    await escribir(t, 'Días de crédito *', '15');
    await tocar(t, boton('Actualizar'));
    expect(find.text('Cobro'), findsNothing);
    expect(t.widget<TextField>(campo('Días de crédito')).controller!.text, '15', reason: 'propone los del cliente');
    expect(campo('Días de crédito'), findsOneWidget, reason: 'vuelve a la venta con Crédito elegido');
    await capturar(t, '05-credito-habilitado');
  });

  testWidgets('rechazo de Hacienda: la factura existe y el carrito queda vacío', (t) async {
    await abrir(t);
    await hastaElCobro(t);
    e.servidor
      ..responder(emitir, '<b>Observación</b> de ejemplo<br>')
      ..responder('GET /facturacion/factura/listado_error_dte', {
        'facturas': [
          {'id_factura': 90, 'numero_factura': '0000001024'},
          {'id_factura': 80, 'numero_factura': '0000001000'},
        ],
        'motivos': <dynamic>[],
      });
    await tocar(t, boton('Cobrar'));
    await capturar(t, '05-rechazo');
    expect(find.text('Factura N.º 0000001024'), findsOneWidget);
    expect(find.text('Observación de ejemplo'), findsOneWidget);
    expect(find.text('Cobrar'), findsNothing);
    expect(e.almacen.datos[claveVenta], isNull);
  });

  testWidgets('error 400: no se creó, se conserva la venta y se puede repetir', (t) async {
    await abrir(t);
    await hastaElCobro(t);
    e.servidor.fallar(emitir, const Falla(400, 'El total no coincide con cantidad × precio.'));
    await tocar(t, boton('Cobrar'));
    await capturar(t, '05-error');
    expect(find.text('El total no coincide con cantidad × precio.'), findsOneWidget);
    expect((jsonDecode(e.almacen.datos[claveVenta]!) as Map)['enviada'], isFalse);
    expect(find.text('Cobrar'), findsOneWidget);
  });

  testWidgets('corte al cobrar: no deja cobrar otra vez sin comprobar', (t) async {
    await abrir(t);
    await hastaElCobro(t);
    e.servidor.fallar(emitir, const Corte(enviada: true));
    await tocar(t, boton('Cobrar'));
    await capturar(t, '05-sin-respuesta');
    expect(find.text('No recibimos respuesta'), findsOneWidget);
    expect(find.text('Cobrar'), findsNothing);

    await tocar(t, find.text('Revisar Facturas'));
    expect(find.text('Emitidas'), findsOneWidget);
    await tocar(t, find.text('Vender'));
    expect(find.text('No recibimos respuesta'), findsOneWidget, reason: 'sigue pendiente');
    await tocar(t, find.text('No existe, volver al cobro'));
    expect(find.text('Efectivo recibido'), findsOneWidget);
    prepararVenta(e);
    await tocar(t, boton('Cobrar'));
    expect(find.text('Factura creada'), findsOneWidget);
    expect(e.servidor.de(emitir), hasLength(2));
  });

  testWidgets('se vuelve al cobro sin datos del sistema: se recargan ahí mismo', (t) async {
    await abrir(t);
    await hastaElCobro(t);
    e.servidor
      ..fallar(emitir, const Corte(enviada: true))
      ..fallar('GET /facturacion/sistema_data', const Corte());
    await tocar(t, boton('Cobrar'));
    await tocar(t, find.text('No existe, volver al cobro'));
    await capturar(t, '05-cobro-sin-datos');
    expect(find.text('No se pudo cargar: datos del sistema.'), findsOneWidget);
    expect(find.text('Faltan los datos del sistema'), findsOneWidget);
    prepararVenta(e);
    await tocar(t, find.text('Reintentar'));
    expect(find.text('Faltan los datos del sistema'), findsNothing);
    await tocar(t, boton('Cobrar'));
    expect(find.text('Factura creada'), findsOneWidget);
  });

  testWidgets('sin conexión desde el principio: no salió nada y se puede repetir', (t) async {
    await abrir(t);
    await hastaElCobro(t);
    e.servidor.fallar(emitir, const Corte());
    await tocar(t, boton('Cobrar'));
    expect(find.text('No hay conexión. Inténtalo de nuevo.'), findsOneWidget);
    expect(find.text('Cobrar'), findsOneWidget);
  });

  testWidgets('la app se cierra mientras cobra: al volver pide comprobar', (t) async {
    await abrir(t);
    await hastaElCobro(t);
    e.servidor.esperar(emitir);
    await tocar(t, boton('Cobrar'));
    await capturar(t, '05-guardando');
    expect(find.text('Guardando…'), findsOneWidget);
    await t.binding.handlePopRoute();
    await asentar(t);
    expect(find.text('Guardando…'), findsOneWidget, reason: '«Atrás» no interrumpe el cobro');
    final guardada = e.almacen.datos[claveVenta]!;
    expect((jsonDecode(guardada) as Map)['enviada'], isTrue);
  });

  testWidgets('al abrir con una venta enviada sin respuesta', (t) async {
    e.almacen.datos[claveVenta] = jsonEncode({
      'usuario': 7, 'documento': 1, 'notas': '', 'enviada': true, 'cliente': null, //
      'pago': {'metodo': 1, 'recibido': null, 'mixto': <String, dynamic>{}, 'dias': 30},
      'lineas': [
        {
          'producto': producto(1, 'A', 'Café', 1.75, 1),
          'tipo': 'GRABADO', 'precio': 1.75, 'cantidad': 2, 'descuento': null, 'nota': '', //
        },
      ],
    });
    await abrir(t);
    expect(find.text('No recibimos respuesta'), findsOneWidget);
    expect(find.text(r'$3.50'), findsOneWidget);
    await tocar(t, find.text('Ya existe'));
    expect(find.text('Carrito vacío'), findsOneWidget);
    expect(e.almacen.datos[claveVenta], isNull);
  });

  testWidgets('cerrar sesión borra la venta', (t) async {
    await abrir(t);
    await llenar(t);
    expect(e.almacen.datos[claveVenta], isNotNull);
    await e.contenedor.read(sesionProvider.notifier).salir();
    await asentar(t);
    expect(e.almacen.datos[claveVenta], isNull);
  });

  testWidgets('la sesión vence a media venta: al volver a entrar sigue ahí', (t) async {
    await abrir(t);
    await llenar(t);
    e.servidor.fallar('GET /x', const Falla(401, 'Unauthorized'));
    await provocar(t, e, '/x');
    expect(find.text('Tu sesión venció. Inicia sesión de nuevo.'), findsOneWidget);
    e.servidor.responder('POST /auth/sign-in', {...usuarioPrueba, 'token': 'otro'});
    await escribir(t, 'Correo electrónico', 'andrea@cafe-ejemplo.test');
    await escribir(t, 'Contraseña', 'ejemplo123');
    await tocar(t, find.widgetWithText(InkWell, 'Iniciar sesión'));
    await tocar(t, find.text('Vender'));
    expect(find.text('3 ítems'), findsOneWidget);
  });

  testWidgets('la cuenta se bloquea a media venta: al desbloquearla sigue ahí', (t) async {
    await abrir(t);
    await llenar(t);
    e.servidor.fallar('GET /x', const Falla(402, 'Suspendida'));
    await provocar(t, e, '/x');
    expect(find.text('Cuenta bloqueada'), findsOneWidget);
    e.servidor.responder('GET /suscripcion/estado', {'estado': 'activo'});
    await tocar(t, find.text('Reintentar'));
    await tocar(t, find.text('Vender'));
    expect(find.text('3 ítems'), findsOneWidget);
  });

  testWidgets('la venta de otro usuario no se muestra', (t) async {
    e.almacen.datos[claveVenta] = jsonEncode({
      'usuario': 99, 'documento': 1, 'notas': '', 'enviada': true, 'cliente': null, 'lineas': <dynamic>[], //
      'pago': {'metodo': 1, 'mixto': <String, dynamic>{}, 'dias': 30},
    });
    await abrir(t);
    expect(find.text('Carrito vacío'), findsOneWidget);
  });

  testWidgets('salir con productos pide confirmar y descarta', (t) async {
    await abrir(t);
    await llenar(t);
    await t.binding.handlePopRoute();
    await asentar(t);
    await tocar(t, find.text('Seguir'));
    expect(find.text('3 ítems'), findsOneWidget);
    await tocar(t, find.byTooltip('Salir de la venta'));
    await tocar(t, find.text('Salir'));
    expect(find.text('Venta bruta hoy'), findsOneWidget);
    await tocar(t, find.text('Vender'));
    expect(find.text('Carrito vacío'), findsOneWidget);
  });

  testWidgets('selector: busca sin tildes, lee códigos y muestra sus estados', (t) async {
    await abrir(t);
    await tocar(t, find.text('Agregar ítem'));
    expect(find.text('Otros 1'), findsOneWidget, reason: 'categoría desconocida');
    expect(find.textContaining('Vacía'), findsNothing);
    await escribir(t, 'Buscar por nombre o código', 'cafe');
    expect(find.text('Café 250 ml'), findsOneWidget);
    await escribir(t, 'Buscar por nombre o código', 'chocolate');
    await capturar(t, '05-selector-sin-resultados');
    await tocar(t, find.text('Limpiar búsqueda'));
    for (var i = 0; i < 2; i++) {
      await escribir(t, 'Buscar por nombre o código', '7504');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await asentar(t);
    }
    await tocar(t, find.text('Agregar 1 ítem'));
    expect(find.text('COM-001 · 2 × \$5.60'), findsOneWidget);
  });

  testWidgets('selector con error y datos que no cargan', (t) async {
    e.servidor
      ..fallar('GET /facturacion/factura/catalogo-pos', const Corte())
      ..fallar('GET /facturacion/factura/obtener_metodos_pago', const Corte());
    await abrir(t);
    expect(find.text('No se pudo cargar: métodos de pago.'), findsOneWidget);
    await tocar(t, find.text('Agregar ítem'));
    await capturar(t, '05-selector-error');
    prepararVenta(e);
    await tocar(t, find.text('Reintentar').last);
    expect(find.text('Café 250 ml'), findsOneWidget);
  });

  testWidgets('quitar, escribir la cantidad y precio en cero', (t) async {
    await abrir(t);
    await llenar(t);
    await tocar(t, find.byTooltip('Quitar Jugo natural'));
    await tocar(t, find.text('Sí, quitar'));
    expect(find.text('2 ítems'), findsOneWidget);
    await tocar(t, find.text('2').first);
    await escribir(t, 'Cantidad', '48');
    await tocar(t, find.text('Listo'));
    expect(find.text('BEB-001 · 48 × \$1.75'), findsOneWidget);
    await tocar(t, find.text('Ajustar').first);
    await escribir(t, 'Precio unitario', '0');
    await tocar(t, find.text('Listo'));
    expect(find.text('Hay líneas con total 0'), findsOneWidget);
  });

  testWidgets('letra grande en un teléfono pequeño', (t) async {
    await abrir(t, escala: 1.6, tamano: const Size(360, 640));
    await tocar(t, find.text('Agregar ítem'));
    await tocar(t, find.byTooltip('Agregar Café 250 ml'));
    await tocar(t, find.text('Agregar 1 ítem'));
    await capturar(t, '05-letra-grande');
    await tocar(t, boton('Continuar'));
    await t.drag(find.byType(ListView).last, const Offset(0, -600));
    await asentar(t);
    await tocar(t, find.text('Continuar sin cliente'));
    await capturar(t, '05-letra-grande-cobro');
    expect(t.takeException(), isNull);
  });
}
