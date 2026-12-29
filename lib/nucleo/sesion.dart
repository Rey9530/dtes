import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';
import 'archivos.dart';
import 'errores.dart';
import 'formatos.dart';

/// Lo que la app recuerda de quien entró.
class Usuario {
  const Usuario({
    required this.id,
    required this.correo,
    required this.nombres,
    required this.apellidos,
    required this.empresa,
    this.imprimeTicket = false,
  });

  Usuario.deJson(Map<String, dynamic> j)
    : id = aEntero(j['id']),
      correo = aTexto(j['usuario']),
      nombres = aTexto(j['nombres']),
      apellidos = aTexto(j['apellidos']),
      empresa = aTexto(j['nombre_comercial']).isNotEmpty ? aTexto(j['nombre_comercial']) : aTexto(j['nombre_sistema']),
      imprimeTicket = j['tipo_impresion'] == 'TICKET';

  final int id;
  final String correo;
  final String nombres;
  final String apellidos;
  final String empresa;

  /// La empresa imprime en ticket, no solo en hoja carta.
  final bool imprimeTicket;

  String get nombreCompleto => '$nombres $apellidos'.trim();

  String get iniciales => [nombres, apellidos].where((p) => p.isNotEmpty).map((p) => p[0].toUpperCase()).join();

  Usuario conNombre(String nombres, String apellidos) => Usuario(
    id: id,
    correo: correo,
    nombres: nombres,
    apellidos: apellidos,
    empresa: empresa,
    imprimeTicket: imprimeTicket,
  );

  Map<String, dynamic> aJson() => {
    'id': id,
    'usuario': correo,
    'nombres': nombres,
    'apellidos': apellidos,
    'nombre_sistema': empresa,
    'tipo_impresion': imprimeTicket ? 'TICKET' : 'NINGUNO',
  };
}

enum FaseSesion { cargando, cerrada, abierta, bloqueada }

class Sesion {
  const Sesion(this.fase, {this.usuario, this.vencida = false});

  final FaseSesion fase;
  final Usuario? usuario;

  /// Se cerró porque el token dejó de servir, no porque el usuario salió.
  final bool vencida;
}

/// Donde se guarda la sesión: el almacenamiento cifrado del sistema.
abstract interface class Almacen {
  Future<String?> leer(String clave);
  Future<void> guardar(String clave, String? valor);
}

class AlmacenSeguro implements Almacen {
  static const _almacen = FlutterSecureStorage();

  @override
  Future<String?> leer(String clave) => _almacen.read(key: clave);

  @override
  Future<void> guardar(String clave, String? valor) => _almacen.write(key: clave, value: valor);
}

final almacenProvider = Provider<Almacen>((ref) => AlmacenSeguro());

/// Venta en curso; se borra al cerrar sesión.
const claveVenta = 'venta';

/// Cambia cuando la app crea, anula o cobra algo. Las listas y totales lo observan para volver a cargarse.
final cambiosProvider = NotifierProvider<Cambios, int>(Cambios.new);

class Cambios extends Notifier<int> {
  @override
  int build() => 0;

  void avisar() => state++;
}

/// Logo de la empresa que entró, o `null` si no tiene. Va aparte de la sesión porque puede pesar más de 1 MB.
final logoProvider = NotifierProvider<Logo, Uint8List?>(Logo.new);

class Logo extends Notifier<Uint8List?> {
  @override
  Uint8List? build() => null;

  Future<void> recuperar() async {
    try {
      state = await ref.read(archivosProvider).leerLogo();
    } on Object {
      // Sin logo la app funciona igual; vuelve a llegar al renovar la sesión.
    }
  }

  /// Recibe la imagen como la envía el servidor: `data:image/png;base64,…`, vacía o nula.
  Future<void> cambiar(String imagen) async {
    Uint8List? bytes;
    try {
      if (imagen.isNotEmpty) bytes = base64Decode(imagen.split(',').last.trim());
    } on FormatException {
      // Imagen dañada: como si no tuviera.
    }
    state = bytes;
    try {
      await ref.read(archivosProvider).guardarLogo(bytes);
    } on Object {
      // Se ve mientras la app siga abierta.
    }
  }
}

