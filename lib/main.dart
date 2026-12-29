import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'nucleo/archivos.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const Archivos().limpiar();
  // Sin reintentos automáticos: cada pantalla ofrece su botón «Reintentar».
  runApp(ProviderScope(retry: (_, _) => null, child: const App()));
}
