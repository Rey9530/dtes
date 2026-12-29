import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../nucleo/api.dart';
import '../../nucleo/sesion.dart';

/// Facturas que Hacienda no ha aceptado y el catálogo de motivos de contingencia.
class ConErrores {
  ConErrores.deJson(Map<String, dynamic> j) : documentos = (j['facturas'] as List).cast();

  final List<Map<String, dynamic>> documentos;
}

final erroresProvider = FutureProvider.autoDispose<ConErrores>((ref) async {
  ref.watch(cambiosProvider);
  return ConErrores.deJson(await ref.read(apiProvider).get('/facturacion/factura/listado_error_dte'));
});
