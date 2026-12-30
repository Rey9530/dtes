import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helixsys_erp/diseno/diseno.dart';

import '../../apoyo/apoyo.dart';
import '../../apoyo/datos_venta.dart';

void main() {
  const guardar = 'PUT /perfil';
  const clave = 'PUT /perfil/actualizar_clave';
  late Entorno e;
  late Map<String, dynamic> perfil;
  setUp(() {
    prepararVenta(e = Entorno());
    perfil = {
      ...usuarioPrueba,
      'dui': '00000000-0',
      'Sucursales': {'nombre': 'Casa Matriz'},
      'Roles': {'nombre': 'Facturación'},
    };
    e.servidor.respuestas['GET /perfil'] = (_) => perfil;
    e.servidor.respuestas[guardar] = (p) => perfil = {...perfil, ...(p.cuerpo as Map).cast<String, dynamic>()};
    e.servidor.responder(clave, {});
  });

  Future<void> abrir(WidgetTester t, {double escala = 1, Size tamano = const Size(412, 915)}) async {
    await abrirApp(t, e, escalaTexto: escala, tamano: tamano);
    await tocar(t, find.bySemanticsLabel('Mi perfil'));
  }

  Finder boton(String nombre) => find.widgetWithText(Boton, nombre);

  testWidgets('muestra quién es, su sucursal y su rol', (t) async {
    await abrir(t);
    await capturar(t, '13-perfil');
    expect(find.text('Andrea Molina'), findsOneWidget);
    expect(find.text('andrea@cafe-ejemplo.test'), findsOneWidget);
    expect(find.text('Casa Matriz · Facturación'), findsOneWidget);
  });

  testWidgets('abre la política de privacidad', (t) async {
    final enlaces = anotarEnlaces(t);
    await abrir(t);
    await tocar(t, find.text('Política de privacidad'));
    expect(enlaces, ['https://helixsys.dev/politicas/']);
  });

  testWidgets('cargando', (t) async {
    e.servidor.esperar('GET /perfil');
    await abrir(t);
    await capturar(t, '13-cargando');
    expect(find.bySemanticsLabel('Cargando'), findsOneWidget);
  });

  testWidgets('si no carga, permite reintentar y también salir', (t) async {
    e.servidor.fallar('GET /perfil', const Corte());
    await abrir(t);
    await capturar(t, '13-error');
    expect(find.text('No se pudo cargar tu perfil'), findsOneWidget);
    expect(boton('Cerrar sesión'), findsOneWidget);
    e.servidor.responder('GET /perfil', perfil);
    await tocar(t, find.text('Reintentar'));
    expect(find.text('Andrea Molina'), findsOneWidget);
  });

  group('información personal', () {
    Future<void> abrirDatos(WidgetTester t) async {
      await abrir(t);
      await tocar(t, find.text('Información personal'));
    }

    testWidgets('valida como el servidor', (t) async {
      await abrirDatos(t);
      await capturar(t, '13-datos');
      await escribir(t, 'Nombre', 'Ana');
      await escribir(t, 'DUI', '12');
      await tocar(t, boton('Actualizar'));
      await capturar(t, '13-datos-validacion');
      expect(find.text('Mínimo 4 caracteres'), findsNWidgets(2));
      expect(e.servidor.de(guardar), isEmpty);
      expect(t.widget<TextField>(campo('Usuario')).enabled, isFalse);
    });

    testWidgets('guarda y actualiza el nombre en toda la app y en el teléfono', (t) async {
      await abrirDatos(t);
      await escribir(t, 'Nombre', ' Beatriz ');
      await tocar(t, boton('Actualizar'));
      await capturar(t, '13-datos-guardado');
      expect(e.servidor.de(guardar).single.cuerpo, {'nombres': 'Beatriz', 'apellidos': 'Molina', 'dui': '00000000-0'});
      expect(find.text('Tus datos se actualizaron.'), findsOneWidget);
      expect(find.text('Beatriz Molina'), findsOneWidget);
      expect(find.text('BM'), findsWidgets);
      expect(jsonDecode(e.almacen.datos['sesion']!)['usuario']['nombres'], 'Beatriz');
    });

    testWidgets('un DUI vacío no se envía, porque el servidor lo rechaza', (t) async {
      await abrirDatos(t);
      await escribir(t, 'DUI', '');
      await tocar(t, boton('Actualizar'));
      expect(e.servidor.de(guardar).single.cuerpo, {'nombres': 'Andrea', 'apellidos': 'Molina'});
    });

    testWidgets('guardando y error', (t) async {
      e.servidor.esperar(guardar);
      await abrirDatos(t);
      await tocar(t, boton('Actualizar'));
      expect(find.text('Guardando…'), findsOneWidget);
      await tocar(t, find.byTooltip('Atrás'));
      expect(find.text('Guardando…'), findsOneWidget, reason: 'no se sale a medio guardar');
    });

    testWidgets('sin conexión conserva lo escrito', (t) async {
      e.servidor.fallar(guardar, const Corte());
      await abrirDatos(t);
      await escribir(t, 'Nombre', 'Beatriz');
      await tocar(t, boton('Actualizar'));
      await capturar(t, '13-datos-error');
      expect(find.text('No se pudieron guardar tus datos'), findsOneWidget);
      expect(find.text('Beatriz'), findsOneWidget);
    });
  });

  group('contraseña', () {
    Future<void> llenar(WidgetTester t, String actual, String nueva, String repetida) async {
      await abrir(t);
      await tocar(t, find.text('Actualizar contraseña'));
      await escribir(t, 'Contraseña actual *', actual);
      await escribir(t, 'Nueva contraseña *', nueva);
      await escribir(t, 'Confirmar contraseña *', repetida);
      await tocar(t, boton('Actualizar contraseña'));
    }

    testWidgets('valida antes de enviar', (t) async {
      await llenar(t, '', 'corta', 'otra');
      await capturar(t, '13-clave-validacion');
      expect(find.text('Ingresa tu contraseña actual'), findsOneWidget);
      expect(find.text('Mínimo 8 caracteres'), findsOneWidget);
      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
      expect(e.servidor.de(clave), isEmpty);
    });

    testWidgets('la actual es incorrecta: lo dice en su campo', (t) async {
      e.servidor.fallar(clave, const Falla(404, 'La clave actual es incorrecta'));
      await llenar(t, 'ejemplo123', 'ejemplo-2026', 'ejemplo-2026');
      await capturar(t, '13-clave-incorrecta');
      expect(find.text('La clave actual es incorrecta'), findsOneWidget);
      expect(find.byType(Aviso), findsNothing);
    });

    testWidgets('la cambia y la sesión sigue abierta', (t) async {
      await llenar(t, 'ejemplo123', 'ejemplo-2026', 'ejemplo-2026');
      await capturar(t, '13-clave-lista');
      expect(e.servidor.de(clave).single.cuerpo, {
        'clave_actual': 'ejemplo123',
        'clave_nueva': 'ejemplo-2026',
        'clave_confirmada': 'ejemplo-2026',
      });
      expect(find.text('Tu contraseña se actualizó.'), findsOneWidget);
      expect(find.text('Andrea Molina'), findsOneWidget);
    });

    testWidgets('corte sin respuesta: avisa que pudo cambiar', (t) async {
      e.servidor.fallar(clave, const Corte(enviada: true));
      await llenar(t, 'ejemplo123', 'ejemplo-2026', 'ejemplo-2026');
      expect(find.text('No recibimos respuesta'), findsOneWidget);
    });
  });

  group('cerrar sesión', () {
    testWidgets('sale al login y borra lo guardado', (t) async {
      await abrir(t);
      await tocar(t, boton('Cerrar sesión'));
      expect(find.text('Iniciar sesión'), findsWidgets);
      expect(e.almacen.datos, isEmpty);
    });

    testWidgets('con una venta a medias pregunta primero', (t) async {
      await abrirApp(t, e);
      await tocar(t, find.text('Vender'));
      await tocar(t, find.text('Agregar ítem'));
      await tocar(t, find.byTooltip(RegExp('^Agregar ')).first);
      await tocar(t, find.text('Agregar 1 ítem'));
      final venta = e.almacen.datos['venta']!;
      // Como si Android hubiera cerrado la app con la venta abierta.
      await t.pumpWidget(const SizedBox());
      final sesion = e.almacen.datos['sesion']!;
      prepararVenta(e = Entorno());
      e.servidor.respuestas['GET /perfil'] = (_) => perfil;
      e.almacen.datos.addAll({'venta': venta, 'sesion': sesion});
      await abrir(t);
      await tocar(t, boton('Cerrar sesión'));
      await capturar(t, '13-cerrar');
      expect(find.text('Tienes una venta sin terminar. Si cierras sesión, se borrará.'), findsOneWidget);
      await tocar(t, find.text('Cancelar'));
      expect(e.almacen.datos['venta'], isNotNull);
      await tocar(t, boton('Cerrar sesión'));
      await tocar(t, boton('Cerrar sesión').last);
      expect(e.almacen.datos, isEmpty);
    });
  });

  testWidgets('letra grande en pantalla pequeña', (t) async {
    await abrir(t, escala: 2, tamano: const Size(320, 640));
    await capturar(t, '13-grande');
    await tocar(t, find.text('Actualizar contraseña'));
    expect(t.takeException(), isNull);
  });
}
