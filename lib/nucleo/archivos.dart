import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

final archivosProvider = Provider<Archivos>((ref) => const Archivos());

/// Compartir e imprimir documentos, sin conservar copias, y recordar el logo de la empresa.
class Archivos {
  const Archivos();

  Future<void> compartir(Uint8List bytes, String nombre) async {
    final carpeta = await Directory('${(await getTemporaryDirectory()).path}/compartir').create(recursive: true);
    final archivo = await File('${carpeta.path}/$nombre').writeAsBytes(bytes);
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile(archivo.path)]));
    } finally {
      // Quien lo recibe usa la copia que hace share_plus; esa se borra en [limpiar].
      await archivo.delete();
    }
  }

  Future<void> imprimir(Uint8List bytes, String nombre) =>
      Printing.layoutPdf(name: nombre, onLayout: (_) async => bytes);

  Future<File> _logo() async => File('${(await getApplicationSupportDirectory()).path}/logo');

  Future<Uint8List?> leerLogo() async {
    final archivo = await _logo();
    return archivo.existsSync() ? archivo.readAsBytes() : null;
  }

  /// Con `null` borra el que hubiera.
  Future<void> guardarLogo(Uint8List? bytes) async {
    final archivo = await _logo();
    if (bytes != null) {
      await archivo.writeAsBytes(bytes);
    } else if (archivo.existsSync()) {
      await archivo.delete();
    }
  }

  /// Al abrir la app y al cerrar sesión.
  Future<void> limpiar() async {
    try {
      final temporal = (await getTemporaryDirectory()).path;
      for (final nombre in const ['compartir', 'share_plus']) {
        final carpeta = Directory('$temporal/$nombre');
        if (carpeta.existsSync()) await carpeta.delete(recursive: true);
      }
    } on Object {
      // No impide usar la app; se vuelve a intentar la próxima vez.
    }
  }
}
