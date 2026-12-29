import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'diseno/diseno.dart';
import 'nucleo/sesion.dart';
import 'rutas.dart';

class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(onResume: () => ref.read(sesionProvider.notifier).renovarSiHaceFalta());
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'HelixSYS ERP',
    debugShowCheckedModeBanner: false,
    routerConfig: ref.watch(rutasProvider),
    locale: const Locale('es', 'SV'),
    supportedLocales: const [Locale('es', 'SV'), Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: tema,
  );
}