final sesionProvider = NotifierProvider<ControlSesion, Sesion>(ControlSesion.new);

class ControlSesion extends Notifier<Sesion> {
  static const _clave = 'sesion';
  static const _cadaCuanto = Duration(days: 1);

  late DateTime _renovada;

  Api get _api => ref.read(apiProvider);

  @override
  Sesion build() {
    _api
      ..alCaducar = _caducar
      ..alSuspender = () {
        if (state.usuario != null) state = Sesion(FaseSesion.bloqueada, usuario: state.usuario);
      };
    Future(_recuperar);
    return const Sesion(FaseSesion.cargando);
  }

  /// Al abrir la app se entra con lo guardado, sin esperar a la red.
  Future<void> _recuperar() async {
    try {
      final guardado = await ref.read(almacenProvider).leer(_clave);
      if (guardado != null) {
        final j = jsonDecode(guardado) as Map<String, dynamic>;
        _api.token = j['token'] as String;
        _renovada = DateTime.parse(j['renovada'] as String);
        final usuario = Usuario.deJson(j['usuario'] as Map<String, dynamic>);
        await ref.read(logoProvider.notifier).recuperar();
        state = Sesion(FaseSesion.abierta, usuario: usuario);
        await renovarSiHaceFalta();
        return;
      }
    } on Object {
      // Datos dañados o ilegibles: se vuelve a pedir el ingreso.
      _api.token = null;
    }
    state = const Sesion(FaseSesion.cerrada);
  }

  Future<void> entrar(String correo, String clave) async {
    final datos = await _api.post('/auth/sign-in', {'usuario': correo, 'password': clave, 'origen': 'app'});
    await _abrir(datos as Map<String, dynamic>);
  }

  /// El token dura 30 días. Se cambia por uno nuevo una vez al día, al abrir la app o volver a ella.
  Future<void> renovarSiHaceFalta() async {
    if (state.fase != FaseSesion.abierta || DateTime.now().difference(_renovada) < _cadaCuanto) return;
    final antes = _api.token;
    try {
      final datos = await _api.post('/auth/sign-in-with-token');
      if (_api.token == antes) await _abrir(datos as Map<String, dynamic>);
    } on ErrorApi {
      // Sin conexión se sigue con el token actual; el 401 y el 402 ya se atendieron en la API.
    }
  }

  /// «Reintentar» en Cuenta bloqueada. Devuelve `false` si sigue bloqueada.
  Future<bool> consultarCuenta() async {
    final datos = await _api.get('/suscripcion/estado', consulta: {'refrescar': 1}) as Map<String, dynamic>;
    if (datos['estado'] == 'bloqueado') return false;
    state = Sesion(FaseSesion.abierta, usuario: state.usuario);
    return true;
  }

  Future<void> cambiarNombre(String nombres, String apellidos) async {
    state = Sesion(state.fase, usuario: state.usuario!.conNombre(nombres, apellidos));
    await _guardar();
  }

  Future<void> salir() => _cerrar(vencida: false);

  void _caducar() {
    if (_api.token != null) _cerrar(vencida: true);
  }

  Future<void> _abrir(Map<String, dynamic> datos) async {
    _api.token = datos['token'] as String;
    _renovada = DateTime.now();
    state = Sesion(FaseSesion.abierta, usuario: Usuario.deJson(datos));
    await _guardar();
    await ref.read(logoProvider.notifier).cambiar(aTexto(datos['icono_sistema']));
  }

  Future<void> _cerrar({required bool vencida}) async {
    _api.token = null;
    state = Sesion(FaseSesion.cerrada, vencida: vencida);
    unawaited(ref.read(archivosProvider).limpiar());
    final almacen = ref.read(almacenProvider);
    await almacen.guardar(_clave, null);
    // Si solo venció la sesión, la venta espera a que el mismo usuario vuelva a entrar.
    if (!vencida) await almacen.guardar(claveVenta, null);
    await ref.read(logoProvider.notifier).cambiar('');
  }

  Future<void> _guardar() => ref
      .read(almacenProvider)
      .guardar(
        _clave,
        jsonEncode({'token': _api.token, 'renovada': _renovada.toIso8601String(), 'usuario': state.usuario!.aJson()}),
      );
}
