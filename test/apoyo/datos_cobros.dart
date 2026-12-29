import 'package:helixsys_erp/nucleo/formatos.dart';

import 'apoyo.dart';

Map<String, dynamic> abono(int id, double monto, {String metodo = 'Transferencia', String nota = ''}) => {
  'id_abono': id,
  'fecha_abono': '2026-12-${'$id'.padLeft(2, '0')}T15:30:00.000Z',
  'monto_abono': monto,
  'referencia_pago': 'REF-$id', //
  'comentario': nota, 'estado': 'ACTIVO', 'Metodo': {'nombre': metodo},
  'Usuarios': {'nombres': 'Andrea', 'apellidos': 'Molina'},
};

/// [dias] que faltan para vencer, contados desde hoy.
Map<String, dynamic> cuenta(
  int id,
  String cliente,
  String tipo,
  int numero,
  int dias,
  double total, {
  int idCliente = 12,
  List<Map<String, dynamic>> abonos = const [],
}) {
  final h = hoy();
  String dia(int mas) => DateTime.utc(h.year, h.month, h.day + mas, 18).toIso8601String();
  return {
    'id_factura': id, 'id_cliente': idCliente, 'cliente': cliente, 'numero_factura': '$numero'.padLeft(10, '0'), //
    'fecha_creacion': dia(dias - 30), 'fecha_de_pago': dia(dias), 'total': total, 'AbonoCpc': abonos,
    'numero_control': 'DTE-03-M001P001-${'$numero'.padLeft(15, '0')}',
    'codigo_generacion': '00000000-0000-4000-8000-${'$numero'.padLeft(12, '0')}',
    'sello_recibido': '2026${'$numero'.padLeft(36, '0')}',
    'Bloque': {
      'Tipo': {'nombre': tipo},
    },
  };
}

const _ccf = 'Comprobante de crédito fiscal';
final dosAbonos = [abono(5, 120, metodo: 'Efectivo'), abono(18, 80, nota: 'Segundo abono')];
Map<String, dynamic> roble280([List<Map<String, dynamic>>? abonos]) =>
    cuenta(280, 'Distribuidora El Roble', _ccf, 280, 0, 565, abonos: abonos ?? dosAbonos);

final cuentas = [
  cuenta(902, 'Carlos Menjívar', 'Factura', 902, -38, 265.75, idCliente: 9),
  cuenta(247, 'Panadería San Miguel', _ccf, 247, -30, 678, idCliente: 10, abonos: [abono(3, 78)]),
  roble280(),
  cuenta(282, 'Hotel Brisas del Lago', _ccf, 282, 2, 339.25, idCliente: 14),
  cuenta(305, 'Distribuidora El Roble', _ccf, 305, 17, 400),
];

Map<String, dynamic> listaCobros(List<Map<String, dynamic>> filas) {
  double abonado(Map<String, dynamic> f) => (f['AbonoCpc'] as List).fold(0, (s, a) => s + (a['monto_abono'] as double));
  return {
    'data': filas,
    'total': filas.length,
    'monto_total': filas.fold<double>(0, (s, f) => s + (f['total'] as double) - abonado(f)),
  };
}

/// Responde según el cliente pedido, como el servidor.
void responderCobros(Entorno e, List<Map<String, dynamic>> filas) =>
    e.servidor.respuestas['GET /facturacion/cxc/listado-cxc'] = (p) => listaCobros([
      for (final f in filas)
        if (p.consulta['id_cliente'] == 0 || p.consulta['id_cliente'] == f['id_cliente']) f,
    ]);
