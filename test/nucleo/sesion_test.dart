import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:helixsys_erp/nucleo/api.dart';
import 'package:helixsys_erp/nucleo/errores.dart';
import 'package:helixsys_erp/nucleo/sesion.dart';

import '../apoyo/apoyo.dart';

void main() {
  late Entorno entorno;
  Sesion sesion() => entorno.contenedor.read(sesionProvider);
  ControlSesion control() => entorno.contenedor.read(sesionProvider.notifier);
  Api api() => entorno.contenedor.read(apiProvider);

  Future<void> iniciar(Entorno e) async {
    entorno = e;
    addTearDown(e.contenedor.dispose);
    sesion();
    await pumpEventQueue();
  }

  void guardarSesion(Entorno e, {required Duration antiguedad}) => e.almacen.datos['sesion'] = jsonEncode({
    'token': 'viejo',
    'renovada': DateTime.now().subtract(antiguedad).toIso8601String(),
    'usuario': usuarioPrueba,
  });

  test('sin nada guardado pide entrar', () async {
    await iniciar(Entorno(conSesion: false));
    expect(sesion().fase, FaseSesion.cerrada);
    expect(sesion().vencida, isFalse);
  });

  test('entrar guarda el token y pide la sesión larga de la app', () async {
    await iniciar(Entorno(conSesion: false));
    entorno.servidor.responder('POST /auth/sign-in', {...usuarioPrueba, 'token': 'nuevo', 'dui': '00000000-0'});
    await control().entrar('andrea@cafe-ejemplo.test', 'clave');

    expect(sesion().fase, FaseSesion.abierta);
    expect(sesion().usuario!.iniciales, 'AM');
    expect(entorno.servidor.recibidas.single.cuerpo, {
      'usuario': 'andrea@cafe-ejemplo.test',
      'password': 'clave',
      'origen': 'app',
    });
    final guardado = entorno.almacen.datos['sesion']!;
    expect(guardado, contains('nuevo'));
    expect(guardado, isNot(contains('00000000-0')), reason: 'solo se guarda lo necesario');
    expect(guardado, isNot(contains('clave"')));
  });

  test('recupera la sesión guardada sin usar la red', () async {
    await iniciar(Entorno());
    expect(sesion().fase, FaseSesion.abierta);
    expect(entorno.servidor.recibidas, isEmpty);
  });

  test('datos guardados dañados: vuelve a pedir el ingreso', () async {
    final e = Entorno()..almacen.datos['sesion'] = '{mal';
    await iniciar(e);
    expect(sesion().fase, FaseSesion.cerrada);
  });

  test('renueva el token después de un día', () async {
    final e = Entorno(conSesion: false);
    guardarSesion(e, antiguedad: const Duration(days: 2));
    e.servidor.responder('POST /auth/sign-in-with-token', {...usuarioPrueba, 'token': 'nuevo'});
    await iniciar(e);
    expect(api().token, 'nuevo');
    expect(e.almacen.datos['sesion'], contains('nuevo'));

    await control().renovarSiHaceFalta();
    expect(e.servidor.recibidas, hasLength(1), reason: 'solo una vez al día');
  });

  test('sin conexión al renovar, la sesión sigue abierta', () async {
    final e = Entorno(conSesion: false);
    guardarSesion(e, antiguedad: const Duration(days: 2));
    e.servidor.fallar('POST /auth/sign-in-with-token', const Corte());
    await iniciar(e);
    expect(sesion().fase, FaseSesion.abierta);
    expect(api().token, 'viejo');
  });

  test('401: cierra la sesión y borra el token', () async {
    await iniciar(Entorno());
    entorno.servidor.fallar('GET /perfil', const Falla(401, 'Unauthorized'));
    await expectLater(api().get('/perfil'), throwsA(isA<ErrorApi>()));
    await pumpEventQueue();
    expect(sesion().fase, FaseSesion.cerrada);
    expect(sesion().vencida, isTrue);
    expect(entorno.almacen.datos, isEmpty);
  });

  test('un 401 atrasado de otra sesión no cierra la actual', () async {
    await iniciar(Entorno());
    entorno.servidor.respuestas['GET /perfil'] = (_) {
      api().token = 'otra-sesion';
      throw const Falla(401, 'Unauthorized');
    };
    await expectLater(api().get('/perfil'), throwsA(isA<ErrorApi>()));
    expect(sesion().fase, FaseSesion.abierta);
  });

  test('402: bloquea la cuenta y se abre al regularizarse', () async {
    await iniciar(Entorno());
    entorno.servidor.fallar('GET /perfil', const Falla(402, 'Suspendida'));
    await expectLater(api().get('/perfil'), throwsA(isA<ErrorApi>()));
    expect(sesion().fase, FaseSesion.bloqueada);

    entorno.servidor.responder('GET /suscripcion/estado', {'estado': 'bloqueado'});
    expect(await control().consultarCuenta(), isFalse);
    expect(sesion().fase, FaseSesion.bloqueada);

    entorno.servidor.responder('GET /suscripcion/estado', {'estado': 'al_dia'});
    expect(await control().consultarCuenta(), isTrue);
    expect(sesion().fase, FaseSesion.abierta);
  });

  group('errores de la API', () {
    Future<ErrorApi> error(Exception falla) async {
      await iniciar(Entorno());
      entorno.servidor.fallar('GET /x', falla);
      return api().get('/x').then((_) => throw StateError('debía fallar'), onError: (Object e) => e as ErrorApi);
    }

    test('mensaje en texto y en lista', () async {
      expect((await error(const Falla(400, 'Uno'))).mensaje, 'Uno');
      expect((await error(const Falla(400, ['Uno', 'Dos']))).mensaje, 'Uno\nDos');
    });

    test('los mensajes técnicos no se muestran', () async {
      expect((await error(const Falla(500, 'Internal server error'))).mensaje, ErrorApi.delServidor);
    });

    test('distingue lo que no salió de lo que pudo procesarse', () async {
      expect((await error(const Corte())).dudoso, isFalse);
      expect((await error(const Corte(enviada: true))).dudoso, isTrue);
      expect((await error(const Falla(504, 'x'))).dudoso, isTrue);
      expect((await error(const Falla(400, 'x'))).dudoso, isFalse);
    });
  });
}
