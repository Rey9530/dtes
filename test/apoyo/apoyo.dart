import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helixsys_erp/app.dart';
import 'package:helixsys_erp/nucleo/api.dart';
import 'package:helixsys_erp/nucleo/archivos.dart';
import 'package:helixsys_erp/nucleo/sesion.dart';

/// Una petición que llegó al servidor falso.
class Peticion {
  Peticion(this.metodo, this.ruta, this.consulta, this.cuerpo, this.token);
  final String metodo;
  final String ruta;
  final Map<String, dynamic> consulta;
  final dynamic cuerpo;
  final String? token;
}

/// Falla HTTP: `throw const Falla(404, 'No existe')`.
class Falla implements Exception {
  const Falla(this.codigo, this.mensaje);
  final int codigo;
  final Object mensaje;
}

/// Corte de red. `enviada` indica que el servidor alcanzó a recibir la petición.
class Corte implements Exception {
  const Corte({this.enviada = false});
  final bool enviada;
}

/// Sustituye la red. Las respuestas se registran por `'METODO /ruta'` y van dentro de `data`.
class ServidorFalso implements HttpClientAdapter {
  final Map<String, FutureOr<dynamic> Function(Peticion)> respuestas = {};
  final List<Peticion> recibidas = [];

  void responder(String clave, dynamic datos) => respuestas[clave] = (_) => datos;
  void fallar(String clave, Exception falla) => respuestas[clave] = (_) => throw falla;

  /// Deja la petición sin responder, para ver el estado de carga.
  void esperar(String clave) => respuestas[clave] = (_) => Completer<dynamic>().future;

  Iterable<Peticion> de(String clave) => recibidas.where((p) => '${p.metodo} ${p.ruta}' == clave);

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? _, Future<void>? _) async {
    final autorizacion = o.headers['Authorization'] as String?;
    final p = Peticion(o.method, o.path, o.queryParameters, o.data, autorizacion?.replaceFirst('Bearer ', ''));
    recibidas.add(p);
    final respuesta = respuestas['${p.metodo} ${p.ruta}'];
    if (respuesta == null) return _json(501, {'message': 'Sin respuesta preparada: ${p.metodo} ${p.ruta}'});
    try {
      return _json(200, {'data': await respuesta(p), 'status': true, 'msg': 'Success'});
    } on Falla catch (f) {
      return _json(f.codigo, {'message': f.mensaje, 'statusCode': f.codigo});
    } on Corte catch (c) {
      throw DioException(
        requestOptions: o,
        type: c.enviada ? DioExceptionType.receiveTimeout : DioExceptionType.connectionError,
        error: c.enviada ? null : const SocketException('', osError: OSError('', 111)),
      );
    }
  }

  ResponseBody _json(int codigo, Object cuerpo) => ResponseBody.fromString(
    jsonEncode(cuerpo),
    codigo,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
    },
  );

  @override
  void close({bool force = false}) {}
}

class AlmacenMemoria implements Almacen {
  final Map<String, String> datos = {};

  @override
  Future<String?> leer(String clave) async => datos[clave];

  @override
  Future<void> guardar(String clave, String? valor) async => valor == null ? datos.remove(clave) : datos[clave] = valor;
}

/// Anota lo que se habría compartido o impreso.
class ArchivosFalsos implements Archivos {
  final List<String> acciones = [];

  @override
  Future<void> compartir(Uint8List bytes, String nombre) async => acciones.add('compartir $nombre');

  @override
  Future<void> imprimir(Uint8List bytes, String nombre) async => acciones.add('imprimir $nombre');

  @override
  Future<void> limpiar() async => acciones.add('limpiar');

  Uint8List? logo;

  @override
  Future<Uint8List?> leerLogo() async => logo;

  @override
  Future<void> guardarLogo(Uint8List? bytes) async => logo = bytes;
}

const usuarioPrueba = {
  'id': 7,
  'usuario': 'andrea@cafe-ejemplo.test',
  'nombres': 'Andrea',
  'apellidos': 'Molina',
  'nombre_sistema': 'Café Ejemplo',
};

/// Todo lo que necesita una prueba: red falsa, almacén en memoria y contenedor de Riverpod.
class Entorno {
  Entorno({bool conSesion = true}) {
    if (conSesion) {
      almacen.datos['sesion'] = jsonEncode({
        'token': 'token-prueba',
        'renovada': DateTime.now().toIso8601String(),
        'usuario': usuarioPrueba,
      });
    }
  }

  final servidor = ServidorFalso();
  final almacen = AlmacenMemoria();
  final archivos = ArchivosFalsos();

  late final contenedor = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      apiProvider.overrideWithValue(Api(dio: Dio()..httpClientAdapter = servidor)),
      almacenProvider.overrideWithValue(almacen),
      archivosProvider.overrideWithValue(archivos),
    ],
  );
}

bool _fuentesListas = false;

