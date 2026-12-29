import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Sin reintentos automáticos: cada pantalla ofrece su botón «Reintentar».
  runApp(ProviderScope(retry: (_, _) => null, child: const App()));
}
