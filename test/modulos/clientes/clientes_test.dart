import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helixsys_erp/diseno/diseno.dart';

import '../../apoyo/apoyo.dart';
import '../../apoyo/datos.dart';
import '../../apoyo/datos_clientes.dart';

void main() {
  const listar = 'GET /facturacion/cliente';
  late Entorno e;
  setUp(() {
    prepararServidor(e = Entorno());
    prepararClientes(e);
  });

  Future<void> abrir(WidgetTester t, {double escala = 1, Size tamano = const Size(412, 915)}) async {
    await abrirApp(t, e, escalaTexto: escala, tamano: tamano);
    await tocar(t, find.text('Clientes').last);
  }

  Finder boton(String nombre) => find.widgetWithText(Boton, nombre);
  Future<void> elegir(WidgetTester t, String etiqueta, String opcion) async {
    await tocar(t, find.bySemanticsLabel(etiqueta));
    await tocar(t, find.text(opcion).last);
  }

  group('lista', () {
    testWidgets('muestra los clientes y busca desde 4 caracteres', (t) async {
      await abrir(t);
      await capturar(t, '06-lista');
      expect(find.text('4 clientes'), findsOneWidget);
      expect(find.text('compras@elroble.test · 2222-0000'), findsOneWidget);

      await escribir(t, 'Buscar', 'ana');
      await asentar(t);
      expect(find.text('Escribe al menos 4 caracteres para buscar.'), findsOneWidget);
      expect(e.servidor.de(listar), hasLength(1), reason: 'el servidor ignoraría la búsqueda');

      e.servidor.responder(listar, listaClientes([]));
      await escribir(t, 'Buscar', 'nadie');
      await asentar(t);
      await capturar(t, '06-sin-resultados');
      expect(e.servidor.de(listar).last.consulta['query'], 'nadie');
      expect(find.text('No se encontraron clientes'), findsOneWidget);
    });

    testWidgets('pide la página siguiente al bajar', (t) async {
      Map<String, dynamic> pagina(int desde) =>
          listaClientes([for (var i = 0; i < 20; i++) filaCliente(desde - i, 'Cliente ${desde - i}')], total: 40);
      e.servidor.respuestas[listar] = (p) => pagina(p.consulta['pagina'] == 1 ? 100 : 80);
      await abrir(t);
      await t.drag(find.byType(CustomScrollView).hitTestable(), const Offset(0, -1500));
      await asentar(t);
      expect(e.servidor.de(listar).map((p) => p.consulta['pagina']), [1, 2]);
      await t.drag(find.byType(CustomScrollView).hitTestable(), const Offset(0, -3000));
      await asentar(t);
      expect(find.text('Cliente 61'), findsOneWidget);
    });

    testWidgets('cargando', (t) async {
      e.servidor.esperar(listar);
      await abrir(t);
      await capturar(t, '06-cargando');
      expect(find.byType(EsqueletoLista), findsWidgets);
    });

    testWidgets('error y reintento', (t) async {
      e.servidor.fallar(listar, const Corte());
      await abrir(t);
      await capturar(t, '06-error');
      expect(find.text('No se pudieron cargar los clientes'), findsOneWidget);
      e.servidor.responder(listar, listaClientes(clientes));
      await tocar(t, find.text('Reintentar').hitTestable());
      expect(find.text('Ana Lucía Portillo'), findsOneWidget);
    });
  });

  group('detalle', () {
    Future<void> abrirCliente(WidgetTester t, String nombre) async {
      await abrir(t);
      await tocar(t, find.text(nombre));
    }

    testWidgets('ficha, saldo e historial', (t) async {
      await abrirCliente(t, 'Distribuidora El Roble');
      await capturar(t, '06-detalle');
      expect(find.text('NIT 0000-000000-000-0'), findsOneWidget);
      expect(find.text('Venta al por mayor de alimentos'), findsOneWidget);
      expect(find.text(r'$365.00'), findsOneWidget);
      expect(find.text(r'$622.50'), findsOneWidget, reason: 'total acumulado');
      expect(find.text('28/12/2026 · Vence 10/01/2027'), findsOneWidget);
      expect(find.text('Anulada'), findsOneWidget);
      expect(find.text('Pagado'), findsOneWidget);
    });

    testWidgets('estado de cuenta: falla y después se comparte', (t) async {
      const pdf = 'POST /facturacion/cxc/estado-cuenta-pdf';
      e.servidor.fallar(pdf, const Corte());
      await abrirCliente(t, 'Distribuidora El Roble');
      await tocar(t, boton('Estado de cuenta'));
      await capturar(t, '06-estado-cuenta-error');
      expect(find.text('No se pudo generar el estado de cuenta.'), findsOneWidget);
      e.servidor.responder(pdf, 'JVBERi0=');
      await tocar(t, boton('Estado de cuenta'));
      expect(e.servidor.de(pdf).last.cuerpo, {'id_cliente': 12});
      expect(e.archivos.acciones.last, startsWith('compartir estado-cuenta-distribuidora-el-roble-'));
      expect(find.text('No se pudo generar el estado de cuenta.'), findsNothing);
    });

    testWidgets('sin documentos', (t) async {
      await abrirCliente(t, 'Ana Lucía Portillo');
      await capturar(t, '06-detalle-vacio');
      expect(find.text('No hay documentos'), findsOneWidget);
      expect(find.text('DUI 00000000-0'), findsOneWidget);
    });

    testWidgets('fallan los documentos y el saldo', (t) async {
      e.servidor
        ..fallar('GET /facturacion/cliente/facturas/12', const Corte())
        ..fallar('GET /facturacion/cxc/estado-cuenta/12', const Corte());
      await abrirCliente(t, 'Distribuidora El Roble');
      await capturar(t, '06-detalle-error');
      expect(find.text('No se pudieron cargar los documentos'), findsOneWidget);
      e.servidor.responder('GET /facturacion/cliente/facturas/12', {
        'cliente': {...roble, 'Facturas': historial},
      });
      await tocar(t, find.text('Reintentar').hitTestable());
      expect(find.text('—'), findsOneWidget, reason: 'el saldo sigue sin conocerse');
    });
  });

  group('formulario', () {
    const crear = 'POST /facturacion/cliente';
    const actualizar = 'PUT /facturacion/cliente/12';

    testWidgets('crear pasando por los cinco pasos', (t) async {
      e.servidor.responder(crear, {'id_cliente': 13});
      await abrir(t);
      await tocar(t, find.text('Nuevo cliente'));
      await capturar(t, '07-1');
      await tocar(t, boton('Continuar'));
      await capturar(t, '07-1-validacion');
      expect(find.text('Por favor ingrese un nombre válido.'), findsOneWidget);
      await escribir(t, 'Nombre o razón social *', 'Hotel Brisas');
      await elegir(t, 'Tipo de documento', 'DUI');
      await escribir(t, 'No. de documento', '00000000-0');
      await tocar(t, boton('Continuar'));

      await escribir(t, 'Correo', 'hotel@');
      await escribir(t, 'Correos extras (notificaciones adicionales)', 'a@b.test;malo');
      await tocar(t, boton('Continuar'));
      await capturar(t, '07-2-validacion');
      expect(find.text('Por favor ingrese un correo válido.'), findsOneWidget);
      await escribir(t, 'Correo', 'hotel@brisas.test');
      await escribir(t, 'Correos extras (notificaciones adicionales)', 'a@b.test; c@d.test');
      await t.pump();
      await capturar(t, '07-2');
      await tocar(t, boton('Continuar'));

      await tocar(t, find.bySemanticsLabel('Giro o actividad económica'));
      await capturar(t, '07-actividad');
      await escribir(t, 'Buscar actividad', 'panaderia');
      expect(find.text('Venta al por mayor de alimentos'), findsNothing);
      await tocar(t, find.text('Elaboración de productos de panadería'));
      await tocar(t, find.text('Sí'));
      await capturar(t, '07-3');
      await tocar(t, boton('Continuar'));

      await elegir(t, 'Distrito', 'ILOPANGO');
      await capturar(t, '07-4');
      expect(find.text('San Salvador Este'), findsOneWidget);
      await tocar(t, boton('Continuar'));

      await capturar(t, '07-5');
      await tocar(t, find.text('Sí'));
      await escribir(t, 'Días de crédito *', '0');
      await tocar(t, boton('Guardar cliente'));
      await capturar(t, '07-5-validacion');
      expect(e.servidor.de(crear), isEmpty);
      await escribir(t, 'Días de crédito *', '20');
      await tocar(t, boton('Guardar cliente'));
      await capturar(t, '06-guardado');
      expect(find.text('Cliente guardado'), findsOneWidget);
      expect(e.servidor.de(listar), hasLength(2), reason: 'la lista se actualiza');
      final cuerpo = e.servidor.de(crear).single.cuerpo as Map;
      const esperado = {
        'nombre': 'Hotel Brisas',
        'razon_social': null,
        'nota': '',
        'id_tipo_documento': 2,
        'dui': '00000000-0',
        'id_actividad_economica': 6, //
        'retencion_1': 1, 'id_pais': 57, 'id_distrito': 220, 'id_municipio': 22, 'credito': 1, 'dias_credito': 20,
      };
      expect({for (final c in esperado.keys) c: cuerpo[c]}, esperado);
    });

    testWidgets('editar conserva lo que la app no muestra', (t) async {
      e.servidor.responder(actualizar, roble);
      await abrir(t);
      await tocar(t, find.text('Distribuidora El Roble'));
      await tocar(t, find.text('Editar'));
      await capturar(t, '07-editar');
      await escribir(t, 'Nombre comercial', 'El Roble 2');
      await tocar(t, boton('Guardar'));
      final cuerpo = e.servidor.de(actualizar).single.cuerpo as Map;
      expect(cuerpo, {
        for (final c in const [
          'nombre', 'dui', 'nit', 'giro', 'tipo_precio', 'registro_nrc', 'correo', 'correos_extras', 'telefono', //
          'contacto', 'responsable_receptor', 'documento_responsable', 'direccion', 'nota', 'id_tipo_documento',
          'id_actividad_economica', 'id_tipo_cliente', 'id_pais', 'id_municipio', 'id_distrito', 'credito',
          'dias_credito',
        ])
          c: roble[c],
        'razon_social': 'El Roble 2',
        'retencion_1': 1,
        'monto_maximo_credito': 2500,
      });
      expect(find.text('Historial de documentos'), findsOneWidget, reason: 'vuelve a la ficha');
    });

    testWidgets('cambiar de departamento vacía municipio y distrito', (t) async {
      e.servidor.responder(actualizar, roble);
      await abrir(t);
      await tocar(t, find.text('Distribuidora El Roble'));
      await tocar(t, find.text('Editar'));
      for (var i = 0; i < 3; i++) {
        await tocar(t, boton('Continuar'));
      }
      await elegir(t, 'Municipio', 'San Salvador Este');
      expect(find.text('SAN SALVADOR'), findsNothing, reason: 'el distrito era de otro municipio');
      await elegir(t, 'Departamento', 'Santa Ana');
      expect(find.text('San Salvador Este'), findsNothing);
      await elegir(t, 'Municipio', 'Santa Ana Centro');
      await tocar(t, boton('Guardar'));
      final cuerpo = e.servidor.de(actualizar).single.cuerpo as Map;
      expect([cuerpo['id_municipio'], cuerpo['id_distrito']], [3, 0]);
    });

    testWidgets('error del servidor: conserva lo escrito', (t) async {
      e.servidor.fallar(crear, const Falla(400, 'Ya existe un cliente con ese documento.'));
      await abrir(t);
      await tocar(t, find.text('Nuevo cliente'));
      await escribir(t, 'Nombre o razón social *', 'Repetido');
      await tocar(t, boton('Guardar'));
      await capturar(t, '07-error');
      expect(find.text('Ya existe un cliente con ese documento.'), findsOneWidget);
      expect(find.text('Repetido'), findsWidgets);
    });

    testWidgets('letra grande en pantalla pequeña', (t) async {
      await abrir(t, escala: 2, tamano: const Size(320, 640));
      await tocar(t, find.text('Distribuidora El Roble'));
      await capturar(t, '06-grande');
      await tocar(t, find.text('Editar'));
      for (var i = 0; i < 4; i++) {
        await tocar(t, boton('Continuar'));
      }
      await capturar(t, '07-grande');
      expect(t.takeException(), isNull);
    });
  });
}