/// Abre la app completa en una pantalla de 412 × 915, como los lienzos del diseño.
Future<void> abrirApp(
  WidgetTester tester,
  Entorno entorno, {
  double escalaTexto = 1,
  Size tamano = const Size(412, 915),
}) async {
  if (!_fuentesListas) {
    // Leer archivos necesita el reloj real, no el simulado de las pruebas.
    await tester.runAsync(() async {
      for (final (familia, archivos) in const [
        ('Inter', ['Inter-400', 'Inter-500', 'Inter-600']),
        ('Sora', ['Sora-600']),
      ]) {
        final cargador = FontLoader(familia);
        for (final a in archivos) {
          cargador.addFont(rootBundle.load('assets/fuentes/$a.ttf'));
        }
        await cargador.load();
      }
    });
    _fuentesListas = true;
  }
  await tester.runAsync(() async {
    for (final logo in const ['helixsys-logo-claro', 'helixsys-isotipo']) {
      final lista = Completer<void>();
      AssetImage('assets/marca/$logo.png')
          .resolve(ImageConfiguration(bundle: rootBundle, devicePixelRatio: 1))
          .addListener(ImageStreamListener((_, _) => lista.isCompleted ? null : lista.complete()));
      await lista.future;
    }
  });
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = tamano
    ..padding = const FakeViewPadding(top: 28)
    ..viewPadding = const FakeViewPadding(top: 28);
  tester.platformDispatcher.textScaleFactorTestValue = escalaTexto;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  addTearDown(entorno.contenedor.dispose);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _claveCaptura,
      child: UncontrolledProviderScope(container: entorno.contenedor, child: const App()),
    ),
  );
  await asentar(tester);
}

/// Deja pasar respuestas y animaciones. No usa `pumpAndSettle` porque los giradores no terminan nunca.
Future<void> asentar(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tocar(WidgetTester tester, Finder donde) async {
  await tester.ensureVisible(donde);
  await tester.pump();
  await tester.tap(donde);
  await asentar(tester);
}

/// Escribe en el campo que tiene esa etiqueta.
Future<void> escribir(WidgetTester tester, String etiqueta, String valor) async {
  await tester.enterText(campo(etiqueta), valor);
  await tester.pump();
}

Finder campo(String etiqueta) => find.descendant(
  of: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == etiqueta),
  matching: find.byType(TextField),
);

final _claveCaptura = GlobalKey();

/// Un logo de prueba en PNG, de ese tamaño.
Future<Uint8List> logoPrueba(WidgetTester tester, int ancho, int alto) async {
  final bytes = await tester.runAsync(() async {
    final grabadora = ui.PictureRecorder();
    final area = Rect.fromLTWH(0, 0, ancho.toDouble(), alto.toDouble());
    Canvas(grabadora)
      ..drawRect(area, Paint()..color = const Color(0xFF7A1F3D))
      ..drawOval(area.deflate(alto / 6), Paint()..color = const Color(0xFFF7B84B));
    final imagen = await grabadora.endRecording().toImage(ancho, alto);
    return imagen.toByteData(format: ui.ImageByteFormat.png);
  });
  return bytes!.buffer.asUint8List();
}

/// Decodificar imágenes necesita el reloj real.
Future<void> esperarImagenes(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump();
  }
}

/// Guarda la pantalla en la carpeta `CAPTURAS`; sin esa variable no hace nada.
/// `CAPTURAS=/ruta flutter test` sirve para comparar con `docs-app-movil/diseno/vistas`.
Future<void> capturar(WidgetTester tester, String nombre, {double escala = 1}) async {
  final carpeta = Platform.environment['CAPTURAS'];
  if (carpeta == null) return;
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
  });
  await tester.pump();
  await tester.runAsync(() async {
    final capa = _claveCaptura.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final imagen = await capa.toImage(pixelRatio: escala);
    final bytes = await imagen.toByteData(format: ui.ImageByteFormat.png);
    await File('$carpeta/$nombre.png').create(recursive: true).then((f) => f.writeAsBytes(bytes!.buffer.asUint8List()));
  });
}

/// Hace una petición cualquiera para ver cómo reacciona la app a su error.
Future<void> provocar(WidgetTester tester, Entorno e, String ruta) async {
  unawaited(e.contenedor.read(apiProvider).get(ruta).then((_) {}, onError: (_) {}));
  await asentar(tester);
}

/// Anota los enlaces que la app pide abrir. `abre: false` simula un teléfono sin aplicación para ellos.
List<String> anotarEnlaces(WidgetTester tester, {bool abre = true}) {
  final enlaces = <String>[];
  const canal = MethodChannel('plugins.flutter.io/url_launcher');
  final mensajero = tester.binding.defaultBinaryMessenger;
  mensajero.setMockMethodCallHandler(canal, (llamada) async {
    if (llamada.method == 'launch') enlaces.add((llamada.arguments as Map)['url'] as String);
    return abre;
  });
  addTearDown(() => mensajero.setMockMethodCallHandler(canal, null));
  return enlaces;
}
