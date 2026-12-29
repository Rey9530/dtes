import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../nucleo/api.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';

/// Ventas de hoy y del mes. `bruta` lleva IVA; `neta`, no.
class Indicadores {
  Indicadores.deJson(Map<String, dynamic> j)
    : hoy = Ventas._(j, 'Hoy'),
      mes = Ventas._(j, 'Mes'),
      crecimiento = aNumero(j['crecimientoMensualBruto']);

  final Ventas hoy;
  final Ventas mes;

  /// Porcentaje frente al mes anterior; 0 si no cambió o no hubo ventas.
  final double crecimiento;
}

class Ventas {
  Ventas._(Map<String, dynamic> j, String periodo)
    : bruta = aNumero(j['ventaBruta$periodo']),
      iva = aNumero(j['iva$periodo']),
      neta = aNumero(j['ventas$periodo']),
      ticket = aNumero(j['ticketBruto$periodo']),
      transacciones = aEntero(j['transacciones$periodo']);

  final double bruta;
  final double iva;
  final double neta;
  final double ticket;
  final int transacciones;
}

class ResumenPorCobrar {
  ResumenPorCobrar.deJson(Map<String, dynamic> j)
    : pendiente = aNumero(j['totalPendiente']),
      vencido = aNumero(j['totalVencido']),
      proximo = aNumero(j['proximosVencimientos']),
      facturas = aEntero(j['numeroFacturasPendientes']);

  final double pendiente;
  final double vencido;
  final double proximo;
  final int facturas;
}

final indicadoresProvider = FutureProvider.autoDispose<Indicadores>((ref) async {
  ref.watch(cambiosProvider);
  return Indicadores.deJson(await ref.read(apiProvider).get('/facturacion/graficas/dashboard-kpis'));
});

final resumenPorCobrarProvider = FutureProvider.autoDispose<ResumenPorCobrar>((ref) async {
  ref.watch(cambiosProvider);
  return ResumenPorCobrar.deJson(await ref.read(apiProvider).get('/facturacion/graficas/cuentas-por-cobrar'));
});
