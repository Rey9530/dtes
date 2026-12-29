import 'package:flutter/foundation.dart';

/// Producción solo en la versión de lanzamiento. En depuración, `10.0.2.2` es el equipo visto desde el
/// emulador; para un teléfono real: `flutter run --dart-define=API_URL=http://IP-DEL-EQUIPO:3001`.
const urlApi = kReleaseMode
    ? 'https://dtes-bk.helixsys.dev'
    : String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:3001');

const whatsappSoporte = 'https://wa.me/50360004443';
const correoSoporte = 'asistencia@helixsys.dev';
