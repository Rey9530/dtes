import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../apoyo/apoyo.dart';

void main() {
  late Entorno e;
  setUp(() => e = Entorno(conSesion: false));

  group('Iniciar sesión', () {
    testWidgets('valida antes de enviar', (t) async {
      await abrirApp(t, e);
      await capturar(t, '01-login');
      await escribir(t, 'Correo electrónico', 'andrea.molina@');
      await tocar(t, find.widgetWithText(InkWell, 'Iniciar sesión'));
      expect(find.text('El correo debe ser válido'), findsOneWidget);
      expect(find.text('La contraseña es requerida'), findsOneWidget);
      expect(e.servidor.recibidas, isEmpty);
      await capturar(t, '01-login-validacion');
    });

    Future<void> enviar(WidgetTester t) async {
      await escribir(t, 'Correo electrónico', 'andrea@cafe-ejemplo.test');
      await escribir(t, 'Contraseña', 'ejemplo123');
      await tocar(t, find.widgetWithText(InkWell, 'Iniciar sesión'));
    }

    testWidgets('credenciales incorrectas, luego entra', (t) async {
      await abrirApp(t, e);
      e.servidor.fallar('POST /auth/sign-in', const Falla(404, 'El email o clave no existe'));
      await enviar(t);
      expect(find.text('El usuario o clave son incorrectos'), findsOneWidget);
      await capturar(t, '01-login-error');

      e.servidor.responder('POST /auth/sign-in', {...usuarioPrueba, 'token': 'x'});
      await enviar(t);
      expect(find.text('Iniciar sesión'), findsNothing);
    });

    testWidgets('los campos y el botón tienen identificador para Maestro', (t) async {
      await abrirApp(t, e);
      for (final id in ['login_correo', 'login_clave', 'login_entrar']) {
        expect(find.bySemanticsIdentifier(id), findsOneWidget, reason: id);
      }
    });

    testWidgets('verificando', (t) async {
      await abrirApp(t, e);
      e.servidor.esperar('POST /auth/sign-in');
      await enviar(t);
      expect(find.text('Verificando…'), findsOneWidget);
      await capturar(t, '01-login-verificando');
    });
  });

  group('Recuperar contraseña', () {
    Future<void> abrir(WidgetTester t) async {
      await abrirApp(t, e);
      await escribir(t, 'Correo electrónico', 'andrea@cafe-ejemplo.test');
      await tocar(t, find.text('¿Olvidaste tu contraseña?'));
    }

    Future<void> codigo(WidgetTester t, String v) async {
      await escribir(t, 'Código de 6 dígitos', v);
      await tocar(t, find.text('Continuar'));
    }

    testWidgets('recorrido completo', (t) async {
      e.servidor
        ..responder('POST /auth/recuperar-clave', {'mensaje': ''})
        ..fallar(
          'POST /auth/verificar-codigo',
          const Falla(400, 'El código no es correcto o ya venció. Revísalo o solicita uno nuevo.'),
        )
        ..responder('POST /auth/restablecer-clave', {'mensaje': ''});
      await abrir(t);
      await capturar(t, '12-clave');
      await tocar(t, find.text('Enviar código'));
      expect(find.textContaining('Reenviar código en'), findsOneWidget);
      await capturar(t, '12-clave-codigo-vacio');

      await codigo(t, '482911');
      expect(find.textContaining('El código no es correcto'), findsOneWidget);
      await capturar(t, '12-clave-codigo-error');

      e.servidor.responder('POST /auth/verificar-codigo', {'permiso': 'abc'});
      await codigo(t, '482913');
      await escribir(t, 'Contraseña nueva', 'corta');
      await escribir(t, 'Repetir contraseña', 'otra');
      await tocar(t, find.text('Guardar contraseña'));
      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
      await capturar(t, '12-clave-nueva-validacion');

      await escribir(t, 'Contraseña nueva', 'ejemplo-2026');
      await escribir(t, 'Repetir contraseña', 'ejemplo-2026');
      await tocar(t, find.text('Guardar contraseña'));
      expect(e.servidor.recibidas.last.cuerpo, {'permiso': 'abc', 'clave_nueva': 'ejemplo-2026'});
      await capturar(t, '12-clave-lista');

      await tocar(t, find.text('Iniciar sesión'));
      expect(find.text('andrea@cafe-ejemplo.test'), findsOneWidget, reason: 'conserva el correo');
    });

    testWidgets('permiso vencido: vuelve al primer paso', (t) async {
      e.servidor
        ..responder('POST /auth/recuperar-clave', {})
        ..responder('POST /auth/verificar-codigo', {'permiso': 'abc'})
        ..fallar(
          'POST /auth/restablecer-clave',
          const Falla(400, 'El tiempo para cambiar la contraseña terminó. Solicita un código nuevo.'),
        );
      await abrir(t);
      await tocar(t, find.text('Enviar código'));
      await codigo(t, '482913');
      await escribir(t, 'Contraseña nueva', 'ejemplo-2026');
      await escribir(t, 'Repetir contraseña', 'ejemplo-2026');
      await tocar(t, find.text('Guardar contraseña'));
      expect(find.text('Recupera tu contraseña'), findsOneWidget);
      expect(find.textContaining('terminó'), findsOneWidget);
      await capturar(t, '12-clave-tiempo');
    });

    testWidgets('al volver, el login toma el correo nuevo y olvida el error anterior', (t) async {
      e.servidor.fallar('POST /auth/sign-in', const Falla(404, 'x'));
      await abrirApp(t, e);
      await escribir(t, 'Correo electrónico', 'otra@cafe-ejemplo.test');
      await escribir(t, 'Contraseña', 'mala');
      await tocar(t, find.widgetWithText(InkWell, 'Iniciar sesión'));
      await tocar(t, find.text('¿Olvidaste tu contraseña?'));
      await escribir(t, 'Correo electrónico', 'andrea@cafe-ejemplo.test');
      await tocar(t, find.byTooltip('Atrás'));
      expect(find.text('andrea@cafe-ejemplo.test'), findsOneWidget);
      expect(find.text('El usuario o clave son incorrectos'), findsNothing);
      expect(find.text('Tu contraseña'), findsOneWidget, reason: 'la contraseña queda vacía');
    });

    testWidgets('sin conexión', (t) async {
      e.servidor.fallar('POST /auth/recuperar-clave', const Corte());
      await abrir(t);
      await tocar(t, find.text('Enviar código'));
      expect(find.text('No hay conexión. Inténtalo de nuevo.'), findsOneWidget);
    });
  });

  testWidgets('Cuenta bloqueada', (t) async {
    e = Entorno();
    await abrirApp(t, e);
    e.servidor
      ..fallar('GET /x', const Falla(402, 'Suspendida'))
      ..fallar('GET /suscripcion/estado', const Corte());
    await provocar(t, e, '/x');
    expect(find.text('Cuenta bloqueada'), findsOneWidget);
    await capturar(t, '14-bloqueada');

    await tocar(t, find.text('Reintentar'));
    expect(find.text('No pudimos consultar tu cuenta'), findsOneWidget);
    await capturar(t, '14-bloqueada-sin-conexion');

    await tocar(t, find.text('Cerrar sesión'));
    expect(find.text('Ingresa tus credenciales para continuar.'), findsOneWidget);
  });

  testWidgets('la política de privacidad se abre sin iniciar sesión', (t) async {
    final enlaces = anotarEnlaces(t);
    await abrirApp(t, e);
    await tocar(t, find.text('Política de privacidad'));
    expect(enlaces, ['https://helixsys.dev/politicas/']);
  });

  testWidgets('avisa si el teléfono no puede abrir la política', (t) async {
    anotarEnlaces(t, abre: false);
    await abrirApp(t, e);
    await tocar(t, find.text('Política de privacidad'));
    expect(find.text('No hay una aplicación para abrir este enlace.'), findsOneWidget);
  });

  testWidgets('letra grande en un teléfono pequeño', (t) async {
    await abrirApp(t, e, escalaTexto: 2, tamano: const Size(320, 568));
    await capturar(t, '01-login-letra-grande');
    expect(t.takeException(), isNull);
  });
}
